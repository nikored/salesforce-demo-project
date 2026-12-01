/**
 * Data access for Country_Profile__c. Reads and writes use USER_MODE so
 * CRUD/FLS/sharing are enforced. Experience guests get Read via
 * SkyBridge_Guest_Booking + SkyBridge_Guest_Read_Countries sharing; cache
 * writes are gated in CountryProfileService (guest licenses cannot Edit).
 * Match-then-update/insert (not Database.upsert) avoids ISO2__c
 * DUPLICATE_VALUE when a row exists but was not visible to the caller.
 */
public inherited sharing class CountryProfileDao {
  private static final String FIELDS = 'Id, Name, ISO2__c, Official_Name__c, Region__c, Currencies__c, Languages__c, Calling_Code__c, Timezones__c, Driving_Side__c, Is_Schengen__c, Flag_URL__c, Last_Synced__c, Source_Status__c';

  public Country_Profile__c findByIso2(String iso2) {
    if (String.isBlank(iso2)) {
      return null;
    }
    String normalized = iso2.trim().toUpperCase();
    List<Country_Profile__c> rows = Database.query(
      'SELECT ' +
        FIELDS +
        ' FROM Country_Profile__c WHERE ISO2__c = :normalized WITH USER_MODE LIMIT 1'
    );
    return rows.isEmpty() ? null : rows[0];
  }

  /**
   * Bulk lookup by ISO-2 for cache-through writers (e.g. airport Country__c).
   */
  public Map<String, Country_Profile__c> findByIso2Codes(
    Set<String> iso2Codes
  ) {
    Map<String, Country_Profile__c> byIso2 = new Map<String, Country_Profile__c>();
    if (iso2Codes == null || iso2Codes.isEmpty()) {
      return byIso2;
    }
    Set<String> normalized = new Set<String>();
    for (String iso2 : iso2Codes) {
      if (String.isNotBlank(iso2)) {
        normalized.add(iso2.trim().toUpperCase());
      }
    }
    if (normalized.isEmpty()) {
      return byIso2;
    }
    for (
      Country_Profile__c row : Database.query(
        'SELECT ' +
          FIELDS +
          ' FROM Country_Profile__c WHERE ISO2__c IN :normalized WITH USER_MODE'
      )
    ) {
      byIso2.put(row.ISO2__c, row);
    }
    return byIso2;
  }

  public Country_Profile__c findByName(String name) {
    if (String.isBlank(name)) {
      return null;
    }
    String trimmed = name.trim();
    List<Country_Profile__c> rows = Database.query(
      'SELECT ' +
        FIELDS +
        ' FROM Country_Profile__c WHERE Name = :trimmed WITH USER_MODE LIMIT 1'
    );
    return rows.isEmpty() ? null : rows[0];
  }

  public Country_Profile__c findById(Id recordId) {
    if (recordId == null) {
      return null;
    }
    List<Country_Profile__c> rows = Database.query(
      'SELECT ' +
        FIELDS +
        ' FROM Country_Profile__c WHERE Id = :recordId WITH USER_MODE LIMIT 1'
    );
    return rows.isEmpty() ? null : rows[0];
  }

  /**
   * Insert-or-update by ISO-2 for callers that can write the cache
   * (Country_Explorer / internal users). Prefer explicit match over
   * Database.upsert so a visible row always updates instead of inserting.
   */
  public Country_Profile__c upsertByIso2(Country_Profile__c record) {
    if (record == null || String.isBlank(record.ISO2__c)) {
      return null;
    }
    String iso2 = record.ISO2__c.trim().toUpperCase();
    record.ISO2__c = iso2;

    Country_Profile__c existing = findByIso2(iso2);
    if (existing != null) {
      record.Id = existing.Id;
      Database.update(record, AccessLevel.USER_MODE);
    } else {
      record.Id = null;
      Database.insert(record, AccessLevel.USER_MODE);
    }
    return findById(record.Id);
  }

  public void updateRecord(Country_Profile__c record) {
    Database.update(record, AccessLevel.USER_MODE);
  }
}
