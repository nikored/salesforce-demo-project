/**
 * Booking status returned to callers (REST status endpoint, LWC Ticket Sales).
 * bookingNumber is the Booking__c auto-number Name (BK-…).
 */
public class BookingStatusData {
  @AuraEnabled
  public Id bookingId { get; set; }
  @AuraEnabled
  public String bookingNumber { get; set; }
  @AuraEnabled
  public String status { get; set; }
  @AuraEnabled
  public String source { get; set; }
  @AuraEnabled
  public Decimal totalFare { get; set; }
  @AuraEnabled
  public Id flightId { get; set; }
  @AuraEnabled
  public String failureReason { get; set; }
  @AuraEnabled
  public Boolean syncedWithRemote { get; set; }
  @AuraEnabled
  public String idempotencyKey { get; set; }
  @AuraEnabled
  public List<TicketData> tickets { get; set; }
  /** Ticket Ids confirmed in the latest saga result event (when known). */
  @AuraEnabled
  public List<Id> successfulIds { get; set; }
  /** Ticket Ids that failed in the latest saga result event (when known). */
  @AuraEnabled
  public List<Id> failedIds { get; set; }

  public static BookingStatusData fromRecord(Booking__c record) {
    BookingStatusData data = new BookingStatusData();
    data.bookingId = record.Id;
    data.bookingNumber = record.Name;
    data.status = record.Status__c;
    data.source = record.Source__c;
    data.totalFare = record.Total_Fare__c;
    data.failureReason = record.Failure_Reason__c;
    data.syncedWithRemote = record.Synced_With_Remote__c;
    data.idempotencyKey = record.Idempotency_Key__c;
    return data;
  }
}
