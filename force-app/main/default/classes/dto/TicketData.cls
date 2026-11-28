/**
 * DTO for a booked seat on a flight, as stored in Ticket__c. One Ticket__c
 * is 1:1 with a SondaHub booking (ProjectGoals §2); Salesforce remains the
 * source of truth, the locator and external id are written back after the
 * confirmation callout.
 */
public class TicketData {
  @AuraEnabled
  public Id ticketId;
  @AuraEnabled
  public String ticketNumber;
  @AuraEnabled
  public Id flightId;
  @AuraEnabled
  public String flightNumber;
  @AuraEnabled
  public String cabin;
  @AuraEnabled
  public String seat;
  @AuraEnabled
  public Decimal fare;
  @AuraEnabled
  public Integer bags;
  @AuraEnabled
  public String locator;
  @AuraEnabled
  public String status;

  public static TicketData fromRecord(Ticket__c record) {
    TicketData data = new TicketData();
    data.ticketId = record.Id;
    data.ticketNumber = record.Name;
    data.flightId = record.Flight__c;
    data.flightNumber = record.Flight__r != null
      ? record.Flight__r.Flight_Number__c
      : null;
    data.cabin = record.Cabin__c;
    data.seat = record.Seat__c;
    data.fare = record.Fare__c;
    data.bags = record.Bags__c != null ? record.Bags__c.intValue() : null;
    data.locator = record.Locator__c;
    data.status = record.Status__c;
    return data;
  }
}
