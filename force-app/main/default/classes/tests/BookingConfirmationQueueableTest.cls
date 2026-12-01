/**
 * BookingConfirmationQueueable tests against the stub gateway: full
 * confirmation writes locators and correlation ids back, partial and total
 * faults roll the booking status and release the failed seats.
 */
@isTest
private class BookingConfirmationQueueableTest {
  @isTest
  static void confirmsAllTicketsAndWritesBackLocator() {
    SagaFixture fixture = new SagaFixture(2);

    Test.startTest();
    run(fixture, new StubFlightSoapGateway());
    Test.stopTest();

    Booking__c booking = [
      SELECT Status__c, Synced_With_Remote__c
      FROM Booking__c
      WHERE Id = :fixture.booking.Id
    ];
    Assert.areEqual('Confirmed', booking.Status__c);
    Assert.isTrue(booking.Synced_With_Remote__c);

    List<Ticket__c> tickets = [
      SELECT Status__c, Locator__c, External_Id__c
      FROM Ticket__c
      WHERE Booking__c = :fixture.booking.Id
      ORDER BY Seat__c
    ];
    Assert.areEqual(2, tickets.size());
    for (Ticket__c ticket : tickets) {
      Assert.areEqual('Confirmed', ticket.Status__c);
      Assert.areEqual('X7K2P9', ticket.Locator__c);
      Assert.areEqual(
        ticket.Id + '-7777',
        ticket.External_Id__c,
        'Expected the {ticketId}-{sondaId} correlation key'
      );
    }
  }

  @isTest
  static void missingRemoteFlightConfirmsLocallyUnsynced() {
    SagaFixture fixture = new SagaFixture(1);
    StubFlightSoapGateway stub = new StubFlightSoapGateway();
    stub.createBookingFault = new IntegrationException(
      'SondaHub CreateBooking failed:  flight_id points at flight 2501, which does not exist. faultcode=soap:Client faultactor='
    );

    Test.startTest();
    run(fixture, stub);
    Test.stopTest();

    Booking__c booking = [
      SELECT Status__c, Synced_With_Remote__c, Failure_Reason__c
      FROM Booking__c
      WHERE Id = :fixture.booking.Id
    ];
    Assert.areEqual('Confirmed', booking.Status__c);
    Assert.isFalse(booking.Synced_With_Remote__c);
    Assert.isNull(booking.Failure_Reason__c);

    Ticket__c ticket = [
      SELECT Status__c, Locator__c, Flight_Seat_Key__c, External_Id__c
      FROM Ticket__c
      WHERE Booking__c = :fixture.booking.Id
    ];
    Assert.areEqual('Confirmed', ticket.Status__c);
    Assert.isTrue(
      ticket.Locator__c != null && ticket.Locator__c.startsWith('L'),
      ticket.Locator__c
    );
    Assert.isNotNull(ticket.Flight_Seat_Key__c);
    Assert.isNull(ticket.External_Id__c);

    Flight__c updated = [
      SELECT Seats_Available__c
      FROM Flight__c
      WHERE Id = :fixture.flight.Id
    ];
    Assert.areEqual(
      179,
      updated.Seats_Available__c,
      'Local confirm must keep the allocated seat'
    );
  }

  @isTest
  static void sendsCabinSeatBagsAndPassengerToSonda() {
    SagaFixture fixture = new SagaFixture(1);
    StubFlightSoapGateway stub = new StubFlightSoapGateway();

    Test.startTest();
    run(fixture, stub);
    Test.stopTest();

    Assert.isNotNull(stub.createBookingRequest);
    Assert.areEqual('Economy', stub.createBookingRequest.cabin);
    Assert.areEqual('1A', stub.createBookingRequest.seat);
    Assert.areEqual(1, stub.createBookingRequest.bags);
    Assert.areEqual('Ada', stub.createBookingRequest.firstName);
    Assert.areEqual('Lovelace', stub.createBookingRequest.lastName);
  }

  @isTest
  static void partialFaultMarksPartiallyFailedAndReleasesOneSeat() {
    SagaFixture fixture = new SagaFixture(2);
    StubFlightSoapGateway stub = new StubFlightSoapGateway();
    stub.createBookingFaultAfter = 1;

    Test.startTest();
    run(fixture, stub);
    Test.stopTest();

    Booking__c booking = [
      SELECT Status__c
      FROM Booking__c
      WHERE Id = :fixture.booking.Id
    ];
    Assert.areEqual('Partially Failed', booking.Status__c);

    List<Ticket__c> tickets = [
      SELECT Status__c, Seat__c, Flight_Seat_Key__c
      FROM Ticket__c
      WHERE Booking__c = :fixture.booking.Id
      ORDER BY Seat__c
    ];
    Assert.areEqual('Confirmed', tickets[0].Status__c);
    Assert.areNotEqual(null, tickets[0].Flight_Seat_Key__c);
    Assert.areEqual('Failed', tickets[1].Status__c);
    Assert.areEqual(null, tickets[1].Flight_Seat_Key__c);

    // One of the two seats went back to the flight.
    Flight__c updated = [
      SELECT Seats_Available__c
      FROM Flight__c
      WHERE Id = :fixture.flight.Id
    ];
    Assert.areEqual(179, updated.Seats_Available__c);
  }

  @isTest
  static void totalFaultMarksFailedAndReleasesAllSeats() {
    SagaFixture fixture = new SagaFixture(2);
    StubFlightSoapGateway stub = new StubFlightSoapGateway();
    stub.createBookingFault = new IntegrationException('SondaHub is down');

    Test.startTest();
    run(fixture, stub);
    Test.stopTest();

    Booking__c booking = [
      SELECT Status__c, Failure_Reason__c, Synced_With_Remote__c
      FROM Booking__c
      WHERE Id = :fixture.booking.Id
    ];
    Assert.areEqual('Failed', booking.Status__c);
    Assert.areEqual('SondaHub is down', booking.Failure_Reason__c);
    Assert.isFalse(booking.Synced_With_Remote__c);
    Assert.areEqual(
      0,
      [
        SELECT COUNT()
        FROM Ticket__c
        WHERE Booking__c = :fixture.booking.Id AND Status__c = 'Pending'
      ]
    );

    Flight__c updated = [
      SELECT Seats_Available__c
      FROM Flight__c
      WHERE Id = :fixture.flight.Id
    ];
    Assert.areEqual(180, updated.Seats_Available__c);
  }

  @isTest
  static void skipsTicketsThatAreNoLongerPending() {
    SagaFixture fixture = new SagaFixture(1);
    Ticket__c ticket = [
      SELECT Status__c
      FROM Ticket__c
      WHERE Booking__c = :fixture.booking.Id
    ];
    ticket.Status__c = 'Cancelled';
    update ticket;

    StubFlightSoapGateway stub = new StubFlightSoapGateway();
    Test.startTest();
    run(fixture, stub);
    Test.stopTest();

    Assert.areEqual(0, stub.createBookingCalls, 'No callout expected');
  }

  @isTest
  static void sondaFlightIdExtractsNumericCorrelationSuffix() {
    Assert.areEqual(
      '123',
      BookingConfirmationQueueable.sondaFlightId('0063h00000Xyz-123')
    );
    Assert.isNull(
      BookingConfirmationQueueable.sondaFlightId('0063h00000Xyz-abc')
    );
    Assert.isNull(BookingConfirmationQueueable.sondaFlightId(null));
    Assert.isNull(BookingConfirmationQueueable.sondaFlightId(''));
  }

  private static void run(SagaFixture fixture, StubFlightSoapGateway stub) {
    new BookingConfirmationQueueable(new List<Id>{ fixture.booking.Id }, stub)
      .execute(null);
  }

  /**
   * A Pending booking with Pending tickets on a fresh 180-seat flight, with
   * the seat counter already decremented as BookingService would have left
   * it.
   */
  private class SagaFixture {
    private final Flight__c flight;
    private final Booking__c booking;

    private SagaFixture(Integer passengerCount) {
      Airport__c origin = TestDataFactory.newAirport('EZE', 'Ezeiza');
      Airport__c destination = TestDataFactory.newAirport('YYZ', 'Pearson');
      insert new List<Airport__c>{ origin, destination };
      Aircraft__c aircraft = TestDataFactory.newAircraft();
      insert aircraft;
      this.flight = TestDataFactory.newFlight(origin, destination);
      this.flight.Aircraft__c = aircraft.Id;
      insert this.flight;

      this.booking = TestDataFactory.newBooking('API', null);
      insert this.booking;

      // Mirrors production: allocation decrements the counter, then the
      // tickets are inserted with the allocated seats.
      List<Ticket__c> tickets = new List<Ticket__c>();
      List<String> seats = new SeatInventoryService()
        .allocateSeats(this.flight.Id, 'Economy', passengerCount);
      for (Integer i = 0; i < passengerCount; i++) {
        tickets.add(
          new Ticket__c(
            Booking__c = this.booking.Id,
            Flight__c = this.flight.Id,
            Cabin__c = 'Economy',
            Seat__c = seats[i],
            Fare__c = 299,
            Bags__c = 1,
            Status__c = 'Pending',
            Passenger_First_Name__c = 'Ada',
            Passenger_Last_Name__c = 'Lovelace',
            Flight_Seat_Key__c = this.flight.Id + '|' + seats[i]
          )
        );
      }
      insert tickets;
    }
  }
}
