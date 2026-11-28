/**
 * SeatInventoryService tests: seat map geometry across cabins, occupied-seat
 * skipping, the not-bookable and sold-out guards, and seat release.
 */
@isTest
private class SeatInventoryServiceTest {
  @isTest
  static void allocatesFirstSeatsOfEachCabin() {
    Flight__c flight = newBookableFlight();

    List<String> economy = new SeatInventoryService()
      .allocateSeats(flight.Id, 'Economy', 3);
    // 72 economy seats fill rows 1-12; business starts at index 72 (row 13).
    Assert.areEqual(new List<String>{ '1A', '1B', '1C' }, economy);
    List<String> business = new SeatInventoryService()
      .allocateSeats(flight.Id, 'Business', 2);
    Assert.areEqual(new List<String>{ '13A', '13B' }, business);

    Flight__c updated = [
      SELECT Seats_Available__c
      FROM Flight__c
      WHERE Id = :flight.Id
    ];
    Assert.areEqual(175, updated.Seats_Available__c);
  }

  @isTest
  static void skipsSeatsHeldByActiveTickets() {
    Flight__c flight = newBookableFlight();
    insert pendingTicket(flight, '1A');

    List<String> seats = new SeatInventoryService()
      .allocateSeats(flight.Id, 'Economy', 2);
    Assert.areEqual(new List<String>{ '1B', '1C' }, seats);
  }

  @isTest
  static void cabinFullThrows() {
    Flight__c flight = newBookableFlight();
    SeatInventoryService service = new SeatInventoryService();
    // Allocation alone only decrements the counter; occupied seats come from
    // active tickets — mirror BookingService by inserting them after allocate.
    List<String> held = service.allocateSeats(flight.Id, 'Business', 18);
    Booking__c booking = TestDataFactory.newBooking('Portal', null);
    insert booking;
    List<Ticket__c> tickets = new List<Ticket__c>();
    for (String seat : held) {
      tickets.add(
        new Ticket__c(
          Booking__c = booking.Id,
          Flight__c = flight.Id,
          Cabin__c = 'Business',
          Seat__c = seat,
          Fare__c = 299,
          Status__c = 'Pending',
          Flight_Seat_Key__c = flight.Id + '|' + seat
        )
      );
    }
    insert tickets;

    SeatUnavailableException caught;
    try {
      service.allocateSeats(flight.Id, 'Business', 1);
    } catch (SeatUnavailableException e) {
      caught = e;
    }
    Assert.isNotNull(caught, 'Expected SeatUnavailableException');
    Assert.isTrue(caught.getMessage().contains('Business'));
  }

  @isTest
  static void fullAircraftWithoutCabinCapacityThrows() {
    Flight__c flight = newBookableFlight();

    SeatUnavailableException caught;
    try {
      new SeatInventoryService().allocateSeats(flight.Id, 'First', 1);
    } catch (SeatUnavailableException e) {
      caught = e;
    }
    Assert.isNotNull(caught, 'Expected SeatUnavailableException');
    Assert.isTrue(caught.getMessage().contains('no First seats'));
  }

  @isTest
  static void departedFlightThrows() {
    Flight__c flight = newBookableFlight();
    flight.Status__c = 'Departed';
    update flight;

    SeatUnavailableException caught;
    try {
      new SeatInventoryService().allocateSeats(flight.Id, 'Economy', 1);
    } catch (SeatUnavailableException e) {
      caught = e;
    }
    Assert.isNotNull(caught, 'Expected SeatUnavailableException');
    Assert.isTrue(caught.getMessage().contains('Departed'));
  }

  @isTest
  static void flightWithoutAircraftThrows() {
    Flight__c flight = newBookableFlight();
    flight.Aircraft__c = null;
    update flight;

    SeatUnavailableException caught;
    try {
      new SeatInventoryService().allocateSeats(flight.Id, 'Economy', 1);
    } catch (SeatUnavailableException e) {
      caught = e;
    }
    Assert.isNotNull(caught, 'Expected SeatUnavailableException');
    Assert.isTrue(caught.getMessage().contains('no aircraft'));
  }

  @isTest
  static void exhaustedSeatCounterThrows() {
    Flight__c flight = newBookableFlight();
    flight.Seats_Available__c = 2;
    update flight;

    SeatUnavailableException caught;
    try {
      new SeatInventoryService().allocateSeats(flight.Id, 'Economy', 3);
    } catch (SeatUnavailableException e) {
      caught = e;
    }
    Assert.isNotNull(caught, 'Expected SeatUnavailableException');
    Assert.isTrue(caught.getMessage().contains('sold out'));
  }

  @isTest
  static void unknownFlightThrows() {
    ValidationException caught;
    try {
      new SeatInventoryService().allocateSeats(null, 'Economy', 1);
    } catch (ValidationException e) {
      caught = e;
    }
    Assert.isNotNull(caught, 'Expected ValidationException');
  }

  @isTest
  static void releaseRestoresCounterCappedAtTotal() {
    Flight__c flight = newBookableFlight();
    SeatInventoryService service = new SeatInventoryService();
    service.allocateSeats(flight.Id, 'Economy', 5);

    service.releaseSeats(flight.Id, 10);
    Flight__c updated = [
      SELECT Seats_Available__c
      FROM Flight__c
      WHERE Id = :flight.Id
    ];
    Assert.areEqual(180, updated.Seats_Available__c);
  }

  @isTest
  static void invalidCabinIsAValidationError() {
    Flight__c flight = newBookableFlight();
    ValidationException caught;
    try {
      new SeatInventoryService().allocateSeats(flight.Id, 'Premium', 1);
    } catch (ValidationException e) {
      caught = e;
    }
    Assert.isNotNull(caught, 'Expected ValidationException');
  }

  private static Flight__c newBookableFlight() {
    Airport__c origin = TestDataFactory.newAirport('EZE', 'Ezeiza');
    Airport__c destination = TestDataFactory.newAirport('YYZ', 'Pearson');
    insert new List<Airport__c>{ origin, destination };
    Aircraft__c aircraft = TestDataFactory.newAircraft();
    insert aircraft;
    Flight__c flight = TestDataFactory.newFlight(origin, destination);
    flight.Aircraft__c = aircraft.Id;
    flight.Seats_Total__c = 180;
    flight.Seats_Available__c = 180;
    insert flight;
    return flight;
  }

  private static Ticket__c pendingTicket(Flight__c flight, String seat) {
    Booking__c booking = TestDataFactory.newBooking('Portal', null);
    insert booking;
    return new Ticket__c(
      Booking__c = booking.Id,
      Flight__c = flight.Id,
      Cabin__c = 'Economy',
      Seat__c = seat,
      Fare__c = 299,
      Status__c = 'Pending',
      Flight_Seat_Key__c = flight.Id + '|' + seat
    );
  }
}
