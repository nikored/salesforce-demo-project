/**
 * Client for the REST Countries v5 API, called server-side only through the
 * RestCountries_NC Named Credential so the API key never reaches the browser.
 *
 * Two lookup styles:
 *  - exact:  GET /countries/v5/codes.alpha_2/{iso2}   (term is a 2-letter code)
 *  - search: GET /countries/v5?q={term}&response_fields=... (everything else)
 *
 * Flags come from the anonymous flag CDN, built from the ISO-2 code, so they
 * never spend API quota.
 */
public class RestCountriesClient implements IRestCountriesClient {
  private static final String NAMED_CREDENTIAL = 'callout:RestCountries_NC';
  private static final String BASE_PATH = '/countries/v5';
  private static final String RESPONSE_FIELDS = 'names,codes,region,currencies,languages,calling_codes,timezones';
  private static final String FLAG_CDN_BASE = 'https://flags.restcountries.com/v5/w320/';
  private static final Integer TIMEOUT_MS = 10000;

  public CountryData findCountry(String term) {
    if (String.isBlank(term)) {
      return null;
    }
    HttpRequest request = new HttpRequest();
    request.setEndpoint(buildEndpoint(term.trim()));
    request.setMethod('GET');
    request.setTimeout(TIMEOUT_MS);

    HttpResponse response = new Http().send(request);
    Integer status = response.getStatusCode();
    if (status == 404) {
      return null;
    }
    if (status != 200) {
      throw new IntegrationException(
        'REST Countries request failed with HTTP ' + status
      );
    }
    return parseFirstObject(response.getBody());
  }

  private static String buildEndpoint(String term) {
    if (Pattern.matches('^[A-Za-z]{2}$', term)) {
      return NAMED_CREDENTIAL +
        BASE_PATH +
        '/codes.alpha_2/' +
        term.toUpperCase();
    }
    return NAMED_CREDENTIAL +
      BASE_PATH +
      '?q=' +
      EncodingUtil.urlEncode(term, 'UTF-8') +
      '&response_fields=' +
      RESPONSE_FIELDS;
  }

  private static CountryData parseFirstObject(String body) {
    Map<String, Object> root;
    try {
      root = (Map<String, Object>) JSON.deserializeUntyped(body);
    } catch (Exception e) {
      throw new IntegrationException(
        'REST Countries returned malformed JSON: ' + e.getMessage()
      );
    }

    List<Object> objects = asList(path(root, 'data', 'objects'));
    if (objects.isEmpty() || !(objects[0] instanceof Map<String, Object>)) {
      return null;
    }
    Map<String, Object> country = (Map<String, Object>) objects[0];

    CountryData data = new CountryData();
    data.iso2Code = firstNonBlank(
      asString(path(country, 'codes', 'alpha_2')),
      asString(path(country, 'codes', 'alpha2')),
      asString(country.get('iso2'))
    );
    if (data.iso2Code != null) {
      data.iso2Code = data.iso2Code.toUpperCase();
    }
    data.name = firstNonBlank(
      asString(path(country, 'names', 'common')),
      asString(path(country, 'name', 'common')),
      asString(country.get('name'))
    );
    data.officialName = firstNonBlank(
      asString(path(country, 'names', 'official')),
      asString(path(country, 'name', 'official'))
    );
    data.region = firstNonBlank(
      asString(country.get('region')),
      asString(path(country, 'geography', 'region'))
    );
    data.currencies = joinEntries(country.get('currencies'));
    data.languages = joinEntries(country.get('languages'));
    data.callingCode = joinEntries(
      firstNonNull(country.get('calling_codes'), country.get('callingCodes'))
    );
    data.timezones = joinEntries(country.get('timezones'));
    data.isSchengen = asBoolean(
      firstNonNull(
        path(country, 'memberships', 'schengen'),
        path(country, 'memberships', 'schengen_area')
      )
    );
    data.drivingSide = normalizeDrivingSide(
      asString(
        firstNonNull(
          path(country, 'cars', 'driving_side'),
          path(country, 'road', 'driving_side')
        )
      )
    );
    if (data.iso2Code != null) {
      data.flagUrl = FLAG_CDN_BASE + data.iso2Code.toLowerCase() + '.png';
    }
    return data;
  }

  private static Object path(
    Map<String, Object> source,
    String key1,
    String key2
  ) {
    Object nested = source == null ? null : source.get(key1);
    return nested instanceof Map<String, Object>
      ? ((Map<String, Object>) nested).get(key2)
      : null;
  }

  private static Object firstNonNull(Object first, Object second) {
    return first != null ? first : second;
  }

  private static String firstNonBlank(String first, String second) {
    return firstNonBlank(first, second, null);
  }

  private static String firstNonBlank(
    String first,
    String second,
    String third
  ) {
    if (String.isNotBlank(first)) {
      return first;
    }
    return String.isNotBlank(second) ? second : third;
  }

  private static List<Object> asList(Object value) {
    return value instanceof List<Object>
      ? (List<Object>) value
      : new List<Object>();
  }

  private static String asString(Object value) {
    return value == null ? null : String.valueOf(value);
  }

  private static Boolean asBoolean(Object value) {
    if (value instanceof Boolean) {
      return (Boolean) value;
    }
    return value == null ? null : Boolean.valueOf(String.valueOf(value));
  }

  private static String normalizeDrivingSide(String value) {
    if (String.isBlank(value)) {
      return null;
    }
    String lower = value.trim().toLowerCase();
    if (lower == 'left') {
      return 'Left';
    }
    if (lower == 'right') {
      return 'Right';
    }
    return null;
  }

  /**
   * Joins a list of values that may be plain strings or objects with a
   * name/code/value-ish property into a single display string.
   */
  private static String joinEntries(Object value) {
    List<String> parts = new List<String>();
    for (Object entry : asList(value)) {
      if (entry instanceof Map<String, Object>) {
        Map<String, Object> entryMap = (Map<String, Object>) entry;
        String part = firstNonBlank(
          asString(entryMap.get('name')),
          asString(entryMap.get('code')),
          asString(entryMap.get('value'))
        );
        if (String.isNotBlank(part)) {
          parts.add(part);
        }
      } else if (entry != null) {
        parts.add(String.valueOf(entry));
      }
    }
    return parts.isEmpty() ? null : String.join(parts, ', ');
  }
}
