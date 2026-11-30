/**
 * Ticket-sales flight search: local Published/Scheduled flights only (no
 * SondaHub callouts). Used by BookingController for Agent and Portal UX.
 */
public interface IBookableFlightService {
  /**
   * Resolves all local airports for each country ISO-2 and returns bookable
   * flights on any origin→destination IATA pair between those sets. Throws
   * ValidationException when inputs are blank/same or a side has no airport.
   */
  List<FlightData> searchByCountries(String originIso2, String destinationIso2);
}
