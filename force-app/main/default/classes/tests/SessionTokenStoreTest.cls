/**
 * SessionTokenStore tests: singleton token round trip and no-op on blanks.
 */
@isTest
private class SessionTokenStoreTest {
  @isTest
  static void saveThenGet_returnsToken() {
    SessionTokenStore store = new SessionTokenStore();
    Test.startTest();
    store.saveToken(SessionTokenStore.PROVIDER_SONDAHUB, 'token-one');
    String first = store.getToken(SessionTokenStore.PROVIDER_SONDAHUB);
    store.saveToken(SessionTokenStore.PROVIDER_SONDAHUB, 'token-two');
    String second = store.getToken(SessionTokenStore.PROVIDER_SONDAHUB);
    Test.stopTest();

    Assert.areEqual('token-one', first);
    Assert.areEqual('token-two', second);
    Assert.areEqual(
      1,
      [SELECT COUNT() FROM Integration_Session__c],
      'The store must keep a single session row'
    );
  }

  @isTest
  static void blankTokenIsIgnored() {
    SessionTokenStore store = new SessionTokenStore();
    Test.startTest();
    store.saveToken(SessionTokenStore.PROVIDER_SONDAHUB, null);
    store.saveToken(SessionTokenStore.PROVIDER_SONDAHUB, '');
    Test.stopTest();

    Assert.areEqual(0, [SELECT COUNT() FROM Integration_Session__c]);
    Assert.isNull(store.getToken(SessionTokenStore.PROVIDER_SONDAHUB));
  }

  @isTest
  static void unknownProviderReturnsNull() {
    Assert.isNull(new SessionTokenStore().getToken('UnknownProvider'));
    Assert.isNull(new SessionTokenStore().getToken(null));
  }
}
