@isTest
private class RestCountriesClientTest {
  private static final String CANADA_JSON =
    '{"success":true,"data":{"objects":[' +
    '{"names":{"common":"Canada","official":"Canada"},' +
    '"codes":{"alpha_2":"CA","alpha_3":"CAN"},' +
    '"region":"Americas",' +
    '"currencies":[{"code":"CAD","name":"Canadian dollar"}],' +
    '"languages":[{"name":"English"},{"name":"French"}],' +
    '"calling_codes":["+1"],' +
    '"timezones":["UTC-08:00","UTC-05:00"],' +
    '"memberships":{"schengen":false},' +
    '"cars":{"driving_side":"right"}}' +
    '],"meta":{"total":1}}}';

  private class MockResponse implements HttpCalloutMock {
    private final Integer status;
    private final String body;
    private HttpRequest lastRequest;

    private MockResponse(Integer status, String body) {
      this.status = status;
      this.body = body;
    }

    public HttpResponse respond(HttpRequest request) {
      this.lastRequest = request;
      HttpResponse response = new HttpResponse();
      response.setStatusCode(status);
      response.setBody(body);
      return response;
    }
  }

  @isTest
  static void exactLookupByIso2MapsDto() {
    MockResponse mock = new MockResponse(200, CANADA_JSON);
    Test.setMock(HttpCalloutMock.class, mock);

    Test.startTest();
    CountryData data = new RestCountriesClient().findCountry('ca');
    Test.stopTest();

    Assert.isTrue(
      mock.lastRequest.getEndpoint().contains('/countries/v5/codes.alpha_2/CA'),
      'Two-letter term should use the exact alpha_2 endpoint, got: ' +
      mock.lastRequest.getEndpoint()
    );
    Assert.areEqual('CA', data.iso2Code);
    Assert.areEqual('Canada', data.name);
    Assert.areEqual('Canada', data.officialName);
    Assert.areEqual('Americas', data.region);
    Assert.areEqual('Canadian dollar', data.currencies);
    Assert.areEqual('English, French', data.languages);
    Assert.areEqual('+1', data.callingCode);
    Assert.areEqual('UTC-08:00, UTC-05:00', data.timezones);
    Assert.areEqual('Right', data.drivingSide);
    Assert.areEqual(false, data.isSchengen);
    Assert.areEqual(
      'https://flags.restcountries.com/v5/w320/ca.png',
      data.flagUrl,
      'Flag URL should come from the flag CDN keyed by lower-case ISO-2'
    );
  }

  @isTest
  static void freeTextUsesSearchEndpoint() {
    MockResponse mock = new MockResponse(200, CANADA_JSON);
    Test.setMock(HttpCalloutMock.class, mock);

    Test.startTest();
    CountryData data = new RestCountriesClient().findCountry('Canada');
    Test.stopTest();

    Assert.isTrue(
      mock.lastRequest.getEndpoint().contains('/countries/v5?q=Canada'),
      'Free text should use the search endpoint, got: ' +
      mock.lastRequest.getEndpoint()
    );
    Assert.isTrue(
      mock.lastRequest.getEndpoint().contains('response_fields='),
      'Search should trim the payload with response_fields'
    );
    Assert.areEqual('Canada', data.name);
  }

  @isTest
  static void notFoundReturnsNull() {
    Test.setMock(HttpCalloutMock.class, new MockResponse(404, '{}'));

    Test.startTest();
    CountryData data = new RestCountriesClient().findCountry('ZZ');
    Test.stopTest();

    Assert.isNull(data);
  }

  @isTest
  static void rateLimitedThrowsIntegrationException() {
    Test.setMock(HttpCalloutMock.class, new MockResponse(429, '{}'));
    assertThrowsIntegrationException('ZZ');
  }

  @isTest
  static void quotaFrozenThrowsIntegrationException() {
    Test.setMock(HttpCalloutMock.class, new MockResponse(403, '{}'));
    assertThrowsIntegrationException('ZZ');
  }

  @isTest
  static void serverErrorThrowsIntegrationException() {
    Test.setMock(HttpCalloutMock.class, new MockResponse(500, '{}'));
    assertThrowsIntegrationException('ZZ');
  }

  @isTest
  static void malformedJsonThrowsIntegrationException() {
    Test.setMock(HttpCalloutMock.class, new MockResponse(200, 'not json'));
    assertThrowsIntegrationException('ZZ');
  }

  @isTest
  static void emptyObjectsReturnsNull() {
    Test.setMock(
      HttpCalloutMock.class,
      new MockResponse(200, '{"success":true,"data":{"objects":[]}}')
    );

    Test.startTest();
    CountryData data = new RestCountriesClient().findCountry('Atlantis');
    Test.stopTest();

    Assert.isNull(data);
  }

  @isTest
  static void blankTermReturnsNullWithoutCallout() {
    Test.startTest();
    CountryData data = new RestCountriesClient().findCountry('  ');
    Test.stopTest();

    Assert.isNull(data);
  }

  private static void assertThrowsIntegrationException(String term) {
    Boolean thrown = false;
    Test.startTest();
    try {
      new RestCountriesClient().findCountry(term);
    } catch (IntegrationException e) {
      thrown = true;
    }
    Test.stopTest();
    Assert.isTrue(thrown, 'Expected IntegrationException');
  }
}
