/**
 * Booking intake and modifications. Experience Cloud guests cannot update
 * Flight seat counters (Secure Guest User Record Access) even with
 * SYSTEM_MODE DML in their transaction, so Portal/Agent LWC calls
 * requestBookingAsync — validate + publish Booking_Requested__e with the
 * full payload, no DML. BookingIntakeQueueable (Automated Process)
 * allocates seats, inserts rows, and chains confirmation. REST still uses
 * createPendingBooking for a synchronous Pending insert + Booking_Id__c
 * event. Cancel / changeCabin enqueue Booking_Modification_Requested__e
 * when hub sync is required.
 */
public with sharing class BookingService implements IBookingService {
  public static final String ACTION_CANCEL = 'Cancel';
  public static final String ACTION_CHANGE_CABIN = 'ChangeCabin';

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

  public BookingStatusData requestBookingAsync(
    BookingRequestData request,
    String source
  ) {
    validate(request, source);
    if (String.isBlank(request.idempotencyKey)) {
      throw new ValidationException(
        'idempotencyKey is required for async booking intake.'
      );
    }

    Booking__c existing = bookingDao.findByIdempotencyKey(
      request.idempotencyKey
    );
    if (existing != null) {
      return statusWithTickets(existing);
    }

    Flight__c flight = flightDao.findById(request.flightId);
    Decimal farePerTicket = farePerTicket(flight, request.cabin);

    EventBus.publish(
      new Booking_Requested__e(
        Request_Payload__c = JSON.serialize(request),
        Source__c = source,
        Idempotency_Key__c = request.idempotencyKey
      )
    );

    BookingStatusData status = new BookingStatusData();
    status.status = 'Pending';
    status.source = source;
    status.idempotencyKey = request.idempotencyKey;
    status.flightId = request.flightId;
    status.totalFare = farePerTicket * request.passengers.size();
    status.tickets = new List<TicketData>();
    return status;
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

    List<Ticket__c> tickets = buildTickets(
      booking.Id,
      request,
      seats,
      farePerTicket
    );
    ticketDao.insertTickets(tickets);

    EventBus.publish(new Booking_Requested__e(Booking_Id__c = booking.Id));

    BookingStatusData status = BookingStatusData.fromRecord(booking);
    // Total_Fare__c is a roll-up summary that recalculates from the tickets
    // after commit; report the computed total to the caller directly.
    status.totalFare = farePerTicket * request.passengers.size();
    status.flightId = request.flightId;
    status.tickets = new List<TicketData>();
    for (Ticket__c ticket : tickets) {
      status.tickets.add(TicketData.fromRecord(ticket));
    }
    return status;
  }

  public BookingModificationResult cancelBooking(
    String bookingNumber,
    String idempotencyKey
  ) {
    BookingModificationResult replay = replayIfKnown(idempotencyKey);
    if (replay != null) {
      return replay;
    }

    Booking__c booking = requireBooking(bookingNumber);
    if (booking.Status__c == 'Cancelled' || booking.Status__c == 'Failed') {
      throw new ConflictException(
        'Booking ' + bookingNumber + ' is already ' + booking.Status__c + '.'
      );
    }
    if (String.isNotBlank(booking.Pending_Modification__c)) {
      throw new ConflictException(
        'Booking ' + bookingNumber + ' already has a pending modification.'
      );
    }

    List<Ticket__c> tickets = ticketDao.findByBookingIds(
      new Set<Id>{ booking.Id }
    );

    if (booking.Status__c == 'Draft' || booking.Status__c == 'Pending') {
      cancelLocally(booking, tickets);
      Booking__c refreshed = bookingDao.findById(booking.Id);
      if (String.isNotBlank(idempotencyKey)) {
        bookingDao.updateOutcomes(
          new List<Booking__c>{
            new Booking__c(
              Id = booking.Id,
              Modification_Idempotency_Key__c = idempotencyKey
            )
          }
        );
        refreshed = bookingDao.findById(booking.Id);
      }
      return BookingModificationResult.of(statusWithTickets(refreshed), false);
    }

    if (
      booking.Status__c != 'Confirmed' &&
      booking.Status__c != 'Partially Failed'
    ) {
      throw new ConflictException(
        'Booking ' +
          bookingNumber +
          ' cannot be cancelled in status ' +
          booking.Status__c +
          '.'
      );
    }

    bookingDao.updateOutcomes(
      new List<Booking__c>{
        new Booking__c(
          Id = booking.Id,
          Pending_Modification__c = ACTION_CANCEL,
          Modification_Idempotency_Key__c = idempotencyKey
        )
      }
    );
    EventBus.publish(
      new Booking_Modification_Requested__e(
        Booking_Id__c = booking.Id,
        Action__c = ACTION_CANCEL
      )
    );
    return BookingModificationResult.of(
      statusWithTickets(bookingDao.findById(booking.Id)),
      true
    );
  }

  public BookingModificationResult changeCabin(
    String bookingNumber,
    String cabin,
    String idempotencyKey
  ) {
    BookingModificationResult replay = replayIfKnown(idempotencyKey);
    if (replay != null) {
      return replay;
    }

    if (
      String.isBlank(cabin) ||
      !Constants.CABIN_FARE_MULTIPLIERS.containsKey(cabin)
    ) {
      throw new ValidationException(
        'cabin must be one of: ' + String.join(Constants.CABIN_ORDER, ', ')
      );
    }

    Booking__c booking = requireBooking(bookingNumber);
    if (booking.Status__c != 'Confirmed') {
      throw new ConflictException(
        'Cabin changes require a Confirmed booking; status is ' +
          booking.Status__c +
          '.'
      );
    }
    if (String.isNotBlank(booking.Pending_Modification__c)) {
      throw new ConflictException(
        'Booking ' + bookingNumber + ' already has a pending modification.'
      );
    }

    List<Ticket__c> tickets = ticketDao.findByBookingIds(
      new Set<Id>{ booking.Id }
    );
    if (tickets.isEmpty()) {
      throw new ValidationException('Booking has no tickets to update.');
    }
    for (Ticket__c ticket : tickets) {
      if (ticket.Status__c != 'Confirmed') {
        throw new ConflictException(
          'All tickets must be Confirmed before a cabin change.'
        );
      }
    }

    Id flightId = tickets[0].Flight__c;
    for (Ticket__c ticket : tickets) {
      if (ticket.Flight__c != flightId) {
        throw new ValidationException(
          'Multi-flight bookings cannot change cabin via this API.'
        );
      }
      if (ticket.Cabin__c == cabin) {
        throw new ValidationException(
          'Tickets are already in cabin ' + cabin + '.'
        );
      }
    }

    List<String> newSeats = seatService.allocateSeats(
      flightId,
      cabin,
      tickets.size()
    );
    Flight__c flight = flightDao.findById(flightId);
    Decimal farePerTicket = farePerTicket(flight, cabin);

    List<Ticket__c> updates = new List<Ticket__c>();
    for (Integer i = 0; i < tickets.size(); i++) {
      Ticket__c ticket = tickets[i];
      String newSeat = newSeats[i];
      updates.add(
        new Ticket__c(
          Id = ticket.Id,
          Previous_Seat__c = ticket.Seat__c,
          Previous_Cabin__c = ticket.Cabin__c,
          Seat__c = newSeat,
          Cabin__c = cabin,
          Fare__c = farePerTicket,
          Flight_Seat_Key__c = flightId + '|' + newSeat
        )
      );
    }
    ticketDao.updateOutcomes(updates);
    // Old seats are free again for occupancy; restore the counter.
    seatService.releaseSeats(flightId, tickets.size());

    bookingDao.updateOutcomes(
      new List<Booking__c>{
        new Booking__c(
          Id = booking.Id,
          Pending_Modification__c = ACTION_CHANGE_CABIN,
          Modification_Idempotency_Key__c = idempotencyKey
        )
      }
    );
    EventBus.publish(
      new Booking_Modification_Requested__e(
        Booking_Id__c = booking.Id,
        Action__c = ACTION_CHANGE_CABIN
      )
    );
    return BookingModificationResult.of(
      statusWithTickets(bookingDao.findById(booking.Id)),
      true
    );
  }

  /**
   * Shared ticket builder for sync intake and BookingIntakeQueueable.
   */
  public static List<Ticket__c> buildTickets(
    Id bookingId,
    BookingRequestData request,
    List<String> seats,
    Decimal farePerTicket
  ) {
    List<Ticket__c> tickets = new List<Ticket__c>();
    for (Integer i = 0; i < request.passengers.size(); i++) {
      String seat = seats[i];
      tickets.add(
        new Ticket__c(
          Booking__c = bookingId,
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
    return tickets;
  }

  public static Decimal farePerTicket(Flight__c flight, String cabin) {
    Decimal baseFare = flight != null &&
      flight.Base_Fare__c != null
      ? flight.Base_Fare__c
      : 0;
    return baseFare * Constants.CABIN_FARE_MULTIPLIERS.get(cabin);
  }

  private BookingModificationResult replayIfKnown(String idempotencyKey) {
    if (String.isBlank(idempotencyKey)) {
      return null;
    }
    Booking__c existing = bookingDao.findByModificationIdempotencyKey(
      idempotencyKey
    );
    if (existing == null) {
      return null;
    }
    Boolean asyncPending = String.isNotBlank(existing.Pending_Modification__c);
    return BookingModificationResult.of(
      statusWithTickets(existing),
      asyncPending
    );
  }

  private Booking__c requireBooking(String bookingNumber) {
    if (String.isBlank(bookingNumber)) {
      throw new ValidationException('bookingNumber is required.');
    }
    Booking__c booking = bookingDao.findByNumber(bookingNumber);
    if (booking == null) {
      throw new NotFoundException(
        'No booking with number ' + bookingNumber + '.'
      );
    }
    return booking;
  }

  private void cancelLocally(Booking__c booking, List<Ticket__c> tickets) {
    bookingDao.updateOutcomes(
      new List<Booking__c>{
        new Booking__c(Id = booking.Id, Status__c = 'Cancelled')
      }
    );
    ticketDao.releaseTickets(tickets, 'Cancelled');
    Map<Id, Integer> countsByFlight = new Map<Id, Integer>();
    for (Ticket__c ticket : tickets) {
      Integer count = countsByFlight.containsKey(ticket.Flight__c)
        ? countsByFlight.get(ticket.Flight__c)
        : 0;
      countsByFlight.put(ticket.Flight__c, count + 1);
    }
    for (Id flightId : countsByFlight.keySet()) {
      seatService.releaseSeats(flightId, countsByFlight.get(flightId));
    }
  }

  private BookingStatusData statusWithTickets(Booking__c booking) {
    BookingStatusData status = BookingStatusData.fromRecord(booking);
    status.tickets = new List<TicketData>();
    for (
      Ticket__c ticket : ticketDao.findByBookingIds(new Set<Id>{ booking.Id })
    ) {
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
}
