/**
 * DTO for one booking on the SondaHub boundary (CreateBooking). The passenger
 * travels as JSON text inside the SOAP field, per the upstream contract
 * (ProjectGoals §5.3). Cabins are Economy / Business / First only; the hub's
 * `premium` cabin is never sent.
 */
public class BookingData {
  @AuraEnabled
  public String externalId;
  @AuraEnabled
  public String sondaFlightId;
  @AuraEnabled
  public String cabin;
  @AuraEnabled
  public String seat;
  @AuraEnabled
  public Integer bags;
  @AuraEnabled
  public Decimal fare;
  @AuraEnabled
  public String firstName;
  @AuraEnabled
  public String lastName;
  @AuraEnabled
  public String locator;
  @AuraEnabled
  public String status;
}
