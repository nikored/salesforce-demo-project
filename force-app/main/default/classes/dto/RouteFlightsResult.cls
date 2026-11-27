/**
 * Result of a route flight check: the resolved route airports (one per
 * country, auto-picked from SondaHub), the flights on that route — the hub's
 * (SOAP) list first, then locally Scheduled + Published flights the hub does
 * not echo back — and the airlines available for scheduling.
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
