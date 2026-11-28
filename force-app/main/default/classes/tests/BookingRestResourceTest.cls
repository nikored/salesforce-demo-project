/**
 * BookingRestResource tests via RestContext: 202 + statusUrl on create,
 * 422 on validation, 409 on not-bookable, idempotent replay on repeated
 * Idempotency-Key, and the GET status endpoint.
 */
@isTest
private class BookingRestResourceTest {
  private static final String BASE = '/services/apexrest/skybridge/v1/';

  @isTest
  static void postCreatesBookingAndReturns202() {
    Flight__c flight = newBookableFlight();
    RestRequest request = new RestRequest();
    request.httpMethod = 'POST';
    request.requestUri = BASE + 'bookings';
    request.headers.put('Idempotency-Key', 'rest-test-1');
    request.requestBody = Blob.valueOf(
      JSON.serialize(
        new Map<String, Object>{
          'flightId' => flight.Id,
          'cabin' => 'Economy',
          'bags' => 2,
          'passengers' => new List<Object>{
            new Map<String, Object>{
              'firstName' => 'Ada',
              'lastName' => 'Lovelace'
            },
            new Map<String, Object>{
              'firstName' => 'Alan',
              'lastName' => 'Turing'
            }
          }
        }
      )
    );
    RestContext.request = request;
    RestContext.response = new RestResponse();

    BookingRestResource.createBooking();

    RestResponse response = RestContext.response;
    Assert.areEqual(202, response.statusCode);
    Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(
      response.responseBody.toString()
    );
    Assert.areEqual('Pending', body.get('status'));
    Assert.areEqual('API', body.get('source'));
    Assert.isTrue(String.valueOf(body.get('bookingNumber')).startsWith('BK-'));
    Assert.areEqual(
      BASE + 'bookings/' + body.get('bookingNumber'),
      body.get('statusUrl')
    );
    Assert.areEqual(
      String.valueOf(body.get('bookingId')),
      response.headers.get('X-Correlation-Id')
    );

    Id storedBookingId = (Id) body.get('bookingId');
    Booking__c stored = [
      SELECT Status__c, Idempotency_Key__c, Total_Fare__c
      FROM Booking__c
      WHERE Id = :storedBookingId
    ];
    Assert.areEqual('Pending', stored.Status__c);
    Assert.areEqual('rest-test-1', stored.Idempotency_Key__c);
    Assert.areEqual(598.00, stored.Total_Fare__c);
  }

  @isTest
  static void postWithSameIdempotencyKeyReturnsOriginal() {
    Flight__c flight = newBookableFlight();
    RestRequest first = postRequest(flight.Id, 'rest-replay-1');
    RestContext.request = first;
    RestContext.response = new RestResponse();
    BookingRestResource.createBooking();
    String firstNumber = (String) ((Map<String, Object>) JSON.deserializeUntyped(
        RestContext.response.responseBody.toString()
      ))
      .get('bookingNumber');

    RestContext.request = postRequest(flight.Id, 'rest-replay-1');
    RestContext.response = new RestResponse();
    BookingRestResource.createBooking();

    Assert.areEqual(200, RestContext.response.statusCode);
    Map<String, Object> replay = (Map<String, Object>) JSON.deserializeUntyped(
      RestContext.response.responseBody.toString()
    );
    Assert.areEqual(firstNumber, replay.get('bookingNumber'));
    Assert.areEqual(1, [SELECT COUNT() FROM Booking__c]);
  }

  @isTest
  static void postWithInvalidBodyReturns422() {
    Flight__c flight = newBookableFlight();
    RestRequest request = postRequest(flight.Id, null);
    request.requestBody = Blob.valueOf('{"flightId": "x", "cabin": 42}');
    RestContext.request = request;
    RestContext.response = new RestResponse();

    BookingRestResource.createBooking();

    Assert.areEqual(422, RestContext.response.statusCode);
    Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(
      RestContext.response.responseBody.toString()
    );
    Assert.isTrue(String.valueOf(body.get('message')).length() > 0);
    Assert.areEqual(0, [SELECT COUNT() FROM Booking__c]);
  }

  @isTest
  static void postOnDepartedFlightReturns409() {
    Flight__c flight = newBookableFlight();
    flight.Status__c = 'Departed';
    update flight;
    RestContext.request = postRequest(flight.Id, null);
    RestContext.response = new RestResponse();

    BookingRestResource.createBooking();

    Assert.areEqual(409, RestContext.response.statusCode);
    Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(
      RestContext.response.responseBody.toString()
    );
    Assert.areEqual('Conflict', body.get('error'));
    Assert.areEqual(0, [SELECT COUNT() FROM Booking__c]);
  }

  @isTest
  static void postOnFullCabinReturns409() {
    // The aircraft has 18 business seats; fill them with two 9-passenger
    // bookings (the per-booking passenger cap), then one more Business
    // request must 409 (postRequest defaults to Economy, which still has room).
    Flight__c tight = newBookableFlight();
    BookingService service = new BookingService();
    for (Integer booking = 0; booking < 2; booking++) {
      service.createPendingBooking(
        TestDataFactory.newBookingRequest(
          tight.Id,
          'Business',
          new List<PassengerData>{
            TestDataFactory.newPassenger('A', 'One'),
            TestDataFactory.newPassenger('B', 'Two'),
            TestDataFactory.newPassenger('C', 'Three'),
            TestDataFactory.newPassenger('D', 'Four'),
            TestDataFactory.newPassenger('E', 'Five'),
            TestDataFactory.newPassenger('F', 'Six'),
            TestDataFactory.newPassenger('G', 'Seven'),
            TestDataFactory.newPassenger('H', 'Eight'),
            TestDataFactory.newPassenger('I', 'Nine')
          }
        ),
        'API'
      );
    }

    RestRequest overflow = postRequest(tight.Id, null);
    overflow.requestBody = Blob.valueOf(
      JSON.serialize(
        new Map<String, Object>{
          'flightId' => tight.Id,
          'cabin' => 'Business',
          'bags' => 1,
          'passengers' => new List<Object>{
            new Map<String, Object>{
              'firstName' => 'Ada',
              'lastName' => 'Lovelace'
            }
          }
        }
      )
    );
    RestContext.request = overflow;
    RestContext.response = new RestResponse();
    BookingRestResource.createBooking();

    Assert.areEqual(409, RestContext.response.statusCode);
    Assert.areEqual(2, [SELECT COUNT() FROM Booking__c]);
  }

  @isTest
  static void getReturnsBookingStatusWithTickets() {
    Flight__c flight = newBookableFlight();
    BookingStatusData created = new BookingService()
      .createPendingBooking(
        TestDataFactory.newBookingRequest(
          flight.Id,
          'Economy',
          new List<PassengerData>{
            TestDataFactory.newPassenger('Ada', 'Lovelace')
          }
        ),
        'API'
      );

    RestRequest request = new RestRequest();
    request.httpMethod = 'GET';
    request.requestUri = BASE + 'bookings/' + created.bookingNumber;
    RestContext.request = request;
    RestContext.response = new RestResponse();

    BookingRestResource.getBooking();

    Assert.areEqual(200, RestContext.response.statusCode);
    Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(
      RestContext.response.responseBody.toString()
    );
    Assert.areEqual('Pending', body.get('status'));
    List<Object> tickets = (List<Object>) body.get('tickets');
    Assert.areEqual(1, tickets.size());
    Map<String, Object> ticket = (Map<String, Object>) tickets[0];
    Assert.areEqual('1A', ticket.get('seat'));
  }

  @isTest
  static void getUnknownBookingReturns404() {
    RestRequest request = new RestRequest();
    request.httpMethod = 'GET';
    request.requestUri = BASE + 'bookings/BK-999999';
    RestContext.request = request;
    RestContext.response = new RestResponse();

    BookingRestResource.getBooking();

    Assert.areEqual(404, RestContext.response.statusCode);
  }

  @isTest
  static void getUnknownPathReturns400() {
    RestRequest request = new RestRequest();
    request.httpMethod = 'GET';
    request.requestUri = BASE + 'flights';
    RestContext.request = request;
    RestContext.response = new RestResponse();

    BookingRestResource.getBooking();

    Assert.areEqual(400, RestContext.response.statusCode);
  }

  private static RestRequest postRequest(Id flightId, String idempotencyKey) {
    RestRequest request = new RestRequest();
    request.httpMethod = 'POST';
    request.requestUri = BASE + 'bookings';
    if (idempotencyKey != null) {
      request.headers.put('Idempotency-Key', idempotencyKey);
    }
    request.requestBody = Blob.valueOf(
      JSON.serialize(
        new Map<String, Object>{
          'flightId' => flightId,
          'cabin' => 'Economy',
          'bags' => 1,
          'passengers' => new List<Object>{
            new Map<String, Object>{
              'firstName' => 'Ada',
              'lastName' => 'Lovelace'
            }
          }
        }
      )
    );
    return request;
  }

  private static Flight__c newBookableFlight() {
    Airport__c origin = TestDataFactory.newAirport('EZE', 'Ezeiza');
    Airport__c destination = TestDataFactory.newAirport('YYZ', 'Pearson');
    insert new List<Airport__c>{ origin, destination };
    Aircraft__c aircraft = TestDataFactory.newAircraft();
    insert aircraft;
    Flight__c flight = TestDataFactory.newFlight(origin, destination);
    flight.Aircraft__c = aircraft.Id;
    insert flight;
    return flight;
  }
}
