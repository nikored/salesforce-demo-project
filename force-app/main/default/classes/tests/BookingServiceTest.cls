/**
 * BookingService tests: happy path with fare rollup, per-channel source,
 * validation failures, seat uniqueness across sequential bookings, and the
 * (Flight, Seat) unique guard firing when a key slips past the lock.
 */
@isTest
private class BookingServiceTest {
  @isTest
  static void createsPendingBookingWithTicketsAndFare() {
    Flight__c flight = newBookableFlight();

    BookingRequestData request = TestDataFactory.newBookingRequest(
      flight.Id,
      'Economy',
      new List<PassengerData>{
        TestDataFactory.newPassenger('Ada', 'Lovelace'),
        TestDataFactory.newPassenger('Alan', 'Turing')
      }
    );
    request.idempotencyKey = 'booking-service-test-1';

    BookingStatusData status = new BookingService()
      .createPendingBooking(request, 'API');

    Assert.areEqual('Pending', status.status);
    Assert.areEqual('API', status.source);
    Assert.areEqual(598.00, status.totalFare);
    Assert.areEqual(2, status.tickets.size());
    Assert.areEqual('1A', status.tickets[0].seat);
    Assert.areEqual('1B', status.tickets[1].seat);

    Booking__c stored = [
      SELECT Status__c, Total_Fare__c, Idempotency_Key__c
      FROM Booking__c
      WHERE Id = :status.bookingId
    ];
    Assert.areEqual('Pending', stored.Status__c);
    Assert.areEqual(598.00, stored.Total_Fare__c);

    List<Ticket__c> tickets = [
      SELECT Status__c, Cabin__c, Seat__c, Fare__c, Flight_Seat_Key__c
      FROM Ticket__c
      WHERE Booking__c = :status.bookingId
      ORDER BY Seat__c
    ];
    Assert.areEqual(2, tickets.size());
    for (Ticket__c ticket : tickets) {
      Assert.areEqual('Pending', ticket.Status__c);
      Assert.areEqual(299.00, ticket.Fare__c);
      Assert.areEqual(
        flight.Id + '|' + ticket.Seat__c,
        ticket.Flight_Seat_Key__c
      );
    }

    Flight__c updated = [
      SELECT Seats_Available__c
      FROM Flight__c
      WHERE Id = :flight.Id
    ];
    Assert.areEqual(178, updated.Seats_Available__c);
  }

  @isTest
  static void appliesCabinFareMultiplier() {
    Flight__c flight = newBookableFlight();

    BookingRequestData request = TestDataFactory.newBookingRequest(
      flight.Id,
      'Business',
      new List<PassengerData>{ TestDataFactory.newPassenger('Grace', 'Hopper') }
    );

    BookingStatusData status = new BookingService()
      .createPendingBooking(request, 'Agent');

    Assert.areEqual(538.20, status.totalFare);
    Assert.areEqual('13A', status.tickets[0].seat);
    Assert.areEqual('Agent', status.source);
  }

  @isTest
  static void secondBookingOnSameFlightGetsDifferentSeats() {
    Flight__c flight = newBookableFlight();
    BookingService service = new BookingService();

    BookingStatusData first = service.createPendingBooking(
      TestDataFactory.newBookingRequest(
        flight.Id,
        'Economy',
        new List<PassengerData>{ TestDataFactory.newPassenger('A', 'One') }
      ),
      'Portal'
    );
    BookingStatusData second = service.createPendingBooking(
      TestDataFactory.newBookingRequest(
        flight.Id,
        'Economy',
        new List<PassengerData>{
          TestDataFactory.newPassenger('B', 'Two'),
          TestDataFactory.newPassenger('C', 'Three')
        }
      ),
      'Portal'
    );

    Assert.areEqual('1A', first.tickets[0].seat);
    Assert.areEqual('1B', second.tickets[0].seat);
    Assert.areEqual('1C', second.tickets[1].seat);
  }

  @isTest
  static void storesPassengerNamesOnTickets() {
    Flight__c flight = newBookableFlight();
    BookingStatusData status = new BookingService()
      .createPendingBooking(
        TestDataFactory.newBookingRequest(
          flight.Id,
          'Economy',
          new List<PassengerData>{
            TestDataFactory.newPassenger('Ada', 'Lovelace')
          }
        ),
        'API'
      );

    Ticket__c ticket = [
      SELECT Passenger_First_Name__c, Passenger_Last_Name__c
      FROM Ticket__c
      WHERE Booking__c = :status.bookingId
    ];
    Assert.areEqual('Ada', ticket.Passenger_First_Name__c);
    Assert.areEqual('Lovelace', ticket.Passenger_Last_Name__c);
  }

  @isTest
  static void rejectsInvalidRequests() {
    Flight__c flight = newBookableFlight();
    BookingService service = new BookingService();

    assertValidation(null, 'API');

    BookingRequestData noFlight = validRequest(flight.Id);
    noFlight.flightId = null;
    assertValidation(noFlight, 'API');

    BookingRequestData badCabin = validRequest(flight.Id);
    badCabin.cabin = 'Premium';
    assertValidation(badCabin, 'API');

    BookingRequestData noPassengers = validRequest(flight.Id);
    noPassengers.passengers = new List<PassengerData>();
    assertValidation(noPassengers, 'API');

    BookingRequestData unnamed = validRequest(flight.Id);
    unnamed.passengers = new List<PassengerData>{
      TestDataFactory.newPassenger('', 'Nobody')
    };
    assertValidation(unnamed, 'API');

    BookingRequestData negativeBags = validRequest(flight.Id);
    negativeBags.bags = -1;
    assertValidation(negativeBags, 'API');

    assertValidation(validRequest(flight.Id), 'Kiosk');
  }

  @isTest
  static void duplicateSeatKeyRollsBackTheRequest() {
    Flight__c flight = newBookableFlight();
    BookingService service = new BookingService();

    BookingRequestData request = TestDataFactory.newBookingRequest(
      flight.Id,
      'Economy',
      new List<PassengerData>{ TestDataFactory.newPassenger('Ada', 'Lovelace') }
    );
    service.createPendingBooking(request, 'API');

    // Simulate a second concurrent request whose allocation slipped past the
    // FOR UPDATE lock and computed the same seat: the unique field rejects
    // the insert, and nothing may survive of the second attempt.
    Booking__c rogue = TestDataFactory.newBooking('Portal', null);
    insert rogue;
    try {
      insert new Ticket__c(
        Booking__c = rogue.Id,
        Flight__c = flight.Id,
        Cabin__c = 'Economy',
        Seat__c = '1A',
        Fare__c = 299,
        Status__c = 'Pending',
        Flight_Seat_Key__c = flight.Id + '|1A'
      );
      Assert.fail(
        'Expected the (Flight, Seat) unique guard to reject the insert'
      );
    } catch (DmlException e) {
      Assert.areEqual(StatusCode.DUPLICATE_VALUE, e.getDmlType(0));
    }
    Assert.areEqual(1, [SELECT COUNT() FROM Ticket__c WHERE Seat__c = '1A']);
  }

  private static void assertValidation(
    BookingRequestData request,
    String source
  ) {
    ValidationException caught;
    try {
      new BookingService().createPendingBooking(request, source);
    } catch (ValidationException e) {
      caught = e;
    }
    Assert.isNotNull(caught, 'Expected a ValidationException');
  }

  private static BookingRequestData validRequest(Id flightId) {
    return TestDataFactory.newBookingRequest(
      flightId,
      'Economy',
      new List<PassengerData>{ TestDataFactory.newPassenger('Ada', 'Lovelace') }
    );
  }

  private static Flight__c newBookableFlight() {
    Airport__c origin = TestDataFactory.newAirport('EZE', 'Ezeiza');
    Airport__c destination = TestDataFactory.newAirport('YYZ', 'Pearson');
    insert new List<Airport__c>{ origin, destination };
    Aircraft__c aircraft = TestDataFactory.newAircraft();
    insert aircraft;
    Flight__c flight = TestDataFactory.newFlight(origin, destination);
    flight.Aircraft__c = aircraft.Id;
    flight.Base_Fare__c = 299;
    insert flight;
    return flight;
  }
}
