/**
 * DTO returned to the UI for a country lookup. Built either from a cached
 * Country_Profile__c record or from a live REST Countries callout.
 */
public class CountryData {
  public static final String SOURCE_CACHE = 'CACHE';
  public static final String SOURCE_CALLOUT = 'CALLOUT';

  @AuraEnabled
  public Id recordId;
  @AuraEnabled
  public String iso2Code;
  @AuraEnabled
  public String name;
  @AuraEnabled
  public String officialName;
  @AuraEnabled
  public String region;
  @AuraEnabled
  public String currencies;
  @AuraEnabled
  public String languages;
  @AuraEnabled
  public String callingCode;
  @AuraEnabled
  public String timezones;
  @AuraEnabled
  public String drivingSide;
  @AuraEnabled
  public Boolean isSchengen;
  @AuraEnabled
  public String flagUrl;
  @AuraEnabled
  public Datetime lastSynced;
  @AuraEnabled
  public String sourceStatus;
  @AuraEnabled
  public String source;

  public static CountryData fromRecord(Country_Profile__c record) {
    CountryData data = new CountryData();
    data.recordId = record.Id;
    data.iso2Code = record.ISO2__c;
    data.name = record.Name;
    data.officialName = record.Official_Name__c;
    data.region = record.Region__c;
    data.currencies = record.Currencies__c;
    data.languages = record.Languages__c;
    data.callingCode = record.Calling_Code__c;
    data.timezones = record.Timezones__c;
    data.drivingSide = record.Driving_Side__c;
    data.isSchengen = record.Is_Schengen__c;
    data.flagUrl = record.Flag_URL__c;
    data.lastSynced = record.Last_Synced__c;
    data.sourceStatus = record.Source_Status__c;
    return data;
  }

  public Country_Profile__c toRecord() {
    Country_Profile__c record = new Country_Profile__c(
      Name = this.name,
      ISO2__c = this.iso2Code,
      Official_Name__c = this.officialName,
      Region__c = this.region,
      Currencies__c = this.currencies,
      Languages__c = this.languages,
      Calling_Code__c = this.callingCode,
      Timezones__c = this.timezones,
      Driving_Side__c = this.drivingSide,
      Is_Schengen__c = this.isSchengen == true,
      Flag_URL__c = this.flagUrl,
      Last_Synced__c = this.lastSynced,
      Source_Status__c = this.sourceStatus
    );
    if (this.recordId != null) {
      record.Id = this.recordId;
    }
    return record;
  }
}
