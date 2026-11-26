/**
 * Test data builders. Builders return unsaved records/DTOs so tests control
 * when (and whether) DML happens.
 */
@isTest
public class TestDataFactory {
  public static Country_Profile__c newCountryProfile(String iso2, String name) {
    return new Country_Profile__c(
      Name = name,
      ISO2__c = iso2,
      Official_Name__c = 'Test Official Name',
      Region__c = 'Test Region',
      Currencies__c = 'Test Dollar',
      Languages__c = 'English, French',
      Calling_Code__c = '+1',
      Timezones__c = 'UTC-08:00, UTC-05:00',
      Driving_Side__c = 'Right',
      Is_Schengen__c = false,
      Flag_URL__c = 'https://flags.restcountries.com/v5/w320/' +
        iso2.toLowerCase() +
        '.png',
      Last_Synced__c = Datetime.now(),
      Source_Status__c = 'Synced'
    );
  }

  public static CountryData newCountryData(String iso2, String name) {
    CountryData data = new CountryData();
    data.iso2Code = iso2;
    data.name = name;
    data.officialName = 'Test Official Name';
    data.region = 'Test Region';
    data.currencies = 'Test Dollar';
    data.languages = 'English, French';
    data.callingCode = '+1';
    data.timezones = 'UTC-08:00, UTC-05:00';
    data.drivingSide = 'Right';
    data.isSchengen = false;
    data.flagUrl =
      'https://flags.restcountries.com/v5/w320/' +
      iso2.toLowerCase() +
      '.png';
    return data;
  }
}
