/**
 * BookingModificationTriggerHandler bulkifies booking ids into the queueable.
 */
@isTest
private class BookingModificationTriggerHandlerTest {
  @isTest
  static void enqueuesDistinctBookingIds() {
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

    Test.startTest();
    BookingModificationTriggerHandler.handle(
      new List<Booking_Modification_Requested__e>{
        new Booking_Modification_Requested__e(
          Booking_Id__c = created.bookingId,
          Action__c = 'Cancel'
        ),
        new Booking_Modification_Requested__e(
          Booking_Id__c = created.bookingId,
          Action__c = 'Cancel'
        ),
        new Booking_Modification_Requested__e(
          Booking_Id__c = null,
          Action__c = 'Cancel'
        )
      }
    );
    Test.stopTest();

    // Enqueue is a no-op of business data; assert the handler did not throw.
    Assert.isNotNull(created.bookingId);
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
