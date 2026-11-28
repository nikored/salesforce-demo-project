/**
 * Transaction Finalizer for BookingConfirmationQueueable. When the
 * queueable itself dies on an unhandled exception (limit, unexpected null),
 * the tickets were never written and the bookings would sit Pending
 * forever. The finalizer fails them cleanly, releases their seats and
 * announces Booking_Failed__e so subscribers see the saga close.
 *
 * Deeper back-off retry via System.AsyncOptions (delay) is a documented
 * follow-up, same as FlightPublishQueueable: transient SondaHub faults are
 * already handled per ticket inside the queueable, and DraftExpirySchedulable
 * sweeps whatever remains.
 */
public class BookingConfirmationFinalizer implements Finalizer {
  private final List<Id> bookingIds;

  public BookingConfirmationFinalizer(List<Id> bookingIds) {
    this.bookingIds = bookingIds != null ? bookingIds : new List<Id>();
  }

  public void execute(FinalizerContext context) {
    if (
      context.getResult() == ParentJobResult.SUCCESS || bookingIds.isEmpty()
    ) {
      return;
    }
    handleFailure(
      bookingIds,
      'The confirmation job crashed: ' + context.getException()?.getMessage()
    );
  }

  /**
   * Terminal cleanup for a crashed confirmation run: fails the bookings,
   * releases their tickets and seats, and announces Booking_Failed__e.
   * Split out so tests can exercise it without a FinalizerContext.
   */
  @TestVisible
  private void handleFailure(List<Id> failedBookingIds, String message) {
    TicketDao ticketDao = new TicketDao();
    List<Ticket__c> tickets = ticketDao.findByBookingIds(
      new Set<Id>(failedBookingIds)
    );
    List<Ticket__c> pending = new List<Ticket__c>();
    Map<Id, Integer> countsByFlight = new Map<Id, Integer>();
    for (Ticket__c ticket : tickets) {
      if (ticket.Status__c != 'Pending') {
        continue;
      }
      pending.add(ticket);
      Integer count = countsByFlight.containsKey(ticket.Flight__c)
        ? countsByFlight.get(ticket.Flight__c)
        : 0;
      countsByFlight.put(ticket.Flight__c, count + 1);
    }

    List<Booking__c> bookingOutcomes = new List<Booking__c>();
    List<Booking_Failed__e> events = new List<Booking_Failed__e>();
    String reason = String.isNotBlank(message)
      ? message.abbreviate(1000)
      : 'The confirmation job crashed.';
    for (Id bookingId : failedBookingIds) {
      bookingOutcomes.add(
        new Booking__c(
          Id = bookingId,
          Status__c = 'Failed',
          Failure_Reason__c = reason
        )
      );
      events.add(
        new Booking_Failed__e(
          Booking_Id__c = bookingId,
          Error_Code__c = 'ConfirmationCrashed',
          Error_Message__c = reason
        )
      );
    }
    new BookingDao().updateOutcomes(bookingOutcomes);
    ticketDao.releaseTickets(pending, 'Failed');

    ISeatInventoryService seats = new SeatInventoryService();
    for (Id flightId : countsByFlight.keySet()) {
      seats.releaseSeats(flightId, countsByFlight.get(flightId));
    }
    if (!events.isEmpty()) {
      EventBus.publish(events);
    }
  }
}
