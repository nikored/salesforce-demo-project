@isTest
private class CountryProfileServiceTest {
  private class StubClient implements IRestCountriesClient {
    private CountryData result;
    private Exception toThrow;
    private Integer calls = 0;

    private StubClient returning(CountryData data) {
      this.result = data;
      return this;
    }

    private StubClient throwing(Exception e) {
      this.toThrow = e;
      return this;
    }

    public CountryData findCountry(String term) {
      this.calls++;
      if (this.toThrow != null) {
        throw this.toThrow;
      }
      return this.result;
    }
  }

  @isTest
  static void freshCacheHitSkipsCallout() {
    Country_Profile__c record = TestDataFactory.newCountryProfile(
      'CA',
      'Canada'
    );
    insert record;
    StubClient stub = new StubClient()
      .throwing(new IntegrationException('callout should not happen'));
    CountryProfileService service = new CountryProfileService(
      stub,
      new CountryProfileDao()
    );

    Test.startTest();
    CountryData data = service.getByTerm('CA');
    Test.stopTest();

    Assert.areEqual(0, stub.calls, 'Fresh cache must not spend a callout');
    Assert.areEqual(CountryData.SOURCE_CACHE, data.source);
    Assert.areEqual('Canada', data.name);
  }

  @isTest
  static void cacheMissCallsOutAndCreatesRecord() {
    StubClient stub = new StubClient()
      .returning(TestDataFactory.newCountryData('JP', 'Japan'));
    CountryProfileService service = new CountryProfileService(
      stub,
      new CountryProfileDao()
    );

    Test.startTest();
    CountryData data = service.getByTerm('Japan');
    Test.stopTest();

    Assert.areEqual(1, stub.calls);
    Assert.areEqual(CountryData.SOURCE_CALLOUT, data.source);
    Assert.isNotNull(
      data.recordId,
      'A Country_Profile__c should have been created'
    );

    Country_Profile__c saved = [
      SELECT ISO2__c, Name, Source_Status__c, Last_Synced__c
      FROM Country_Profile__c
      WHERE ISO2__c = 'JP'
    ];
    Assert.areEqual('Japan', saved.Name);
    Assert.areEqual('Synced', saved.Source_Status__c);
    Assert.isNotNull(saved.Last_Synced__c);
  }

  @isTest
  static void readOnlyUserGetsCalloutWithoutCacheDml() {
    // Simulate Experience guest: Country_Profile is not creatable/updateable,
    // so getByTerm must return live data without inserting (avoids
    // DUPLICATE_VALUE when the row exists but guest cannot see/edit it).
    CountryProfileService.canWriteCacheOverride = false;
    StubClient stub = new StubClient()
      .returning(TestDataFactory.newCountryData('US', 'United States'));
    CountryProfileService service = new CountryProfileService(
      stub,
      new CountryProfileDao()
    );

    Test.startTest();
    CountryData data = service.getByTerm('US');
    Test.stopTest();

    Assert.areEqual(1, stub.calls);
    Assert.areEqual(CountryData.SOURCE_CALLOUT, data.source);
    Assert.areEqual('US', data.iso2Code);
    Assert.areEqual(
      0,
      [SELECT COUNT() FROM Country_Profile__c WHERE ISO2__c = 'US'],
      'Read-only path must not insert a Country_Profile__c'
    );
  }

  @isTest
  static void staleCacheIsRefreshedByCallout() {
    Country_Profile__c record = TestDataFactory.newCountryProfile(
      'DE',
      'Germany'
    );
    record.Last_Synced__c = Datetime.now()
      .addDays(-(CountryProfileService.TTL_DAYS + 1));
    insert record;
    StubClient stub = new StubClient()
      .returning(TestDataFactory.newCountryData('DE', 'Germany'));
    CountryProfileService service = new CountryProfileService(
      stub,
      new CountryProfileDao()
    );

    Test.startTest();
    CountryData data = service.getByTerm('DE');
    Test.stopTest();

    Assert.areEqual(1, stub.calls, 'Stale cache should trigger a refresh');
    Assert.areEqual(CountryData.SOURCE_CALLOUT, data.source);
    Assert.areEqual(
      1,
      [SELECT COUNT() FROM Country_Profile__c WHERE ISO2__c = 'DE']
    );
  }

  @isTest
  static void upstreamFailureServesStaleCache() {
    Country_Profile__c record = TestDataFactory.newCountryProfile(
      'FR',
      'France'
    );
    record.Last_Synced__c = Datetime.now()
      .addDays(-(CountryProfileService.TTL_DAYS + 1));
    insert record;
    StubClient stub = new StubClient()
      .throwing(new IntegrationException('quota frozen'));
    CountryProfileService service = new CountryProfileService(
      stub,
      new CountryProfileDao()
    );

    Test.startTest();
    CountryData data = service.getByTerm('FR');
    Test.stopTest();

    Assert.areEqual(CountryData.SOURCE_CACHE, data.source);
    Assert.areEqual('Stale', data.sourceStatus);
    Assert.areEqual(
      'Stale',
      [SELECT Source_Status__c FROM Country_Profile__c WHERE Id = :record.Id]
      .Source_Status__c
    );
  }

  @isTest
  static void upstreamFailureWithoutCacheRethrows() {
    StubClient stub = new StubClient()
      .throwing(new IntegrationException('quota frozen'));
    CountryProfileService service = new CountryProfileService(
      stub,
      new CountryProfileDao()
    );

    Boolean thrown = false;
    Test.startTest();
    try {
      service.getByTerm('XX');
    } catch (IntegrationException e) {
      thrown = true;
    }
    Test.stopTest();

    Assert.isTrue(
      thrown,
      'No cache to fall back on, so the error must surface'
    );
  }

  @isTest
  static void upstreamNotFoundReturnsNull() {
    StubClient stub = new StubClient().returning(null);
    CountryProfileService service = new CountryProfileService(
      stub,
      new CountryProfileDao()
    );

    Test.startTest();
    CountryData data = service.getByTerm('Atlantis');
    Test.stopTest();

    Assert.isNull(data);
  }

  @isTest
  static void upstreamNotFoundServesStaleCache() {
    Country_Profile__c record = TestDataFactory.newCountryProfile(
      'IT',
      'Italy'
    );
    record.Last_Synced__c = Datetime.now()
      .addDays(-(CountryProfileService.TTL_DAYS + 1));
    insert record;
    StubClient stub = new StubClient().returning(null);
    CountryProfileService service = new CountryProfileService(
      stub,
      new CountryProfileDao()
    );

    Test.startTest();
    CountryData data = service.getByTerm('IT');
    Test.stopTest();

    Assert.areEqual(CountryData.SOURCE_CACHE, data.source);
    Assert.areEqual('Stale', data.sourceStatus);
  }

  @isTest
  static void resyncRefreshesRecordIgnoringTtl() {
    Country_Profile__c record = TestDataFactory.newCountryProfile(
      'CA',
      'Canada'
    );
    record.Last_Synced__c = Datetime.now();
    insert record;
    CountryData fresh = TestDataFactory.newCountryData('CA', 'Canada');
    fresh.region = 'North America';
    StubClient stub = new StubClient().returning(fresh);
    CountryProfileService service = new CountryProfileService(
      stub,
      new CountryProfileDao()
    );

    Test.startTest();
    CountryData data = service.resync(record.Id);
    Test.stopTest();

    Assert.areEqual(1, stub.calls, 'Re-sync must always call out');
    Assert.areEqual(CountryData.SOURCE_CALLOUT, data.source);
    Assert.areEqual('North America', data.region);
    Assert.areEqual('Synced', data.sourceStatus);
  }

  @isTest
  static void resyncUnknownRecordReturnsNull() {
    CountryProfileService service = new CountryProfileService(
      new StubClient(),
      new CountryProfileDao()
    );

    Test.startTest();
    CountryData data = service.resync(
      Country_Profile__c.SObjectType.getDescribe(
          SObjectDescribeOptions.DEFERRED
        )
        .getKeyPrefix() + '000000000000'
    );
    Test.stopTest();

    Assert.isNull(data);
  }

  @isTest
  static void resyncUpstreamNotFoundThrows() {
    Country_Profile__c record = TestDataFactory.newCountryProfile(
      'CA',
      'Canada'
    );
    insert record;
    StubClient stub = new StubClient().returning(null);
    CountryProfileService service = new CountryProfileService(
      stub,
      new CountryProfileDao()
    );

    Boolean thrown = false;
    Test.startTest();
    try {
      service.resync(record.Id);
    } catch (IntegrationException e) {
      thrown = true;
    }
    Test.stopTest();

    Assert.isTrue(thrown, 'Re-sync must not silently serve the stale record');
  }

  @isTest
  static void resyncUpstreamFailureThrows() {
    Country_Profile__c record = TestDataFactory.newCountryProfile(
      'CA',
      'Canada'
    );
    insert record;
    StubClient stub = new StubClient()
      .throwing(new IntegrationException('quota frozen'));
    CountryProfileService service = new CountryProfileService(
      stub,
      new CountryProfileDao()
    );

    Boolean thrown = false;
    Test.startTest();
    try {
      service.resync(record.Id);
    } catch (IntegrationException e) {
      thrown = true;
    }
    Test.stopTest();

    Assert.isTrue(thrown);
  }

  @isTest
  static void getByIdReturnsCachedRecord() {
    Country_Profile__c record = TestDataFactory.newCountryProfile(
      'ES',
      'Spain'
    );
    insert record;
    CountryProfileService service = new CountryProfileService(
      new StubClient(),
      new CountryProfileDao()
    );

    Test.startTest();
    CountryData data = service.getById(record.Id);
    Test.stopTest();

    Assert.areEqual('Spain', data.name);
    Assert.areEqual(CountryData.SOURCE_CACHE, data.source);
  }

  @isTest
  static void getByIdUnknownReturnsNull() {
    CountryProfileService service = new CountryProfileService(
      new StubClient(),
      new CountryProfileDao()
    );

    Test.startTest();
    CountryData data = service.getById(
      Country_Profile__c.SObjectType.getDescribe(
          SObjectDescribeOptions.DEFERRED
        )
        .getKeyPrefix() + '000000000000'
    );
    Test.stopTest();

    Assert.isNull(data);
  }
}
