/**
 * Portal guest status reads for ticketSalesConsole Refresh (and Agent
 * empApi follow-up via the same controller methods). Booking__c is Private;
 * Secure Guest User Record Access still enforces sharing under SYSTEM_MODE,
 * and guest share recalculation can lag. without sharing lets the guest
 * resolve a booking they already hold the Idempotency_Key (or Id) for.
 * Tickets are ControlledByParent but loaded here the same way for consistency.
 */
public without sharing class BookingGuestStatusAccess {
  public static Booking__c findById(Id bookingId) {
    return new BookingDao().findById(bookingId);
  }

  public static Booking__c findByIdempotencyKey(String idempotencyKey) {
    return new BookingDao().findByIdempotencyKey(idempotencyKey);
  }

  public static List<Ticket__c> findTicketsByBookingId(Id bookingId) {
    return new TicketDao().findByBookingIds(new Set<Id>{ bookingId });
  }
}
