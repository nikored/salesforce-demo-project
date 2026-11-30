/**
 * Modification saga (cancel / change cabin): UpdateBooking callouts first,
 * then one bulk local outcome write + flush (same callout-then-DML rules as
 * BookingConfirmationQueueable).
 */
public class BookingModificationQueueable implements Queueable, Database.AllowsCallouts {
  private final List<Id> bookingIds;
  private final IFlightSoapGateway gateway;

  public BookingModificationQueueable(List<Id> bookingIds) {
    this(bookingIds, new SondaFlightsGateway());
  }

  @TestVisible
  private BookingModificationQueueable(
    List<Id> bookingIds,
    IFlightSoapGateway gateway
  ) {
    this.bookingIds = bookingIds != null ? bookingIds : new List<Id>();
    this.gateway = gateway;
  }

  public static void enqueue(List<Id> bookingIds) {
    if (bookingIds == null || bookingIds.isEmpty()) {
      return;
    }
    if (!Test.isRunningTest()) {
      Integer active = [
        SELECT COUNT()
        FROM AsyncApexJob
        WHERE
          ApexClass.Name = 'BookingModificationQueueable'
          AND Status IN ('Holding', 'Queued', 'Preparing', 'Processing')
      ];
      if (active > 0) {
        return;
      }
    }
    System.enqueueJob(new BookingModificationQueueable(bookingIds));
  }

  public void execute(QueueableContext context) {
    BookingDao bookingDao = new BookingDao();
    TicketDao ticketDao = new TicketDao();
    Set<Id> ids = new Set<Id>(bookingIds);
    List<Ticket__c> tickets = ticketDao.findByBookingIds(ids);
    Map<Id, Booking__c> bookings = new Map<Id, Booking__c>();
    for (Id bookingId : ids) {
      Booking__c booking = bookingDao.findById(bookingId);
      if (booking != null) {
        bookings.put(bookingId, booking);
      }
    }

    Map<Id, List<Ticket__c>> ticketsByBooking = new Map<Id, List<Ticket__c>>();
    for (Ticket__c ticket : tickets) {
      if (!ticketsByBooking.containsKey(ticket.Booking__c)) {
        ticketsByBooking.put(ticket.Booking__c, new List<Ticket__c>());
      }
      ticketsByBooking.get(ticket.Booking__c).add(ticket);
    }

    List<Ticket__c> ticketOutcomes = new List<Ticket__c>();
    List<Booking__c> bookingOutcomes = new List<Booking__c>();
    Map<Id, Integer> seatsToRelease = new Map<Id, Integer>();
    Set<Id> failedTicketIds = new Set<Id>();

    for (Id bookingId : bookings.keySet()) {
      Booking__c booking = bookings.get(bookingId);
      String action = booking.Pending_Modification__c;
      List<Ticket__c> bookingTickets = ticketsByBooking.containsKey(bookingId)
        ? ticketsByBooking.get(bookingId)
        : new List<Ticket__c>();

      if (action == BookingService.ACTION_CANCEL) {
        processCancel(
          booking,
          bookingTickets,
          ticketOutcomes,
          bookingOutcomes,
          seatsToRelease,
          failedTicketIds
        );
      } else if (action == BookingService.ACTION_CHANGE_CABIN) {
        processChangeCabin(
          booking,
          bookingTickets,
          ticketOutcomes,
          bookingOutcomes,
          failedTicketIds
        );
      }
    }

    ticketDao.updateOutcomes(ticketOutcomes);
    bookingDao.updateOutcomes(bookingOutcomes);
    ISeatInventoryService seats = new SeatInventoryService();
    for (Id flightId : seatsToRelease.keySet()) {
      seats.releaseSeats(flightId, seatsToRelease.get(flightId));
    }
    SondaFlightsGateway.flush();
  }

  private void processCancel(
    Booking__c booking,
    List<Ticket__c> tickets,
    List<Ticket__c> ticketOutcomes,
    List<Booking__c> bookingOutcomes,
    Map<Id, Integer> seatsToRelease,
    Set<Id> failedTicketIds
  ) {
    Integer failed = 0;
    Integer cancelled = 0;
    for (Ticket__c ticket : tickets) {
      if (ticket.Status__c == 'Cancelled' || ticket.Status__c == 'Failed') {
        cancelled++;
        continue;
      }
      String hubId = hubBookingId(ticket.External_Id__c);
      if (String.isNotBlank(hubId)) {
        try {
          BookingData draft = new BookingData();
          draft.externalId = hubId;
          draft.status = 'cancelled';
          draft.cabin = ticket.Cabin__c;
          draft.seat = ticket.Seat__c;
          draft.bags = ticket.Bags__c != null ? ticket.Bags__c.intValue() : 0;
          draft.fare = ticket.Fare__c;
          draft.firstName = ticket.Passenger_First_Name__c;
          draft.lastName = ticket.Passenger_Last_Name__c;
          gateway.updateBooking(draft);
        } catch (Exception e) {
          failed++;
          failedTicketIds.add(ticket.Id);
          continue;
        }
      }
      ticketOutcomes.add(
        new Ticket__c(
          Id = ticket.Id,
          Status__c = 'Cancelled',
          Flight_Seat_Key__c = null
        )
      );
      cancelled++;
      Integer count = seatsToRelease.containsKey(ticket.Flight__c)
        ? seatsToRelease.get(ticket.Flight__c)
        : 0;
      seatsToRelease.put(ticket.Flight__c, count + 1);
    }

    String status = failed == 0
      ? 'Cancelled'
      : (cancelled == 0 ? booking.Status__c : 'Partially Failed');
    bookingOutcomes.add(
      new Booking__c(
        Id = booking.Id,
        Status__c = status,
        Pending_Modification__c = failed == 0
          ? null
          : booking.Pending_Modification__c
      )
    );
  }

  private void processChangeCabin(
    Booking__c booking,
    List<Ticket__c> tickets,
    List<Ticket__c> ticketOutcomes,
    List<Booking__c> bookingOutcomes,
    Set<Id> failedTicketIds
  ) {
    Integer failed = 0;
    for (Ticket__c ticket : tickets) {
      String hubId = hubBookingId(ticket.External_Id__c);
      if (String.isBlank(hubId)) {
        ticketOutcomes.add(
          new Ticket__c(
            Id = ticket.Id,
            Previous_Seat__c = null,
            Previous_Cabin__c = null
          )
        );
        continue;
      }
      try {
        BookingData draft = new BookingData();
        draft.externalId = hubId;
        draft.status = 'confirmed';
        draft.cabin = ticket.Cabin__c;
        draft.seat = ticket.Seat__c;
        draft.bags = ticket.Bags__c != null ? ticket.Bags__c.intValue() : 0;
        draft.fare = ticket.Fare__c;
        draft.firstName = ticket.Passenger_First_Name__c;
        draft.lastName = ticket.Passenger_Last_Name__c;
        gateway.updateBooking(draft);
        ticketOutcomes.add(
          new Ticket__c(
            Id = ticket.Id,
            Previous_Seat__c = null,
            Previous_Cabin__c = null
          )
        );
      } catch (Exception e) {
        failed++;
        failedTicketIds.add(ticket.Id);
        // Roll seats back to the previous cabin/seat.
        ticketOutcomes.add(
          new Ticket__c(
            Id = ticket.Id,
            Seat__c = ticket.Previous_Seat__c,
            Cabin__c = ticket.Previous_Cabin__c,
            Flight_Seat_Key__c = ticket.Flight__c +
              '|' +
              ticket.Previous_Seat__c,
            Previous_Seat__c = null,
            Previous_Cabin__c = null
          )
        );
      }
    }

    bookingOutcomes.add(
      new Booking__c(
        Id = booking.Id,
        Pending_Modification__c = failed == 0
          ? null
          : booking.Pending_Modification__c,
        Status__c = failed == 0
          ? 'Confirmed'
          : (failed == tickets.size() ? 'Partially Failed' : 'Partially Failed')
      )
    );
  }

  @TestVisible
  private static String hubBookingId(String externalId) {
    if (String.isBlank(externalId)) {
      return null;
    }
    String suffix = externalId.substringAfterLast('-');
    return Pattern.matches('\\d+', suffix) ? suffix : null;
  }
}
