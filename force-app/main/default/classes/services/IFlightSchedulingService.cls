/**
 * Callable API for the flight scheduling flow: check the flights SondaHub
 * already has on a country-to-country route, and schedule a new flight that
 * is stored locally as Pending and published to SondaHub asynchronously.
 */
public interface IFlightSchedulingService {
  /**
   * Resolves both countries to their SondaHub airports (first airport per
   * country), caches them locally, and returns the flights on the route plus
   * the airlines available for scheduling.
   */
  RouteFlightsResult checkFlights(String originIso2, String destinationIso2);

  /**
   * Creates a local Flight__c (Publish_Status = Pending) and enqueues the
   * queueable that publishes it to SondaHub via SOAP CreateFlight. Returns
   * the new Flight__c Id.
   */
  Id scheduleFlight(
    String originIata,
    String destinationIata,
    String flightNumber,
    String airlineId,
    Datetime departure,
    Decimal baseFare,
    Integer seatsTotal
  );
}
