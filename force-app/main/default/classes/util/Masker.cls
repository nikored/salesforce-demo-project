/**
 * Strips secrets from payloads before they are written to Integration_Log__c.
 */
public class Masker {
  public static final String MASK = '***';

  /**
   * Replaces every occurrence of the given secret with a fixed mask.
   */
  public static String maskToken(String payload, String token) {
    if (String.isBlank(payload) || String.isBlank(token)) {
      return payload;
    }
    return payload.replace(token, MASK);
  }
}
