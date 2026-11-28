/**
 * Implements the booking intake of the saga: validate → allocate seats →
 * insert Pending records → fire Booking_Requested__e. The heavy lifting
 * (SondaHub confirmation) happens afterwards in
 * BookingConfirmationQueueable; this method never makes callouts, so the
 * REST endpoint can stay a thin, synchronous 202-Accepted (ProjectGoals
 * §5.1: fire a platform event and let a trigger bulkify the rest).
 *
 * Salesforce is the source of truth: the booking exists here as Pending
 * before any callout, and the confirmation only writes the hub's locator
 * and id back onto the ticket.
 */
public with sharing class BookingService implements IBookingService {
  private final ISeatInventoryService seatService;
  private final BookingDao bookingDao;
  private final TicketDao ticketDao;
  private final FlightDao flightDao;

  public BookingService() {
    this(
      new SeatInventoryService(),
      new BookingDao(),
      new TicketDao(),
      new FlightDao()
    );
  }

  @TestVisible
  private BookingService(
    ISeatInventoryService seatService,
    BookingDao bookingDao,
    TicketDao ticketDao,
    FlightDao flightDao
  ) {
    this.seatService = seatService;
    this.bookingDao = bookingDao;
    this.ticketDao = ticketDao;
    this.flightDao = flightDao;
  }

  public BookingStatusData createPendingBooking(
    BookingRequestData request,
    String source
  ) {
    validate(request, source);

    // Seats first: the FOR UPDATE lock fails fast when the cabin is full,
    // before any booking/ticket row exists. Validation has already checked
    // everything else, so the inserts below cannot fail on bad input.
    List<String> seats = seatService.allocateSeats(
      request.flightId,
      request.cabin,
      request.passengers.size()
    );

    Flight__c flight = flightDao.findById(request.flightId);
    Decimal farePerTicket = farePerTicket(flight, request.cabin);

    Booking__c booking = new Booking__c(
      Booker__c = request.contactId,
      Source__c = source,
      Status__c = 'Pending',
      Idempotency_Key__c = request.idempotencyKey
    );
    // Total_Fare__c is a roll-up summary of Ticket__c.Fare__c and computes
    // itself once the tickets are inserted. insertBooking requeries so
    // booking.Name (BK-…) is populated for the status response.
    booking = bookingDao.insertBooking(booking);

    List<Ticket__c> tickets = new List<Ticket__c>();
    for (Integer i = 0; i < request.passengers.size(); i++) {
      String seat = seats[i];
      tickets.add(
        new Ticket__c(
          Booking__c = booking.Id,
          Flight__c = request.flightId,
          Cabin__c = request.cabin,
          Seat__c = seat,
          Fare__c = farePerTicket,
          Bags__c = request.bags != null ? request.bags : 0,
          Status__c = 'Pending',
          Passenger_First_Name__c = request.passengers[i].firstName.trim(),
          Passenger_Last_Name__c = request.passengers[i].lastName.trim(),
          Flight_Seat_Key__c = request.flightId + '|' + seat
        )
      );
    }
    ticketDao.insertTickets(tickets);

    EventBus.publish(new Booking_Requested__e(Booking_Id__c = booking.Id));

    BookingStatusData status = BookingStatusData.fromRecord(booking);
    // Total_Fare__c is a roll-up summary that recalculates from the tickets
    // after commit; report the computed total to the caller directly.
    status.totalFare = farePerTicket * request.passengers.size();
    status.tickets = new List<TicketData>();
    for (Ticket__c ticket : tickets) {
      status.tickets.add(TicketData.fromRecord(ticket));
    }
    return status;
  }

  private static void validate(BookingRequestData request, String source) {
    if (request == null) {
      throw new ValidationException('A booking request body is required.');
    }
    if (
      String.isBlank(source) ||
      !new Set<String>{ 'Portal', 'Agent', 'API' }.contains(source)
    ) {
      throw new ValidationException(
        'Source must be one of: Portal, Agent, API.'
      );
    }
    if (request.flightId == null) {
      throw new ValidationException('flightId is required.');
    }
    if (
      String.isBlank(request.cabin) ||
      !Constants.CABIN_FARE_MULTIPLIERS.containsKey(request.cabin)
    ) {
      throw new ValidationException(
        'cabin must be one of: ' + String.join(Constants.CABIN_ORDER, ', ')
      );
    }
    if (request.bags != null && request.bags < 0) {
      throw new ValidationException('bags cannot be negative.');
    }
    if (
      request.passengers == null ||
      request.passengers.isEmpty() ||
      request.passengers.size() > Constants.MAX_PASSENGERS_PER_BOOKING
    ) {
      throw new ValidationException(
        'Between 1 and ' +
          Constants.MAX_PASSENGERS_PER_BOOKING +
          ' passengers are required.'
      );
    }
    for (PassengerData passenger : request.passengers) {
      if (
        passenger == null ||
        String.isBlank(passenger.firstName) ||
        String.isBlank(passenger.lastName)
      ) {
        throw new ValidationException(
          'Every passenger needs a first and last name.'
        );
      }
    }
  }

  private static Decimal farePerTicket(Flight__c flight, String cabin) {
    Decimal baseFare = flight != null &&
      flight.Base_Fare__c != null
      ? flight.Base_Fare__c
      : 0;
    return baseFare * Constants.CABIN_FARE_MULTIPLIERS.get(cabin);
  }
}
