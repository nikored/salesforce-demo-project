/**
 * Aura/LWC entry point for the flight scheduler. Thin by design: validation
 * and exception translation only; orchestration lives in
 * FlightSchedulingService (CountryController pattern).
 */
public with sharing class SchedulingController {
  @AuraEnabled
  public static RouteFlightsResult checkFlights(
    String originIso2,
    String destinationIso2
  ) {
    try {
      return new FlightSchedulingService()
        .checkFlights(originIso2, destinationIso2);
    } catch (AuraHandledException e) {
      throw e;
    } catch (Exception e) {
      throwHandled(e.getMessage());
      return null;
    } finally {
      SondaFlightsGateway.flush();
    }
  }

  @AuraEnabled
  public static Id scheduleFlight(
    String originIata,
    String destinationIata,
    String flightNumber,
    String airlineId,
    Datetime departure,
    Decimal baseFare,
    Integer seatsTotal
  ) {
    try {
      return new FlightSchedulingService()
        .scheduleFlight(
          originIata,
          destinationIata,
          flightNumber,
          airlineId,
          departure,
          baseFare,
          seatsTotal
        );
    } catch (AuraHandledException e) {
      throw e;
    } catch (Exception e) {
      throwHandled(e.getMessage());
      return null;
    }
  }

  @AuraEnabled(cacheable=true)
  public static String getFlightPublishStatus(Id recordId) {
    if (recordId == null) {
      throwHandled('No Flight record Id was provided.');
    }
    try {
      Flight__c flight = new FlightDao().findById(recordId);
      if (flight == null) {
        throwHandled('Flight record not found.');
      }
      return flight.Publish_Status__c;
    } catch (AuraHandledException e) {
      throw e;
    } catch (Exception e) {
      throwHandled(e.getMessage());
      return null;
    }
  }

  // AuraHandledException swallows the constructor message unless setMessage
  // is called, so always route through here.
  private static void throwHandled(String message) {
    AuraHandledException e = new AuraHandledException(message);
    e.setMessage(message);
    throw e;
  }
}
