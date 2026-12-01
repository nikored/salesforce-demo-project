/**
 * PATCH /bookings/{bookingNumber} body: cancel or changeCabin.
 */
public class BookingPatchRequestData {
  public String action;
  public String cabin;
}
