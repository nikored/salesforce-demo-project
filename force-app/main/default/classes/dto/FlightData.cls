/**
 * DTO for a scheduled flight, as returned by the SondaHub SOAP gateway and as
 * stored in Flight__c. SondaHub ids are numeric; they travel as Strings here
 * because Flight__c.External_Id__c is text.
 */
public class FlightData {
  /** Salesforce Flight__c Id when the row is local; null for hub-only rows. */
  @AuraEnabled
  public Id recordId;
  @AuraEnabled
  public Id recordId;
  @AuraEnabled
  public String externalId;
  @AuraEnabled
  public String flightNumber;
  @AuraEnabled
  public String airlineId;
  @AuraEnabled
  public String originIata;
  @AuraEnabled
  public String destinationIata;
  @AuraEnabled
  public Datetime scheduledDeparture;
  @AuraEnabled
  public Datetime scheduledArrival;
  @AuraEnabled
  public String status;
  @AuraEnabled
  public String gate;
  @AuraEnabled
  public String terminal;
  @AuraEnabled
  public String aircraft;
  @AuraEnabled
  public Integer seatsTotal;
  @AuraEnabled
  public Integer seatsAvailable;
  @AuraEnabled
  public Decimal baseFare;

  public static FlightData fromRecord(Flight__c record) {
    FlightData data = new FlightData();
    data.recordId = record.Id;
    data.externalId = record.External_Id__c;
    data.flightNumber = record.Flight_Number__c;
    data.airlineId = record.Airline__r != null
      ? record.Airline__r.External_Id__c
      : null;
    data.originIata = record.Origin_Airport__r != null
      ? record.Origin_Airport__r.IATA__c
      : null;
    data.destinationIata = record.Destination_Airport__r != null
      ? record.Destination_Airport__r.IATA__c
      : null;
    data.scheduledDeparture = record.Scheduled_Departure__c;
    data.scheduledArrival = record.Scheduled_Arrival__c;
    data.status = record.Status__c;
    data.gate = record.Gate__c;
    data.terminal = record.Terminal__c;
    data.seatsTotal = record.Seats_Total__c != null
      ? record.Seats_Total__c.intValue()
      : null;
    data.seatsAvailable = record.Seats_Available__c != null
      ? record.Seats_Available__c.intValue()
      : null;
    data.baseFare = record.Base_Fare__c;
    return data;
  }
}
