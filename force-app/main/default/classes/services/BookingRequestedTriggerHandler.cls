/**
 * Bulkified handler behind BookingRequestedTrigger (ProjectGoals §4).
 * Two event shapes share Booking_Requested__e:
 * 1. Request_Payload__c (+ Source / Idempotency_Key) — Experience/LWC async
 *    intake → BookingIntakeQueueable (inserts + chain confirmation).
 * 2. Booking_Id__c only — sync REST intake or stuck-Pending re-enqueue →
 *    BookingConfirmationQueueable.
 */
public class BookingRequestedTriggerHandler {
  public static void handle(List<Booking_Requested__e> events) {
    if (events == null || events.isEmpty()) {
      return;
    }
    List<BookingIntakeQueueable.IntakeRequest> intakes = new List<BookingIntakeQueueable.IntakeRequest>();
    Set<Id> bookingIds = new Set<Id>();

    for (Booking_Requested__e event : events) {
      if (String.isNotBlank(event.Request_Payload__c)) {
        BookingRequestData request = parsePayload(event.Request_Payload__c);
        if (request == null) {
          continue;
        }
        if (
          String.isBlank(request.idempotencyKey) &&
          String.isNotBlank(event.Idempotency_Key__c)
        ) {
          request.idempotencyKey = event.Idempotency_Key__c;
        }
        String source = String.isNotBlank(event.Source__c)
          ? event.Source__c
          : 'Portal';
        intakes.add(new BookingIntakeQueueable.IntakeRequest(request, source));
        continue;
      }
      if (String.isBlank(event.Booking_Id__c)) {
        continue;
      }
      try {
        bookingIds.add(Id.valueOf(event.Booking_Id__c.trim()));
      } catch (StringException e) {
        System.debug(
          LoggingLevel.WARN,
          'Skipping malformed Booking_Id__c on Booking_Requested__e: ' +
          e.getMessage()
        );
      }
    }

    if (!intakes.isEmpty()) {
      BookingIntakeQueueable.enqueue(intakes);
    }
    if (!bookingIds.isEmpty()) {
      BookingConfirmationQueueable.enqueue(new List<Id>(bookingIds));
    }
  }

  private static BookingRequestData parsePayload(String payload) {
    try {
      return (BookingRequestData) JSON.deserialize(
        payload,
        BookingRequestData.class
      );
    } catch (Exception e) {
      System.debug(
        LoggingLevel.WARN,
        'Skipping malformed Request_Payload__c on Booking_Requested__e: ' +
        e.getMessage()
      );
      return null;
    }
  }
}
