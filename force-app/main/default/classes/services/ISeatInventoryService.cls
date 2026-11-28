/**
 * Seat allocation against a flight's Aircraft cabin capacities.
 * Implementations serialize concurrent bookings with a FOR UPDATE lock on
 * Flight__c; a seat is never sold twice on the same flight (ProjectGoals
 * §5.6) — enforced in depth by the lock + seat counter here and by the
 * Ticket__c.Flight_Seat_Key__c unique field at the database level.
 */
public interface ISeatInventoryService {
  /**
   * Locks the flight, validates it is bookable, and allocates the given
   * number of free seats in the cabin, decrementing Seats_Available__c in
   * the same locked transaction. Throws SeatUnavailableException when the
   * flight is not bookable or the cabin is full.
   */
  List<String> allocateSeats(Id flightId, String cabin, Integer count);

  /**
   * Returns count seats to the flight's availability. Used when a booking
   * fails or expires; runs as automation (system mode), not the booker.
   */
  void releaseSeats(Id flightId, Integer count);
}
