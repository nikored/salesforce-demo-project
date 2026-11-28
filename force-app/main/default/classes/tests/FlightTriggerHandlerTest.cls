/**
 * FlightTriggerHandler: auto-assigns an Active aircraft based at the origin
 * airport when a flight becomes Published. Hard block when none exist is
 * temporarily disabled (Backlog.md).
 */
@isTest
private class FlightTriggerHandlerTest {
  @isTest
  static void becomingPublished_assignsOriginHomeAircraft() {
    Fixture fx = new Fixture();
    Aircraft__c plane = TestDataFactory.newAircraft(fx.origin.Id);
    plane.Tail_Number__c = 'LV-AAA';
    insert plane;

    Flight__c flight = TestDataFactory.newFlight(fx.origin, fx.destination);
    flight.Airline__c = fx.airline.Id;
    insert flight;

    Test.startTest();
    flight.Publish_Status__c = 'Published';
    update flight;
    Test.stopTest();

    Flight__c reloaded = [
      SELECT Aircraft__c
      FROM Flight__c
      WHERE Id = :flight.Id
    ];
    Assert.areEqual(
      plane.Id,
      reloaded.Aircraft__c,
      'Published flight should receive an origin-home aircraft'
    );
  }

  @isTest
  static void becomingPublished_keepsExplicitAircraft() {
    Fixture fx = new Fixture();
    Aircraft__c homePlane = TestDataFactory.newAircraft(fx.origin.Id);
    homePlane.Tail_Number__c = 'LV-HOME';
    Aircraft__c chosen = TestDataFactory.newAircraft(fx.destination.Id);
    chosen.Tail_Number__c = 'LV-CHOSEN';
    chosen.Name = 'CHOSEN';
    insert new List<Aircraft__c>{ homePlane, chosen };

    Flight__c flight = TestDataFactory.newFlight(fx.origin, fx.destination);
    flight.Airline__c = fx.airline.Id;
    flight.Aircraft__c = chosen.Id;
    insert flight;

    Test.startTest();
    flight.Publish_Status__c = 'Published';
    update flight;
    Test.stopTest();

    Assert.areEqual(
      chosen.Id,
      [SELECT Aircraft__c FROM Flight__c WHERE Id = :flight.Id].Aircraft__c,
      'An already-assigned aircraft must not be replaced'
    );
  }

  @isTest
  static void becomingPublished_withoutHomeAircraft_isAllowedTemporarily() {
    // BACKLOG: restore block when origin-home aircraft guard is re-enabled.
    Fixture fx = new Fixture();
    Flight__c flight = TestDataFactory.newFlight(fx.origin, fx.destination);
    flight.Airline__c = fx.airline.Id;
    insert flight;

    Test.startTest();
    flight.Publish_Status__c = 'Published';
    update flight;
    Test.stopTest();

    Flight__c reloaded = [
      SELECT Publish_Status__c, Aircraft__c
      FROM Flight__c
      WHERE Id = :flight.Id
    ];
    Assert.areEqual('Published', reloaded.Publish_Status__c);
    Assert.isNull(reloaded.Aircraft__c);
  }

  @isTest
  static void publishQueueable_assignsAircraftOnSuccess() {
    Fixture fx = new Fixture();
    Aircraft__c plane = TestDataFactory.newAircraft(fx.origin.Id);
    insert plane;
    Flight__c flight = TestDataFactory.newFlight(fx.origin, fx.destination);
    flight.Airline__c = fx.airline.Id;
    insert flight;
    Test.setMock(WebServiceMock.class, new SondaFlightsSoapMock());

    Test.startTest();
    new FlightPublishQueueable().execute(null);
    Test.stopTest();

    Flight__c reloaded = [
      SELECT Publish_Status__c, Aircraft__c
      FROM Flight__c
      WHERE Id = :flight.Id
    ];
    Assert.areEqual('Published', reloaded.Publish_Status__c);
    Assert.areEqual(plane.Id, reloaded.Aircraft__c);
  }

  @isTest
  static void flightDao_lockAndSeatHelpersCoverPublishPathNeighbors() {
    Fixture fx = new Fixture();
    insert TestDataFactory.newAircraft(fx.origin.Id);
    Flight__c flight = TestDataFactory.newFlight(fx.origin, fx.destination);
    flight.Airline__c = fx.airline.Id;
    insert flight;

    FlightDao dao = new FlightDao();
    Assert.isNotNull(dao.findById(flight.Id));
    Assert.isTrue(dao.hasPendingForPublish());
    Flight__c locked = dao.lockByIdForAutomation(flight.Id);
    Assert.areEqual(flight.Id, locked.Id);
    locked.Seats_Available__c = locked.Seats_Available__c - 1;
    dao.updateSeatCountForAutomation(locked);
    Flight__c userLocked = dao.lockById(flight.Id);
    userLocked.Seats_Available__c = userLocked.Seats_Available__c - 1;
    dao.updateSeatCount(userLocked);
  }

  @isTest
  static void publishQueueable_withoutHomeAircraft_stillPublishesTemporarily() {
    // BACKLOG: restore fail-without-callout when origin-home aircraft guard
    // is re-enabled (see Backlog.md).
    Fixture fx = new Fixture();
    Flight__c flight = TestDataFactory.newFlight(fx.origin, fx.destination);
    flight.Airline__c = fx.airline.Id;
    insert flight;
    Test.setMock(WebServiceMock.class, new SondaFlightsSoapMock());

    Test.startTest();
    new FlightPublishQueueable().execute(null);
    Test.stopTest();

    Flight__c reloaded = [
      SELECT Publish_Status__c, Aircraft__c, External_Id__c
      FROM Flight__c
      WHERE Id = :flight.Id
    ];
    Assert.areEqual('Published', reloaded.Publish_Status__c);
    Assert.isNull(reloaded.Aircraft__c);
    Assert.isNotNull(reloaded.External_Id__c);
  }

  private class Fixture {
    Airport__c origin;
    Airport__c destination;
    Airline__c airline;

    Fixture() {
      this.origin = TestDataFactory.newAirport('EZE', 'Ministro Pistarini');
      this.destination = TestDataFactory.newAirport('YYZ', 'Toronto Pearson');
      this.airline = TestDataFactory.newAirline('SB', 'SkyBridge Air');
      insert new List<Airport__c>{ this.origin, this.destination };
      insert this.airline;
    }
  }
}
