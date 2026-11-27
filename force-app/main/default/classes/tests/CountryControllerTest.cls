@isTest
private class CountryControllerTest {
  private static final String CANADA_JSON =
    '{"success":true,"data":{"objects":[' +
    '{"names":{"common":"Canada"},"codes":{"alpha_2":"CA"},' +
    '"region":"Americas","currencies":[{"name":"Canadian dollar"}],' +
    '"languages":[{"name":"English"}],"calling_codes":["+1"],' +
    '"timezones":["UTC-05:00"],"memberships":{"schengen":false},' +
    '"cars":{"driving_side":"right"}}]}}';

  private class OkMock implements HttpCalloutMock {
    public HttpResponse respond(HttpRequest request) {
      HttpResponse response = new HttpResponse();
      response.setStatusCode(200);
      response.setBody(CANADA_JSON);
      return response;
    }
  }

  @isTest
  static void getCountryReturnsDataAndPersists() {
    Test.setMock(HttpCalloutMock.class, new OkMock());

    Test.startTest();
    CountryData data = CountryController.getCountry('Canada');
    Test.stopTest();

    Assert.areEqual('Canada', data.name);
    Assert.areEqual(CountryData.SOURCE_CALLOUT, data.source);
    Assert.isNotNull(data.recordId);
    Assert.areEqual(
      'https://flags.restcountries.com/v5/w320/ca.png',
      data.flagUrl
    );
  }

  @isTest
  static void getCountryBlankQueryThrows() {
    assertAuraHandled(null);
  }

  private class EmptyMock implements HttpCalloutMock {
    public HttpResponse respond(HttpRequest request) {
      HttpResponse response = new HttpResponse();
      response.setStatusCode(200);
      response.setBody('{"success":true,"data":{"objects":[]}}');
      return response;
    }
  }

  @isTest
  static void getCountryUnknownThrows() {
    Test.setMock(HttpCalloutMock.class, new EmptyMock());
    assertAuraHandled('Atlantis');
  }

  @isTest
  static void resyncCountryReturnsFreshData() {
    Country_Profile__c record = TestDataFactory.newCountryProfile(
      'CA',
      'Canada'
    );
    insert record;
    Test.setMock(HttpCalloutMock.class, new OkMock());

    Test.startTest();
    CountryData data = CountryController.resyncCountry(record.Id);
    Test.stopTest();

    Assert.areEqual('Canada', data.name);
    Assert.areEqual(CountryData.SOURCE_CALLOUT, data.source);
  }

  @isTest
  static void resyncCountryNullThrows() {
    Boolean thrown = false;
    Test.startTest();
    try {
      CountryController.resyncCountry(null);
    } catch (AuraHandledException e) {
      thrown = true;
    }
    Test.stopTest();
    Assert.isTrue(thrown, 'Expected AuraHandledException');
  }

  @isTest
  static void getCountryByIdReturnsRecord() {
    Country_Profile__c record = TestDataFactory.newCountryProfile(
      'BR',
      'Brazil'
    );
    insert record;

    Test.startTest();
    CountryData data = CountryController.getCountryById(record.Id);
    Test.stopTest();

    Assert.areEqual('Brazil', data.name);
    Assert.areEqual(CountryData.SOURCE_CACHE, data.source);
  }

  @isTest
  static void getCountryByIdNullThrows() {
    assertAuraHandledById(null);
  }

  @isTest
  static void getCountryByIdUnknownThrows() {
    assertAuraHandledById(
      Country_Profile__c.SObjectType.getDescribe(
          SObjectDescribeOptions.DEFERRED
        )
        .getKeyPrefix() + '000000000000'
    );
  }

  private static void assertAuraHandled(String query) {
    Boolean thrown = false;
    Test.startTest();
    try {
      CountryController.getCountry(query);
    } catch (AuraHandledException e) {
      thrown = true;
    }
    Test.stopTest();
    Assert.isTrue(thrown, 'Expected AuraHandledException');
  }

  private static void assertAuraHandledById(Id recordId) {
    Boolean thrown = false;
    Test.startTest();
    try {
      CountryController.getCountryById(recordId);
    } catch (AuraHandledException e) {
      thrown = true;
    }
    Test.stopTest();
    Assert.isTrue(thrown, 'Expected AuraHandledException');
  }
}
