/**
 * Confirmation leg of the booking saga (Request and Reply async,
 * ProjectGoals §5.6): one SondaHub CreateBooking callout per Pending ticket,
 * then a single bulk write of outcomes and the result events.
 *
 * Batched by design like FlightPublishQueueable: one execution confirms up
 * to MAX_TICKETS_PER_EXECUTION tickets (the platform allows 100 callouts per
 * transaction) and chains itself while tickets remain. All callouts happen
 * before any DML — outcomes are collected in memory, because a callout after
 * uncommitted work is rejected by the platform.
 *
 * Salesforce is the source of truth: the local booking already exists as
 * Pending; a confirmed callout only writes the hub's locator and id back
 * onto the ticket, and a fault marks the ticket Failed and gives the seat
 * back. Writers stay serialized through the session-token replay in
 * SondaFlightsGateway (§5.3).
 */
public class BookingConfirmationQueueable implements Queueable, Database.AllowsCallouts {
  @TestVisible
  private static final Integer MAX_TICKETS_PER_EXECUTION = 90;

  private final List<Id> bookingIds;
  private final IFlightSoapGateway gateway;

  public BookingConfirmationQueueable(List<Id> bookingIds) {
    this(bookingIds, new SondaFlightsGateway());
  }

  @TestVisible
  private BookingConfirmationQueueable(
    List<Id> bookingIds,
    IFlightSoapGateway gateway
  ) {
    this.bookingIds = bookingIds != null ? bookingIds : new List<Id>();
    this.gateway = gateway;
  }

  /**
   * Enqueues a confirmation run unless one is already queued or running.
   * The enqueue is intentionally lossy — DraftExpirySchedulable re-enqueues
   * stale Pending bookings, so a skipped enqueue is recovered, not lost.
   * The finalizer is attached inside execute() via System.attachFinalizer.
   */
  public static void enqueue(List<Id> bookingIds) {
    if (bookingIds == null || bookingIds.isEmpty()) {
      return;
    }
    // Skip the active-job guard in tests: AsyncApexJob is org-visible and
    // parallel test classes can see each other's Queued/Processing rows,
    // which would silently drop the enqueue and leave bookings Pending.
    if (!Test.isRunningTest()) {
      Integer active = [
        SELECT COUNT()
        FROM AsyncApexJob
        WHERE
          ApexClass.Name = 'BookingConfirmationQueueable'
          AND Status IN ('Holding', 'Queued', 'Preparing', 'Processing')
      ];
      if (active > 0) {
        return;
      }
    }
    System.enqueueJob(new BookingConfirmationQueueable(bookingIds));
  }

  public void execute(QueueableContext context) {
    attachFinalizer();
    TicketDao ticketDao = new TicketDao();
    List<Ticket__c> pending = ticketDao.findPendingForConfirmation(
      new Set<Id>(bookingIds)
    );
    if (pending.isEmpty()) {
      return;
    }

    Integer split = Math.min(pending.size(), MAX_TICKETS_PER_EXECUTION);
    List<Ticket__c> batch = new List<Ticket__c>();
    for (Integer i = 0; i < split; i++) {
      batch.add(pending[i]);
    }

    // All callouts first, outcomes in memory; one DML after the loop.
    List<Ticket__c> outcomes = new List<Ticket__c>();
    Map<Id, TicketFailure> failures = new Map<Id, TicketFailure>();
    for (Ticket__c ticket : batch) {
      try {
        BookingData created = gateway.createBooking(toDraft(ticket));
        outcomes.add(
          new Ticket__c(
            Id = ticket.Id,
            Status__c = 'Confirmed',
            Locator__c = created.locator,
            External_Id__c = correlationKey(ticket.Id, created.externalId)
          )
        );
      } catch (Exception e) {
        // Clear the (Flight, Seat) unique key so the seat can be resold —
        // same contract as TicketDao.releaseTickets / the finalizer.
        outcomes.add(
          new Ticket__c(
            Id = ticket.Id,
            Status__c = 'Failed',
            Flight_Seat_Key__c = null
          )
        );
        failures.put(ticket.Id, new TicketFailure(e));
      }
    }

    ticketDao.updateOutcomes(outcomes);
    writeBookingOutcomes(batch, failures);
    releaseFailedSeats(batch, failures.keySet());
    publishResultEvents(batch, failures);
    SondaFlightsGateway.flush();

    if (pending.size() > split) {
      List<Id> remainder = new List<Id>(bookingIds);
      System.enqueueJob(new BookingConfirmationQueueable(remainder, gateway));
    }
  }

  /**
   * Attaches the crash-recovery finalizer. System.attachFinalizer is only
   * allowed from a genuinely enqueued job, so tests invoking execute()
   * directly skip it (the queueable tests cover the failure handling through
   * BookingConfirmationFinalizer.handleFailure directly).
   */
  private void attachFinalizer() {
    if (Test.isRunningTest()) {
      return;
    }
    System.attachFinalizer(new BookingConfirmationFinalizer(bookingIds));
  }

  /**
   * Rolls the ticket outcomes up to their bookings: all tickets Confirmed →
   * Confirmed; none → Failed; otherwise Partially Failed.
   */
  private void writeBookingOutcomes(
    List<Ticket__c> batch,
    Map<Id, TicketFailure> failures
  ) {
    Set<Id> failedTicketIds = failures.keySet();
    Map<Id, List<Ticket__c>> byBooking = new Map<Id, List<Ticket__c>>();
    for (Ticket__c ticket : batch) {
      if (!byBooking.containsKey(ticket.Booking__c)) {
        byBooking.put(ticket.Booking__c, new List<Ticket__c>());
      }
      byBooking.get(ticket.Booking__c).add(ticket);
    }
    List<Booking__c> outcomes = new List<Booking__c>();
    for (Id bookingId : byBooking.keySet()) {
      List<Ticket__c> tickets = byBooking.get(bookingId);
      Integer failed = 0;
      String failureReason;
      for (Ticket__c ticket : tickets) {
        if (failedTicketIds.contains(ticket.Id)) {
          failed++;
          if (failureReason == null && failures.containsKey(ticket.Id)) {
            failureReason = failures.get(ticket.Id).message;
          }
        }
      }
      String status = failed == 0
        ? 'Confirmed'
        : (failed == tickets.size() ? 'Failed' : 'Partially Failed');
      Booking__c outcome = new Booking__c(Id = bookingId, Status__c = status);
      if (failed > 0 && String.isNotBlank(failureReason)) {
        outcome.Failure_Reason__c = failureReason.abbreviate(1000);
      } else if (failed == 0) {
        outcome.Failure_Reason__c = null;
      }
      outcomes.add(outcome);
    }
    new BookingDao().updateOutcomes(outcomes);
  }

  /**
   * Failed tickets give their seats back so the flight can resell them;
   * Confirmed tickets keep theirs. Releases are grouped per flight so the
   * inventory lock is taken once per flight.
   */
  private void releaseFailedSeats(
    List<Ticket__c> batch,
    Set<Id> failedTicketIds
  ) {
    if (failedTicketIds.isEmpty()) {
      return;
    }
    Map<Id, Integer> countsByFlight = new Map<Id, Integer>();
    for (Ticket__c ticket : batch) {
      if (failedTicketIds.contains(ticket.Id)) {
        Integer count = countsByFlight.containsKey(ticket.Flight__c)
          ? countsByFlight.get(ticket.Flight__c)
          : 0;
        countsByFlight.put(ticket.Flight__c, count + 1);
      }
    }
    ISeatInventoryService seats = new SeatInventoryService();
    for (Id flightId : countsByFlight.keySet()) {
      seats.releaseSeats(flightId, countsByFlight.get(flightId));
    }
  }

  private void publishResultEvents(
    List<Ticket__c> batch,
    Map<Id, TicketFailure> failures
  ) {
    Map<Id, List<Ticket__c>> byBooking = new Map<Id, List<Ticket__c>>();
    for (Ticket__c ticket : batch) {
      if (!byBooking.containsKey(ticket.Booking__c)) {
        byBooking.put(ticket.Booking__c, new List<Ticket__c>());
      }
      byBooking.get(ticket.Booking__c).add(ticket);
    }
    List<Booking_Confirmed__e> confirmedEvents = new List<Booking_Confirmed__e>();
    List<Booking_Failed__e> failedEvents = new List<Booking_Failed__e>();
    for (Id bookingId : byBooking.keySet()) {
      List<Ticket__c> tickets = byBooking.get(bookingId);
      Integer failed = 0;
      Decimal totalFare = 0;
      for (Ticket__c ticket : tickets) {
        if (failures.containsKey(ticket.Id)) {
          failed++;
        }
        totalFare += ticket.Fare__c != null ? ticket.Fare__c : 0;
      }
      if (failed == 0) {
        confirmedEvents.add(
          new Booking_Confirmed__e(
            Booking_Id__c = bookingId,
            Booking_Number__c = tickets[0].Booking__r.Name,
            Locator_Count__c = tickets.size(),
            Total_Fare__c = totalFare
          )
        );
      } else {
        TicketFailure first = null;
        for (Ticket__c ticket : tickets) {
          if (failures.containsKey(ticket.Id)) {
            first = failures.get(ticket.Id);
            break;
          }
        }
        failedEvents.add(
          new Booking_Failed__e(
            Booking_Id__c = bookingId,
            Booking_Number__c = tickets[0].Booking__r.Name,
            Error_Code__c = first.code != null
              ? first.code.abbreviate(255)
              : 'ConfirmationFailed',
            Error_Message__c = first.message != null
              ? first.message.abbreviate(255)
              : 'Booking confirmation failed.'
          )
        );
      }
    }
    if (!confirmedEvents.isEmpty()) {
      EventBus.publish(confirmedEvents);
    }
    if (!failedEvents.isEmpty()) {
      EventBus.publish(failedEvents);
    }
  }

  /**
   * Builds the SondaHub draft for one ticket. The hub flight id is the
   * numeric suffix of Flight__c.External_Id__c (the correlation key from
   * FlightPublishQueueable); when absent (flight not published) nothing is
   * sent and the mock accepts it — Salesforce stays the source of truth.
   */
  private static BookingData toDraft(Ticket__c ticket) {
    BookingData draft = new BookingData();
    draft.sondaFlightId = sondaFlightId(ticket.Flight__r?.External_Id__c);
    draft.cabin = ticket.Cabin__c;
    draft.seat = ticket.Seat__c;
    draft.bags = ticket.Bags__c != null ? ticket.Bags__c.intValue() : 0;
    draft.fare = ticket.Fare__c;
    draft.firstName = ticket.Passenger_First_Name__c;
    draft.lastName = ticket.Passenger_Last_Name__c;
    return draft;
  }

  @TestVisible
  private static String sondaFlightId(String externalId) {
    if (String.isBlank(externalId)) {
      return null;
    }
    String suffix = externalId.substringAfterLast('-');
    return Pattern.matches('\\d+', suffix) ? suffix : null;
  }

  /**
   * Same mock-server artifact as FlightPublishQueueable: SondaHub's
   * created-record ids reset with the seed, so the raw id is not unique over
   * time and Ticket__c.External_Id__c is unique. The stored correlation key
   * prefixes the local record Id.
   */
  @TestVisible
  private static String correlationKey(Id ticketId, String sondaId) {
    return String.isBlank(sondaId) ? null : ticketId + '-' + sondaId;
  }

  /**
   * A ticket whose confirmation faulted, with the failure reason for the
   * Booking_Failed__e payload.
   */
  private class TicketFailure {
    public final String code;
    public final String message;

    private TicketFailure(Exception e) {
      this.code = e instanceof IntegrationException
        ? 'SondaHubFault'
        : 'Unexpected';
      this.message = e.getMessage();
    }
  }
}
