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
}
