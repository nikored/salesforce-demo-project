/**
 * BookingController: search translation, async Agent/Portal create (PE
 * intake), idempotent replay, and status polling by Id / idempotency key.
 */
@isTest
private class BookingControllerTest {
  @isTest
  static void searchFlights_returnsBookableRows() {
    seedBookableRoute();

    Test.startTest();
    List<FlightData> flights = BookingController.searchFlights('AR', 'CA');
    Test.stopTest();

    Assert.areEqual(1, flights.size());
    Assert.isNotNull(flights[0].recordId);
  }

  @isTest
  static void searchFlights_translatesValidationToAura() {
    AuraHandledException caught;
    try {
      BookingController.searchFlights('AR', 'AR');
    } catch (AuraHandledException e) {
      caught = e;
    }
    Assert.isNotNull(caught);
  }

  @isTest
  static void createBooking_agentPathPublishesAsyncIntake() {
    Flight__c flight = newBookableFlight();
    BookingRequestData request = TestDataFactory.newBookingRequest(
      flight.Id,
      'Economy',
      new List<PassengerData>{ TestDataFactory.newPassenger('Ada', 'Lovelace') }
    );
    request.idempotencyKey = 'ctrl-agent-1';
    Test.setMock(WebServiceMock.class, new SondaFlightsSoapMock());

    Test.startTest();
    BookingStatusData status = BookingController.createBooking(
      request,
      'Agent'
    );
    Test.getEventBus().deliver();
    Test.stopTest();

    Assert.areEqual('Pending', status.status);
    Assert.areEqual('Agent', status.source);
    Assert.areEqual('ctrl-agent-1', status.idempotencyKey);
    Assert.isNull(status.bookingId);

    Booking__c stored = [
      SELECT Status__c, Source__c
      FROM Booking__c
      WHERE Idempotency_Key__c = 'ctrl-agent-1'
    ];
    // Intake materializes Pending; confirmation is a separate transaction.
    Assert.areEqual('Pending', stored.Status__c);
    Assert.areEqual('Agent', stored.Source__c);
    Assert.areEqual(
      1,
      [SELECT COUNT() FROM Ticket__c WHERE Booking__c = :stored.Id]
    );
  }

  @isTest
  static void createBooking_rejectsApiSource() {
    Flight__c flight = newBookableFlight();
    BookingRequestData request = validRequest(flight.Id);

    AuraHandledException caught;
    try {
      BookingController.createBooking(request, 'API');
    } catch (AuraHandledException e) {
      caught = e;
    }
    Assert.isNotNull(caught);
  }

  @isTest
  static void createBooking_idempotentReplayReturnsOriginal() {
    Flight__c flight = newBookableFlight();
    BookingRequestData request = validRequest(flight.Id);
    request.idempotencyKey = 'ctrl-idem-1';
    Test.setMock(WebServiceMock.class, new SondaFlightsSoapMock());

    Test.startTest();
    BookingController.createBooking(request, 'Portal');
    Test.getEventBus().deliver();
    Test.stopTest();

    BookingStatusData second = BookingController.createBooking(
      request,
      'Portal'
    );

    Assert.isNotNull(second.bookingId);
    Assert.areEqual(1, [SELECT COUNT() FROM Booking__c]);
  }

  @isTest
  static void getBookingStatus_includesTickets() {
    Flight__c flight = newBookableFlight();
    BookingRequestData request = validRequest(flight.Id);
    request.idempotencyKey = 'ctrl-status-1';
    Test.setMock(WebServiceMock.class, new SondaFlightsSoapMock());

    Test.startTest();
    BookingController.createBooking(request, 'Portal');
    Test.getEventBus().deliver();
    Test.stopTest();

    Booking__c stored = [
      SELECT Id
      FROM Booking__c
      WHERE Idempotency_Key__c = 'ctrl-status-1'
    ];
    BookingStatusData status = BookingController.getBookingStatus(stored.Id);

    Assert.areEqual(stored.Id, status.bookingId);
    Assert.areEqual(1, status.tickets.size());
    Assert.areEqual('Pending', status.tickets[0].status);
  }

  @isTest
  static void getBookingStatusByIdempotencyKey_pollsUntilMaterialized() {
    Flight__c flight = newBookableFlight();
    BookingRequestData request = validRequest(flight.Id);
    request.idempotencyKey = 'ctrl-poll-1';
    Test.setMock(WebServiceMock.class, new SondaFlightsSoapMock());

    BookingStatusData before = BookingController.getBookingStatusByIdempotencyKey(
      'ctrl-poll-1'
    );
    Assert.areEqual('Pending', before.status);
    Assert.isNull(before.bookingId);

    Test.startTest();
    BookingController.createBooking(request, 'Portal');
    Test.getEventBus().deliver();
    Test.stopTest();

    BookingStatusData after = BookingController.getBookingStatusByIdempotencyKey(
      'ctrl-poll-1'
    );
    Assert.isNotNull(after.bookingId);
    Assert.isFalse(after.tickets.isEmpty());
  }

  @isTest
  static void getBookingStatus_requiresId() {
    AuraHandledException caught;
    try {
      BookingController.getBookingStatus(null);
    } catch (AuraHandledException e) {
      caught = e;
    }
    Assert.isNotNull(caught);
  }

  @isTest
  static void getBookingStatusByIdempotencyKey_requiresKey() {
    AuraHandledException caught;
    try {
      BookingController.getBookingStatusByIdempotencyKey('  ');
    } catch (AuraHandledException e) {
      caught = e;
    }
    Assert.isNotNull(caught);
  }

  @isTest
  static void createBooking_requiresIdempotencyKey() {
    Flight__c flight = newBookableFlight();
    BookingRequestData request = validRequest(flight.Id);
    request.idempotencyKey = null;

    AuraHandledException caught;
    try {
      BookingController.createBooking(request, 'Portal');
    } catch (AuraHandledException e) {
      caught = e;
    }
    Assert.isNotNull(caught);
  }

  @isTest
  static void getBookingStatus_missingBooking() {
    Flight__c flight = newBookableFlight();
    Id missingBookingId = flight.Id;
    delete flight;

    AuraHandledException caught;
    try {
      BookingController.getBookingStatus(missingBookingId);
    } catch (AuraHandledException e) {
      caught = e;
    }
    Assert.isNotNull(caught);
  }

  private static void seedBookableRoute() {
    Country_Profile__c ar = TestDataFactory.newCountryProfile(
      'AR',
      'Argentina'
    );
    Country_Profile__c ca = TestDataFactory.newCountryProfile('CA', 'Canada');
    insert new List<Country_Profile__c>{ ar, ca };

    Airport__c origin = TestDataFactory.newAirport('EZE', 'Ezeiza');
    origin.Country__c = ar.Id;
    Airport__c destination = TestDataFactory.newAirport('YYZ', 'Pearson');
    destination.Country__c = ca.Id;
    insert new List<Airport__c>{ origin, destination };

    Aircraft__c aircraft = TestDataFactory.newAircraft();
    insert aircraft;
    Flight__c flight = TestDataFactory.newFlight(origin, destination);
    flight.Aircraft__c = aircraft.Id;
    flight.Publish_Status__c = 'Published';
    insert flight;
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
