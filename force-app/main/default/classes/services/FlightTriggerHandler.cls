/**
 * Bulkified handler behind FlightTrigger. When a flight becomes Published
 * without an aircraft, assigns any Active Aircraft__c whose Home_Airport__c
 * matches the flight origin (the airport resolved for the origin country in
 * the scheduler). BACKLOG: re-enable the hard block when none exist
 * (temporarily allows publish without an aircraft — see Backlog.md).
 */
public class FlightTriggerHandler {
  private static final String PUBLISHED = 'Published';

  public static void handleBefore(
    List<Flight__c> news,
    Map<Id, Flight__c> oldMap
  ) {
    if (news == null || news.isEmpty()) {
      return;
    }

    Map<Flight__c, Id> originByFlight = flightsNeedingAircraft(news, oldMap);
    if (originByFlight.isEmpty()) {
      return;
    }

    Map<Id, Id> aircraftByHomeAirport = firstAircraftByHomeAirport(
      new Set<Id>(originByFlight.values())
    );

    for (Flight__c flight : originByFlight.keySet()) {
      Id aircraftId = aircraftByHomeAirport.get(originByFlight.get(flight));
      if (aircraftId == null) {
        // BACKLOG: re-enable — block publish when no origin-home aircraft.
        // flight.addError(
        //   'No active aircraft is based at the origin airport. Assign an aircraft with that home airport before publishing.'
        // );
        continue;
      }
      flight.Aircraft__c = aircraftId;
    }
  }

  /**
   * Flights transitioning to Published without an aircraft, keyed to their
   * origin airport. Rows missing an origin are rejected with addError.
   */
  private static Map<Flight__c, Id> flightsNeedingAircraft(
    List<Flight__c> news,
    Map<Id, Flight__c> oldMap
  ) {
    Map<Flight__c, Id> originByFlight = new Map<Flight__c, Id>();
    for (Flight__c flight : news) {
      Flight__c prior = oldMap == null ? null : oldMap.get(flight.Id);
      if (!isBecomingPublished(flight, prior)) {
        continue;
      }
      if (resolveAircraftId(flight, prior) != null) {
        continue;
      }
      Id originId = resolveOriginAirportId(flight, prior);
      if (originId == null) {
        flight.addError(
          'A published flight requires an origin airport so an aircraft can be assigned.'
        );
        continue;
      }
      originByFlight.put(flight, originId);
    }
    return originByFlight;
  }

  private static Boolean isBecomingPublished(
    Flight__c flight,
    Flight__c prior
  ) {
    if (flight.Publish_Status__c != PUBLISHED) {
      return false;
    }
    return prior == null || prior.Publish_Status__c != PUBLISHED;
  }

  /**
   * Partial updates (e.g. publish outcomes) only set changed fields on
   * Trigger.new; other fields appear null. Prefer the prior row when the
   * inbound value is blank.
   */
  private static Id resolveAircraftId(Flight__c flight, Flight__c prior) {
    if (flight.Aircraft__c != null) {
      return flight.Aircraft__c;
    }
    return prior != null ? prior.Aircraft__c : null;
  }

  private static Id resolveOriginAirportId(Flight__c flight, Flight__c prior) {
    if (flight.Origin_Airport__c != null) {
      return flight.Origin_Airport__c;
    }
    return prior != null ? prior.Origin_Airport__c : null;
  }

  private static Map<Id, Id> firstAircraftByHomeAirport(Set<Id> airportIds) {
    Map<Id, Id> byHome = new Map<Id, Id>();
    for (
      Aircraft__c aircraft : new AircraftDao()
        .findActiveByHomeAirports(airportIds)
    ) {
      if (!byHome.containsKey(aircraft.Home_Airport__c)) {
        byHome.put(aircraft.Home_Airport__c, aircraft.Id);
      }
    }
    return byHome;
  }
}
