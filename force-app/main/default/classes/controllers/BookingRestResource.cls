/**
 * Inbound REST API for SkyBridge (ProjectGoals §5.1). Thin by design: JSON
 * parsing, idempotency and HTTP status translation only — orchestration
 * lives in BookingService / FlightSchedulingService / CountryProfileService.
 *
 * POST   /bookings — create (202 + Idempotency-Key); status includes
 *                    flightId and failureReason once known
 * POST   /flights — schedule local flight; returns flightId for booking
 * GET    /bookings/{bookingNumber} — status
 * PATCH  /bookings/{bookingNumber} — cancel or changeCabin
 * GET    /flights?origin=&destination=&date=&cabin=&limit=
 * GET    /countries/{iso2} — cached country brief
 */
@RestResource(urlMapping='/skybridge/v1/*')
global with sharing class BookingRestResource {
  private static final String BASE_PATH = '/skybridge/v1/';
  private static final String STATUS_URL_PREFIX = '/services/apexrest/skybridge/v1/bookings/';
  private static final Integer DEFAULT_FLIGHT_LIMIT = 50;
  private static final Integer MAX_FLIGHT_LIMIT = 200;

  @HttpPost
  global static void handlePost() {
    ensureResponse();
    try {
      List<String> segments = pathSegments();
      if (segments.size() == 1 && segments[0] == 'bookings') {
        createBooking();
        return;
      }
      if (segments.size() == 1 && segments[0] == 'flights') {
        createFlight();
        return;
      }
      respondError(
        400,
        'Bad Request',
        'Expected POST /skybridge/v1/bookings or /skybridge/v1/flights.'
      );
    } catch (SeatUnavailableException e) {
      respondError(409, 'Conflict', e);
    } catch (ConflictException e) {
      respondError(409, 'Conflict', e);
    } catch (ValidationException e) {
      respondError(422, 'Unprocessable Entity', e);
    } catch (IntegrationException e) {
      respondError(422, 'Unprocessable Entity', e);
    } catch (DmlException e) {
      if (
        e.getDmlType(0) == StatusCode.DUPLICATE_VALUE &&
        String.isNotBlank(idempotencyKey())
      ) {
        Booking__c existing = new BookingDao()
          .findByIdempotencyKey(idempotencyKey());
        if (existing != null) {
          respond(200, enrichStatus(BookingStatusData.fromRecord(existing)));
          return;
        }
      }
      respondError(500, 'Internal Server Error', e);
    } catch (Exception e) {
      respondError(500, 'Internal Server Error', e);
    }
  }

  private static void createBooking() {
    BookingRequestData request = (BookingRequestData) parseBody(
      BookingRequestData.class
    );
    String key = idempotencyKey();
    if (String.isNotBlank(key)) {
      Booking__c existing = new BookingDao().findByIdempotencyKey(key);
      if (existing != null) {
        respond(200, enrichStatus(BookingStatusData.fromRecord(existing)));
        return;
      }
      request.idempotencyKey = key;
    }

    BookingStatusData status = new BookingService()
      .createPendingBooking(request, 'API');
    RestContext.response.addHeader(
      'X-Correlation-Id',
      String.valueOf(status.bookingId)
    );
    respond(202, statusBody(status));
  }

  private static void createFlight() {
    FlightScheduleRequestData request = (FlightScheduleRequestData) parseBody(
      FlightScheduleRequestData.class
    );
    Id flightId = new FlightSchedulingService()
      .scheduleFlight(
        request.originIata,
        request.destinationIata,
        request.flightNumber,
        request.airlineId,
        request.departure,
        request.baseFare,
        request.seatsTotal
      );
    Flight__c flight = new FlightDao().findById(flightId);
    RestContext.response.addHeader(
      'X-Correlation-Id',
      String.valueOf(flightId)
    );
    respond(
      202,
      new Map<String, Object>{
        'flightId' => flightId,
        'flightNumber' => flight != null ? flight.Flight_Number__c : null,
        'publishStatus' => flight != null
          ? flight.Publish_Status__c
          : 'Pending',
        'status' => flight != null ? flight.Status__c : 'Scheduled',
        'scheduledDeparture' => flight != null
          ? flight.Scheduled_Departure__c
          : request.departure,
        'baseFare' => flight != null ? flight.Base_Fare__c : request.baseFare,
        'statusUrl' => '/services/data/v68.0/sobjects/Flight__c/' + flightId
      }
    );
  }

  @HttpGet
  global static void handleGet() {
    ensureResponse();
    try {
      List<String> segments = pathSegments();
      if (segments.isEmpty()) {
        respondError(
          400,
          'Bad Request',
          'Expected a resource path under /skybridge/v1/.'
        );
        return;
      }
      if (segments[0] == 'bookings') {
        getBooking(segments);
        return;
      }
      if (segments[0] == 'flights') {
        getFlights();
        return;
      }
      if (segments[0] == 'countries') {
        getCountry(segments);
        return;
      }
      respondError(
        400,
        'Bad Request',
        'Unknown resource. Use bookings, flights, or countries.'
      );
    } catch (NotFoundException e) {
      respondError(404, 'Not Found', e);
    } catch (ValidationException e) {
      respondError(422, 'Unprocessable Entity', e);
    } catch (Exception e) {
      respondError(500, 'Internal Server Error', e);
    } finally {
      // Flight search may have issued SondaHub callouts.
      SondaFlightsGateway.flush();
    }
  }

  @HttpPatch
  global static void patchBooking() {
    ensureResponse();
    try {
      List<String> segments = pathSegments();
      if (segments.size() != 2 || segments[0] != 'bookings') {
        respondError(
          400,
          'Bad Request',
          'Expected PATCH /skybridge/v1/bookings/{bookingNumber}.'
        );
        return;
      }
      BookingPatchRequestData patch = (BookingPatchRequestData) parseBody(
        BookingPatchRequestData.class
      );
      if (patch == null || String.isBlank(patch.action)) {
        throw new ValidationException(
          'action is required (cancel or changeCabin).'
        );
      }
      String action = patch.action.trim().toLowerCase();
      BookingModificationResult result;
      if (action == 'cancel') {
        result = new BookingService()
          .cancelBooking(segments[1], idempotencyKey());
      } else if (action == 'changecabin') {
        result = new BookingService()
          .changeCabin(segments[1], patch.cabin, idempotencyKey());
      } else {
        throw new ValidationException('action must be cancel or changeCabin.');
      }
      Integer code = result.asyncAccepted == true ? 202 : 200;
      if (result.status != null && result.status.bookingId != null) {
        RestContext.response.addHeader(
          'X-Correlation-Id',
          String.valueOf(result.status.bookingId)
        );
      }
      respond(code, enrichStatus(result.status));
    } catch (NotFoundException e) {
      respondError(404, 'Not Found', e);
    } catch (SeatUnavailableException e) {
      respondError(409, 'Conflict', e);
    } catch (ConflictException e) {
      respondError(409, 'Conflict', e);
    } catch (ValidationException e) {
      respondError(422, 'Unprocessable Entity', e);
    } catch (DmlException e) {
      if (
        e.getDmlType(0) == StatusCode.DUPLICATE_VALUE &&
        String.isNotBlank(idempotencyKey())
      ) {
        Booking__c existing = new BookingDao()
          .findByModificationIdempotencyKey(idempotencyKey());
        if (existing != null) {
          Boolean asyncPending = String.isNotBlank(
            existing.Pending_Modification__c
          );
          respond(
            asyncPending ? 202 : 200,
            enrichStatus(BookingStatusData.fromRecord(existing))
          );
          return;
        }
      }
      respondError(500, 'Internal Server Error', e);
    } catch (Exception e) {
      respondError(500, 'Internal Server Error', e);
    }
  }

  private static void getBooking(List<String> segments) {
    if (segments.size() != 2) {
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
    respond(200, enrichStatus(BookingStatusData.fromRecord(booking)));
  }

  private static void getCountry(List<String> segments) {
    if (segments.size() != 2 || String.isBlank(segments[1])) {
      throw new ValidationException(
        'Expected GET /skybridge/v1/countries/{iso2}.'
      );
    }
    String iso2 = segments[1].trim();
    if (iso2.length() != 2) {
      throw new ValidationException('iso2 must be a 2-letter country code.');
    }
    CountryData country = new CountryProfileService().getByTerm(iso2);
    if (country == null) {
      respondError(404, 'Not Found', 'No country found for ' + iso2 + '.');
      return;
    }
    respond(200, country);
  }

  private static void getFlights() {
    Map<String, String> params = RestContext.request?.params;
    String origin = params != null ? params.get('origin') : null;
    String destination = params != null ? params.get('destination') : null;
    if (String.isBlank(origin) || String.isBlank(destination)) {
      throw new ValidationException(
        'origin and destination ISO2 query parameters are required.'
      );
    }
    Integer limitSize = parseLimit(params != null ? params.get('limit') : null);
    String dateFilter = params != null ? params.get('date') : null;
    String cabin = params != null ? params.get('cabin') : null;
    if (
      String.isNotBlank(cabin) &&
      !Constants.CABIN_FARE_MULTIPLIERS.containsKey(cabin)
    ) {
      throw new ValidationException(
        'cabin must be one of: ' + String.join(Constants.CABIN_ORDER, ', ')
      );
    }

    RouteFlightsResult route = new FlightSchedulingService()
      .checkFlights(origin.trim(), destination.trim());
    List<FlightData> flights = route.flights != null
      ? route.flights
      : new List<FlightData>();
    List<FlightData> filtered = new List<FlightData>();
    for (FlightData flight : flights) {
      if (!matchesDate(flight, dateFilter)) {
        continue;
      }
      if (!matchesCabin(flight, cabin)) {
        continue;
      }
      filtered.add(flight);
      if (filtered.size() >= limitSize) {
        break;
      }
    }

    respond(
      200,
      new Map<String, Object>{
        'origin' => route.originAirport,
        'destination' => route.destinationAirport,
        'flights' => filtered,
        'airlines' => route.airlines,
        'limit' => limitSize
      }
    );
  }

  private static Integer parseLimit(String raw) {
    if (String.isBlank(raw)) {
      return DEFAULT_FLIGHT_LIMIT;
    }
    Integer parsed;
    try {
      parsed = Integer.valueOf(raw.trim());
    } catch (Exception e) {
      throw new ValidationException('limit must be an integer.');
    }
    if (parsed < 1) {
      throw new ValidationException('limit must be at least 1.');
    }
    return Math.min(parsed, MAX_FLIGHT_LIMIT);
  }

  private static Boolean matchesDate(FlightData flight, String dateFilter) {
    if (String.isBlank(dateFilter)) {
      return true;
    }
    if (flight.scheduledDeparture == null) {
      return false;
    }
    Date day;
    try {
      day = Date.valueOf(dateFilter.trim());
    } catch (Exception e) {
      throw new ValidationException('date must be YYYY-MM-DD.');
    }
    Date departureDay = flight.scheduledDeparture.date();
    return departureDay == day;
  }

  private static Boolean matchesCabin(FlightData flight, String cabin) {
    if (String.isBlank(cabin)) {
      return true;
    }
    // Hub-only rows have no local seat map; pass them through. Local rows
    // need at least one seat available for the shopping list.
    if (flight.recordId == null) {
      return true;
    }
    return flight.seatsAvailable == null || flight.seatsAvailable > 0;
  }

  private static Object parseBody(Type apexType) {
    Blob body = RestContext.request?.requestBody;
    if (body == null || body.size() == 0) {
      throw new ValidationException('A JSON request body is required.');
    }
    try {
      Object parsed = JSON.deserialize(body.toString(), apexType);
      if (parsed == null) {
        throw new ValidationException('A JSON request body is required.');
      }
      return parsed;
    } catch (JSONException e) {
      throw new ValidationException(
        'The request body is not valid JSON for this operation.'
      );
    }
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
    String remainder = uri.substring(base + BASE_PATH.length());
    if (String.isBlank(remainder)) {
      return new List<String>();
    }
    List<String> segments = remainder.split('/');
    for (Integer i = 0; i < segments.size(); i++) {
      segments[i] = EncodingUtil.urlDecode(segments[i], 'UTF-8');
    }
    return segments;
  }

  /**
   * Loads tickets + flightId onto a booking status (for GET and idempotent
   * POST replay). failureReason comes from Booking__c when confirmation failed.
   */
  private static Map<String, Object> enrichStatus(BookingStatusData status) {
    if (status == null || status.bookingId == null) {
      return statusBody(status);
    }
    status.tickets = new List<TicketData>();
    for (
      Ticket__c ticket : new TicketDao()
        .findByBookingIds(new Set<Id>{ status.bookingId })
    ) {
      status.tickets.add(TicketData.fromRecord(ticket));
      if (status.flightId == null) {
        status.flightId = ticket.Flight__c;
      }
    }
    return statusBody(status);
  }

  private static Map<String, Object> statusBody(BookingStatusData status) {
    return new Map<String, Object>{
      'bookingId' => status.bookingId,
      'bookingNumber' => status.bookingNumber,
      'status' => status.status,
      'source' => status.source,
      'totalFare' => status.totalFare,
      'flightId' => status.flightId,
      'failureReason' => status.failureReason,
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
