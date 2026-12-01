/**
 * Gateway over the SondaHub Flights SOAP service (see SondaFlightsSoapStub).
 * Owns endpoint configuration, the session-token round trip, SOAP fault
 * translation and Integration_Log__c audit rows with masked payloads.
 * This is the only class that touches the SOAP stub.
 */
public inherited sharing class SondaFlightsGateway implements IFlightSoapGateway {
  private static final String ENDPOINT = 'callout:SondaHub_NC/soap/flights';
  private static final String SESSION_HEADER = 'X-Sondahub-Session';
  private static final String PROVIDER = SessionTokenStore.PROVIDER_SONDAHUB;

  private final SessionTokenStore tokenStore;

  public SondaFlightsGateway() {
    this(new SessionTokenStore());
  }

  @TestVisible
  private SondaFlightsGateway(SessionTokenStore tokenStore) {
    this.tokenStore = tokenStore;
  }

  public List<AirportData> listAirports(String countryIso2) {
    SondaFlightsSoapStub.ListAirports_element request = new SondaFlightsSoapStub.ListAirports_element();
    SondaFlightsSoapStub.Filter byCountry = new SondaFlightsSoapStub.Filter();
    byCountry.field = 'country';
    byCountry.value = countryIso2;
    request.filter = new List<SondaFlightsSoapStub.Filter>{ byCountry };

    String correlationId = newCorrelationId();
    SondaFlightsSoapStub.ListAirportsResponse_element response = (SondaFlightsSoapStub.ListAirportsResponse_element) call(
      'ListAirports',
      newStub(),
      request,
      SondaFlightsSoapStub.ListAirportsResponse_element.class,
      serializeRequest(request.filter),
      correlationId,
      false
    );

    List<AirportData> results = new List<AirportData>();
    if (
      response != null &&
      response.airports != null &&
      response.airports.airport != null
    ) {
      for (SondaFlightsSoapStub.Airport airport : response.airports.airport) {
        results.add(toAirportData(airport));
      }
    }
    return results;
  }

  public List<AirlineData> listAirlines() {
    SondaFlightsSoapStub.ListAirlines_element request = new SondaFlightsSoapStub.ListAirlines_element();

    String correlationId = newCorrelationId();
    SondaFlightsSoapStub.ListAirlinesResponse_element response = (SondaFlightsSoapStub.ListAirlinesResponse_element) call(
      'ListAirlines',
      newStub(),
      request,
      SondaFlightsSoapStub.ListAirlinesResponse_element.class,
      '{}',
      correlationId,
      false
    );

    List<AirlineData> results = new List<AirlineData>();
    if (
      response != null &&
      response.airlines != null &&
      response.airlines.airline != null
    ) {
      for (SondaFlightsSoapStub.Airline airline : response.airlines.airline) {
        results.add(toAirlineData(airline));
      }
    }
    return results;
  }

  public List<FlightData> listFlights(
    String originIata,
    String destinationIata
  ) {
    SondaFlightsSoapStub.ListFlights_element request = new SondaFlightsSoapStub.ListFlights_element();
    SondaFlightsSoapStub.Filter byOrigin = new SondaFlightsSoapStub.Filter();
    byOrigin.field = 'origin';
    byOrigin.value = originIata;
    SondaFlightsSoapStub.Filter byDestination = new SondaFlightsSoapStub.Filter();
    byDestination.field = 'destination';
    byDestination.value = destinationIata;
    request.filter = new List<SondaFlightsSoapStub.Filter>{
      byOrigin,
      byDestination
    };

    String correlationId = newCorrelationId();
    SondaFlightsSoapStub.ListFlightsResponse_element response = (SondaFlightsSoapStub.ListFlightsResponse_element) call(
      'ListFlights',
      newStub(),
      request,
      SondaFlightsSoapStub.ListFlightsResponse_element.class,
      serializeRequest(request.filter),
      correlationId,
      false
    );

    List<FlightData> results = new List<FlightData>();
    if (
      response != null &&
      response.flights != null &&
      response.flights.flight != null
    ) {
      for (SondaFlightsSoapStub.Flight flight : response.flights.flight) {
        results.add(toFlightData(flight));
      }
    }
    return results;
  }

  public FlightData createFlight(FlightData draft) {
    SondaFlightsSoapStub.CreateFlight_element request = new SondaFlightsSoapStub.CreateFlight_element();
    request.flight = toStubFlight(draft);

    String correlationId = newCorrelationId();
    SondaFlightsSoapStub.CreateFlightResponse_element response = (SondaFlightsSoapStub.CreateFlightResponse_element) call(
      'CreateFlight',
      newStub(),
      request,
      SondaFlightsSoapStub.CreateFlightResponse_element.class,
      JSON.serialize(draft),
      correlationId,
      true
    );

    if (response == null || response.flight == null) {
      throw new IntegrationException(
        'SondaHub CreateFlight returned an empty response.'
      );
    }
    return toFlightData(response.flight);
  }

  public BookingData createBooking(BookingData draft) {
    SondaFlightsSoapStub.CreateBooking_element request = new SondaFlightsSoapStub.CreateBooking_element();
    request.booking = toStubBooking(draft);

    String correlationId = newCorrelationId();
    SondaFlightsSoapStub.CreateBookingResponse_element response = (SondaFlightsSoapStub.CreateBookingResponse_element) call(
      'CreateBooking',
      newStub(),
      request,
      SondaFlightsSoapStub.CreateBookingResponse_element.class,
      JSON.serialize(draft),
      correlationId,
      true
    );

    if (response == null || response.booking == null) {
      throw new IntegrationException(
        'SondaHub CreateBooking returned an empty response.'
      );
    }
    return toBookingData(response.booking);
  }

  public BookingData updateBooking(BookingData draft) {
    SondaFlightsSoapStub.UpdateBooking_element request = new SondaFlightsSoapStub.UpdateBooking_element();
    request.booking = toStubBooking(draft);

    String correlationId = newCorrelationId();
    SondaFlightsSoapStub.UpdateBookingResponse_element response = (SondaFlightsSoapStub.UpdateBookingResponse_element) call(
      'UpdateBooking',
      newStub(),
      request,
      SondaFlightsSoapStub.UpdateBookingResponse_element.class,
      JSON.serialize(draft),
      correlationId,
      true
    );

    if (response == null || response.booking == null) {
      throw new IntegrationException(
        'SondaHub UpdateBooking returned an empty response.'
      );
    }
    return toBookingData(response.booking);
  }

  /**
   * Wraps WebServiceCallout.invoke with fault translation, session-token
   * handling and audit logging. The stub instance is passed in so tests can
   * substitute a mock.
   */
  private Object call(
    String operation,
    SondaFlightsSoapStub stub,
    Object request,
    Type responseType,
    String requestPayload,
    String correlationId,
    Boolean isWrite
  ) {
    Object response;
    String faultCode;
    try {
      if (isWrite) {
        attachSessionToken(stub);
      }
      response = invoke(operation, stub, request, responseType);
      if (isWrite) {
        captureSessionToken(stub);
      }
    } catch (CalloutException e) {
      faultCode = parseFaultCode(e.getMessage());
      logCall(
        operation,
        correlationId,
        Masker.maskToken(requestPayload, currentToken()),
        Masker.maskToken(e.getMessage(), currentToken()),
        'Failed',
        faultCode
      );
      // The fault log stays buffered: flushing here would be DML between
      // callouts and block the next call in a batch loop. Callers flush in
      // their finally block.
      throw new IntegrationException(
        'SondaHub ' +
          operation +
          ' failed' +
          (String.isBlank(faultCode) ? '' : ' (' + faultCode + ')') +
          ': ' +
          parseFaultMessage(e.getMessage())
      );
    }

    String responsePayload = JSON.serialize(response);
    logCall(
      operation,
      correlationId,
      Masker.maskToken(requestPayload, currentToken()),
      Masker.maskToken(responsePayload, currentToken()),
      'Success',
      null
    );
    return response;
  }

  @TestVisible
  private Object invoke(
    String operation,
    SondaFlightsSoapStub stub,
    Object request,
    Type responseType
  ) {
    // One branch per operation; the invoke metadata mirrors the generated
    // stub methods, centralized here so session/log handling has one path.
    if (operation == 'ListAirports') {
      return stub.ListAirports(
        (SondaFlightsSoapStub.ListAirports_element) request
      );
    }
    if (operation == 'ListAirlines') {
      return stub.ListAirlines(
        (SondaFlightsSoapStub.ListAirlines_element) request
      );
    }
    if (operation == 'ListFlights') {
      return stub.ListFlights(
        (SondaFlightsSoapStub.ListFlights_element) request
      );
    }
    if (operation == 'CreateFlight') {
      return stub.CreateFlight(
        (SondaFlightsSoapStub.CreateFlight_element) request
      );
    }
    if (operation == 'CreateBooking') {
      return stub.CreateBooking(
        (SondaFlightsSoapStub.CreateBooking_element) request
      );
    }
    if (operation == 'UpdateBooking') {
      return stub.UpdateBooking(
        (SondaFlightsSoapStub.UpdateBooking_element) request
      );
    }
    throw new IntegrationException('Unknown operation: ' + operation);
  }

  /**
   * Newest session token seen in this transaction. Kept in memory (not
   * written to Integration_Session__c) because a DML between callouts would
   * block the next callout in a batch loop; flush() persists it at the end.
   * Each write in the same transaction chains the newest token in memory.
   */
  private static String latestToken;

  private void attachSessionToken(SondaFlightsSoapStub stub) {
    String token = currentToken();
    if (String.isNotBlank(token)) {
      stub.inputHttpHeaders_x = new Map<String, String>{
        SESSION_HEADER => token
      };
    }
  }

  private void captureSessionToken(SondaFlightsSoapStub stub) {
    if (stub.outputHttpHeaders_x != null) {
      String token = stub.outputHttpHeaders_x.get(SESSION_HEADER);
      if (String.isNotBlank(token)) {
        latestToken = token;
      }
    }
  }

  private String currentToken() {
    return String.isNotBlank(latestToken)
      ? latestToken
      : tokenStore.getToken(PROVIDER);
  }

  private SondaFlightsSoapStub newStub() {
    SondaFlightsSoapStub stub = new SondaFlightsSoapStub();
    stub.endpoint_x = ENDPOINT;
    stub.timeout_x = 20000;
    return stub;
  }

  private static String newCorrelationId() {
    return EncodingUtil.convertToHex(Crypto.generateAesKey(128));
  }

  private static String serializeRequest(
    List<SondaFlightsSoapStub.Filter> filters
  ) {
    List<Map<String, String>> view = new List<Map<String, String>>();
    for (SondaFlightsSoapStub.Filter filter : filters) {
      view.add(
        new Map<String, String>{
          'field' => filter.field,
          'value' => filter.value
        }
      );
    }
    return JSON.serialize(view);
  }

  /**
   * SOAP faults surface as CalloutException with limited structure; extract
   * the declared ServiceFault fields defensively (ProjectGoals §12).
   */
  @TestVisible
  private static String parseFaultCode(String exceptionMessage) {
    return parseFaultField(exceptionMessage, 'code');
  }

  @TestVisible
  private static String parseFaultMessage(String exceptionMessage) {
    String parsed = parseFaultField(exceptionMessage, 'message');
    if (String.isNotBlank(parsed)) {
      return parsed;
    }
    // Fault detail absent: fall back to the raw faultstring content.
    Integer start = exceptionMessage != null
      ? exceptionMessage.indexOf('Fault:')
      : -1;
    if (start > -1) {
      return exceptionMessage.substring(start + 6).abbreviate(1000);
    }
    return exceptionMessage != null
      ? exceptionMessage.abbreviate(1000)
      : 'Unknown SOAP fault';
  }

  private static String parseFaultField(String exceptionMessage, String field) {
    if (String.isBlank(exceptionMessage)) {
      return null;
    }
    Pattern pattern = Pattern.compile(
      '<(?:\\w+:)?' + field + '>([^<]*)</(?:\\w+:)?' + field + '>'
    );
    Matcher matcher = pattern.matcher(exceptionMessage);
    return matcher.find() ? matcher.group(1) : null;
  }

  /**
   * Audit rows are buffered, not inserted per call: inserting after a callout
   * would leave uncommitted work pending and block the next callout in the
   * same transaction (the platform rejects callouts with pending DML). The
   * transaction boundary (controller or queueable) calls flush() once all
   * callouts are done — including after a fault, so fault logs are never lost.
   * The buffer is static, so it lives exactly one transaction.
   */
  private static List<Integration_Log__c> pendingLogs = new List<Integration_Log__c>();

  private void logCall(
    String operation,
    String correlationId,
    String requestPayload,
    String responsePayload,
    String status,
    String faultCode
  ) {
    pendingLogs.add(
      new Integration_Log__c(
        Direction__c = 'Outbound',
        Pattern__c = 'RequestReply',
        Endpoint__c = ENDPOINT,
        Operation__c = operation,
        Status__c = status,
        Occurred_At__c = Datetime.now(),
        Correlation_Id__c = correlationId,
        Request_Payload__c = requestPayload?.abbreviate(32768),
        Response_Payload__c = responsePayload?.abbreviate(32768),
        Fault_Code__c = faultCode
      )
    );
  }

  /**
   * Persists the transaction's integration side effects: the buffered audit
   * rows and the newest session token. Called once by the transaction
   * boundary (controller or queueable) after all callouts are done — a DML
   * any earlier would block subsequent callouts. System mode: integration
   * telemetry, not user data.
   */
  public static void flush() {
    if (String.isNotBlank(latestToken)) {
      new SessionTokenStore()
        .saveToken(SessionTokenStore.PROVIDER_SONDAHUB, latestToken);
      latestToken = null;
    }
    if (pendingLogs.isEmpty()) {
      return;
    }
    Database.insert(pendingLogs, AccessLevel.SYSTEM_MODE);
    pendingLogs.clear();
  }

  private static AirportData toAirportData(SondaFlightsSoapStub.Airport src) {
    AirportData data = new AirportData();
    data.externalId = src.id != null ? String.valueOf(src.id) : null;
    data.iata = src.iata;
    data.name = src.name;
    data.city = src.city;
    data.countryIso2 = src.country;
    data.timezone = src.timezone;
    data.latitude = src.lat != null ? Decimal.valueOf(src.lat) : null;
    data.longitude = src.lon != null ? Decimal.valueOf(src.lon) : null;
    return data;
  }

  private static AirlineData toAirlineData(SondaFlightsSoapStub.Airline src) {
    AirlineData data = new AirlineData();
    data.externalId = src.id != null ? String.valueOf(src.id) : null;
    data.code = src.code;
    data.name = src.name;
    data.alliance = src.alliance;
    return data;
  }

  private static FlightData toFlightData(SondaFlightsSoapStub.Flight src) {
    FlightData data = new FlightData();
    data.externalId = src.id != null ? String.valueOf(src.id) : null;
    data.flightNumber = src.number_x;
    data.airlineId = src.airline_id != null
      ? String.valueOf(src.airline_id)
      : null;
    data.originIata = src.origin;
    data.destinationIata = src.destination;
    data.scheduledDeparture = src.scheduled_departure;
    data.scheduledArrival = src.scheduled_arrival;
    data.status = src.status;
    data.gate = src.gate;
    data.terminal = src.terminal;
    data.aircraft = src.aircraft;
    data.seatsTotal = src.seats_total != null
      ? src.seats_total.intValue()
      : null;
    data.seatsAvailable = src.seats_available != null
      ? src.seats_available.intValue()
      : null;
    data.baseFare = src.base_fare != null
      ? Decimal.valueOf(src.base_fare)
      : null;
    return data;
  }

  private static SondaFlightsSoapStub.Flight toStubFlight(FlightData src) {
    SondaFlightsSoapStub.Flight flight = new SondaFlightsSoapStub.Flight();
    flight.number_x = src.flightNumber;
    flight.airline_id = String.isNotBlank(src.airlineId)
      ? Long.valueOf(src.airlineId)
      : null;
    flight.origin = src.originIata;
    flight.destination = src.destinationIata;
    flight.scheduled_departure = src.scheduledDeparture;
    flight.scheduled_arrival = src.scheduledArrival;
    flight.status = src.status;
    if (src.seatsTotal != null) {
      flight.seats_total = src.seatsTotal;
    }
    flight.base_fare = src.baseFare != null ? src.baseFare.doubleValue() : null;
    return flight;
  }

  private static BookingData toBookingData(SondaFlightsSoapStub.Booking src) {
    BookingData data = new BookingData();
    data.externalId = src.id != null ? String.valueOf(src.id) : null;
    data.sondaFlightId = src.flight_id != null
      ? String.valueOf(src.flight_id)
      : null;
    data.cabin = Constants.cabinFromSonda(src.cabin);
    data.seat = src.seat;
    data.bags = src.bags != null ? src.bags.intValue() : null;
    data.fare = src.fare != null ? Decimal.valueOf(src.fare) : null;
    data.locator = src.locator;
    data.status = src.status;
    return data;
  }

  /**
   * The passenger travels as JSON text inside the SOAP string field, per the
   * upstream contract (ProjectGoals §5.3). Cabins are Economy / Business /
   * First only — the hub's `premium` cabin is never sent (§5.6).
   */
  private static SondaFlightsSoapStub.Booking toStubBooking(BookingData src) {
    SondaFlightsSoapStub.Booking booking = new SondaFlightsSoapStub.Booking();
    if (String.isNotBlank(src.externalId) && src.externalId.isNumeric()) {
      booking.id = Long.valueOf(src.externalId);
    }
    booking.flight_id = String.isNotBlank(src.sondaFlightId)
      ? Long.valueOf(src.sondaFlightId)
      : null;
    if (String.isNotBlank(src.firstName) || String.isNotBlank(src.lastName)) {
      booking.passenger = JSON.serialize(
        new Map<String, String>{
          'first_name' => src.firstName,
          'last_name' => src.lastName
        }
      );
    }
    booking.cabin = Constants.cabinToSonda(src.cabin);
    booking.seat = src.seat;
    if (src.bags != null) {
      booking.bags = src.bags;
    }
    booking.fare = src.fare != null ? src.fare.doubleValue() : null;
    booking.status = src.status;
    return booking;
  }
}
