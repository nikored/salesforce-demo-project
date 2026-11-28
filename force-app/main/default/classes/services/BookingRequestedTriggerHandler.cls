/**
 * Bulkified handler behind BookingRequestedTrigger (the logic-less trigger
 * on Booking_Requested__e, ProjectGoals §4). Each booking request publishes
 * one event; the trigger batch can carry thousands, so the handler dedups
 * the booking ids and enqueues a single confirmation queueable for the
 * batch — the platform-event trigger is what makes the REST endpoint
 * scalable (currentState.md §5.1).
 */
public class BookingRequestedTriggerHandler {
  public static void handle(List<Booking_Requested__e> events) {
    if (events == null || events.isEmpty()) {
      return;
    }
    Set<Id> bookingIds = new Set<Id>();
    for (Booking_Requested__e event : events) {
      if (String.isBlank(event.Booking_Id__c)) {
        continue;
      }
      try {
        bookingIds.add(Id.valueOf(event.Booking_Id__c.trim()));
      } catch (StringException e) {
        // Malformed event payload: skip the bad row, keep the batch.
        System.debug(
          LoggingLevel.WARN,
          'Skipping malformed Booking_Id__c on Booking_Requested__e: ' +
          e.getMessage()
        );
      }
    }
    if (!bookingIds.isEmpty()) {
      BookingConfirmationQueueable.enqueue(new List<Id>(bookingIds));
    }
  }
}
