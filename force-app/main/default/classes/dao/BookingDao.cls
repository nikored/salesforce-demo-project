/**
 * Data access for Booking__c. All SOQL/DML for the object lives here. Channel
 * inserts run in user mode; the status flips written by the confirmation
 * queueable and the expiry sweeper run in system mode because they are
 * integration bookkeeping, not user edits (FlightDao convention).
 */
public inherited sharing class BookingDao {
  private static final String FIELDS = 'Id, Name, Status__c, Source__c, Total_Fare__c, Failure_Reason__c, Synced_With_Remote__c, Idempotency_Key__c, Modification_Idempotency_Key__c, Pending_Modification__c, Booker__c, CreatedDate';

  public Booking__c findById(Id recordId) {
    if (recordId == null) {
      return null;
    }
    List<Booking__c> rows = Database.query(
      'SELECT ' +
        FIELDS +
        ' FROM Booking__c WHERE Id = :recordId WITH SYSTEM_MODE LIMIT 1'
    );
    return rows.isEmpty() ? null : rows[0];
  }

  public Booking__c findByNumber(String bookingNumber) {
    if (String.isBlank(bookingNumber)) {
      return null;
    }
    List<Booking__c> rows = Database.query(
      'SELECT ' +
        FIELDS +
        ' FROM Booking__c WHERE Name = :bookingNumber WITH SYSTEM_MODE LIMIT 1'
    );
    return rows.isEmpty() ? null : rows[0];
  }

  /**
   * Idempotency lookup: a replayed request carries the same Idempotency-Key
   * and returns the original booking instead of creating a second one.
   */
  public Booking__c findByIdempotencyKey(String idempotencyKey) {
    if (String.isBlank(idempotencyKey)) {
      return null;
    }
    List<Booking__c> rows = Database.query(
      'SELECT ' +
        FIELDS +
        ' FROM Booking__c WHERE Idempotency_Key__c = :idempotencyKey WITH SYSTEM_MODE LIMIT 1'
    );
    return rows.isEmpty() ? null : rows[0];
  }

  /**
   * PATCH Idempotency-Key replay: returns the booking that already accepted
   * this modification key.
   */
  public Booking__c findByModificationIdempotencyKey(String idempotencyKey) {
    if (String.isBlank(idempotencyKey)) {
      return null;
    }
    List<Booking__c> rows = Database.query(
      'SELECT ' +
        FIELDS +
        ' FROM Booking__c WHERE Modification_Idempotency_Key__c = :idempotencyKey WITH SYSTEM_MODE LIMIT 1'
    );
    return rows.isEmpty() ? null : rows[0];
  }

  public Booking__c insertBooking(Booking__c record) {
    Database.insert(record, AccessLevel.USER_MODE);
    // Auto-number Name is not always refreshed onto the in-memory row after
    // USER_MODE insert; requery so callers (REST statusUrl, bookingNumber)
    // see BK-….
    return findById(record.Id);
  }

  /**
   * Intake insert from BookingIntakeQueueable (Automated Process). System
   * mode: Experience guests never own the DML — Secure Guest User Record
   * Access blocks Flight/Booking writes even with AccessLevel.SYSTEM_MODE
   * when the running user is the site guest.
   */
  public Booking__c insertBookingForAutomation(Booking__c record) {
    Database.insert(record, AccessLevel.SYSTEM_MODE);
    return findById(record.Id);
  }

  /**
   * Bulk write of confirmation/expiry outcomes. One update after all
   * callouts: any DML between callouts would block the next one.
   */
  public void updateOutcomes(List<Booking__c> outcomes) {
    if (outcomes == null || outcomes.isEmpty()) {
      return;
    }
    Database.update(outcomes, AccessLevel.SYSTEM_MODE);
  }

  /**
   * Draft bookings older than the cutoff: the channel never submitted them,
   * so they are cancelled and their seats released.
   */
  public List<Booking__c> findStaleDrafts(Datetime cutoff) {
    return Database.query(
      'SELECT ' +
        FIELDS +
        ' FROM Booking__c WHERE Status__c = \'Draft\'' +
        ' AND CreatedDate < :cutoff WITH SYSTEM_MODE LIMIT 200'
    );
  }

  /**
   * Pending bookings older than the cutoff whose confirmation never
   * completed: the sweeper fails them (and re-enqueues the merely stuck
   * ones via findStuckPending).
   */
  public List<Booking__c> findStalePending(Datetime cutoff) {
    return Database.query(
      'SELECT ' +
        FIELDS +
        ' FROM Booking__c WHERE Status__c = \'Pending\'' +
        ' AND CreatedDate < :cutoff WITH SYSTEM_MODE LIMIT 200'
    );
  }

  /**
   * Pending bookings whose confirmation callout never completed: the sweeper
   * re-enqueues them (the guarded enqueue no-ops while a job is active).
   */
  public List<Booking__c> findStuckPending(Datetime cutoff) {
    return Database.query(
      'SELECT ' +
        FIELDS +
        ' FROM Booking__c WHERE Status__c = \'Pending\'' +
        ' AND CreatedDate < :cutoff WITH SYSTEM_MODE LIMIT 200'
    );
  }
}
