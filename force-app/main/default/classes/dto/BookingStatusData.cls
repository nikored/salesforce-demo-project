/**
 * Booking status returned to callers (REST status endpoint, future channels).
 * bookingNumber is the Booking__c auto-number Name (BK-…).
 */
public class BookingStatusData {
  @AuraEnabled
  public Id bookingId;
  @AuraEnabled
  public String bookingNumber;
  @AuraEnabled
  public String status;
  @AuraEnabled
  public String source;
  @AuraEnabled
  public Decimal totalFare;
  @AuraEnabled
  public Id flightId;
  @AuraEnabled
  public String failureReason;
  @AuraEnabled
  public List<TicketData> tickets;

  public static BookingStatusData fromRecord(Booking__c record) {
    BookingStatusData data = new BookingStatusData();
    data.bookingId = record.Id;
    data.bookingNumber = record.Name;
    data.status = record.Status__c;
    data.source = record.Source__c;
    data.totalFare = record.Total_Fare__c;
    data.failureReason = record.Failure_Reason__c;
    return data;
  }
}
