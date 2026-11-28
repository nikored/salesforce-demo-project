/**
 * Data access for Aircraft__c. Publish-path lookups run in system mode
 * because FlightPublishQueueable outcomes are integration bookkeeping
 * (same rationale as FlightDao.updatePublishOutcomes).
 */
public inherited sharing class AircraftDao {
  private static final String FIELDS = 'Id, Name, Tail_Number__c, Status__c, Home_Airport__c, Economy_Seats__c, Business_Seats__c, First_Class_Seats__c';

  /**
   * Active aircraft based at any of the given airports, ordered so callers
   * can pick the first match per home airport ("any plane" for now).
   */
  public List<Aircraft__c> findActiveByHomeAirports(Set<Id> airportIds) {
    if (airportIds == null || airportIds.isEmpty()) {
      return new List<Aircraft__c>();
    }
    return Database.query(
      'SELECT ' +
        FIELDS +
        ' FROM Aircraft__c' +
        ' WHERE Status__c = \'Active\'' +
        ' AND Home_Airport__c IN :airportIds' +
        ' WITH SYSTEM_MODE ORDER BY Tail_Number__c ASC'
    );
  }
}
