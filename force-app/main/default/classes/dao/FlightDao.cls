/**
 * Data access for Flight__c. All SOQL/DML for the object lives here. The
 * dispatcher-path insert runs in user mode; the publish-status flips written
 * by FlightPublishQueueable run in system mode because they are
 * integration bookkeeping, not user edits (ProjectGoals §3).
 */
public inherited sharing class FlightDao {
  private static final String FIELDS = 'Id, Name, Flight_Number__c, Status__c, Publish_Status__c, Scheduled_Departure__c, Scheduled_Arrival__c, Base_Fare__c, Seats_Total__c, Seats_Available__c, External_Id__c, Origin_Airport__c, Origin_Airport__r.IATA__c, Destination_Airport__c, Destination_Airport__r.IATA__c, Airline__c';

  public Flight__c findById(Id recordId) {
    if (recordId == null) {
      return null;
    }
    List<Flight__c> rows = Database.query(
      'SELECT ' +
        FIELDS +
        ' FROM Flight__c WHERE Id = :recordId WITH SYSTEM_MODE LIMIT 1'
    );
    return rows.isEmpty() ? null : rows[0];
  }

  public Flight__c insertFlight(Flight__c record) {
    Database.insert(record, AccessLevel.USER_MODE);
    return findById(record.Id);
  }

  /**
   * Marks the flight Published after the SOAP CreateFlight round trip and
   * stores the SondaHub id on External_Id__c. System mode: integration
   * bookkeeping written from the queueable, independent of the dispatcher's
   * FLS.
   */
  public void markPublished(Id recordId, String externalId) {
    updatePublishStatus(recordId, 'Published', externalId);
  }

  public void markFailed(Id recordId) {
    updatePublishStatus(recordId, 'Failed', null);
  }

  private void updatePublishStatus(
    Id recordId,
    String publishStatus,
    String externalId
  ) {
    Flight__c record = new Flight__c(
      Id = recordId,
      Publish_Status__c = publishStatus
    );
    if (String.isNotBlank(externalId)) {
      record.External_Id__c = externalId;
    }
    Database.update(record, AccessLevel.SYSTEM_MODE);
  }
}
