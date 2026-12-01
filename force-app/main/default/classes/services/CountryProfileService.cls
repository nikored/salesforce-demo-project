/**
 * Cache-first country lookups. Reads Country_Profile__c through the DAO and
 * only spends a REST Countries call (1,000/month free tier) when the record
 * is missing or older than the TTL. Fresh callout results are upserted when
 * the running user can write the cache. Experience guests cannot Edit
 * Country_Profile__c (Guest User License), so they get the live DTO without
 * DML — Secure Guest User Record Access still requires guest sharing rules
 * for cache reads.
 */
public with sharing class CountryProfileService {
  @TestVisible
  private static final Integer TTL_DAYS = 30;

  private final IRestCountriesClient client;
  private final CountryProfileDao dao;

  public CountryProfileService() {
    this(new RestCountriesClient(), new CountryProfileDao());
  }

  @TestVisible
  private CountryProfileService(
    IRestCountriesClient client,
    CountryProfileDao dao
  ) {
    this.client = client;
    this.dao = dao;
  }

  public CountryData getById(Id recordId) {
    Country_Profile__c record = dao.findById(recordId);
    if (record == null) {
      return null;
    }
    CountryData data = CountryData.fromRecord(record);
    data.source = CountryData.SOURCE_CACHE;
    return data;
  }

  /**
   * Forces a fresh callout for an already-cached record, ignoring the TTL,
   * and updates the record with the response. Upstream errors surface to the
   * caller instead of falling back to the stale record.
   */
  public CountryData resync(Id recordId) {
    Country_Profile__c record = dao.findById(recordId);
    if (record == null) {
      return null;
    }
    CountryData live = client.findCountry(record.ISO2__c);
    if (live == null) {
      throw new IntegrationException(
        'REST Countries returned no match for ' + record.ISO2__c
      );
    }
    live.sourceStatus = 'Synced';
    live.lastSynced = Datetime.now();
    if (!canWriteCache()) {
      live.recordId = record.Id;
      live.source = CountryData.SOURCE_CALLOUT;
      return live;
    }
    Country_Profile__c saved = dao.upsertByIso2(live.toRecord());
    CountryData data = CountryData.fromRecord(saved);
    data.source = CountryData.SOURCE_CALLOUT;
    return data;
  }

  public CountryData getByTerm(String term) {
    Country_Profile__c cached = findCached(term);
    if (cached != null && isFresh(cached)) {
      CountryData data = CountryData.fromRecord(cached);
      data.source = CountryData.SOURCE_CACHE;
      return data;
    }

    CountryData live;
    try {
      live = client.findCountry(term);
    } catch (IntegrationException e) {
      // Upstream down or quota frozen: serve the stale cache if we have one.
      if (cached != null) {
        return serveStale(cached);
      }
      throw e;
    }

    if (live == null) {
      return cached != null ? serveStale(cached) : null;
    }

    live.sourceStatus = 'Synced';
    live.lastSynced = Datetime.now();
    if (!canWriteCache()) {
      // Guest (and any read-only user): return callout data without DML.
      // Inserting would hit DUPLICATE_VALUE when the row exists but is not
      // visible / not editable under Secure Guest User Record Access.
      if (cached != null) {
        live.recordId = cached.Id;
      }
      live.source = CountryData.SOURCE_CALLOUT;
      return live;
    }

    Country_Profile__c saved = dao.upsertByIso2(live.toRecord());
    CountryData data = CountryData.fromRecord(saved);
    data.source = CountryData.SOURCE_CALLOUT;
    return data;
  }

  private Country_Profile__c findCached(String term) {
    if (String.isBlank(term)) {
      return null;
    }
    String trimmed = term.trim();
    if (Pattern.matches('^[A-Za-z]{2}$', trimmed)) {
      Country_Profile__c byIso = dao.findByIso2(trimmed);
      if (byIso != null) {
        return byIso;
      }
    }
    return dao.findByName(trimmed);
  }

  private static Boolean isFresh(Country_Profile__c record) {
    return record.Last_Synced__c != null &&
      record.Last_Synced__c >= Datetime.now().addDays(-TTL_DAYS);
  }

  private CountryData serveStale(Country_Profile__c cached) {
    if (canWriteCache()) {
      cached.Source_Status__c = 'Stale';
      dao.updateRecord(cached);
    }
    CountryData data = CountryData.fromRecord(cached);
    data.source = CountryData.SOURCE_CACHE;
    return data;
  }

  @TestVisible
  private static Boolean canWriteCacheOverride;

  @TestVisible
  private static Boolean canWriteCache() {
    if (canWriteCacheOverride != null) {
      return canWriteCacheOverride;
    }
    Schema.DescribeSObjectResult describe = Country_Profile__c.SObjectType.getDescribe(
      SObjectDescribeOptions.DEFERRED
    );
    return describe.isCreateable() && describe.isUpdateable();
  }
}
