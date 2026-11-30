@isTest
private class CountryProfileDaoTest {
  @isTest
  static void findByIso2NormalizesCase() {
    insert TestDataFactory.newCountryProfile('CA', 'Canada');

    Test.startTest();
    Country_Profile__c found = new CountryProfileDao().findByIso2('ca');
    Test.stopTest();

    Assert.areEqual('Canada', found.Name);
  }

  @isTest
  static void findByNameMatches() {
    insert TestDataFactory.newCountryProfile('CA', 'Canada');

    Test.startTest();
    Country_Profile__c found = new CountryProfileDao().findByName('Canada');
    Test.stopTest();

    Assert.areEqual('CA', found.ISO2__c);
  }

  @isTest
  static void findByIso2Codes_returnsMatchingProfiles() {
    insert new List<Country_Profile__c>{
      TestDataFactory.newCountryProfile('AR', 'Argentina'),
      TestDataFactory.newCountryProfile('CA', 'Canada'),
      TestDataFactory.newCountryProfile('US', 'United States')
    };

    Test.startTest();
    Map<String, Country_Profile__c> found = new CountryProfileDao()
      .findByIso2Codes(new Set<String>{ 'ar', 'US', 'ZZ' });
    Test.stopTest();

    Assert.areEqual(2, found.size());
    Assert.areEqual('Argentina', found.get('AR').Name);
    Assert.areEqual('United States', found.get('US').Name);
    Assert.isFalse(found.containsKey('ZZ'));
  }

  @isTest
  static void findersReturnNullForBlankOrMissing() {
    CountryProfileDao dao = new CountryProfileDao();

    Test.startTest();
    Assert.isNull(dao.findByIso2(null));
    Assert.isNull(dao.findByIso2('ZZ'));
    Assert.isNull(dao.findByName(''));
    Assert.isNull(dao.findByName('Atlantis'));
    Assert.isNull(dao.findById(null));
    Test.stopTest();
  }

  @isTest
  static void upsertByIso2InsertsThenUpdates() {
    CountryProfileDao dao = new CountryProfileDao();
    Country_Profile__c record = TestDataFactory.newCountryProfile(
      'MX',
      'Mexico'
    );

    Test.startTest();
    Country_Profile__c inserted = dao.upsertByIso2(record);
    record.Id = null;
    record.Region__c = 'Latin America';
    Country_Profile__c updated = dao.upsertByIso2(record);
    Test.stopTest();

    Assert.areEqual(
      inserted.Id,
      updated.Id,
      'Same ISO2 should update, not duplicate'
    );
    Assert.areEqual('Latin America', updated.Region__c);
    Assert.areEqual(
      1,
      [SELECT COUNT() FROM Country_Profile__c WHERE ISO2__c = 'MX']
    );
  }

  @isTest
  static void updateRecordPersistsChanges() {
    Country_Profile__c record = TestDataFactory.newCountryProfile(
      'CA',
      'Canada'
    );
    insert record;
    record.Source_Status__c = 'Stale';

    Test.startTest();
    new CountryProfileDao().updateRecord(record);
    Test.stopTest();

    Assert.areEqual(
      'Stale',
      [SELECT Source_Status__c FROM Country_Profile__c WHERE Id = :record.Id]
      .Source_Status__c
    );
  }
}
