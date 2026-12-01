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

  /**
   * Creates one booking (one passenger seat) on the hub. One call per
   * Ticket__c: the ticket is 1:1 with a SondaHub booking (ProjectGoals §2).
   * Salesforce remains the source of truth — the locator and hub id are
   * written back onto the ticket after the call.
   */
  BookingData createBooking(BookingData draft);

  /**
   * Updates one hub booking (cancel via status=cancelled, or cabin/seat
   * change). draft.externalId must be the hub booking id.
   */
  BookingData updateBooking(BookingData draft);
}
