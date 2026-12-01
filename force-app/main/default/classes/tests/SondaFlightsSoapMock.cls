/**
 * WebServiceMock for SondaFlightsSoapStub: serves canned responses for the
 * operations the gateway uses, can simulate a ServiceFault, and captures the
 * session-token headers for assertions.
 */
@isTest
public class SondaFlightsSoapMock implements WebServiceMock {
  public static final String SESSION_TOKEN = 'session-token-abc';

  public Boolean faultMode = false;
  public Boolean emptyLists = false;
  public String faultXml = '<ServiceFault><code>conflict</code><message>Flight already exists</message></ServiceFault>';
  public String faultOnFlightNumber;
  public String faultOnSeat;
  public Long nextCreatedFlightId = 500;
  public Long fixedCreatedFlightId;
  public Map<String, String> lastInputHeaders;
  public Integer invokeCount = 0;

  public void doInvoke(
    Object stub,
    Object request,
    Map<String, Object> response,
    String endpoint,
    String soapAction,
    String requestName,
    String responseNS,
    String responseName,
    String responseType
  ) {
    invokeCount++;
    SondaFlightsSoapStub soapStub = (SondaFlightsSoapStub) stub;
    this.lastInputHeaders = soapStub.inputHttpHeaders_x;
    if (faultMode) {
      throw new CalloutException(
        'Web service callout failed: SOAP Fault: ' + faultXml
      );
    }

    if (request instanceof SondaFlightsSoapStub.ListAirports_element) {
      if (emptyLists) {
        // Empty <airports/> element: the inner list deserializes as null.
        SondaFlightsSoapStub.ListAirportsResponse_element empty = new SondaFlightsSoapStub.ListAirportsResponse_element();
        empty.airports = new SondaFlightsSoapStub.AirportList();
        response.put('response_x', empty);
        return;
      }
      response.put('response_x', buildAirportsResponse(request));
      return;
    }
    if (request instanceof SondaFlightsSoapStub.ListAirlines_element) {
      response.put('response_x', buildAirlinesResponse());
      return;
    }
    if (request instanceof SondaFlightsSoapStub.ListFlights_element) {
      response.put('response_x', buildFlightsResponse(request));
      return;
    }
    if (request instanceof SondaFlightsSoapStub.CreateFlight_element) {
      String flightNumber = ((SondaFlightsSoapStub.CreateFlight_element) request)
        .flight.number_x;
      if (flightNumber == faultOnFlightNumber) {
        throw new CalloutException(
          'Web service callout failed: SOAP Fault: ' + faultXml
        );
      }
      soapStub.outputHttpHeaders_x = new Map<String, String>{
        'X-Sondahub-Session' => SESSION_TOKEN
      };
      response.put('response_x', buildCreateFlightResponse(request));
      return;
    }
    if (request instanceof SondaFlightsSoapStub.CreateBooking_element) {
      if (faultOnSeat != null) {
        String seat = ((SondaFlightsSoapStub.CreateBooking_element) request)
          .booking.seat;
        if (seat == faultOnSeat) {
          throw new CalloutException(
            'Web service callout failed: SOAP Fault: ' + faultXml
          );
        }
      }
      soapStub.outputHttpHeaders_x = new Map<String, String>{
        'X-Sondahub-Session' => SESSION_TOKEN
      };
      response.put('response_x', buildCreateBookingResponse(request));
      return;
    }
    if (request instanceof SondaFlightsSoapStub.UpdateBooking_element) {
      soapStub.outputHttpHeaders_x = new Map<String, String>{
        'X-Sondahub-Session' => SESSION_TOKEN
      };
      response.put('response_x', buildUpdateBookingResponse(request));
      return;
    }
    throw new CalloutException('Unexpected request: ' + request);
  }

  private static SondaFlightsSoapStub.ListAirportsResponse_element buildAirportsResponse(
    Object request
  ) {
    String iso2 = ((SondaFlightsSoapStub.ListAirports_element) request)
      .filter[0]
      .value;
    String iata = iso2 == 'AR' ? 'EZE' : 'YYZ';
    String name = iso2 == 'AR'
      ? 'Ministro Pistarini International'
      : 'Toronto Pearson International';

    SondaFlightsSoapStub.Airport airport = new SondaFlightsSoapStub.Airport();
    airport.id = iso2 == 'AR' ? 1 : 2;
    airport.iata = iata;
    airport.name = name;
    airport.city = 'Test City';
    airport.country = iso2;
    airport.timezone = 'UTC';
    airport.lat = -34.0;
    airport.lon = -58.0;

    SondaFlightsSoapStub.AirportList wrapper = new SondaFlightsSoapStub.AirportList();
    wrapper.airport = new List<SondaFlightsSoapStub.Airport>{ airport };

    SondaFlightsSoapStub.ListAirportsResponse_element response = new SondaFlightsSoapStub.ListAirportsResponse_element();
    response.airports = wrapper;
    response.page = 1;
    response.limit_x = 50;
    response.total = 1;
    response.pages = 1;
    return response;
  }

  private static SondaFlightsSoapStub.ListAirlinesResponse_element buildAirlinesResponse() {
    SondaFlightsSoapStub.Airline airline = new SondaFlightsSoapStub.Airline();
    airline.id = 7;
    airline.code = 'SB';
    airline.name = 'SkyBridge Air';

    SondaFlightsSoapStub.AirlineList wrapper = new SondaFlightsSoapStub.AirlineList();
    wrapper.airline = new List<SondaFlightsSoapStub.Airline>{ airline };

    SondaFlightsSoapStub.ListAirlinesResponse_element response = new SondaFlightsSoapStub.ListAirlinesResponse_element();
    response.airlines = wrapper;
    response.page = 1;
    response.limit_x = 50;
    response.total = 1;
    response.pages = 1;
    return response;
  }

  private static SondaFlightsSoapStub.ListFlightsResponse_element buildFlightsResponse(
    Object request
  ) {
    SondaFlightsSoapStub.ListFlights_element listRequest = (SondaFlightsSoapStub.ListFlights_element) request;
    String origin = listRequest.filter[0].value;
    String destination = listRequest.filter[1].value;

    SondaFlightsSoapStub.Flight flight = new SondaFlightsSoapStub.Flight();
    flight.id = 101;
    flight.number_x = 'SB1001';
    flight.airline_id = 7;
    flight.origin = origin;
    flight.destination = destination;
    flight.scheduled_departure = System.now().addDays(2);
    flight.scheduled_arrival = System.now().addDays(2).addHours(2);
    flight.status = 'scheduled';
    flight.gate = 'A1';
    flight.seats_total = 180;
    flight.seats_available = 42;
    flight.base_fare = 450.0;

    SondaFlightsSoapStub.FlightList wrapper = new SondaFlightsSoapStub.FlightList();
    wrapper.flight = new List<SondaFlightsSoapStub.Flight>{ flight };

    SondaFlightsSoapStub.ListFlightsResponse_element response = new SondaFlightsSoapStub.ListFlightsResponse_element();
    response.flights = wrapper;
    response.page = 1;
    response.limit_x = 50;
    response.total = 1;
    response.pages = 1;
    return response;
  }

  private SondaFlightsSoapStub.CreateFlightResponse_element buildCreateFlightResponse(
    Object request
  ) {
    SondaFlightsSoapStub.Flight requestFlight = ((SondaFlightsSoapStub.CreateFlight_element) request)
      .flight;
    SondaFlightsSoapStub.Flight flight = new SondaFlightsSoapStub.Flight();
    flight.id = fixedCreatedFlightId != null
      ? fixedCreatedFlightId
      : nextCreatedFlightId++;
    flight.number_x = requestFlight.number_x;
    flight.airline_id = requestFlight.airline_id;
    flight.origin = requestFlight.origin;
    flight.destination = requestFlight.destination;
    flight.scheduled_departure = requestFlight.scheduled_departure;
    flight.status = 'scheduled';

    SondaFlightsSoapStub.CreateFlightResponse_element response = new SondaFlightsSoapStub.CreateFlightResponse_element();
    response.flight = flight;
    return response;
  }

  private static SondaFlightsSoapStub.CreateBookingResponse_element buildCreateBookingResponse(
    Object request
  ) {
    SondaFlightsSoapStub.Booking requestBooking = ((SondaFlightsSoapStub.CreateBooking_element) request)
      .booking;
    SondaFlightsSoapStub.Booking booking = new SondaFlightsSoapStub.Booking();
    booking.id = 9001;
    booking.flight_id = requestBooking.flight_id;
    booking.passenger = requestBooking.passenger;
    booking.cabin = requestBooking.cabin;
    booking.seat = requestBooking.seat;
    booking.bags = requestBooking.bags;
    booking.fare = requestBooking.fare;
    booking.locator = 'A1B2C3';
    booking.status = 'confirmed';

    SondaFlightsSoapStub.CreateBookingResponse_element response = new SondaFlightsSoapStub.CreateBookingResponse_element();
    response.booking = booking;
    return response;
  }

  private static SondaFlightsSoapStub.UpdateBookingResponse_element buildUpdateBookingResponse(
    Object request
  ) {
    SondaFlightsSoapStub.Booking requestBooking = ((SondaFlightsSoapStub.UpdateBooking_element) request)
      .booking;
    SondaFlightsSoapStub.Booking booking = new SondaFlightsSoapStub.Booking();
    booking.id = requestBooking.id != null ? requestBooking.id : 9001;
    booking.flight_id = requestBooking.flight_id;
    booking.passenger = requestBooking.passenger;
    booking.cabin = requestBooking.cabin;
    booking.seat = requestBooking.seat;
    booking.bags = requestBooking.bags;
    booking.fare = requestBooking.fare;
    booking.locator = requestBooking.locator != null
      ? requestBooking.locator
      : 'A1B2C3';
    booking.status = requestBooking.status != null
      ? requestBooking.status
      : 'confirmed';

    SondaFlightsSoapStub.UpdateBookingResponse_element response = new SondaFlightsSoapStub.UpdateBookingResponse_element();
    response.booking = booking;
    return response;
  }
}
