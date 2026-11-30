/**
 * DTO for an airport, as returned by the SondaHub SOAP gateway and as cached
 * in Airport__c. countryIso2 holds the SondaHub airport.country value.
 */
public class AirportData {
  @AuraEnabled
  public String externalId;
  @AuraEnabled
  public String iata;
  @AuraEnabled
  public String name;
  @AuraEnabled
  public String city;
  @AuraEnabled
  public String countryIso2;
  @AuraEnabled
  public String timezone;
  @AuraEnabled
  public Decimal latitude;
  @AuraEnabled
  public Decimal longitude;

  public static AirportData fromRecord(Airport__c record) {
    AirportData data = new AirportData();
    data.externalId = record.External_Id__c;
    data.iata = record.IATA__c;
    data.name = record.Name;
    data.city = record.City__c;
    data.countryIso2 = record.Country__r != null
      ? record.Country__r.ISO2__c
      : null;
    data.timezone = record.Timezone__c;
    data.latitude = record.Latitude__c;
    data.longitude = record.Longitude__c;
    return data;
  }

  /**
   * Maps SOAP/DTO fields onto Airport__c. Country__c is set by the caller
   * (FlightSchedulingService.cacheAirports) after resolving Country_Profile__c
   * by countryIso2 — DTOs do not perform SOQL.
   */
  public Airport__c toRecord() {
    return new Airport__c(
      External_Id__c = this.externalId,
      IATA__c = this.iata,
      Name = this.name,
      City__c = this.city,
      Timezone__c = this.timezone,
      Latitude__c = this.latitude,
      Longitude__c = this.longitude
    );
  }
}
