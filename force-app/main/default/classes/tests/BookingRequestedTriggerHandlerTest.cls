/**
 * End-to-end trigger test: publishing Booking_Requested__e delivers to the
 * logic-less trigger, the handler enqueues BookingConfirmationQueueable, and
 * the SondaHub WebServiceMock confirms the booking. Also covers the
 * handler's dedup/bulk behavior and malformed payloads.
 */
@isTest
private class BookingRequestedTriggerHandlerTest {
  @isTest
  static void publishedEventConfirmsTheBooking() {
    SagaFixture fixture = new SagaFixture(1);
    Test.setMock(WebServiceMock.class, new SondaFlightsSoapMock());

    Test.startTest();
    EventBus.publish(
      new Booking_Requested__e(Booking_Id__c = fixture.booking.Id)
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
    EventBus.publish(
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
    EventBus.publish(
      new Booking_Requested__e(Booking_Id__c = fixture.booking.Id)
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
        new Booking_Requested__e(Booking_Id__c = 'not-an-id')
      }
    );
    Test.stopTest();
    // No bookings, no exceptions: the bad rows were skipped.
    Assert.areEqual(0, [SELECT COUNT() FROM Booking__c]);
  }

  /**
   * Same fixture shape as BookingConfirmationQueueableTest: a Pending
   * booking with allocated seats on a fresh flight.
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
