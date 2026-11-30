/**
 * Data access for Flight__c. All SOQL/DML for the object lives here. The
 * dispatcher-path insert runs in user mode; the publish-status flips written
 * by FlightPublishQueueable run in system mode because they are
 * integration bookkeeping, not user edits (ProjectGoals §3).
 */
public inherited sharing class FlightDao {
  private static final String FIELDS = 'Id, Name, Flight_Number__c, Status__c, Publish_Status__c, Scheduled_Departure__c, Scheduled_Arrival__c, Base_Fare__c, Seats_Total__c, Seats_Available__c, External_Id__c, Origin_Airport__c, Origin_Airport__r.IATA__c, Destination_Airport__c, Destination_Airport__r.IATA__c, Airline__c';
  private static final String PUBLISH_FIELDS = 'Id, Flight_Number__c, Scheduled_Departure__c, Scheduled_Arrival__c, Seats_Total__c, Base_Fare__c, Aircraft__c, Origin_Airport__c, Origin_Airport__r.IATA__c, Destination_Airport__r.IATA__c, Airline__r.External_Id__c';
  private static final String ROUTE_LIST_FIELDS = 'Id, Flight_Number__c, Status__c, Gate__c, Terminal__c, Scheduled_Departure__c, Scheduled_Arrival__c, Base_Fare__c, Seats_Total__c, Seats_Available__c, External_Id__c, Origin_Airport__r.IATA__c, Destination_Airport__r.IATA__c, Airline__r.External_Id__c';
  private static final String LOCK_FIELDS = 'Id, Name, Flight_Number__c, Status__c, Scheduled_Departure__c, Seats_Total__c, Seats_Available__c, Base_Fare__c, External_Id__c, Aircraft__c, Aircraft__r.Economy_Seats__c, Aircraft__r.Business_Seats__c, Aircraft__r.First_Class_Seats__c';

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
   * Oldest Pending flights awaiting SOAP publish, capped at maxRows so the
   * queueable stays under the 100-callouts-per-transaction limit.
   */
  public List<Flight__c> findPendingForPublish(Integer maxRows) {
    return Database.query(
      'SELECT ' +
        PUBLISH_FIELDS +
        ' FROM Flight__c WHERE Publish_Status__c = \'Pending\'' +
        ' WITH SYSTEM_MODE ORDER BY CreatedDate ASC LIMIT :maxRows'
    );
  }

  public Boolean hasPendingForPublish() {
    return Database.countQuery(
        'SELECT COUNT() FROM Flight__c WHERE Publish_Status__c = \'Pending\''
      ) > 0;
  }

  /**
   * Dispatcher-created flights on a route that are Scheduled and already
   * Published to SondaHub, oldest departure first. These are appended to the
   * SOAP route list by FlightSchedulingService because the hub never echoes
   * them back. System mode like findById: the dispatcher permission set does
   * not grant FLS on every displayed field.
   */
  public List<Flight__c> findScheduledPublishedByRoute(
    String originIata,
    String destinationIata
  ) {
    return Database.query(
      'SELECT ' +
        ROUTE_LIST_FIELDS +
        ' FROM Flight__c' +
        ' WHERE Status__c = \'Scheduled\'' +
        ' AND Publish_Status__c = \'Published\'' +
        ' AND Origin_Airport__r.IATA__c = :originIata' +
        ' AND Destination_Airport__r.IATA__c = :destinationIata' +
        ' WITH SYSTEM_MODE ORDER BY Scheduled_Departure__c ASC'
    );
  }

  /**
   * Bookable local flights across any origin→destination IATA pair for ticket
   * sales: Scheduled + Published, aircraft assigned, seats left, departing in
   * the future. System mode like findScheduledPublishedByRoute: ticket-sales
   * permsets do not grant FLS on every displayed column (Gate/Terminal/etc.);
   * Flight OWD remains Public Read Only. Seat lock on book still uses
   * USER_MODE (lockById).
   */
  public List<Flight__c> findBookableByRoute(
    Set<String> originIatas,
    Set<String> destinationIatas
  ) {
    Set<String> origins = normalizeIatas(originIatas);
    Set<String> destinations = normalizeIatas(destinationIatas);
    if (origins.isEmpty() || destinations.isEmpty()) {
      return new List<Flight__c>();
    }
    Datetime now = Datetime.now();
    return Database.query(
      'SELECT ' +
        ROUTE_LIST_FIELDS +
        ' FROM Flight__c' +
        ' WHERE Status__c = \'Scheduled\'' +
        ' AND Publish_Status__c = \'Published\'' +
        ' AND Aircraft__c != null' +
        ' AND Origin_Airport__r.IATA__c IN :origins' +
        ' AND Destination_Airport__r.IATA__c IN :destinations' +
        ' AND Scheduled_Departure__c > :now' +
        ' AND Seats_Available__c > 0' +
        ' WITH SYSTEM_MODE ORDER BY Scheduled_Departure__c ASC'
    );
  }

  private static Set<String> normalizeIatas(Set<String> iataCodes) {
    Set<String> normalized = new Set<String>();
    if (iataCodes == null) {
      return normalized;
    }
    for (String code : iataCodes) {
      if (String.isNotBlank(code)) {
        normalized.add(code.trim().toUpperCase());
      }
    }
    return normalized;
  }

  /**
   * Locks the flight row for seat allocation (SELECT … FOR UPDATE). User
   * mode: the caller must be allowed to see the flight to book it. The lock
   * serializes concurrent bookings so two agents (or an agent and a portal
   * customer) cannot take the last seat at once (ProjectGoals §5.6).
   */
  public Flight__c lockById(Id recordId) {
    if (recordId == null) {
      return null;
    }
    List<Flight__c> rows = Database.query(
      'SELECT ' +
        LOCK_FIELDS +
        ' FROM Flight__c WHERE Id = :recordId WITH USER_MODE LIMIT 1 FOR UPDATE'
    );
    return rows.isEmpty() ? null : rows[0];
  }

  /**
   * Same lock for automation (queueable outcome release, expiry sweeper):
   * the async user has no FLS grant, and seat counters are integration
   * bookkeeping rather than user edits.
   */
  public Flight__c lockByIdForAutomation(Id recordId) {
    if (recordId == null) {
      return null;
    }
    List<Flight__c> rows = Database.query(
      'SELECT ' +
        LOCK_FIELDS +
        ' FROM Flight__c WHERE Id = :recordId WITH SYSTEM_MODE LIMIT 1 FOR UPDATE'
    );
    return rows.isEmpty() ? null : rows[0];
  }

  /**
   * Writes the seat counter on a row the caller already holds FOR UPDATE.
   * The Seats_Available__c delta was computed by SeatInventoryService.
   */
  public void updateSeatCount(Flight__c record) {
    Database.update(record, AccessLevel.USER_MODE);
  }

  public void updateSeatCountForAutomation(Flight__c record) {
    Database.update(record, AccessLevel.SYSTEM_MODE);
  }

  /**
   * Bulk write of publish outcomes collected during the queueable's callout
   * loop. One DML after all callouts: any DML between callouts would leave
   * uncommitted work pending and block the next callout. System mode:
   * integration bookkeeping, independent of the dispatcher's FLS.
   */
  public void updatePublishOutcomes(List<Flight__c> outcomes) {
    if (outcomes == null || outcomes.isEmpty()) {
      return;
    }
    Database.update(outcomes, AccessLevel.SYSTEM_MODE);
  }
}
