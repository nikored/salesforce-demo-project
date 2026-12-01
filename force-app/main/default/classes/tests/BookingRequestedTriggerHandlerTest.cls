/**
 * Handler tests for Booking_Requested__e: the logic-less trigger delegates
 * here, which enqueues BookingConfirmationQueueable. Tests invoke the handler
 * directly (same payload the trigger would pass) so the enqueue → callout
 * path runs inside Test.startTest/stopTest without PE delivery timing gaps.
 */
@isTest
private class BookingRequestedTriggerHandlerTest {
  private static Integer fixtureSequence = 0;

  @isTest
  static void publishedEventConfirmsTheBooking() {
    SagaFixture fixture = new SagaFixture(1);
    Test.setMock(WebServiceMock.class, new SondaFlightsSoapMock());

    Test.startTest();
    BookingRequestedTriggerHandler.handle(
      new List<Booking_Requested__e>{
        new Booking_Requested__e(Booking_Id__c = fixture.booking.Id)
      }
    );
    Test.stopTest();

    Booking__c booking = [
      SELECT Status__c
      FROM Booking__c
      WHERE Id = :fixture.booking.Id
    ];
    Assert.areEqual('Confirmed', booking.Status__c);

    Ticket__c ticket = [
      SELECT Status__c, Locator__c, External_Id__c
      FROM Ticket__c
      WHERE Booking__c = :fixture.booking.Id
    ];
    Assert.areEqual('Confirmed', ticket.Status__c);
    Assert.areEqual('A1B2C3', ticket.Locator__c);
    Assert.areEqual(ticket.Id + '-9001', ticket.External_Id__c);

    List<Integration_Log__c> logs = [
      SELECT Status__c
      FROM Integration_Log__c
      WHERE Operation__c = 'CreateBooking'
    ];
    Assert.areEqual(1, logs.size());
    Assert.areEqual('Success', logs[0].Status__c);
  }

  @isTest
  static void bulkEventsConfirmEveryBooking() {
    SagaFixture first = new SagaFixture(1);
    SagaFixture second = new SagaFixture(1);
    SagaFixture third = new SagaFixture(1);
    Test.setMock(WebServiceMock.class, new SondaFlightsSoapMock());

    Test.startTest();
    BookingRequestedTriggerHandler.handle(
      new List<Booking_Requested__e>{
        new Booking_Requested__e(Booking_Id__c = first.booking.Id),
        new Booking_Requested__e(Booking_Id__c = second.booking.Id),
        new Booking_Requested__e(Booking_Id__c = third.booking.Id)
      }
    );
    Test.stopTest();

    Assert.areEqual(
      3,
      [SELECT COUNT() FROM Booking__c WHERE Status__c = 'Confirmed']
    );
  }

  @isTest
  static void upstreamFaultFailsTheBooking() {
    SagaFixture fixture = new SagaFixture(1);
    SondaFlightsSoapMock mock = new SondaFlightsSoapMock();
    mock.faultMode = true;
    Test.setMock(WebServiceMock.class, mock);

    Test.startTest();
    BookingRequestedTriggerHandler.handle(
      new List<Booking_Requested__e>{
        new Booking_Requested__e(Booking_Id__c = fixture.booking.Id)
      }
    );
    Test.stopTest();

    Booking__c booking = [
      SELECT Status__c
      FROM Booking__c
      WHERE Id = :fixture.booking.Id
    ];
    Assert.areEqual('Failed', booking.Status__c);
    // The failed seat went back to the flight.
    Flight__c updated = [
      SELECT Seats_Available__c
      FROM Flight__c
      WHERE Id = :fixture.flight.Id
    ];
    Assert.areEqual(180, updated.Seats_Available__c);
  }

  @isTest
  static void handlerSkipsMalformedEvents() {
    Test.startTest();
    BookingRequestedTriggerHandler.handle(
      new List<Booking_Requested__e>{
        new Booking_Requested__e(Booking_Id__c = null),
        new Booking_Requested__e(Booking_Id__c = 'not-an-id'),
        new Booking_Requested__e(Request_Payload__c = '{not-json')
      }
    );
    Test.stopTest();
    // No bookings, no exceptions: the bad rows were skipped.
    Assert.areEqual(0, [SELECT COUNT() FROM Booking__c]);
  }

  @isTest
  static void payloadEventRunsIntakeThenConfirmation() {
    Airport__c origin = TestDataFactory.newAirport('EZE', 'Ezeiza');
    Airport__c destination = TestDataFactory.newAirport('YYZ', 'Pearson');
    insert new List<Airport__c>{ origin, destination };
    Aircraft__c aircraft = TestDataFactory.newAircraft();
    insert aircraft;
    Flight__c flight = TestDataFactory.newFlight(origin, destination);
    flight.Aircraft__c = aircraft.Id;
    flight.Base_Fare__c = 299;
    insert flight;

    BookingRequestData request = TestDataFactory.newBookingRequest(
      flight.Id,
      'Economy',
      new List<PassengerData>{ TestDataFactory.newPassenger('Ada', 'Lovelace') }
    );
    request.idempotencyKey = 'handler-payload-1';
    Test.setMock(WebServiceMock.class, new SondaFlightsSoapMock());

    Test.startTest();
    BookingRequestedTriggerHandler.handle(
      new List<Booking_Requested__e>{
        new Booking_Requested__e(
          Request_Payload__c = JSON.serialize(request),
          Source__c = 'Portal',
          Idempotency_Key__c = request.idempotencyKey
        )
      }
    );
    Test.stopTest();

    Booking__c booking = [
      SELECT Status__c
      FROM Booking__c
      WHERE Idempotency_Key__c = 'handler-payload-1'
    ];
    Assert.areEqual('Pending', booking.Status__c);
    Assert.areEqual(
      1,
      [SELECT COUNT() FROM Ticket__c WHERE Booking__c = :booking.Id]
    );
  }

  /**
   * Fires BookingRequestedTrigger via EventBus so the trigger itself gets
   * coverage (handler tests call handle() directly). deliver() runs the
   * trigger; stopTest() then runs the enqueued confirmation job.
   */
  @isTest
  static void triggerDeliversPublishedEventToHandler() {
    SagaFixture fixture = new SagaFixture(1);
    Test.setMock(WebServiceMock.class, new SondaFlightsSoapMock());

    Test.startTest();
    EventBus.publish(
      new Booking_Requested__e(Booking_Id__c = fixture.booking.Id)
    );
    Test.getEventBus().deliver();
    Test.stopTest();

    Booking__c booking = [
      SELECT Status__c
      FROM Booking__c
      WHERE Id = :fixture.booking.Id
    ];
    Assert.areEqual('Confirmed', booking.Status__c);
  }

  /**
   * A Pending booking with allocated seats on a fresh flight. IATA / tail
   * numbers are unique per instance so bulk tests can build several fixtures
   * in one method.
   */
  private class SagaFixture {
    private final Flight__c flight;
    private final Booking__c booking;

    private SagaFixture(Integer passengerCount) {
      fixtureSequence++;
      String pad = String.valueOf(fixtureSequence).leftPad(2, '0');
      Airport__c origin = TestDataFactory.newAirport(
        'A' + pad,
        'Origin ' + pad
      );
      Airport__c destination = TestDataFactory.newAirport(
        'B' + pad,
        'Destination ' + pad
      );
      insert new List<Airport__c>{ origin, destination };
      Aircraft__c aircraft = TestDataFactory.newAircraft();
      aircraft.Tail_Number__c = 'TEST-' + pad;
      aircraft.Name = aircraft.Tail_Number__c;
      insert aircraft;
      this.flight = TestDataFactory.newFlight(origin, destination);
      this.flight.Aircraft__c = aircraft.Id;
      this.flight.Flight_Number__c = 'SB9' + pad;
      insert this.flight;

      this.booking = TestDataFactory.newBooking('API', null);
      insert this.booking;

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
