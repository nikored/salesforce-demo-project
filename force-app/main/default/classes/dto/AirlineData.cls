/**
 * DTO for an airline, as returned by the SondaHub SOAP gateway and as cached
 * in Airline__c.
 */
public class AirlineData {
  @AuraEnabled
  public String externalId;
  @AuraEnabled
  public String code;
  @AuraEnabled
  public String name;
  @AuraEnabled
  public String alliance;

  public static AirlineData fromRecord(Airline__c record) {
    AirlineData data = new AirlineData();
    data.externalId = record.External_Id__c;
    data.code = record.Code__c;
    data.name = record.Name;
    data.alliance = record.Alliance__c;
    return data;
  }

  /**
   * Alliance values from SondaHub do not map 1:1 to the restricted
   * Alliance__c picklist, so the record mapping leaves it blank; alliance
   * sync belongs to the reference-data batch phase.
   */
  public Airline__c toRecord() {
    return new Airline__c(
      External_Id__c = this.externalId,
      Code__c = this.code,
      Name = this.name
    );
  }
}
