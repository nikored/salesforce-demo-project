/**
 * Passenger on a booking request. Names are required; the passenger travels
 * to SondaHub as JSON text inside the SOAP booking (ProjectGoals §5.3).
 * Ticket__c.Passenger__c links a Contact for known travelers; API bookings
 * may carry none (Salesforce remains the source of truth).
 */
public class PassengerData {
  @AuraEnabled
  public String firstName;
  @AuraEnabled
  public String lastName;
}
