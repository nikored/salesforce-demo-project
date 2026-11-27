/**
 * Gateway contract for REST Countries lookups. Service tests inject a stub
 * implementation so no test touches the network.
 */
public interface IRestCountriesClient {
  /**
   * Looks up a single country by ISO-2 code (exact) or free-text term
   * (search). Returns null when the upstream API has no match.
   */
  CountryData findCountry(String term);
}
