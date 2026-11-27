/**
 * SchedulingController tests: pass-through happy paths (WebServiceMock-backed
 * gateway) and exception translation to AuraHandledException.
 */
@isTest
private class SchedulingControllerTest {
  @isTest
  static void checkFlights_returnsRoute() {
    Test.setMock(WebServiceMock.class, new SondaFlightsSoapMock());
    RouteFlightsResult result;
    Test.startTest();
    result = SchedulingController.checkFlights('AR', 'CA');
    Test.stopTest();

    Assert.areEqual('EZE', result.originAirport.iata);
    Assert.areEqual('YYZ', result.destinationAirport.iata);
    Assert.areEqual(1, result.flights.size());
    Assert.areEqual(1, result.airlines.size());
  }

  @isTest
  static void checkFlights_translatesFault() {
    SondaFlightsSoapMock mock = new SondaFlightsSoapMock();
    mock.faultMode = true;
    Test.setMock(WebServiceMock.class, mock);

    Test.startTest();
    try {
      SchedulingController.checkFlights('AR', 'CA');
      Assert.fail('Expected an AuraHandledException');
    } catch (AuraHandledException e) {
      Assert.isNotNull(e.getMessage());
    }
    Test.stopTest();
  }

  @isTest
  static void scheduleFlight_rejectsUnknownRoute() {
    Test.startTest();
    try {
      SchedulingController.scheduleFlight(
        'EZE',
        'YYZ',
        'SB1001',
        '7',
        System.now().addDays(1),
        450,
        180
      );
      Assert.fail('Expected an AuraHandledException');
    } catch (AuraHandledException e) {
      // Message content is asserted at the service layer; the controller
      // contract is the exception type (CountryControllerTest convention).
      Assert.isNotNull(e);
    }
    Test.stopTest();
  }

  @isTest
  static void getFlightPublishStatus_returnsStatus() {
    Airport__c origin = TestDataFactory.newAirport('EZE', 'Ministro Pistarini');
    Airport__c destination = TestDataFactory.newAirport(
      'YYZ',
      'Toronto Pearson'
    );
    insert new List<Airport__c>{ origin, destination };
    Flight__c flight = TestDataFactory.newFlight(origin, destination);
    insert flight;

    Test.startTest();
    String status = SchedulingController.getFlightPublishStatus(flight.Id);
    Test.stopTest();

    Assert.areEqual('Pending', status);
  }

  @isTest
  static void getFlightPublishStatus_rejectsNullId() {
    Test.startTest();
    try {
      SchedulingController.getFlightPublishStatus(null);
      Assert.fail('Expected an AuraHandledException');
    } catch (AuraHandledException e) {
      Assert.isNotNull(e.getMessage());
    }
    Test.stopTest();
  }
}
