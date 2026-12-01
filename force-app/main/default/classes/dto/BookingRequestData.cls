/**
 * Booking request accepted from any channel (REST API today; Experience Cloud
 * and the employee Ticket Sales app use the same shape via BookingService).
 * Properties use { get; set; } so LWC→Apex deserialization populates fields
 * (@AuraEnabled public fields alone stay null on the way in).
 */
public class BookingRequestData {
  @AuraEnabled
  public Id flightId { get; set; }
  @AuraEnabled
  public String cabin { get; set; }
  @AuraEnabled
  public Integer bags { get; set; }
  @AuraEnabled
  public List<PassengerData> passengers { get; set; }
  @AuraEnabled
  public Id contactId { get; set; }
  @AuraEnabled
  public String idempotencyKey { get; set; }
}
