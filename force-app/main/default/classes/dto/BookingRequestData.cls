/**
 * Booking request accepted from any channel (REST API today; Experience Cloud
 * and the employee Ticket Sales app use the same shape via BookingService).
 */
public class BookingRequestData {
  @AuraEnabled
  public Id flightId;
  @AuraEnabled
  public String cabin;
  @AuraEnabled
  public Integer bags;
  @AuraEnabled
  public List<PassengerData> passengers;
  @AuraEnabled
  public Id contactId;
  @AuraEnabled
  public String idempotencyKey;
}
