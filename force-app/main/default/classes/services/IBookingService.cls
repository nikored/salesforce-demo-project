/**
 * Channel-agnostic booking entry point (ProjectGoals §1): the Experience
 * Cloud self-service, the employee Ticket Sales app and the REST API all
 * book through this one service, so validation, pricing, seat allocation
 * and idempotency behave identically regardless of channel.
 */
public interface IBookingService {
  /**
   * Validates the request, allocates seats on the flight, inserts the
   * Booking__c and one Ticket__c per passenger as Pending, and publishes
   * Booking_Requested__e so the confirmation saga continues asynchronously.
   * Throws ValidationException / SeatUnavailableException on bad input.
   */
  BookingStatusData createPendingBooking(
    BookingRequestData request,
    String source
  );

  /**
   * Cancels a booking. Draft/Pending complete locally (200). Confirmed /
   * Partially Failed enqueue Booking_Modification_Requested__e (202).
   * Idempotency-Key replays the prior result.
   */
  BookingModificationResult cancelBooking(
    String bookingNumber,
    String idempotencyKey
  );

  /**
   * Changes cabin on a Confirmed booking: allocates new seats locally then
   * enqueues the modification saga for SondaHub UpdateBooking (202).
   */
  BookingModificationResult changeCabin(
    String bookingNumber,
    String cabin,
    String idempotencyKey
  );
}
