/**
 * BookableFlightService: country→all-airports resolution, Published bookable
 * flights only (aircraft required), and validation when countries lack airports.
 */
@isTest
private class BookableFlightServiceTest {
  @isTest
  static void searchByCountries_returnsPublishedFutureFlights() {
    seedRouteWithBookableFlight();

    Test.startTest();
    List<FlightData> flights = new BookableFlightService()
      .searchByCountries('AR', 'CA');
    Test.stopTest();

    Assert.areEqual(1, flights.size());
    Assert.isNotNull(flights[0].recordId);
    Assert.areEqual('SB1001', flights[0].flightNumber);
    Assert.areEqual('EZE', flights[0].originIata);
    Assert.areEqual('YYZ', flights[0].destinationIata);
  }

  @isTest
  static void searchByCountries_matchesAnyAirportInCountry() {
    RouteSeed seed = seedCountriesAndAirports();
    Airport__c secondaryDest = TestDataFactory.newAirport('YVR', 'Vancouver');
    secondaryDest.Country__c = seed.destination.Country__c;
    insert secondaryDest;

    Aircraft__c aircraft = TestDataFactory.newAircraft();
    insert aircraft;

    Flight__c flight = TestDataFactory.newFlight(seed.origin, secondaryDest);
    flight.Flight_Number__c = 'SB-YVR';
    flight.Aircraft__c = aircraft.Id;
    flight.Publish_Status__c = 'Published';
    insert flight;

    Test.startTest();
    List<FlightData> flights = new BookableFlightService()
      .searchByCountries('AR', 'CA');
    Test.stopTest();

    Assert.areEqual(1, flights.size());
    Assert.areEqual('SB-YVR', flights[0].flightNumber);
    Assert.areEqual('YVR', flights[0].destinationIata);
  }

  @isTest
  static void searchByCountries_skipsPendingPublishPastAndNoAircraft() {
    RouteSeed seed = seedCountriesAndAirports();
    Aircraft__c aircraft = TestDataFactory.newAircraft();
    insert aircraft;

    Flight__c pending = TestDataFactory.newFlight(
      seed.origin,
      seed.destination
    );
    pending.Flight_Number__c = 'SB-PENDING';
    pending.Aircraft__c = aircraft.Id;
    pending.Publish_Status__c = 'Pending';

    Flight__c past = TestDataFactory.newFlight(seed.origin, seed.destination);
    past.Flight_Number__c = 'SB-PAST';
    past.Aircraft__c = aircraft.Id;
    past.Publish_Status__c = 'Published';
    past.Scheduled_Departure__c = System.now().addDays(-1);
    past.Scheduled_Arrival__c = System.now().addDays(-1).addHours(2);

    Flight__c noAircraft = TestDataFactory.newFlight(
      seed.origin,
      seed.destination
    );
    noAircraft.Flight_Number__c = 'SB-NOAC';
    noAircraft.Aircraft__c = null;
    noAircraft.Publish_Status__c = 'Published';

    insert new List<Flight__c>{ pending, past, noAircraft };

    Test.startTest();
    List<FlightData> flights = new BookableFlightService()
      .searchByCountries('AR', 'CA');
    Test.stopTest();

    Assert.areEqual(0, flights.size());
  }

  @isTest
  static void searchByCountries_rejectsSameCountry() {
    ValidationException caught;
    try {
      new BookableFlightService().searchByCountries('AR', 'ar');
    } catch (ValidationException e) {
      caught = e;
    }
    Assert.isNotNull(caught);
  }

  @isTest
  static void searchByCountries_failsWhenNoLocalAirport() {
    Country_Profile__c ar = TestDataFactory.newCountryProfile(
      'AR',
      'Argentina'
    );
    insert ar;

    ValidationException caught;
    try {
      new BookableFlightService().searchByCountries('AR', 'ZZ');
    } catch (ValidationException e) {
      caught = e;
    }
    Assert.isNotNull(caught);
    Assert.isTrue(
      caught.getMessage().contains('No local airports'),
      caught.getMessage()
    );
  }

  private static void seedRouteWithBookableFlight() {
    RouteSeed seed = seedCountriesAndAirports();
    Aircraft__c aircraft = TestDataFactory.newAircraft();
    insert aircraft;
    Flight__c flight = TestDataFactory.newFlight(seed.origin, seed.destination);
    flight.Flight_Number__c = 'SB1001';
    flight.Aircraft__c = aircraft.Id;
    flight.Publish_Status__c = 'Published';
    insert flight;
  }

  private static RouteSeed seedCountriesAndAirports() {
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

    RouteSeed seed = new RouteSeed();
    seed.origin = origin;
    seed.destination = destination;
    return seed;
  }

  private class RouteSeed {
    Airport__c origin;
    Airport__c destination;
  }
}
