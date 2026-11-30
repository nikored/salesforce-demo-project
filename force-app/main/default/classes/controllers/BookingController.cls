/**
 * Aura/LWC entry point for ticket sales (Agent FSM console and Portal
 * Experience). Thin by design: validation and exception translation only;
 * search lives in BookableFlightService, booking intake in BookingService.
 * Portal/Agent create publishes a platform event only — DML runs in
 * BookingIntakeQueueable so Experience guests avoid Secure Guest User
 * Record Access failures on Flight seat updates.
 */
public with sharing class BookingController {
  private static final Set<String> ALLOWED_SOURCES = new Set<String>{
    'Portal',
    'Agent'
  };

  @AuraEnabled
  public static List<FlightData> searchFlights(
    String originIso2,
    String destinationIso2
  ) {
    try {
      return new BookableFlightService()
        .searchByCountries(originIso2, destinationIso2);
    } catch (AuraHandledException e) {
      throw e;
    } catch (ValidationException e) {
      throwHandled(e.getMessage());
      return null;
    } catch (Exception e) {
      throwHandled(e.getMessage());
      return null;
    }
  }

  @AuraEnabled
  public static BookingStatusData createBooking(
    BookingRequestData request,
    String source
  ) {
    try {
      if (String.isBlank(source) || !ALLOWED_SOURCES.contains(source)) {
        throwHandled('Source must be Portal or Agent.');
      }
      if (request != null && String.isNotBlank(request.idempotencyKey)) {
        Booking__c existing = BookingGuestStatusAccess.findByIdempotencyKey(
          request.idempotencyKey
        );
        if (existing != null) {
          return statusWithTickets(existing);
        }
      }
      return new BookingService().requestBookingAsync(request, source);
    } catch (AuraHandledException e) {
      throw e;
    } catch (SeatUnavailableException e) {
      throwHandled(e.getMessage());
      return null;
    } catch (ValidationException e) {
      throwHandled(e.getMessage());
      return null;
    } catch (DmlException e) {
      if (
        e.getDmlType(0) == StatusCode.DUPLICATE_VALUE &&
        request != null &&
        String.isNotBlank(request.idempotencyKey)
      ) {
        Booking__c existing = BookingGuestStatusAccess.findByIdempotencyKey(
          request.idempotencyKey
        );
        if (existing != null) {
          return statusWithTickets(existing);
        }
      }
      throwHandled(e.getMessage());
      return null;
    } catch (Exception e) {
      throwHandled(e.getMessage());
      return null;
    }
  }

  @AuraEnabled
  public static BookingStatusData getBookingStatus(Id bookingId) {
    if (bookingId == null) {
      throwHandled('A booking Id is required.');
    }
    try {
      Booking__c booking = BookingGuestStatusAccess.findById(bookingId);
      if (booking == null) {
        throwHandled('Booking not found.');
      }
      return statusWithOutcomeIds(booking);
    } catch (AuraHandledException e) {
      throw e;
    } catch (Exception e) {
      throwHandled(e.getMessage());
      return null;
    }
  }

  /**
   * LWC status refresh (Portal button / Agent empApi follow-up): resolve by
   * Idempotency_Key until intake materializes the booking, then return status
   * plus ticket outcome Id lists. Uses BookingGuestStatusAccess so Experience
   * guests can see async intake rows (Private OWD + Secure Guest sharing).
   */
  @AuraEnabled
  public static BookingStatusData getBookingStatusByIdempotencyKey(
    String idempotencyKey
  ) {
    if (String.isBlank(idempotencyKey)) {
      throwHandled('An idempotency key is required.');
    }
    try {
      Booking__c booking = BookingGuestStatusAccess.findByIdempotencyKey(
        idempotencyKey.trim()
      );
      if (booking == null) {
        BookingStatusData pending = new BookingStatusData();
        pending.status = 'Pending';
        pending.idempotencyKey = idempotencyKey.trim();
        pending.tickets = new List<TicketData>();
        pending.successfulIds = new List<Id>();
        pending.failedIds = new List<Id>();
        return pending;
      }
      return statusWithOutcomeIds(booking);
    } catch (AuraHandledException e) {
      throw e;
    } catch (Exception e) {
      throwHandled(e.getMessage());
      return null;
    }
  }

  private static BookingStatusData statusWithTickets(Booking__c booking) {
    return statusWithOutcomeIds(booking);
  }

  private static BookingStatusData statusWithOutcomeIds(Booking__c booking) {
    BookingStatusData status = BookingStatusData.fromRecord(booking);
    status.tickets = new List<TicketData>();
    status.successfulIds = new List<Id>();
    status.failedIds = new List<Id>();
    for (
      Ticket__c ticket : BookingGuestStatusAccess.findTicketsByBookingId(
        booking.Id
      )
    ) {
      status.tickets.add(TicketData.fromRecord(ticket));
      if (ticket.Status__c == 'Confirmed') {
        status.successfulIds.add(ticket.Id);
      } else if (ticket.Status__c == 'Failed') {
        status.failedIds.add(ticket.Id);
      }
    }
    return status;
  }

  // AuraHandledException swallows the constructor message unless setMessage
  // is called, so always route through here.
  private static void throwHandled(String message) {
    AuraHandledException e = new AuraHandledException(message);
    e.setMessage(message);
    throw e;
  }
}
