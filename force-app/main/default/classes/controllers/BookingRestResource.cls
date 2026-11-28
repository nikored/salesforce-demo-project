/**
 * Inbound REST API for the booking saga (ProjectGoals §5.1). Thin by
 * design: JSON parsing, idempotency and HTTP status translation only — all
 * orchestration lives in BookingService / the async confirmation chain.
 *
 * POST /skybridge/v1/bookings — create a booking. The endpoint does the
 * local Pending insert and fires Booking_Requested__e; the platform-event
 * trigger bulkifies the confirmation work (currentState.md §5.1). Returns
 * 202 Accepted with a statusUrl; replaying the same Idempotency-Key returns
 * the original booking instead of creating a second one.
 *
 * GET /skybridge/v1/bookings/{bookingNumber} — status, tickets, seats,
 * locators (the statusUrl target).
 *
 * Status codes: 200 (idempotent replay / status), 202 (accepted), 400 (bad
 * path), 404, 409 (sold out or not bookable), 422 (validation), 500.
 */
@RestResource(urlMapping='/skybridge/v1/*')
global with sharing class BookingRestResource {
  private static final String BASE_PATH = '/skybridge/v1/';
  private static final String STATUS_URL_PREFIX = '/services/apexrest/skybridge/v1/bookings/';

  @HttpPost
  global static void createBooking() {
    RestResponse response = ensureResponse();
    try {
      BookingRequestData request = parseBody();
      String idempotencyKey = idempotencyKey();
      if (String.isNotBlank(idempotencyKey)) {
        Booking__c existing = new BookingDao()
          .findByIdempotencyKey(idempotencyKey);
        if (existing != null) {
          respond(200, statusBody(BookingStatusData.fromRecord(existing)));
          return;
        }
        request.idempotencyKey = idempotencyKey;
      }

      BookingStatusData status = new BookingService()
        .createPendingBooking(request, 'API');
      response.addHeader('X-Correlation-Id', String.valueOf(status.bookingId));
      respond(202, statusBody(status));
    } catch (SeatUnavailableException e) {
      respondError(409, 'Conflict', e);
    } catch (ValidationException e) {
      respondError(422, 'Unprocessable Entity', e);
    } catch (DmlException e) {
      // Two concurrent requests with the same Idempotency-Key: the unique
      // field lets one win; the loser serves the winner's booking.
      if (
        e.getDmlType(0) == StatusCode.DUPLICATE_VALUE &&
        String.isNotBlank(idempotencyKey())
      ) {
        Booking__c existing = new BookingDao()
          .findByIdempotencyKey(idempotencyKey());
        if (existing != null) {
          respond(200, statusBody(BookingStatusData.fromRecord(existing)));
          return;
        }
      }
      respondError(500, 'Internal Server Error', e);
    } catch (Exception e) {
      respondError(500, 'Internal Server Error', e);
    }
  }

  @HttpGet
  global static void getBooking() {
    RestResponse response = ensureResponse();
    try {
      List<String> segments = pathSegments();
      if (segments.size() != 2 || segments[0] != 'bookings') {
        respondError(
          400,
          'Bad Request',
          'Expected GET /skybridge/v1/bookings/{bookingNumber}.'
        );
        return;
      }
      Booking__c booking = new BookingDao().findByNumber(segments[1]);
      if (booking == null) {
        respondError(
          404,
          'Not Found',
          'No booking with number ' + segments[1] + '.'
        );
        return;
      }
      BookingStatusData status = BookingStatusData.fromRecord(booking);
      status.tickets = new List<TicketData>();
      for (
        Ticket__c ticket : new TicketDao()
          .findByBookingIds(new Set<Id>{ booking.Id })
      ) {
        status.tickets.add(TicketData.fromRecord(ticket));
      }
      respond(200, statusBody(status));
    } catch (Exception e) {
      respondError(500, 'Internal Server Error', e);
    }
  }

  private static BookingRequestData parseBody() {
    Blob body = RestContext.request?.requestBody;
    if (body == null || body.size() == 0) {
      throw new ValidationException('A JSON request body is required.');
    }
    BookingRequestData request;
    try {
      request = (BookingRequestData) JSON.deserialize(
        body.toString(),
        BookingRequestData.class
      );
    } catch (JSONException e) {
      throw new ValidationException(
        'The request body is not valid JSON for a booking.'
      );
    }
    if (request == null) {
      throw new ValidationException('A JSON request body is required.');
    }
    return request;
  }

  /**
   * Case-insensitive header lookup: HTTP header names must not be trusted
   * to arrive in any particular casing.
   */
  private static String idempotencyKey() {
    Map<String, String> headers = RestContext.request?.headers;
    if (headers == null) {
      return null;
    }
    for (String name : headers.keySet()) {
      if (name.equalsIgnoreCase('Idempotency-Key')) {
        return headers.get(name);
      }
    }
    return null;
  }

  private static List<String> pathSegments() {
    String uri = RestContext.request.requestURI;
    Integer base = uri.indexOf(BASE_PATH);
    if (base < 0) {
      return new List<String>();
    }
    List<String> segments = uri.substring(base + BASE_PATH.length()).split('/');
    for (Integer i = 0; i < segments.size(); i++) {
      segments[i] = EncodingUtil.urlDecode(segments[i], 'UTF-8');
    }
    return segments;
  }

  private static Map<String, Object> statusBody(BookingStatusData status) {
    return new Map<String, Object>{
      'bookingId' => status.bookingId,
      'bookingNumber' => status.bookingNumber,
      'status' => status.status,
      'source' => status.source,
      'totalFare' => status.totalFare,
      'tickets' => status.tickets,
      'statusUrl' => STATUS_URL_PREFIX + status.bookingNumber
    };
  }

  private static void respond(Integer statusCode, Object body) {
    RestResponse response = ensureResponse();
    response.statusCode = statusCode;
    response.responseBody = Blob.valueOf(JSON.serialize(body));
  }

  private static void respondError(
    Integer statusCode,
    String error,
    String message
  ) {
    respond(
      statusCode,
      new Map<String, Object>{ 'error' => error, 'message' => message }
    );
  }

  private static void respondError(
    Integer statusCode,
    String error,
    Exception e
  ) {
    respondError(statusCode, error, e.getMessage());
  }

  private static RestResponse ensureResponse() {
    if (RestContext.response == null) {
      RestContext.response = new RestResponse();
    }
    return RestContext.response;
  }
}
