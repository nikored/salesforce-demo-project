/**
 * Test double for IFlightSoapGateway: no network, fully programmable per
 * test. Used by service and controller tests (ProjectGoals §8).
 */
@isTest
public class StubFlightSoapGateway implements IFlightSoapGateway {
  public Map<String, List<AirportData>> airportsByCountry = new Map<String, List<AirportData>>();
  public List<AirlineData> airlines = new List<AirlineData>();
  public Map<String, List<FlightData>> flightsByRoute = new Map<String, List<FlightData>>();
  public FlightData createFlightRequest;
  public IntegrationException createFault;

  public List<AirportData> listAirports(String countryIso2) {
    return airportsByCountry.containsKey(countryIso2)
      ? airportsByCountry.get(countryIso2)
      : new List<AirportData>();
  }

  public List<AirlineData> listAirlines() {
    return airlines;
  }

  public List<FlightData> listFlights(
    String originIata,
    String destinationIata
  ) {
    String key = originIata + '-' + destinationIata;
    return flightsByRoute.containsKey(key)
      ? flightsByRoute.get(key)
      : new List<FlightData>();
  }

  public FlightData createFlight(FlightData draft) {
    if (createFault != null) {
      throw createFault;
    }
    createFlightRequest = draft;
    draft.externalId = '9999';
    return draft;
  }
}
