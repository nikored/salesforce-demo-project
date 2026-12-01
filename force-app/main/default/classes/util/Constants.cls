/**
 * Shared constants for the booking saga: cabin geometry, fare multipliers and
 * the staleness thresholds used by DraftExpirySchedulable.
 */
public class Constants {
  /**
   * Cabins in seat-map order. The Aircraft capacity fields map 1:1:
   * Economy_Seats__c, Business_Seats__c, First_Class_Seats__c. Premium
   * Economy was dropped 2026-11-27 (ProjectGoals §5.6).
   */
  public static final List<String> CABIN_ORDER = new List<String>{
    'Economy',
    'Business',
    'First'
  };

  /**
   * Fare multiplier per cabin, applied to Flight__c.Base_Fare__c.
   */
  public static final Map<String, Decimal> CABIN_FARE_MULTIPLIERS = new Map<String, Decimal>{
    'Economy' => 1.0,
    'Business' => 1.8,
    'First' => 2.5
  };

  /**
   * Salesforce cabin → SondaHub SOAP cabin (lowercase). Hub rejects Title Case
   * with "cabin must be one of economy, premium, business, first".
   */
  public static final Map<String, String> CABIN_TO_SONDA = new Map<String, String>{
    'Economy' => 'economy',
    'Business' => 'business',
    'First' => 'first'
  };

  /**
   * SondaHub cabin → Salesforce. Hub `premium` maps to Economy (no Premium
   * Economy in SkyBridge UI — ProjectGoals §5.6).
   */
  public static String cabinFromSonda(String sondaCabin) {
    if (String.isBlank(sondaCabin)) {
      return null;
    }
    String key = sondaCabin.trim().toLowerCase();
    if (key == 'business') {
      return 'Business';
    }
    if (key == 'first') {
      return 'First';
    }
    // economy + premium (+ unknown) → Economy
    return 'Economy';
  }

  public static String cabinToSonda(String salesforceCabin) {
    if (String.isBlank(salesforceCabin)) {
      return null;
    }
    String mapped = CABIN_TO_SONDA.get(salesforceCabin);
    return mapped != null ? mapped : salesforceCabin.toLowerCase();
  }

  /**
   * Seats per row when rendering seat codes: row = index / 6 + 1 across the
   * whole aircraft (not per cabin), letter = A-F, so a seat code is unique
   * per flight — the (Flight, Seat) uniqueness guard depends on it.
   */
  public static final Integer SEATS_PER_ROW = 6;

  /**
   * Maximum passengers in one booking request.
   */
  public static final Integer MAX_PASSENGERS_PER_BOOKING = 9;

  public static final Integer STALE_DRAFT_AGE_HOURS = 24;
  public static final Integer STALE_PENDING_AGE_HOURS = 24;
  public static final Integer STUCK_PENDING_AGE_MINUTES = 15;
}
