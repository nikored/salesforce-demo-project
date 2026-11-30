/**
 * Channel-agnostic booking entry point (ProjectGoals §1): the Experience
 * Cloud self-service, the employee Ticket Sales app and the REST API all
 * book through this one service, so validation, pricing, seat allocation
 * and idempotency behave identically regardless of channel.
 */
public interface IBookingService {
  /**
   * Experience / LWC intake: validate and publish Booking_Requested__e with
   * the request payload. No DML in the caller transaction — Secure Guest
   * User Record Access blocks guest updates even in system mode. The
   * BookingIntakeQueueable owns inserts, then confirmation callouts.
   */
  BookingStatusData requestBookingAsync(
    BookingRequestData request,
    String source
  );

  /**
   * Synchronous intake for trusted channels (REST API): allocate seats,
   * insert Pending Booking/Ticket rows, publish Booking_Requested__e with
   * Booking_Id__c so confirmation can proceed.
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
