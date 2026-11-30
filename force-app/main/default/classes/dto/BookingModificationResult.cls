/**
 * Result of a booking cancel or cabin change. asyncAccepted true means the
 * local work queued a platform-event saga (HTTP 202); false means the change
 * completed synchronously (HTTP 200), e.g. local cancel of a Pending booking.
 */
public class BookingModificationResult {
  public BookingStatusData status;
  public Boolean asyncAccepted;

  public static BookingModificationResult of(
    BookingStatusData status,
    Boolean asyncAccepted
  ) {
    BookingModificationResult result = new BookingModificationResult();
    result.status = status;
    result.asyncAccepted = asyncAccepted == true;
    return result;
  }
}
