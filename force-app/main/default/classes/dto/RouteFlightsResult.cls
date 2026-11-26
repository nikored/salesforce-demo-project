/**
 * Result of a route flight check: the resolved route airports (one per
 * country, auto-picked from SondaHub), the flights already on that route,
 * and the airlines available for scheduling.
 */
public class RouteFlightsResult {
  @AuraEnabled
  public AirportData originAirport;
  @AuraEnabled
  public AirportData destinationAirport;
  @AuraEnabled
  public List<FlightData> flights;
  @AuraEnabled
  public List<AirlineData> airlines;
}
