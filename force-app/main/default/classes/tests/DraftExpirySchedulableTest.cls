/**
 * DraftExpirySchedulable tests, driven through the injectable sweep clock:
 * stale drafts cancel, stale pendings fail with seats released, stuck
 * pendings re-enqueue their confirmation, and fresh bookings are untouched.
 */
@isTest
private class DraftExpirySchedulableTest {
  @isTest
  static void stalePendingFailsAndReleasesSeats() {
    Fixture fixture = new Fixture(2);
    Test.setMock(WebServiceMock.class, new SondaFlightsSoapMock());

    Test.startTest();
    new DraftExpirySchedulable().sweep(System.now().addHours(25));
    Test.stopTest();

    Booking__c booking = [
      SELECT Status__c
      FROM Booking__c
      WHERE Id = :fixture.booking.Id
    ];
    Assert.areEqual('Failed', booking.Status__c);
    Assert.areEqual(
      0,
      [
        SELECT COUNT()
        FROM Ticket__c
        WHERE Booking__c = :fixture.booking.Id AND Status__c = 'Pending'
      ]
    );
    Flight__c updated = [
      SELECT Seats_Available__c
      FROM Flight__c
      WHERE Id = :fixture.flight.Id
    ];
    Assert.areEqual(180, updated.Seats_Available__c);
  }

  @isTest
  static void staleDraftIsCancelled() {
    Fixture fixture = new Fixture(1);
    fixture.booking.Status__c = 'Draft';
    update fixture.booking;

    Test.startTest();
    new DraftExpirySchedulable().sweep(System.now().addHours(25));
    Test.stopTest();

    Booking__c booking = [
      SELECT Status__c
      FROM Booking__c
      WHERE Id = :fixture.booking.Id
    ];
    Assert.areEqual('Cancelled', booking.Status__c);
  }

  @isTest
  static void stuckPendingReenqueuesAndConfirms() {
    Fixture fixture = new Fixture(1);
    Test.setMock(WebServiceMock.class, new SondaFlightsSoapMock());

    // 20 minutes old: past the stuck threshold (15 min), short of the stale
    // one (24 h). Sweeping from 30 minutes ahead ages it into group 3 only.
    Test.startTest();
    new DraftExpirySchedulable().sweep(System.now().addMinutes(30));
    Test.stopTest();

    Booking__c booking = [
      SELECT Status__c
      FROM Booking__c
      WHERE Id = :fixture.booking.Id
    ];
    Assert.areEqual('Confirmed', booking.Status__c);
  }

  @isTest
  static void freshBookingsAreUntouched() {
    Fixture fixture = new Fixture(1);
    Test.setMock(WebServiceMock.class, new SondaFlightsSoapMock());

    Test.startTest();
    new DraftExpirySchedulable().sweep(System.now());
    Test.stopTest();

    Booking__c booking = [
      SELECT Status__c
      FROM Booking__c
      WHERE Id = :fixture.booking.Id
    ];
    Assert.areEqual('Pending', booking.Status__c);
  }

  @isTest
  static void scheduleDefaultRegistersCronJobs() {
    Test.startTest();
    Id firstOnHour = DraftExpirySchedulable.scheduleDefault();
    Id secondOnHour = DraftExpirySchedulable.scheduleDefault();
    Test.stopTest();

    Assert.isNotNull(firstOnHour);
    Assert.isNotNull(secondOnHour);
    Assert.areNotEqual(firstOnHour, secondOnHour);
    Set<String> names = new Set<String>{
      DraftExpirySchedulable.JOB_NAME_ON_HOUR,
      DraftExpirySchedulable.JOB_NAME_HALF_HOUR
    };
    Assert.areEqual(
      2,
      [
        SELECT COUNT()
        FROM CronTrigger
        WHERE CronJobDetail.Name IN :names
      ]
    );
  }

  /**
   * A Pending booking with allocated seats, as BookingService would leave
   * it: the seat counter is already decremented by the allocation.
   */
  private class Fixture {
    private final Flight__c flight;
    private final Booking__c booking;

    private Fixture(Integer passengerCount) {
      Airport__c origin = TestDataFactory.newAirport('EZE', 'Ezeiza');
      Airport__c destination = TestDataFactory.newAirport('YYZ', 'Pearson');
      insert new List<Airport__c>{ origin, destination };
      Aircraft__c aircraft = TestDataFactory.newAircraft();
      insert aircraft;
      this.flight = TestDataFactory.newFlight(origin, destination);
      this.flight.Aircraft__c = aircraft.Id;
      insert this.flight;

      this.booking = TestDataFactory.newBooking('API', null);
      insert this.booking;

      List<Ticket__c> tickets = new List<Ticket__c>();
      List<String> seats = new SeatInventoryService()
        .allocateSeats(this.flight.Id, 'Economy', passengerCount);
      for (Integer i = 0; i < passengerCount; i++) {
        tickets.add(
          new Ticket__c(
            Booking__c = this.booking.Id,
            Flight__c = this.flight.Id,
            Cabin__c = 'Economy',
            Seat__c = seats[i],
            Fare__c = 299,
            Bags__c = 1,
            Status__c = 'Pending',
            Passenger_First_Name__c = 'Ada',
            Passenger_Last_Name__c = 'Lovelace',
            Flight_Seat_Key__c = this.flight.Id + '|' + seats[i]
          )
        );
      }
      insert tickets;
    }
  }
}
