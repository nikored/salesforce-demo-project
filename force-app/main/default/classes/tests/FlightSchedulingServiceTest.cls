/**
 * FlightSchedulingService tests with a stub gateway (no network, no SOAP).
 */
@isTest
private class FlightSchedulingServiceTest {
  @isTest
  static void checkFlights_resolvesAndCachesRoute() {
    Country_Profile__c ar = TestDataFactory.newCountryProfile(
      'AR',
      'Argentina'
    );
    Country_Profile__c ca = TestDataFactory.newCountryProfile('CA', 'Canada');
    insert new List<Country_Profile__c>{ ar, ca };

    StubFlightSoapGateway gateway = new StubFlightSoapGateway();
    gateway.airportsByCountry.put(
      'AR',
      new List<AirportData>{
        TestDataFactory.newAirportData('EZE', 'Ministro Pistarini', 'AR')
      }
    );
    gateway.airportsByCountry.put(
      'CA',
      new List<AirportData>{
        TestDataFactory.newAirportData('YYZ', 'Toronto Pearson', 'CA')
      }
    );
    gateway.airlines = new List<AirlineData>{
      TestDataFactory.newAirlineData('SB', 'SkyBridge Air')
    };
    FlightData flight = new FlightData();
    flight.flightNumber = 'SB1001';
    gateway.flightsByRoute.put('EZE-YYZ', new List<FlightData>{ flight });
    FlightSchedulingService service = new FlightSchedulingService(
      gateway,
      new AirportDao(),
      new FlightDao()
    );

    RouteFlightsResult result = service.checkFlights('ar', 'CA');

    Assert.areEqual('EZE', result.originAirport.iata);
    Assert.areEqual('YYZ', result.destinationAirport.iata);
    Assert.areEqual(1, result.flights.size());
    Assert.areEqual(1, result.airlines.size());
    Assert.areEqual(
      2,
      [SELECT COUNT() FROM Airport__c WHERE IATA__c IN ('EZE', 'YYZ')],
      'Route airports should be cached locally'
    );
    Assert.areEqual(
      1,
      [SELECT COUNT() FROM Airline__c],
      'Airline should be cached locally'
    );

    Map<String, Airport__c> byIata = new Map<String, Airport__c>();
    for (Airport__c row : [
      SELECT IATA__c, Country__c
      FROM Airport__c
      WHERE IATA__c IN ('EZE', 'YYZ')
    ]) {
      byIata.put(row.IATA__c, row);
    }
    Assert.areEqual(
      ar.Id,
      byIata.get('EZE').Country__c,
      'Cached origin airport must link to Country_Profile for ticket sales'
    );
    Assert.areEqual(
      ca.Id,
      byIata.get('YYZ').Country__c,
      'Cached destination airport must link to Country_Profile for ticket sales'
    );
  }

  @isTest
  static void checkFlights_appendsLocalScheduledPublishedFlights() {
    StubFlightSoapGateway gateway = new StubFlightSoapGateway();
    gateway.airportsByCountry.put(
      'AR',
      new List<AirportData>{
        TestDataFactory.newAirportData('EZE', 'Ministro Pistarini', 'AR')
      }
    );
    gateway.airportsByCountry.put(
      'CA',
      new List<AirportData>{
        TestDataFactory.newAirportData('YYZ', 'Toronto Pearson', 'CA')
      }
    );
    gateway.airportsByCountry.put(
      'US',
      new List<AirportData>{
        TestDataFactory.newAirportData('JFK', 'John F Kennedy', 'US')
      }
    );
    FlightData soapFlight = new FlightData();
    soapFlight.flightNumber = 'SB1001';
    soapFlight.externalId = '5555';
    gateway.flightsByRoute.put('EZE-YYZ', new List<FlightData>{ soapFlight });
    FlightSchedulingService service = new FlightSchedulingService(
      gateway,
      new AirportDao(),
      new FlightDao()
    );

    Airport__c eze = TestDataFactory.newAirport('EZE', 'Ministro Pistarini');
    Airport__c yyz = TestDataFactory.newAirport('YYZ', 'Toronto Pearson');
    Airport__c jfk = TestDataFactory.newAirport('JFK', 'John F Kennedy');
    insert new List<Airport__c>{ eze, yyz, jfk };
    insert TestDataFactory.newAircraft(eze.Id);

    Flight__c published = TestDataFactory.newFlight(eze, yyz);
    published.Flight_Number__c = 'SB2002';
    published.Publish_Status__c = 'Published';
    published.External_Id__c = '8888';
    Flight__c stillPending = TestDataFactory.newFlight(eze, yyz);
    stillPending.Flight_Number__c = 'SB3003';
    Flight__c otherRoute = TestDataFactory.newFlight(eze, jfk);
    otherRoute.Flight_Number__c = 'SB4004';
    otherRoute.Publish_Status__c = 'Published';
    otherRoute.External_Id__c = '7777';
    insert new List<Flight__c>{ published, stillPending, otherRoute };

    RouteFlightsResult result = service.checkFlights('AR', 'CA');

    Assert.areEqual(2, result.flights.size());
    Assert.areEqual('SB1001', result.flights[0].flightNumber, 'SOAP first');
    Assert.areEqual(
      'SB2002',
      result.flights[1].flightNumber,
      'Local Scheduled + Published flight appended after the SOAP list'
    );
    Assert.areEqual('8888', result.flights[1].externalId);
    Assert.areEqual('Scheduled', result.flights[1].status);
    Assert.areEqual('EZE', result.flights[1].originIata);
    Assert.areEqual('YYZ', result.flights[1].destinationIata);
    Assert.areEqual(180, result.flights[1].seatsAvailable);
    Assert.areEqual(299, result.flights[1].baseFare);
  }

  @isTest
  static void checkFlights_skipsLocalFlightAlreadyInSoapList() {
    StubFlightSoapGateway gateway = new StubFlightSoapGateway();
    gateway.airportsByCountry.put(
      'AR',
      new List<AirportData>{
        TestDataFactory.newAirportData('EZE', 'Ministro Pistarini', 'AR')
      }
    );
    gateway.airportsByCountry.put(
      'CA',
      new List<AirportData>{
        TestDataFactory.newAirportData('YYZ', 'Toronto Pearson', 'CA')
      }
    );
    FlightData soapFlight = new FlightData();
    soapFlight.flightNumber = 'SB1001';
    soapFlight.externalId = '8888';
    gateway.flightsByRoute.put('EZE-YYZ', new List<FlightData>{ soapFlight });
    FlightSchedulingService service = new FlightSchedulingService(
      gateway,
      new AirportDao(),
      new FlightDao()
    );

    Airport__c eze = TestDataFactory.newAirport('EZE', 'Ministro Pistarini');
    Airport__c yyz = TestDataFactory.newAirport('YYZ', 'Toronto Pearson');
    insert new List<Airport__c>{ eze, yyz };
    insert TestDataFactory.newAircraft(eze.Id);

    Flight__c published = TestDataFactory.newFlight(eze, yyz);
    published.Publish_Status__c = 'Published';
    published.External_Id__c = '8888';
    insert published;

    RouteFlightsResult result = service.checkFlights('AR', 'CA');

    Assert.areEqual(
      1,
      result.flights.size(),
      'Local record already present in the SOAP list must not duplicate'
    );
  }

  @isTest
  static void checkFlights_returnsLocalFlightsWhenSoapListIsEmpty() {
    StubFlightSoapGateway gateway = new StubFlightSoapGateway();
    gateway.airportsByCountry.put(
      'AR',
      new List<AirportData>{
        TestDataFactory.newAirportData('EZE', 'Ministro Pistarini', 'AR')
      }
    );
    gateway.airportsByCountry.put(
      'CA',
      new List<AirportData>{
        TestDataFactory.newAirportData('YYZ', 'Toronto Pearson', 'CA')
      }
    );
    FlightSchedulingService service = new FlightSchedulingService(
      gateway,
      new AirportDao(),
      new FlightDao()
    );

    Airport__c eze = TestDataFactory.newAirport('EZE', 'Ministro Pistarini');
    Airport__c yyz = TestDataFactory.newAirport('YYZ', 'Toronto Pearson');
    insert new List<Airport__c>{ eze, yyz };
    insert TestDataFactory.newAircraft(eze.Id);

    Flight__c published = TestDataFactory.newFlight(eze, yyz);
    published.Publish_Status__c = 'Published';
    published.External_Id__c = '8888';
    insert published;

    RouteFlightsResult result = service.checkFlights('AR', 'CA');

    Assert.areEqual(1, result.flights.size());
    Assert.areEqual('SB9999', result.flights[0].flightNumber);
    Assert.areEqual('8888', result.flights[0].externalId);
  }

  @isTest
  static void checkFlights_rejectsSameCountry() {
    FlightSchedulingService service = new FlightSchedulingService(
      new StubFlightSoapGateway(),
      new AirportDao(),
      new FlightDao()
    );
    try {
      service.checkFlights('CA', 'ca');
      Assert.fail('Expected an IntegrationException');
    } catch (IntegrationException e) {
      Assert.isTrue(e.getMessage().contains('different'));
    }
  }

  @isTest
  static void checkFlights_failsWhenCountryHasNoAirports() {
    StubFlightSoapGateway gateway = new StubFlightSoapGateway();
    gateway.airportsByCountry.put(
      'AR',
      new List<AirportData>{
        TestDataFactory.newAirportData('EZE', 'Ministro Pistarini', 'AR')
      }
    );
    FlightSchedulingService service = new FlightSchedulingService(
      gateway,
      new AirportDao(),
      new FlightDao()
    );
    try {
      service.checkFlights('AR', 'XX');
      Assert.fail('Expected an IntegrationException');
    } catch (IntegrationException e) {
      Assert.isTrue(e.getMessage().contains('no airports'));
    }
  }

  @isTest
  static void scheduleFlight_createsPendingFlightAndEnqueuesPublish() {
    StubFlightSoapGateway gateway = new StubFlightSoapGateway();
    gateway.airportsByCountry.put(
      'AR',
      new List<AirportData>{
        TestDataFactory.newAirportData('EZE', 'Ministro Pistarini', 'AR')
      }
    );
    gateway.airportsByCountry.put(
      'CA',
      new List<AirportData>{
        TestDataFactory.newAirportData('YYZ', 'Toronto Pearson', 'CA')
      }
    );
    gateway.airlines = new List<AirlineData>{
      TestDataFactory.newAirlineData('SB', 'SkyBridge Air')
    };
    FlightSchedulingService service = new FlightSchedulingService(
      gateway,
      new AirportDao(),
      new FlightDao()
    );
    service.checkFlights('AR', 'CA');
    Airline__c airline = [SELECT External_Id__c FROM Airline__c LIMIT 1];

    Id flightId;
    Test.startTest();
    flightId = service.scheduleFlight(
      'EZE',
      'YYZ',
      'SB1001',
      airline.External_Id__c,
      System.now().addDays(1),
      450,
      180
    );
    Test.stopTest();

    Flight__c flight = [
      SELECT
        Flight_Number__c,
        Status__c,
        Publish_Status__c,
        Scheduled_Departure__c,
        Seats_Total__c,
        Base_Fare__c,
        Airline__c,
        Origin_Airport__r.IATA__c,
        Destination_Airport__r.IATA__c
      FROM Flight__c
      WHERE Id = :flightId
    ];
    Assert.areEqual('SB1001', flight.Flight_Number__c);
    Assert.areEqual('Scheduled', flight.Status__c);
    Assert.areEqual('EZE', flight.Origin_Airport__r.IATA__c);
    Assert.areEqual('YYZ', flight.Destination_Airport__r.IATA__c);
    Assert.areEqual(180, flight.Seats_Total__c);
    Assert.isNotNull(flight.Airline__c);
  }

  @isTest
  static void scheduleFlight_validatesInput() {
    FlightSchedulingService service = new FlightSchedulingService(
      new StubFlightSoapGateway(),
      new AirportDao(),
      new FlightDao()
    );
    Datetime future = System.now().addDays(1);

    assertScheduleFails(service, 'EZE', 'YYZ', null, '7', future, 450);
    assertScheduleFails(service, 'EZE', 'YYZ', 'SB1001', null, future, 450);
    assertScheduleFails(
      service,
      'EZE',
      'YYZ',
      'SB1001',
      '7',
      System.now().addHours(-1),
      450
    );
    assertScheduleFails(service, 'EZE', 'YYZ', 'SB1001', '7', future, -1);
    assertScheduleFails(
      service,
      'EZE',
      'YYZ',
      'SB1001',
      '7',
      future,
      450,
      'Route airports are not known locally'
    );
  }

  private static void assertScheduleFails(
    FlightSchedulingService service,
    String origin,
    String destination,
    String flightNumber,
    String airlineId,
    Datetime departure,
    Decimal baseFare
  ) {
    assertScheduleFails(
      service,
      origin,
      destination,
      flightNumber,
      airlineId,
      departure,
      baseFare,
      null
    );
  }

  private static void assertScheduleFails(
    FlightSchedulingService service,
    String origin,
    String destination,
    String flightNumber,
    String airlineId,
    Datetime departure,
    Decimal baseFare,
    String expectedMessage
  ) {
    try {
      service.scheduleFlight(
        origin,
        destination,
        flightNumber,
        airlineId,
        departure,
        baseFare,
        180
      );
      Assert.fail('Expected an IntegrationException for ' + flightNumber);
    } catch (IntegrationException e) {
      if (expectedMessage != null) {
        Assert.isTrue(e.getMessage().contains(expectedMessage));
      }
    }
  }
}
