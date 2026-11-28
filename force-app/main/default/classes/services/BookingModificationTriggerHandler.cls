/**
 * Bulkified handler behind BookingModificationTrigger: dedups booking ids
 * and enqueues BookingModificationQueueable.
 */
public class BookingModificationTriggerHandler {
  public static void handle(List<Booking_Modification_Requested__e> events) {
    if (events == null || events.isEmpty()) {
      return;
    }
    Set<Id> bookingIds = new Set<Id>();
    for (Booking_Modification_Requested__e event : events) {
      if (String.isBlank(event.Booking_Id__c)) {
        continue;
      }
      try {
        bookingIds.add(Id.valueOf(event.Booking_Id__c.trim()));
      } catch (StringException e) {
        System.debug(
          LoggingLevel.WARN,
          'Skipping malformed Booking_Id__c on Booking_Modification_Requested__e: ' +
          e.getMessage()
        );
      }
    }
    if (!bookingIds.isEmpty()) {
      BookingModificationQueueable.enqueue(new List<Id>(bookingIds));
    }
  }
}
