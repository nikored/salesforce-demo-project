/**
 * Data access for Airport__c and Airline__c. Reads and dispatcher
 * cache-through writes use USER_MODE (CRUD/FLS/sharing). Experience guests
 * get Airport/Country Read via SkyBridge_Guest_Booking + guest sharing rules.
 */
public inherited sharing class AirportDao {
  private static final String AIRPORT_FIELDS = 'Id, Name, IATA__c, City__c, Country__c, Country__r.ISO2__c, Timezone__c, Latitude__c, Longitude__c, External_Id__c';
  private static final String AIRLINE_FIELDS = 'Id, Name, Code__c, External_Id__c';

  public Airport__c findAirportByIata(String iata) {
    if (String.isBlank(iata)) {
      return null;
    }
    String normalized = iata.trim().toUpperCase();
    List<Airport__c> rows = Database.query(
      'SELECT ' +
        AIRPORT_FIELDS +
        ' FROM Airport__c WHERE IATA__c = :normalized WITH USER_MODE LIMIT 1'
    );
    return rows.isEmpty() ? null : rows[0];
  }

  /**
   * Local airports for a Country_Profile ISO-2 (ticket sales search uses this
   * instead of a SondaHub callout so guest/agent UX stays callout-free).
   */
  public List<Airport__c> findAirportsByCountryIso2(String countryIso2) {
    if (String.isBlank(countryIso2)) {
      return new List<Airport__c>();
    }
    String normalized = countryIso2.trim().toUpperCase();
    return Database.query(
      'SELECT ' +
        AIRPORT_FIELDS +
        ' FROM Airport__c WHERE Country__r.ISO2__c = :normalized' +
        ' WITH USER_MODE ORDER BY IATA__c'
    );
  }

  public List<Airport__c> findAirportsByIata(Set<String> iataCodes) {
    if (iataCodes == null || iataCodes.isEmpty()) {
      return new List<Airport__c>();
    }
    Set<String> normalized = new Set<String>();
    for (String code : iataCodes) {
      if (String.isNotBlank(code)) {
        normalized.add(code.trim().toUpperCase());
      }
    }
    return Database.query(
      'SELECT ' +
        AIRPORT_FIELDS +
        ' FROM Airport__c WHERE IATA__c IN :normalized WITH USER_MODE'
    );
  }

  /**
   * Cache-through write of SOAP airport data, keyed on the unique IATA__c.
   * Name is only set on insert so re-syncs do not rename curated records.
   */
  public Airport__c upsertByIata(Airport__c record) {
    Airport__c existing = findAirportByIata(record.IATA__c);
    if (existing == null) {
      Database.insert(record, AccessLevel.USER_MODE);
      return findAirportByIata(record.IATA__c);
    }
    record.Id = existing.Id;
    Database.update(record, AccessLevel.USER_MODE);
    return findAirportByIata(record.IATA__c);
  }

  public Airline__c findAirlineByExternalId(String externalId) {
    if (String.isBlank(externalId)) {
      return null;
    }
    List<Airline__c> rows = Database.query(
      'SELECT ' +
        AIRLINE_FIELDS +
        ' FROM Airline__c WHERE External_Id__c = :externalId WITH USER_MODE LIMIT 1'
    );
    return rows.isEmpty() ? null : rows[0];
  }

  /**
   * Cache-through write of SOAP airline data, keyed on External_Id__c.
   */
  public Airline__c upsertByExternalId(Airline__c record) {
    Airline__c existing = findAirlineByExternalId(record.External_Id__c);
    if (existing == null) {
      Database.insert(record, AccessLevel.USER_MODE);
      return findAirlineByExternalId(record.External_Id__c);
    }
    record.Id = existing.Id;
    Database.update(record, AccessLevel.USER_MODE);
    return findAirlineByExternalId(record.External_Id__c);
  }
}
