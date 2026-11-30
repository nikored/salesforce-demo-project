/**
 * Async intake for Experience Cloud (and LWC) booking requests. Runs as
 * Automated Process so Secure Guest User Record Access never blocks Flight
 * seat updates or Booking/Ticket inserts. For each Booking_Requested__e
 * payload: allocate seats → insert Pending rows → enqueue confirmation.
 * Intake failures persist a Failed booking (keyed by Idempotency_Key) and
 * publish Booking_Failed__e so Agent empApi / Portal Refresh can resolve.
 */
public class BookingIntakeQueueable implements Queueable {
  private final List<IntakeRequest> requests;

  public BookingIntakeQueueable(List<IntakeRequest> requests) {
    this.requests = requests != null ? requests : new List<IntakeRequest>();
  }

  public static void enqueue(List<IntakeRequest> requests) {
    if (requests == null || requests.isEmpty()) {
      return;
    }
    // Always enqueue: payload events have no Booking__c yet, so the
    // confirmation lossy-guard / DraftExpiry recovery path cannot recover a
    // skipped intake. Idempotency_Key__c dedupes concurrent materialization.
    System.enqueueJob(new BookingIntakeQueueable(requests));
  }

  public void execute(QueueableContext context) {
    BookingDao bookingDao = new BookingDao();
    TicketDao ticketDao = new TicketDao();
    ISeatInventoryService seatService = new SeatInventoryService();
    FlightDao flightDao = new FlightDao();
    List<Id> bookingIdsForConfirm = new List<Id>();

    for (IntakeRequest intake : requests) {
      if (intake == null || intake.request == null) {
        continue;
      }
      if (String.isNotBlank(intake.request.idempotencyKey)) {
        Booking__c existing = bookingDao.findByIdempotencyKey(
          intake.request.idempotencyKey
        );
        if (existing != null) {
          if (existing.Status__c == 'Pending') {
            bookingIdsForConfirm.add(existing.Id);
          }
          continue;
        }
      }
      try {
        Id bookingId = materializePending(
          intake,
          bookingDao,
          ticketDao,
          seatService,
          flightDao
        );
        bookingIdsForConfirm.add(bookingId);
      } catch (Exception e) {
        persistIntakeFailure(intake, e, bookingDao);
      }
    }

    if (!bookingIdsForConfirm.isEmpty()) {
      // Production: enqueue confirmation in a new transaction (callouts after
      // intake DML are illegal in the same txn). Tests skip the chain —
      // stack depth forbids it, and callout-after-DML would fail inline;
      // BookingConfirmationQueueableTest covers the confirm leg separately.
      if (!Test.isRunningTest()) {
        BookingConfirmationQueueable.enqueue(bookingIdsForConfirm);
      }
    }
  }

  private static Id materializePending(
    IntakeRequest intake,
    BookingDao bookingDao,
    TicketDao ticketDao,
    ISeatInventoryService seatService,
    FlightDao flightDao
  ) {
    BookingRequestData request = intake.request;
    List<String> seats = seatService.allocateSeats(
      request.flightId,
      request.cabin,
      request.passengers.size()
    );
    Flight__c flight = flightDao.findById(request.flightId);
    Decimal farePerTicket = BookingService.farePerTicket(flight, request.cabin);

    Booking__c booking = bookingDao.insertBookingForAutomation(
      new Booking__c(
        Booker__c = request.contactId,
        Source__c = intake.source,
        Status__c = 'Pending',
        Idempotency_Key__c = request.idempotencyKey
      )
    );
    ticketDao.insertTicketsForAutomation(
      BookingService.buildTickets(booking.Id, request, seats, farePerTicket)
    );
    return booking.Id;
  }

  private static void persistIntakeFailure(
    IntakeRequest intake,
    Exception e,
    BookingDao bookingDao
  ) {
    String message = e.getMessage();
    if (String.isBlank(message)) {
      message = 'Booking intake failed.';
    }
    Booking__c failed = bookingDao.insertBookingForAutomation(
      new Booking__c(
        Booker__c = intake.request.contactId,
        Source__c = intake.source,
        Status__c = 'Failed',
        Idempotency_Key__c = intake.request.idempotencyKey,
        Failure_Reason__c = message.abbreviate(32768)
      )
    );
    EventBus.publish(
      new Booking_Failed__e(
        Booking_Id__c = failed.Id,
        Booking_Number__c = failed.Name,
        Idempotency_Key__c = intake.request.idempotencyKey,
        Error_Code__c = e instanceof SeatUnavailableException
          ? 'SeatUnavailable'
          : 'IntakeFailed',
        Error_Message__c = message.abbreviate(255),
        Successful_Ids__c = '',
        Failed_Ids__c = String.valueOf(failed.Id)
      )
    );
  }

  /**
   * Deserialized PE payload handed from BookingRequestedTriggerHandler.
   */
  public class IntakeRequest {
    public BookingRequestData request;
    public String source;

    public IntakeRequest(BookingRequestData request, String source) {
      this.request = request;
      this.source = source;
    }
  }
}
