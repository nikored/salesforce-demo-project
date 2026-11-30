/**
 * BookingModificationQueueable: cancel Confirmed tickets via UpdateBooking
 * and clear pending cabin-change staging after a successful hub update.
 */
@isTest
private class BookingModificationQueueableTest {
  @isTest
  static void cancelConfirmedTicketsViaUpdateBooking() {
    Flight__c flight = newBookableFlight();
    BookingStatusData created = new BookingService()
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
    update new Booking__c(
      Id = created.bookingId,
      Status__c = 'Confirmed',
      Pending_Modification__c = 'Cancel'
    );
    Ticket__c ticket = [
      SELECT Id
      FROM Ticket__c
      WHERE Booking__c = :created.bookingId
      LIMIT 1
    ];
    ticket.Status__c = 'Confirmed';
    ticket.External_Id__c = ticket.Id + '-9001';
    update ticket;

    StubFlightSoapGateway stub = new StubFlightSoapGateway();
    Test.startTest();
    new BookingModificationQueueable(new List<Id>{ created.bookingId }, stub)
      .execute(null);
    Test.stopTest();

    Assert.areEqual(1, stub.updateBookingCalls);
    Assert.areEqual('cancelled', stub.updateBookingRequest.status);
    Booking__c booking = [
      SELECT Status__c, Pending_Modification__c
      FROM Booking__c
      WHERE Id = :created.bookingId
    ];
    Assert.areEqual('Cancelled', booking.Status__c);
    Assert.isTrue(String.isBlank(booking.Pending_Modification__c));
  }

  @isTest
  static void changeCabinClearsPreviousFieldsOnSuccess() {
    Flight__c flight = newBookableFlight();
    BookingStatusData created = new BookingService()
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
    update new Booking__c(
      Id = created.bookingId,
      Status__c = 'Confirmed',
      Pending_Modification__c = 'ChangeCabin'
    );
    Ticket__c ticket = [
      SELECT Id, Seat__c, Cabin__c
      FROM Ticket__c
      WHERE Booking__c = :created.bookingId
      LIMIT 1
    ];
    ticket.Status__c = 'Confirmed';
    ticket.External_Id__c = ticket.Id + '-9001';
    ticket.Previous_Seat__c = '1A';
    ticket.Previous_Cabin__c = 'Economy';
    ticket.Cabin__c = 'Business';
    ticket.Seat__c = '13A';
    ticket.Flight_Seat_Key__c = flight.Id + '|13A';
    update ticket;

    StubFlightSoapGateway stub = new StubFlightSoapGateway();
    Test.startTest();
    new BookingModificationQueueable(new List<Id>{ created.bookingId }, stub)
      .execute(null);
    Test.stopTest();

    Assert.areEqual(1, stub.updateBookingCalls);
    Assert.areEqual('Business', stub.updateBookingRequest.cabin);
    Ticket__c refreshed = [
      SELECT Previous_Seat__c, Previous_Cabin__c, Cabin__c
      FROM Ticket__c
      WHERE Id = :ticket.Id
    ];
    Assert.isTrue(String.isBlank(refreshed.Previous_Seat__c));
    Assert.areEqual('Business', refreshed.Cabin__c);
  }

  private static Flight__c newBookableFlight() {
    Airport__c origin = TestDataFactory.newAirport('EZE', 'Ezeiza');
    Airport__c destination = TestDataFactory.newAirport('YYZ', 'Pearson');
    insert new List<Airport__c>{ origin, destination };
    Aircraft__c aircraft = TestDataFactory.newAircraft();
    insert aircraft;
    Flight__c flight = TestDataFactory.newFlight(origin, destination);
    flight.Aircraft__c = aircraft.Id;
    insert flight;
    return flight;
  }
}
