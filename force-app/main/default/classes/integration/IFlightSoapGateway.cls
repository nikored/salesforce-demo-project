/**
 * Gateway over the SondaHub Flights SOAP service. DTOs in, DTOs out; callers
 * never see the SOAP stub. Implementations translate ServiceFault faults into
 * IntegrationException with the upstream code and message.
 */
public interface IFlightSoapGateway {
  /**
   * Airports whose airport.country matches the given ISO-2 code.
   */
  List<AirportData> listAirports(String countryIso2);

  /**
   * All airlines known to the hub.
   */
  List<AirlineData> listAirlines();

  /**
   * Flights between two IATA airports.
   */
  List<FlightData> listFlights(String originIata, String destinationIata);

  /**
   * Creates a flight on the hub. Writes only persist for the caller's SondaHub
   * session token, which the implementation stores and replays transparently.
   */
  FlightData createFlight(FlightData draft);
}
