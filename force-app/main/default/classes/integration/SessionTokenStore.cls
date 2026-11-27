/**
 * Singleton store for the SondaHub session token. SondaHub keeps writes in a
 * session token, not on the server: every answer carries the newest token
 * (also as the X-Sondahub-Session HTTP header) and writes persist only for
 * callers that send it back. SkyBridge keeps one token per provider in the
 * Integration_Session__c singleton.
 *
 * The token is never logged and never returned to the UI.
 *
 * NOTE (ADR candidate, ProjectGoals §5.3): concurrent writers can carry stale
 * tokens and one write vanishes. Serialize writers (SELECT ... FOR UPDATE or
 * chained queueables) before multi-writer use; the single-dispatcher demo
 * does not hit this.
 */
public inherited sharing class SessionTokenStore {
  public static final String PROVIDER_SONDAHUB = 'SondaHub';

  public String getToken(String provider) {
    Integration_Session__c session = findSession(provider);
    return session != null ? session.Sonda_Token__c : null;
  }

  /**
   * Saves the newest token for the provider, creating the singleton row on
   * first use. DML runs in system mode: this is an integration-managed
   * secret, not user data.
   */
  public void saveToken(String provider, String token) {
    if (String.isBlank(token)) {
      return;
    }
    Integration_Session__c session = findSession(provider);
    if (session == null) {
      session = new Integration_Session__c(Provider__c = provider);
    }
    session.Sonda_Token__c = token;
    session.Version__c =
      (session.Version__c == null ? 0 : session.Version__c) + 1;
    upsertSession(session);
  }

  private Integration_Session__c findSession(String provider) {
    if (String.isBlank(provider)) {
      return null;
    }
    List<Integration_Session__c> rows = [
      SELECT Id, Provider__c, Sonda_Token__c, Version__c
      FROM Integration_Session__c
      WHERE Provider__c = :provider
      WITH SYSTEM_MODE
      LIMIT 1
    ];
    return rows.isEmpty() ? null : rows[0];
  }

  private void upsertSession(Integration_Session__c session) {
    Database.upsert(session, AccessLevel.SYSTEM_MODE);
  }
}
