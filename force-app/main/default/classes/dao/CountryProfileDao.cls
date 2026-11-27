/**
 * Data access for Country_Profile__c. All SOQL/DML for the object lives
 * here; queries and writes run in user mode to enforce CRUD/FLS.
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

  public Country_Profile__c upsertByIso2(Country_Profile__c record) {
    Database.UpsertResult result = Database.upsert(
      record,
      Country_Profile__c.ISO2__c,
      AccessLevel.USER_MODE
    );
    return findById(result.getId());
  }

  public void updateRecord(Country_Profile__c record) {
    Database.update(record, AccessLevel.USER_MODE);
  }
}
