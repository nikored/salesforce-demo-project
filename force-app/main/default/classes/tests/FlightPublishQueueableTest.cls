/**
 * FlightPublishQueueable tests: batch publish of Pending flights with
 * per-flight fault isolation, bulk outcome writes, and the single-job
 * enqueue guard.
 */
@isTest
private class FlightPublishQueueableTest {
  @isTest
  static void execute_publishesAllPendingFlights() {
    List<Flight__c> flights = newFlights(2);
    Test.setMock(WebServiceMock.class, new SondaFlightsSoapMock());

    Test.startTest();
    new FlightPublishQueueable().execute(null);
    Test.stopTest();

    List<Flight__c> reloaded = [
      SELECT Publish_Status__c, External_Id__c
      FROM Flight__c
      WHERE Id IN :flights
    ];
    Set<String> externalIds = new Set<String>();
    for (Flight__c flight : reloaded) {
      Assert.areEqual('Published', flight.Publish_Status__c);
      Assert.isNotNull(flight.External_Id__c);
      Assert.isTrue(
        flight.External_Id__c.startsWith(flight.Id + '-'),
        'External id should be the local-id correlation key: ' +
        flight.External_Id__c
      );
      externalIds.add(flight.External_Id__c);
    }
    Assert.areEqual(
      2,
      externalIds.size(),
      'Each flight gets its own SondaHub id'
    );
    Assert.isTrue(
      [
        SELECT COUNT()
        FROM Integration_Log__c
        WHERE Operation__c = 'CreateFlight'
      ] >= 2,
      'Each publish should leave an audit row'
    );
  }

  @isTest
  static void execute_sameSondaIdForTwoFlightsDoesNotCollide() {
    // SondaHub's created-record ids reset with the seed, so two different
    // flights can receive the same upstream id; the correlation key must
    // keep Flight__c.External_Id__c unique anyway.
    SondaFlightsSoapMock mock = new SondaFlightsSoapMock();
    mock.fixedCreatedFlightId = 500;
    Test.setMock(WebServiceMock.class, mock);
    List<Flight__c> flights = newFlights(2);

    Test.startTest();
    new FlightPublishQueueable().execute(null);
    Test.stopTest();

    List<Flight__c> reloaded = [
      SELECT Publish_Status__c, External_Id__c
      FROM Flight__c
      WHERE Id IN :flights
    ];
    Set<String> externalIds = new Set<String>();
    for (Flight__c flight : reloaded) {
      Assert.areEqual('Published', flight.Publish_Status__c);
      Assert.isNotNull(flight.External_Id__c);
      externalIds.add(flight.External_Id__c);
    }
    Assert.areEqual(
      2,
      externalIds.size(),
      'Correlation keys must stay unique even when the Sonda id repeats'
    );
  }

  @isTest
  static void execute_oneFaultDoesNotBlockTheBatch() {
    List<Flight__c> flights = newFlights(2);
    flights[1].Flight_Number__c = 'SB-BAD';
    update flights[1];
    SondaFlightsSoapMock mock = new SondaFlightsSoapMock();
    mock.faultOnFlightNumber = 'SB-BAD';
    Test.setMock(WebServiceMock.class, mock);

    Test.startTest();
    new FlightPublishQueueable().execute(null);
    Test.stopTest();

    Map<Id, Flight__c> reloaded = new Map<Id, Flight__c>(
      [
        SELECT Publish_Status__c, External_Id__c
        FROM Flight__c
        WHERE Id IN :flights
      ]
    );
    Assert.areEqual('Published', reloaded.get(flights[0].Id).Publish_Status__c);
    Assert.areEqual('Failed', reloaded.get(flights[1].Id).Publish_Status__c);
    Assert.isNull(reloaded.get(flights[1].Id).External_Id__c);
  }

  @isTest
  static void execute_soapFaultMarksFlightFailed() {
    List<Flight__c> flights = newFlights(1);
    SondaFlightsSoapMock mock = new SondaFlightsSoapMock();
    mock.faultMode = true;
    Test.setMock(WebServiceMock.class, mock);

    Test.startTest();
    new FlightPublishQueueable().execute(null);
    Test.stopTest();

    Flight__c reloaded = [
      SELECT Publish_Status__c, External_Id__c
      FROM Flight__c
      WHERE Id = :flights[0].Id
    ];
    Assert.areEqual('Failed', reloaded.Publish_Status__c);
    Assert.isNull(reloaded.External_Id__c);
  }

  @isTest
  static void execute_flightWithoutAirlineIdFailsValidation() {
    Airport__c origin = TestDataFactory.newAirport('EZE', 'Ministro Pistarini');
    Airport__c destination = TestDataFactory.newAirport(
      'YYZ',
      'Toronto Pearson'
    );
    insert new List<Airport__c>{ origin, destination };
    insert TestDataFactory.newAircraft(origin.Id);
    Flight__c flight = TestDataFactory.newFlight(origin, destination);
    insert flight;
    Test.setMock(WebServiceMock.class, new SondaFlightsSoapMock());

    Test.startTest();
    new FlightPublishQueueable().execute(null);
    Test.stopTest();

    Assert.areEqual(
      'Failed',
      [SELECT Publish_Status__c FROM Flight__c WHERE Id = :flight.Id]
      .Publish_Status__c,
      'A flight with no airline SondaHub id cannot be published'
    );
  }

  @isTest
  static void execute_noPendingFlightsIsANoOp() {
    Test.setMock(WebServiceMock.class, new SondaFlightsSoapMock());
    Test.startTest();
    new FlightPublishQueueable().execute(null);
    Test.stopTest();
    Assert.areEqual(0, [SELECT COUNT() FROM Integration_Log__c]);
  }

  @isTest
  static void enqueue_skipsWhenAJobIsAlreadyActive() {
    Test.startTest();
    FlightPublishQueueable.enqueue();
    FlightPublishQueueable.enqueue();
    Integer jobs = [
      SELECT COUNT()
      FROM AsyncApexJob
      WHERE
        ApexClass.Name = 'FlightPublishQueueable'
        AND Status IN ('Holding', 'Queued', 'Preparing', 'Processing')
    ];
    Assert.areEqual(1, jobs, 'Only one publish job may be active');
    Test.stopTest();
  }

  private static List<Flight__c> newFlights(Integer count) {
    Airport__c origin = TestDataFactory.newAirport('EZE', 'Ministro Pistarini');
    Airport__c destination = TestDataFactory.newAirport(
      'YYZ',
      'Toronto Pearson'
    );
    Airline__c airline = TestDataFactory.newAirline('SB', 'SkyBridge Air');
    insert new List<Airport__c>{ origin, destination };
    insert airline;
    insert TestDataFactory.newAircraft(origin.Id);

    List<Flight__c> flights = new List<Flight__c>();
    for (Integer i = 0; i < count; i++) {
      Flight__c flight = TestDataFactory.newFlight(origin, destination);
      flight.Flight_Number__c = 'SB900' + i;
      flight.Airline__c = airline.Id;
      flights.add(flight);
    }
    insert flights;
    return flights;
  }
}
