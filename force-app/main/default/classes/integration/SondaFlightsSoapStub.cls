/**
 * SOAP stub for the SondaHub Flights service
 * (https://api.sondahub.com/soap/flights?wsdl, target namespace
 * https://sondahub.com/soap/flights).
 *
 * Authored by hand in the exact conventions of a WSDL2Apex-generated stub
 * (element classes, `*_type_info` field metadata, WebServiceCallout.invoke)
 * for the operations SkyBridge consumes: ListAirports, ListAirlines,
 * ListFlights, CreateFlight, CreateBooking and UpdateBooking. It can be replaced by the
 * output of
 * Setup → Apex Classes → Generate from WSDL at any time; SondaFlightsGateway
 * is the only consumer, so only that class would need re-checking.
 *
 * The SondaHub session token travels in the `X-Sondahub-Session` HTTP header
 * (the WSDL does not bind a SOAP header), which is why the stub exposes the
 * standard inputHttpHeaders_x / outputHttpHeaders_x maps.
 */
public class SondaFlightsSoapStub {
  public String endpoint_x = 'https://api.sondahub.com/soap/flights';
  public Map<String, String> inputHttpHeaders_x;
  public Map<String, String> outputHttpHeaders_x;
  public String clientCertName_x;
  public Integer timeout_x;

  private String[] ns_map_type_info = new List<String>{
    'tns',
    'https://sondahub.com/soap/flights'
  };

  public class Filter {
    public String field;
    public String value;
    private String[] field_type_info = new List<String>{
      'field',
      'https://sondahub.com/soap/flights',
      null,
      '1',
      '1',
      'false'
    };
    private String[] value_type_info = new List<String>{
      'value',
      'https://sondahub.com/soap/flights',
      null,
      '1',
      '1',
      'true'
    };
    private String[] apex_schema_type_info = new List<String>{
      'https://sondahub.com/soap/flights',
      'true',
      'false'
    };
    private String[] field_order_type_info = new List<String>{
      'field',
      'value'
    };
  }

  public class FieldError {
    public String field;
    public String message;
    private String[] field_type_info = new List<String>{
      'field',
      'https://sondahub.com/soap/flights',
      null,
      '1',
      '1',
      'false'
    };
    private String[] message_type_info = new List<String>{
      'message',
      'https://sondahub.com/soap/flights',
      null,
      '1',
      '1',
      'false'
    };
    private String[] apex_schema_type_info = new List<String>{
      'https://sondahub.com/soap/flights',
      'true',
      'false'
    };
    private String[] field_order_type_info = new List<String>{
      'field',
      'message'
    };
  }

  public class ServiceFault {
    public String code;
    public String message;
    public SondaFlightsSoapStub.FieldError[] error;
    private String[] code_type_info = new List<String>{
      'code',
      'https://sondahub.com/soap/flights',
      null,
      '1',
      '1',
      'false'
    };
    private String[] message_type_info = new List<String>{
      'message',
      'https://sondahub.com/soap/flights',
      null,
      '1',
      '1',
      'false'
    };
    private String[] error_type_info = new List<String>{
      'error',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '-1',
      'false'
    };
    private String[] apex_schema_type_info = new List<String>{
      'https://sondahub.com/soap/flights',
      'true',
      'false'
    };
    private String[] field_order_type_info = new List<String>{
      'code',
      'message',
      'error'
    };
  }

  public class Airport {
    public Long id;
    public Datetime created_at;
    public Datetime updated_at;
    public String iata;
    public String name;
    public String city;
    public String country;
    public String timezone;
    public Double lat;
    public Double lon;
    public Long terminals;
    private String[] id_type_info = new List<String>{
      'id',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'false'
    };
    private String[] created_at_type_info = new List<String>{
      'created_at',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] updated_at_type_info = new List<String>{
      'updated_at',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] iata_type_info = new List<String>{
      'iata',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] name_type_info = new List<String>{
      'name',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] city_type_info = new List<String>{
      'city',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] country_type_info = new List<String>{
      'country',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] timezone_type_info = new List<String>{
      'timezone',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] lat_type_info = new List<String>{
      'lat',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] lon_type_info = new List<String>{
      'lon',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] terminals_type_info = new List<String>{
      'terminals',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] apex_schema_type_info = new List<String>{
      'https://sondahub.com/soap/flights',
      'true',
      'false'
    };
    private String[] field_order_type_info = new List<String>{
      'id',
      'created_at',
      'updated_at',
      'iata',
      'name',
      'city',
      'country',
      'timezone',
      'lat',
      'lon',
      'terminals'
    };
  }

  public class AirportList {
    public SondaFlightsSoapStub.Airport[] airport;
    private String[] airport_type_info = new List<String>{
      'airport',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '-1',
      'false'
    };
    private String[] apex_schema_type_info = new List<String>{
      'https://sondahub.com/soap/flights',
      'true',
      'false'
    };
    private String[] field_order_type_info = new List<String>{ 'airport' };
  }

  public class Airline {
    public Long id;
    public Datetime created_at;
    public Datetime updated_at;
    public String code;
    public String name;
    public String alliance;
    public Long fleet_size;
    private String[] id_type_info = new List<String>{
      'id',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'false'
    };
    private String[] created_at_type_info = new List<String>{
      'created_at',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] updated_at_type_info = new List<String>{
      'updated_at',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] code_type_info = new List<String>{
      'code',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] name_type_info = new List<String>{
      'name',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] alliance_type_info = new List<String>{
      'alliance',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] fleet_size_type_info = new List<String>{
      'fleet_size',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] apex_schema_type_info = new List<String>{
      'https://sondahub.com/soap/flights',
      'true',
      'false'
    };
    private String[] field_order_type_info = new List<String>{
      'id',
      'created_at',
      'updated_at',
      'code',
      'name',
      'alliance',
      'fleet_size'
    };
  }

  public class AirlineList {
    public SondaFlightsSoapStub.Airline[] airline;
    private String[] airline_type_info = new List<String>{
      'airline',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '-1',
      'false'
    };
    private String[] apex_schema_type_info = new List<String>{
      'https://sondahub.com/soap/flights',
      'true',
      'false'
    };
    private String[] field_order_type_info = new List<String>{ 'airline' };
  }

  public class Flight {
    public Long id;
    public Datetime created_at;
    public Datetime updated_at;
    public String number_x;
    public Long airline_id;
    public String origin;
    public String destination;
    public Long origin_airport_id;
    public Long destination_airport_id;
    public Date departure_date;
    public Datetime scheduled_departure;
    public Datetime scheduled_arrival;
    public Datetime estimated_departure;
    public Datetime actual_departure;
    public String status;
    public Long delay_minutes;
    public String gate;
    public String terminal;
    public String aircraft;
    public Long duration_minutes;
    public Long distance_km;
    public Long seats_total;
    public Long seats_available;
    public Double base_fare;
    private String[] id_type_info = new List<String>{
      'id',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'false'
    };
    private String[] created_at_type_info = new List<String>{
      'created_at',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] updated_at_type_info = new List<String>{
      'updated_at',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] number_x_type_info = new List<String>{
      'number',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] airline_id_type_info = new List<String>{
      'airline_id',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] origin_type_info = new List<String>{
      'origin',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] destination_type_info = new List<String>{
      'destination',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] origin_airport_id_type_info = new List<String>{
      'origin_airport_id',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] destination_airport_id_type_info = new List<String>{
      'destination_airport_id',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] departure_date_type_info = new List<String>{
      'departure_date',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] scheduled_departure_type_info = new List<String>{
      'scheduled_departure',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] scheduled_arrival_type_info = new List<String>{
      'scheduled_arrival',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] estimated_departure_type_info = new List<String>{
      'estimated_departure',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] actual_departure_type_info = new List<String>{
      'actual_departure',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] status_type_info = new List<String>{
      'status',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] delay_minutes_type_info = new List<String>{
      'delay_minutes',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] gate_type_info = new List<String>{
      'gate',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] terminal_type_info = new List<String>{
      'terminal',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] aircraft_type_info = new List<String>{
      'aircraft',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] duration_minutes_type_info = new List<String>{
      'duration_minutes',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] distance_km_type_info = new List<String>{
      'distance_km',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] seats_total_type_info = new List<String>{
      'seats_total',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] seats_available_type_info = new List<String>{
      'seats_available',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] base_fare_type_info = new List<String>{
      'base_fare',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] apex_schema_type_info = new List<String>{
      'https://sondahub.com/soap/flights',
      'true',
      'false'
    };
    private String[] field_order_type_info = new List<String>{
      'id',
      'created_at',
      'updated_at',
      'number_x',
      'airline_id',
      'origin',
      'destination',
      'origin_airport_id',
      'destination_airport_id',
      'departure_date',
      'scheduled_departure',
      'scheduled_arrival',
      'estimated_departure',
      'actual_departure',
      'status',
      'delay_minutes',
      'gate',
      'terminal',
      'aircraft',
      'duration_minutes',
      'distance_km',
      'seats_total',
      'seats_available',
      'base_fare'
    };
  }

  public class FlightList {
    public SondaFlightsSoapStub.Flight[] flight;
    private String[] flight_type_info = new List<String>{
      'flight',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '-1',
      'false'
    };
    private String[] apex_schema_type_info = new List<String>{
      'https://sondahub.com/soap/flights',
      'true',
      'false'
    };
    private String[] field_order_type_info = new List<String>{ 'flight' };
  }

  public class ListAirports_element {
    public Integer page;
    public Integer limit_x;
    public String sort_x;
    public String q;
    public SondaFlightsSoapStub.Filter[] filter;
    private String[] page_type_info = new List<String>{
      'page',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'false'
    };
    private String[] limit_x_type_info = new List<String>{
      'limit',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'false'
    };
    private String[] sort_x_type_info = new List<String>{
      'sort',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'false'
    };
    private String[] q_type_info = new List<String>{
      'q',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'false'
    };
    private String[] filter_type_info = new List<String>{
      'filter',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '-1',
      'false'
    };
    private String[] apex_schema_type_info = new List<String>{
      'https://sondahub.com/soap/flights',
      'true',
      'false'
    };
    private String[] field_order_type_info = new List<String>{
      'page',
      'limit_x',
      'sort_x',
      'q',
      'filter'
    };
  }

  public class ListAirportsResponse_element {
    public SondaFlightsSoapStub.AirportList airports;
    public Integer page;
    public Integer limit_x;
    public Integer total;
    public Integer pages;
    private String[] airports_type_info = new List<String>{
      'airports',
      'https://sondahub.com/soap/flights',
      null,
      '1',
      '1',
      'false'
    };
    private String[] page_type_info = new List<String>{
      'page',
      'https://sondahub.com/soap/flights',
      null,
      '1',
      '1',
      'false'
    };
    private String[] limit_x_type_info = new List<String>{
      'limit',
      'https://sondahub.com/soap/flights',
      null,
      '1',
      '1',
      'false'
    };
    private String[] total_type_info = new List<String>{
      'total',
      'https://sondahub.com/soap/flights',
      null,
      '1',
      '1',
      'false'
    };
    private String[] pages_type_info = new List<String>{
      'pages',
      'https://sondahub.com/soap/flights',
      null,
      '1',
      '1',
      'false'
    };
    private String[] apex_schema_type_info = new List<String>{
      'https://sondahub.com/soap/flights',
      'true',
      'false'
    };
    private String[] field_order_type_info = new List<String>{
      'airports',
      'page',
      'limit_x',
      'total',
      'pages'
    };
  }

  public class ListAirlines_element {
    public Integer page;
    public Integer limit_x;
    public String sort_x;
    public String q;
    public SondaFlightsSoapStub.Filter[] filter;
    private String[] page_type_info = new List<String>{
      'page',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'false'
    };
    private String[] limit_x_type_info = new List<String>{
      'limit',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'false'
    };
    private String[] sort_x_type_info = new List<String>{
      'sort',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'false'
    };
    private String[] q_type_info = new List<String>{
      'q',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'false'
    };
    private String[] filter_type_info = new List<String>{
      'filter',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '-1',
      'false'
    };
    private String[] apex_schema_type_info = new List<String>{
      'https://sondahub.com/soap/flights',
      'true',
      'false'
    };
    private String[] field_order_type_info = new List<String>{
      'page',
      'limit_x',
      'sort_x',
      'q',
      'filter'
    };
  }

  public class ListAirlinesResponse_element {
    public SondaFlightsSoapStub.AirlineList airlines;
    public Integer page;
    public Integer limit_x;
    public Integer total;
    public Integer pages;
    private String[] airlines_type_info = new List<String>{
      'airlines',
      'https://sondahub.com/soap/flights',
      null,
      '1',
      '1',
      'false'
    };
    private String[] page_type_info = new List<String>{
      'page',
      'https://sondahub.com/soap/flights',
      null,
      '1',
      '1',
      'false'
    };
    private String[] limit_x_type_info = new List<String>{
      'limit',
      'https://sondahub.com/soap/flights',
      null,
      '1',
      '1',
      'false'
    };
    private String[] total_type_info = new List<String>{
      'total',
      'https://sondahub.com/soap/flights',
      null,
      '1',
      '1',
      'false'
    };
    private String[] pages_type_info = new List<String>{
      'pages',
      'https://sondahub.com/soap/flights',
      null,
      '1',
      '1',
      'false'
    };
    private String[] apex_schema_type_info = new List<String>{
      'https://sondahub.com/soap/flights',
      'true',
      'false'
    };
    private String[] field_order_type_info = new List<String>{
      'airlines',
      'page',
      'limit_x',
      'total',
      'pages'
    };
  }

  public class ListFlights_element {
    public Integer page;
    public Integer limit_x;
    public String sort_x;
    public String q;
    public SondaFlightsSoapStub.Filter[] filter;
    private String[] page_type_info = new List<String>{
      'page',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'false'
    };
    private String[] limit_x_type_info = new List<String>{
      'limit',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'false'
    };
    private String[] sort_x_type_info = new List<String>{
      'sort',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'false'
    };
    private String[] q_type_info = new List<String>{
      'q',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'false'
    };
    private String[] filter_type_info = new List<String>{
      'filter',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '-1',
      'false'
    };
    private String[] apex_schema_type_info = new List<String>{
      'https://sondahub.com/soap/flights',
      'true',
      'false'
    };
    private String[] field_order_type_info = new List<String>{
      'page',
      'limit_x',
      'sort_x',
      'q',
      'filter'
    };
  }

  public class ListFlightsResponse_element {
    public SondaFlightsSoapStub.FlightList flights;
    public Integer page;
    public Integer limit_x;
    public Integer total;
    public Integer pages;
    private String[] flights_type_info = new List<String>{
      'flights',
      'https://sondahub.com/soap/flights',
      null,
      '1',
      '1',
      'false'
    };
    private String[] page_type_info = new List<String>{
      'page',
      'https://sondahub.com/soap/flights',
      null,
      '1',
      '1',
      'false'
    };
    private String[] limit_x_type_info = new List<String>{
      'limit',
      'https://sondahub.com/soap/flights',
      null,
      '1',
      '1',
      'false'
    };
    private String[] total_type_info = new List<String>{
      'total',
      'https://sondahub.com/soap/flights',
      null,
      '1',
      '1',
      'false'
    };
    private String[] pages_type_info = new List<String>{
      'pages',
      'https://sondahub.com/soap/flights',
      null,
      '1',
      '1',
      'false'
    };
    private String[] apex_schema_type_info = new List<String>{
      'https://sondahub.com/soap/flights',
      'true',
      'false'
    };
    private String[] field_order_type_info = new List<String>{
      'flights',
      'page',
      'limit_x',
      'total',
      'pages'
    };
  }

  public class Booking {
    public Long id;
    public Datetime created_at;
    public Datetime updated_at;
    public Long flight_id;
    public String passenger;
    public String cabin;
    public String seat;
    public Long bags;
    public Double fare;
    public String locator;
    public String status;
    private String[] id_type_info = new List<String>{
      'id',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'false'
    };
    private String[] created_at_type_info = new List<String>{
      'created_at',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] updated_at_type_info = new List<String>{
      'updated_at',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] flight_id_type_info = new List<String>{
      'flight_id',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] passenger_type_info = new List<String>{
      'passenger',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] cabin_type_info = new List<String>{
      'cabin',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] seat_type_info = new List<String>{
      'seat',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] bags_type_info = new List<String>{
      'bags',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] fare_type_info = new List<String>{
      'fare',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] locator_type_info = new List<String>{
      'locator',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] status_type_info = new List<String>{
      'status',
      'https://sondahub.com/soap/flights',
      null,
      '0',
      '1',
      'true'
    };
    private String[] apex_schema_type_info = new List<String>{
      'https://sondahub.com/soap/flights',
      'true',
      'false'
    };
    private String[] field_order_type_info = new List<String>{
      'id',
      'created_at',
      'updated_at',
      'flight_id',
      'passenger',
      'cabin',
      'seat',
      'bags',
      'fare',
      'locator',
      'status'
    };
  }

  public class CreateFlight_element {
    public SondaFlightsSoapStub.Flight flight;
    private String[] flight_type_info = new List<String>{
      'flight',
      'https://sondahub.com/soap/flights',
      null,
      '1',
      '1',
      'false'
    };
    private String[] apex_schema_type_info = new List<String>{
      'https://sondahub.com/soap/flights',
      'true',
      'false'
    };
    private String[] field_order_type_info = new List<String>{ 'flight' };
  }

  public class CreateFlightResponse_element {
    public SondaFlightsSoapStub.Flight flight;
    private String[] flight_type_info = new List<String>{
      'flight',
      'https://sondahub.com/soap/flights',
      null,
      '1',
      '1',
      'false'
    };
    private String[] apex_schema_type_info = new List<String>{
      'https://sondahub.com/soap/flights',
      'true',
      'false'
    };
    private String[] field_order_type_info = new List<String>{ 'flight' };
  }

  public class CreateBooking_element {
    public SondaFlightsSoapStub.Booking booking;
    private String[] booking_type_info = new List<String>{
      'booking',
      'https://sondahub.com/soap/flights',
      null,
      '1',
      '1',
      'false'
    };
    private String[] apex_schema_type_info = new List<String>{
      'https://sondahub.com/soap/flights',
      'true',
      'false'
    };
    private String[] field_order_type_info = new List<String>{ 'booking' };
  }

  public class CreateBookingResponse_element {
    public SondaFlightsSoapStub.Booking booking;
    private String[] booking_type_info = new List<String>{
      'booking',
      'https://sondahub.com/soap/flights',
      null,
      '1',
      '1',
      'false'
    };
    private String[] apex_schema_type_info = new List<String>{
      'https://sondahub.com/soap/flights',
      'true',
      'false'
    };
    private String[] field_order_type_info = new List<String>{ 'booking' };
  }

  public class UpdateBooking_element {
    public SondaFlightsSoapStub.Booking booking;
    private String[] booking_type_info = new List<String>{
      'booking',
      'https://sondahub.com/soap/flights',
      null,
      '1',
      '1',
      'false'
    };
    private String[] apex_schema_type_info = new List<String>{
      'https://sondahub.com/soap/flights',
      'true',
      'false'
    };
    private String[] field_order_type_info = new List<String>{ 'booking' };
  }

  public class UpdateBookingResponse_element {
    public SondaFlightsSoapStub.Booking booking;
    private String[] booking_type_info = new List<String>{
      'booking',
      'https://sondahub.com/soap/flights',
      null,
      '1',
      '1',
      'false'
    };
    private String[] apex_schema_type_info = new List<String>{
      'https://sondahub.com/soap/flights',
      'true',
      'false'
    };
    private String[] field_order_type_info = new List<String>{ 'booking' };
  }

  public SondaFlightsSoapStub.ListAirportsResponse_element ListAirports(
    SondaFlightsSoapStub.ListAirports_element request_x
  ) {
    SondaFlightsSoapStub.ListAirportsResponse_element response_x;
    Map<String, SondaFlightsSoapStub.ListAirportsResponse_element> response_map_x = new Map<String, SondaFlightsSoapStub.ListAirportsResponse_element>();
    response_map_x.put('response_x', response_x);
    WebServiceCallout.invoke(
      this,
      request_x,
      response_map_x,
      new List<String>{
        endpoint_x,
        '',
        'https://sondahub.com/soap/flights',
        'ListAirports',
        'https://sondahub.com/soap/flights',
        'ListAirportsResponse',
        'SondaFlightsSoapStub.ListAirportsResponse_element'
      }
    );
    response_x = response_map_x.get('response_x');
    return response_x;
  }

  public SondaFlightsSoapStub.ListAirlinesResponse_element ListAirlines(
    SondaFlightsSoapStub.ListAirlines_element request_x
  ) {
    SondaFlightsSoapStub.ListAirlinesResponse_element response_x;
    Map<String, SondaFlightsSoapStub.ListAirlinesResponse_element> response_map_x = new Map<String, SondaFlightsSoapStub.ListAirlinesResponse_element>();
    response_map_x.put('response_x', response_x);
    WebServiceCallout.invoke(
      this,
      request_x,
      response_map_x,
      new List<String>{
        endpoint_x,
        '',
        'https://sondahub.com/soap/flights',
        'ListAirlines',
        'https://sondahub.com/soap/flights',
        'ListAirlinesResponse',
        'SondaFlightsSoapStub.ListAirlinesResponse_element'
      }
    );
    response_x = response_map_x.get('response_x');
    return response_x;
  }

  public SondaFlightsSoapStub.ListFlightsResponse_element ListFlights(
    SondaFlightsSoapStub.ListFlights_element request_x
  ) {
    SondaFlightsSoapStub.ListFlightsResponse_element response_x;
    Map<String, SondaFlightsSoapStub.ListFlightsResponse_element> response_map_x = new Map<String, SondaFlightsSoapStub.ListFlightsResponse_element>();
    response_map_x.put('response_x', response_x);
    WebServiceCallout.invoke(
      this,
      request_x,
      response_map_x,
      new List<String>{
        endpoint_x,
        '',
        'https://sondahub.com/soap/flights',
        'ListFlights',
        'https://sondahub.com/soap/flights',
        'ListFlightsResponse',
        'SondaFlightsSoapStub.ListFlightsResponse_element'
      }
    );
    response_x = response_map_x.get('response_x');
    return response_x;
  }

  public SondaFlightsSoapStub.CreateFlightResponse_element CreateFlight(
    SondaFlightsSoapStub.CreateFlight_element request_x
  ) {
    SondaFlightsSoapStub.CreateFlightResponse_element response_x;
    Map<String, SondaFlightsSoapStub.CreateFlightResponse_element> response_map_x = new Map<String, SondaFlightsSoapStub.CreateFlightResponse_element>();
    response_map_x.put('response_x', response_x);
    WebServiceCallout.invoke(
      this,
      request_x,
      response_map_x,
      new List<String>{
        endpoint_x,
        '',
        'https://sondahub.com/soap/flights',
        'CreateFlight',
        'https://sondahub.com/soap/flights',
        'CreateFlightResponse',
        'SondaFlightsSoapStub.CreateFlightResponse_element'
      }
    );
    response_x = response_map_x.get('response_x');
    return response_x;
  }

  public SondaFlightsSoapStub.CreateBookingResponse_element CreateBooking(
    SondaFlightsSoapStub.CreateBooking_element request_x
  ) {
    SondaFlightsSoapStub.CreateBookingResponse_element response_x;
    Map<String, SondaFlightsSoapStub.CreateBookingResponse_element> response_map_x = new Map<String, SondaFlightsSoapStub.CreateBookingResponse_element>();
    response_map_x.put('response_x', response_x);
    WebServiceCallout.invoke(
      this,
      request_x,
      response_map_x,
      new List<String>{
        endpoint_x,
        '',
        'https://sondahub.com/soap/flights',
        'CreateBooking',
        'https://sondahub.com/soap/flights',
        'CreateBookingResponse',
        'SondaFlightsSoapStub.CreateBookingResponse_element'
      }
    );
    response_x = response_map_x.get('response_x');
    return response_x;
  }

  public SondaFlightsSoapStub.UpdateBookingResponse_element UpdateBooking(
    SondaFlightsSoapStub.UpdateBooking_element request_x
  ) {
    SondaFlightsSoapStub.UpdateBookingResponse_element response_x;
    Map<String, SondaFlightsSoapStub.UpdateBookingResponse_element> response_map_x = new Map<String, SondaFlightsSoapStub.UpdateBookingResponse_element>();
    response_map_x.put('response_x', response_x);
    WebServiceCallout.invoke(
      this,
      request_x,
      response_map_x,
      new List<String>{
        endpoint_x,
        '',
        'https://sondahub.com/soap/flights',
        'UpdateBooking',
        'https://sondahub.com/soap/flights',
        'UpdateBookingResponse',
        'SondaFlightsSoapStub.UpdateBookingResponse_element'
      }
    );
    response_x = response_map_x.get('response_x');
    return response_x;
  }
}
