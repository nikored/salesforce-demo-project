/**
 * Test data builders. Builders return unsaved records/DTOs so tests control
 * when (and whether) DML happens.
 */
@isTest
public class TestDataFactory {
  public static Country_Profile__c newCountryProfile(String iso2, String name) {
    return new Country_Profile__c(
      Name = name,
      ISO2__c = iso2,
      Official_Name__c = 'Test Official Name',
      Region__c = 'Test Region',
      Currencies__c = 'Test Dollar',
      Languages__c = 'English, French',
      Calling_Code__c = '+1',
      Timezones__c = 'UTC-08:00, UTC-05:00',
      Driving_Side__c = 'Right',
      Is_Schengen__c = false,
      Flag_URL__c = 'https://flags.restcountries.com/v5/w320/' +
        iso2.toLowerCase() +
        '.png',
      Last_Synced__c = Datetime.now(),
      Source_Status__c = 'Synced'
    );
  }

  public static CountryData newCountryData(String iso2, String name) {
    CountryData data = new CountryData();
    data.iso2Code = iso2;
    data.name = name;
    data.officialName = 'Test Official Name';
    data.region = 'Test Region';
    data.currencies = 'Test Dollar';
    data.languages = 'English, French';
    data.callingCode = '+1';
    data.timezones = 'UTC-08:00, UTC-05:00';
    data.drivingSide = 'Right';
    data.isSchengen = false;
    data.flagUrl =
      'https://flags.restcountries.com/v5/w320/' +
      iso2.toLowerCase() +
      '.png';
    return data;
  }

  public static Airport__c newAirport(String iata, String name) {
    return new Airport__c(
      IATA__c = iata,
      Name = name,
      City__c = 'Test City',
      Timezone__c = 'UTC',
      External_Id__c = 'sonda-' + iata
    );
  }

  public static AirportData newAirportData(
    String iata,
    String name,
    String countryIso2
  ) {
    AirportData data = new AirportData();
    data.externalId = 'sonda-' + iata;
    data.iata = iata;
    data.name = name;
    data.city = 'Test City';
    data.countryIso2 = countryIso2;
    data.timezone = 'UTC';
    return data;
  }

  public static Airline__c newAirline(String code, String name) {
    return new Airline__c(
      Code__c = code,
      Name = name,
      // SondaHub airline ids are numeric; the publish queueable sends them.
      External_Id__c = '7'
    );
  }

  public static AirlineData newAirlineData(String code, String name) {
    AirlineData data = new AirlineData();
    // SondaHub airline ids are numeric; the scheduler passes them to SOAP.
    data.externalId = '7';
    data.code = code;
    data.name = name;
    return data;
  }

  public static Flight__c newFlight(Airport__c origin, Airport__c destination) {
    return new Flight__c(
      Flight_Number__c = 'SB9999',
      Origin_Airport__c = origin.Id,
      Destination_Airport__c = destination.Id,
      Scheduled_Departure__c = System.now().addDays(1),
      Scheduled_Arrival__c = System.now().addDays(1).addHours(2),
      Status__c = 'Scheduled',
      Publish_Status__c = 'Pending',
      Seats_Total__c = 180,
      Seats_Available__c = 180,
      Base_Fare__c = 299
    );
  }

  /**
   * Aircraft with a typical two-cabin layout: 12 rows of Economy (72 seats)
   * and 3 rows of Business (18 seats), no First.
   */
  public static Aircraft__c newAircraft() {
    return newAircraft(null);
  }

  public static Aircraft__c newAircraft(Id homeAirportId) {
    return new Aircraft__c(
      Name = 'TEST-01',
      Tail_Number__c = 'TEST-01',
      Model__c = 'Test Jet',
      Economy_Seats__c = 72,
      Business_Seats__c = 18,
      First_Class_Seats__c = 0,
      Status__c = 'Active',
      Home_Airport__c = homeAirportId
    );
  }

  public static Booking__c newBooking(String source, String idempotencyKey) {
    return new Booking__c(
      Source__c = source,
      Status__c = 'Pending',
      Idempotency_Key__c = idempotencyKey
    );
  }

  public static PassengerData newPassenger(String firstName, String lastName) {
    PassengerData passenger = new PassengerData();
    passenger.firstName = firstName;
    passenger.lastName = lastName;
    return passenger;
  }

  public static BookingRequestData newBookingRequest(
    Id flightId,
    String cabin,
    List<PassengerData> passengers
  ) {
    BookingRequestData request = new BookingRequestData();
    request.flightId = flightId;
    request.cabin = cabin;
    request.bags = 1;
    request.passengers = passengers;
    return request;
  }
}
