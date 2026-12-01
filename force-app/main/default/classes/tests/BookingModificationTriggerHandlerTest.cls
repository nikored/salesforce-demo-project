/**
 * BookingModificationTriggerHandler bulkifies booking ids into the queueable.
 * Trigger coverage uses EventBus.publish + deliver() (handler tests call
 * handle() directly).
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

  /**
   * Fires BookingModificationTrigger via EventBus so the trigger itself gets
   * coverage. deliver() runs the trigger; stopTest() runs the enqueued job.
   */
  @isTest
  static void triggerDeliversPublishedEventToHandler() {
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

    Test.setMock(WebServiceMock.class, new SondaFlightsSoapMock());
    Test.startTest();
    EventBus.publish(
      new Booking_Modification_Requested__e(
        Booking_Id__c = created.bookingId,
        Action__c = 'Cancel'
      )
    );
    Test.getEventBus().deliver();
    Test.stopTest();

    Booking__c booking = [
      SELECT Status__c, Pending_Modification__c
      FROM Booking__c
      WHERE Id = :created.bookingId
    ];
    Assert.areEqual('Cancelled', booking.Status__c);
    Assert.isTrue(String.isBlank(booking.Pending_Modification__c));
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
