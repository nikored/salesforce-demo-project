/**
 * BookingIntakeQueueable: materializes Portal payload events into Pending
 * bookings, chains confirmation, and persists Failed rows when seats run out.
 */
@isTest
private class BookingIntakeQueueableTest {
  @isTest
  static void materializesPayloadAndConfirms() {
    Flight__c flight = newBookableFlight();
    BookingRequestData request = TestDataFactory.newBookingRequest(
      flight.Id,
      'Economy',
      new List<PassengerData>{
        TestDataFactory.newPassenger('Ada', 'Lovelace'),
        TestDataFactory.newPassenger('Alan', 'Turing')
      }
    );
    request.idempotencyKey = 'intake-ok-1';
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
      SELECT Status__c, Source__c, Total_Fare__c
      FROM Booking__c
      WHERE Idempotency_Key__c = 'intake-ok-1'
    ];
    Assert.areEqual('Pending', booking.Status__c);
    Assert.areEqual('Portal', booking.Source__c);
    Assert.areEqual(598.00, booking.Total_Fare__c);
    Assert.areEqual(
      2,
      [SELECT COUNT() FROM Ticket__c WHERE Booking__c = :booking.Id]
    );
    Flight__c updated = [
      SELECT Seats_Available__c
      FROM Flight__c
      WHERE Id = :flight.Id
    ];
    Assert.areEqual(178, updated.Seats_Available__c);
  }

  @isTest
  static void seatUnavailablePersistsFailedBooking() {
    Flight__c flight = newBookableFlight();
    flight.Seats_Available__c = 0;
    update flight;

    BookingRequestData request = TestDataFactory.newBookingRequest(
      flight.Id,
      'Economy',
      new List<PassengerData>{ TestDataFactory.newPassenger('Ada', 'Lovelace') }
    );
    request.idempotencyKey = 'intake-fail-1';

    Test.startTest();
    BookingIntakeQueueable.enqueue(
      new List<BookingIntakeQueueable.IntakeRequest>{
        new BookingIntakeQueueable.IntakeRequest(request, 'Portal')
      }
    );
    Test.stopTest();

    Booking__c booking = [
      SELECT Status__c, Failure_Reason__c
      FROM Booking__c
      WHERE Idempotency_Key__c = 'intake-fail-1'
    ];
    Assert.areEqual('Failed', booking.Status__c);
    Assert.isTrue(
      String.isNotBlank(booking.Failure_Reason__c),
      'Failure reason should be set'
    );
    Assert.areEqual(0, [SELECT COUNT() FROM Ticket__c]);
  }

  @isTest
  static void duplicateIdempotencyKeyIsDeduped() {
    Flight__c flight = newBookableFlight();
    BookingRequestData request = TestDataFactory.newBookingRequest(
      flight.Id,
      'Economy',
      new List<PassengerData>{ TestDataFactory.newPassenger('Ada', 'Lovelace') }
    );
    request.idempotencyKey = 'intake-dedupe-1';
    Test.setMock(WebServiceMock.class, new SondaFlightsSoapMock());

    List<BookingIntakeQueueable.IntakeRequest> twin = new List<BookingIntakeQueueable.IntakeRequest>{
      new BookingIntakeQueueable.IntakeRequest(request, 'Portal'),
      new BookingIntakeQueueable.IntakeRequest(request, 'Portal')
    };

    Test.startTest();
    BookingIntakeQueueable.enqueue(twin);
    Test.stopTest();

    Assert.areEqual(1, [SELECT COUNT() FROM Booking__c]);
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
