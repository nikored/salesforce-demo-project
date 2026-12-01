/**
 * Local bookable-flight search for ticket sales. Callout-free so guest and
 * agent LWCs can list flights without SondaHub session or Named Cred access.
 * Searches every local airport for each selected country (all origin→
 * destination IATA pairs).
 */
public with sharing class BookableFlightService implements IBookableFlightService {
  private final AirportDao airportDao;
  private final FlightDao flightDao;

  public BookableFlightService() {
    this(new AirportDao(), new FlightDao());
  }

  @TestVisible
  private BookableFlightService(AirportDao airportDao, FlightDao flightDao) {
    this.airportDao = airportDao;
    this.flightDao = flightDao;
  }

  public List<FlightData> searchByCountries(
    String originIso2,
    String destinationIso2
  ) {
    if (String.isBlank(originIso2) || String.isBlank(destinationIso2)) {
      throw new ValidationException(
        'Both an origin and a destination country are required.'
      );
    }
    if (originIso2.trim().equalsIgnoreCase(destinationIso2.trim())) {
      throw new ValidationException(
        'Origin and destination countries must be different.'
      );
    }

    Set<String> originIatas = iatasForCountry(originIso2, 'origin');
    Set<String> destinationIatas = iatasForCountry(
      destinationIso2,
      'destination'
    );

    List<FlightData> flights = new List<FlightData>();
    for (
      Flight__c record : flightDao.findBookableByRoute(
        originIatas,
        destinationIatas
      )
    ) {
      flights.add(FlightData.fromRecord(record));
    }
    return flights;
  }

  private Set<String> iatasForCountry(String countryIso2, String side) {
    List<Airport__c> airports = airportDao.findAirportsByCountryIso2(
      countryIso2
    );
    if (airports.isEmpty()) {
      throw new ValidationException(
        'No local airports found for ' +
          side +
          ' country ' +
          countryIso2.trim().toUpperCase() +
          '.'
      );
    }
    Set<String> iatas = new Set<String>();
    for (Airport__c airport : airports) {
      if (String.isNotBlank(airport.IATA__c)) {
        iatas.add(airport.IATA__c);
      }
    }
    if (iatas.isEmpty()) {
      throw new ValidationException(
        'No local airports found for ' +
          side +
          ' country ' +
          countryIso2.trim().toUpperCase() +
          '.'
      );
    }
    return iatas;
  }
}
