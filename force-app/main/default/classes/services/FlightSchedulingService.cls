/**
 * Implements the flight scheduling flow against the SondaHub SOAP gateway.
 * Reference data (route airports, airlines) is cached through to
 * Airport__c / Airline__c on every check, mirroring the cache-first pattern
 * of CountryProfileService. The SOAP write for a scheduled flight happens in
 * FlightPublishQueueable, after the local insert, to respect the
 * callout-after-DML limit (ProjectGoals §5.3 "Dispatcher clicks Publish;
 * Queueable"). Locally Scheduled + Published flights are appended to the
 * checkFlights route list because the mock hub never echoes them back.
 */
public with sharing class FlightSchedulingService implements IFlightSchedulingService {
  private static final Integer DEFAULT_ARRIVAL_OFFSET_HOURS = 2;

  private final IFlightSoapGateway gateway;
  private final AirportDao airportDao;
  private final FlightDao flightDao;

  public FlightSchedulingService() {
    this(new SondaFlightsGateway(), new AirportDao(), new FlightDao());
  }

  @TestVisible
  private FlightSchedulingService(
    IFlightSoapGateway gateway,
    AirportDao airportDao,
    FlightDao flightDao
  ) {
    this.gateway = gateway;
    this.airportDao = airportDao;
    this.flightDao = flightDao;
  }

  public RouteFlightsResult checkFlights(
    String originIso2,
    String destinationIso2
  ) {
    if (String.isBlank(originIso2) || String.isBlank(destinationIso2)) {
      throw new IntegrationException(
        'Both an origin and a destination country are required.'
      );
    }
    if (originIso2.trim().equalsIgnoreCase(destinationIso2.trim())) {
      throw new IntegrationException(
        'Origin and destination countries must be different.'
      );
    }

    AirportData originAirport = resolveAirport(originIso2, 'origin');
    AirportData destinationAirport = resolveAirport(
      destinationIso2,
      'destination'
    );

    // All callouts happen before any DML: a callout after uncommitted work
    // is rejected by the platform, so the cache-through writes come last.
    List<AirlineData> airlines = gateway.listAirlines();
    List<FlightData> flights = gateway.listFlights(
      originAirport.iata,
      destinationAirport.iata
    );
    appendLocalScheduledFlights(
      flights,
      originAirport.iata,
      destinationAirport.iata
    );

    cacheAirports(new List<AirportData>{ originAirport, destinationAirport });

    RouteFlightsResult result = new RouteFlightsResult();
    result.originAirport = originAirport;
    result.destinationAirport = destinationAirport;
    result.airlines = cacheAirlines(airlines);
    result.flights = flights;
    return result;
  }

  public Id scheduleFlight(
    String originIata,
    String destinationIata,
    String flightNumber,
    String airlineId,
    Datetime departure,
    Decimal baseFare,
    Integer seatsTotal
  ) {
    if (String.isBlank(originIata) || String.isBlank(destinationIata)) {
      throw new IntegrationException(
        'Route airports are required to schedule a flight.'
      );
    }
    if (String.isBlank(flightNumber)) {
      throw new IntegrationException('A flight number is required.');
    }
    if (String.isBlank(airlineId)) {
      throw new IntegrationException('An airline is required.');
    }
    if (!Pattern.matches('^\\d+$', airlineId.trim())) {
      throw new IntegrationException(
        'The airline id must be the numeric SondaHub id.'
      );
    }
    if (departure == null || departure <= Datetime.now()) {
      throw new IntegrationException(
        'The scheduled departure must be in the future.'
      );
    }
    if (baseFare == null || baseFare < 0) {
      throw new IntegrationException('The base fare must be zero or greater.');
    }
    if (seatsTotal == null || seatsTotal <= 0) {
      seatsTotal = 180;
    }

    List<Airport__c> airports = airportDao.findAirportsByIata(
      new Set<String>{ originIata, destinationIata }
    );
    Airport__c origin = matchAirport(airports, originIata);
    Airport__c destination = matchAirport(airports, destinationIata);
    if (origin == null || destination == null) {
      throw new IntegrationException(
        'Route airports are not known locally. Run a route check first.'
      );
    }

    Airline__c airline = airportDao.findAirlineByExternalId(airlineId);

    Flight__c flight = new Flight__c(
      Flight_Number__c = flightNumber.trim(),
      Origin_Airport__c = origin.Id,
      Destination_Airport__c = destination.Id,
      Airline__c = airline != null ? airline.Id : null,
      Scheduled_Departure__c = departure,
      Scheduled_Arrival__c = departure.addHours(DEFAULT_ARRIVAL_OFFSET_HOURS),
      Status__c = 'Scheduled',
      Publish_Status__c = 'Pending',
      Seats_Total__c = seatsTotal,
      Seats_Available__c = seatsTotal,
      Base_Fare__c = baseFare
    );
    flightDao.insertFlight(flight);

    FlightPublishQueueable.enqueue();
    return flight.Id;
  }

  /**
   * SondaHub is a mock in this project: flights scheduled here are never
   * echoed back by listFlights, so locally Scheduled + Published records for
   * the route are appended after the hub's list. A local record whose
   * external id already appears in the hub list is skipped rather than shown
   * twice.
   */
  private void appendLocalScheduledFlights(
    List<FlightData> flights,
    String originIata,
    String destinationIata
  ) {
    Set<String> knownExternalIds = new Set<String>();
    for (FlightData flight : flights) {
      if (String.isNotBlank(flight.externalId)) {
        knownExternalIds.add(flight.externalId);
      }
    }
    for (
      Flight__c record : flightDao.findScheduledPublishedByRoute(
        originIata,
        destinationIata
      )
    ) {
      if (
        String.isNotBlank(record.External_Id__c) &&
        knownExternalIds.contains(record.External_Id__c)
      ) {
        continue;
      }
      flights.add(FlightData.fromRecord(record));
    }
  }

  /**
   * Picks the first SondaHub airport for a country (airport-level picking in
   * the UI is a planned follow-up) and fails loudly when the hub has none.
   */
  private AirportData resolveAirport(String countryIso2, String side) {
    List<AirportData> airports = gateway.listAirports(
      countryIso2.trim().toUpperCase()
    );
    if (airports.isEmpty()) {
      throw new IntegrationException(
        'SondaHub has no airports for ' +
          countryIso2.toUpperCase() +
          ' (' +
          side +
          ').'
      );
    }
    return airports[0];
  }

  /**
   * Cache-through of SOAP airports. Country__c is resolved from the local
   * Country_Profile__c for airport.countryIso2 so ticket sales can find
   * airports by ISO-2 without a SondaHub callout.
   */
  private void cacheAirports(List<AirportData> airportData) {
    Map<String, Id> countryIdsByIso2 = countryIdsFor(airportData);
    for (AirportData data : airportData) {
      if (String.isBlank(data.iata)) {
        continue;
      }
      Airport__c record = data.toRecord();
      if (String.isNotBlank(data.countryIso2)) {
        Id countryId = countryIdsByIso2.get(
          data.countryIso2.trim().toUpperCase()
        );
        if (countryId != null) {
          record.Country__c = countryId;
        }
      }
      airportDao.upsertByIata(record);
    }
  }

  private Map<String, Id> countryIdsFor(List<AirportData> airportData) {
    Set<String> iso2Codes = new Set<String>();
    for (AirportData data : airportData) {
      if (String.isNotBlank(data.countryIso2)) {
        iso2Codes.add(data.countryIso2.trim().toUpperCase());
      }
    }
    Map<String, Id> byIso2 = new Map<String, Id>();
    for (
      Country_Profile__c profile : new CountryProfileDao()
        .findByIso2Codes(iso2Codes)
        .values()
    ) {
      byIso2.put(profile.ISO2__c, profile.Id);
    }
    return byIso2;
  }

  private List<AirlineData> cacheAirlines(List<AirlineData> airlineData) {
    List<AirlineData> cached = new List<AirlineData>();
    for (AirlineData data : airlineData) {
      if (String.isNotBlank(data.externalId)) {
        Airline__c record = airportDao.upsertByExternalId(data.toRecord());
        data.externalId = record.External_Id__c;
        cached.add(data);
      }
    }
    return cached;
  }

  private static Airport__c matchAirport(
    List<Airport__c> airports,
    String iata
  ) {
    for (Airport__c airport : airports) {
      if (airport.IATA__c.equalsIgnoreCase(iata.trim())) {
        return airport;
      }
    }
    return null;
  }
}
