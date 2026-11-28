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
  public BookingData createBookingRequest;
  public IntegrationException createBookingFault;
  public Integer createBookingFaultAfter;
  public Integer createBookingCalls = 0;
  public BookingData updateBookingRequest;
  public IntegrationException updateBookingFault;
  public Integer updateBookingCalls = 0;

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

  public BookingData createBooking(BookingData draft) {
    createBookingCalls++;
    if (createBookingFault != null) {
      throw createBookingFault;
    }
    if (
      createBookingFaultAfter != null &&
      createBookingCalls > createBookingFaultAfter
    ) {
      throw new IntegrationException(
        'SondaHub CreateBooking failed (conflict): seat no longer available'
      );
    }
    createBookingRequest = draft;
    draft.externalId = '7777';
    draft.locator = 'X7K2P9';
    return draft;
  }

  public BookingData updateBooking(BookingData draft) {
    updateBookingCalls++;
    if (updateBookingFault != null) {
      throw updateBookingFault;
    }
    updateBookingRequest = draft;
    if (String.isBlank(draft.externalId)) {
      draft.externalId = '7777';
    }
    if (String.isBlank(draft.locator)) {
      draft.locator = 'X7K2P9';
    }
    return draft;
  }
}
