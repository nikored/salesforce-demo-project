/**
 * SondaFlightsGateway tests against a WebServiceMock: DTO mapping, session
 * token round trip, ServiceFault translation and Integration_Log__c audit.
 */
@isTest
private class SondaFlightsGatewayTest {
  @TestVisible
  private static SondaFlightsGateway newGateway() {
    return new SondaFlightsGateway();
  }

  @isTest
  static void listAirports_mapsAndLogs() {
    Test.setMock(WebServiceMock.class, new SondaFlightsSoapMock());
    List<AirportData> results;
    Test.startTest();
    results = newGateway().listAirports('AR');
    SondaFlightsGateway.flush();
    Test.stopTest();

    Assert.areEqual(1, results.size());
    Assert.areEqual('EZE', results[0].iata);
    Assert.areEqual('Ministro Pistarini International', results[0].name);
    Assert.areEqual('AR', results[0].countryIso2);
    Assert.areEqual('1', results[0].externalId);

    List<Integration_Log__c> logs = [
      SELECT Operation__c, Status__c, Direction__c
      FROM Integration_Log__c
      WHERE Operation__c = 'ListAirports'
    ];
    Assert.areEqual(1, logs.size());
    Assert.areEqual('Success', logs[0].Status__c);
    Assert.areEqual('Outbound', logs[0].Direction__c);
  }

  @isTest
  static void listAirports_emptyListReturnsEmptyWithoutError() {
    SondaFlightsSoapMock mock = new SondaFlightsSoapMock();
    mock.emptyLists = true;
    Test.setMock(WebServiceMock.class, mock);
    List<AirportData> results;
    Test.startTest();
    results = newGateway().listAirports('XX');
    Test.stopTest();

    Assert.isNotNull(results);
    Assert.areEqual(0, results.size());
  }

  @isTest
  static void listFlights_mapsAndLogs() {
    Test.setMock(WebServiceMock.class, new SondaFlightsSoapMock());
    List<FlightData> results;
    Test.startTest();
    results = newGateway().listFlights('EZE', 'YYZ');
    Test.stopTest();

    Assert.areEqual(1, results.size());
    Assert.areEqual('SB1001', results[0].flightNumber);
    Assert.areEqual('EZE', results[0].originIata);
    Assert.areEqual('YYZ', results[0].destinationIata);
    Assert.areEqual(42, results[0].seatsAvailable);
    Assert.areEqual(450, results[0].baseFare);
  }

  @isTest
  static void listAirlines_maps() {
    Test.setMock(WebServiceMock.class, new SondaFlightsSoapMock());
    List<AirlineData> results;
    Test.startTest();
    results = newGateway().listAirlines();
    Test.stopTest();

    Assert.areEqual(1, results.size());
    Assert.areEqual('SB', results[0].code);
    Assert.areEqual('SkyBridge Air', results[0].name);
  }

  /**
   * Seeds a stored session token in a committed transaction so the test's
   * callout is not blocked by uncommitted work.
   */
  @testSetup
  static void seedSessionToken() {
    new SessionTokenStore()
      .saveToken(SessionTokenStore.PROVIDER_SONDAHUB, 'seeded-token');
  }

  @isTest
  static void createFlight_replaysAndCapturesSessionToken() {
    SondaFlightsSoapMock mock = new SondaFlightsSoapMock();
    Test.setMock(WebServiceMock.class, mock);
    SondaFlightsGateway gateway = newGateway();
    FlightData draft = newDraft();

    Test.startTest();
    FlightData created = gateway.createFlight(draft);
    SondaFlightsGateway.flush();
    Test.stopTest();

    Assert.areEqual('500', created.externalId);
    Assert.areEqual(
      'seeded-token',
      mock.lastInputHeaders.get('X-Sondahub-Session'),
      'The stored token must be sent back on writes'
    );
    Assert.areEqual(
      SondaFlightsSoapMock.SESSION_TOKEN,
      new SessionTokenStore().getToken(SessionTokenStore.PROVIDER_SONDAHUB),
      'The newest token from the response must be stored'
    );
  }

  @isTest
  static void createFlight_faultTranslatesToIntegrationException() {
    SondaFlightsSoapMock mock = new SondaFlightsSoapMock();
    mock.faultMode = true;
    Test.setMock(WebServiceMock.class, mock);

    IntegrationException caught;
    Test.startTest();
    try {
      newGateway().createFlight(newDraft());
    } catch (IntegrationException e) {
      caught = e;
    }
    SondaFlightsGateway.flush();
    Test.stopTest();

    Assert.isNotNull(caught, 'Expected an IntegrationException');
    Assert.isTrue(caught.getMessage().contains('conflict'));
    Assert.isTrue(caught.getMessage().contains('Flight already exists'));

    List<Integration_Log__c> logs = [
      SELECT Status__c, Fault_Code__c
      FROM Integration_Log__c
      WHERE Operation__c = 'CreateFlight'
    ];
    Assert.areEqual(1, logs.size());
    Assert.areEqual('Failed', logs[0].Status__c);
    Assert.areEqual('conflict', logs[0].Fault_Code__c);
  }

  @isTest
  static void faultParsing_isDefensive() {
    Assert.areEqual(
      'not_found',
      SondaFlightsGateway.parseFaultCode(
        '<ServiceFault><code>not_found</code><message>nope</message></ServiceFault>'
      )
    );
    Assert.isNull(SondaFlightsGateway.parseFaultCode('connection reset'));
    Assert.areEqual(
      'connection reset',
      SondaFlightsGateway.parseFaultMessage('connection reset')
    );
  }

  @isTest
  static void createBooking_mapsLocatorAndReplaysSessionToken() {
    SondaFlightsSoapMock mock = new SondaFlightsSoapMock();
    Test.setMock(WebServiceMock.class, mock);
    SondaFlightsGateway gateway = newGateway();

    Test.startTest();
    BookingData created = gateway.createBooking(newBookingDraft());
    SondaFlightsGateway.flush();
    Test.stopTest();

    Assert.areEqual('9001', created.externalId);
    Assert.areEqual('A1B2C3', created.locator);
    Assert.areEqual('confirmed', created.status);
    Assert.areEqual(
      'seeded-token',
      mock.lastInputHeaders.get('X-Sondahub-Session'),
      'The stored token must be sent back on writes'
    );
    Assert.areEqual(
      SondaFlightsSoapMock.SESSION_TOKEN,
      new SessionTokenStore().getToken(SessionTokenStore.PROVIDER_SONDAHUB),
      'The newest token from the response must be stored'
    );

    List<Integration_Log__c> logs = [
      SELECT Status__c
      FROM Integration_Log__c
      WHERE Operation__c = 'CreateBooking'
    ];
    Assert.areEqual(1, logs.size());
    Assert.areEqual('Success', logs[0].Status__c);
  }

  @isTest
  static void updateBooking_mapsStatusAndReplaysSessionToken() {
    SondaFlightsSoapMock mock = new SondaFlightsSoapMock();
    Test.setMock(WebServiceMock.class, mock);
    BookingData draft = newBookingDraft();
    draft.externalId = '9001';
    draft.status = 'cancelled';

    Test.startTest();
    BookingData updated = newGateway().updateBooking(draft);
    SondaFlightsGateway.flush();
    Test.stopTest();

    Assert.areEqual('9001', updated.externalId);
    Assert.areEqual('cancelled', updated.status);
    Assert.areEqual(
      'seeded-token',
      mock.lastInputHeaders.get('X-Sondahub-Session')
    );
    List<Integration_Log__c> logs = [
      SELECT Status__c
      FROM Integration_Log__c
      WHERE Operation__c = 'UpdateBooking'
    ];
    Assert.areEqual(1, logs.size());
    Assert.areEqual('Success', logs[0].Status__c);
  }

  @isTest
  static void createBooking_faultTranslatesToIntegrationException() {
    SondaFlightsSoapMock mock = new SondaFlightsSoapMock();
    mock.faultMode = true;
    Test.setMock(WebServiceMock.class, mock);

    IntegrationException caught;
    Test.startTest();
    try {
      newGateway().createBooking(newBookingDraft());
    } catch (IntegrationException e) {
      caught = e;
    }
    SondaFlightsGateway.flush();
    Test.stopTest();

    Assert.isNotNull(caught, 'Expected an IntegrationException');
    List<Integration_Log__c> logs = [
      SELECT Status__c, Fault_Code__c
      FROM Integration_Log__c
      WHERE Operation__c = 'CreateBooking'
    ];
    Assert.areEqual(1, logs.size());
    Assert.areEqual('Failed', logs[0].Status__c);
  }

  private static BookingData newBookingDraft() {
    BookingData draft = new BookingData();
    draft.sondaFlightId = '101';
    draft.cabin = 'Economy';
    draft.seat = '12A';
    draft.bags = 1;
    draft.fare = 450;
    draft.firstName = 'Ada';
    draft.lastName = 'Lovelace';
    return draft;
  }

  private static FlightData newDraft() {
    FlightData draft = new FlightData();
    draft.flightNumber = 'SB1001';
    draft.airlineId = '7';
    draft.originIata = 'EZE';
    draft.destinationIata = 'YYZ';
    draft.scheduledDeparture = System.now().addDays(1);
    draft.status = 'scheduled';
    draft.seatsTotal = 180;
    draft.baseFare = 450;
    return draft;
  }
}
