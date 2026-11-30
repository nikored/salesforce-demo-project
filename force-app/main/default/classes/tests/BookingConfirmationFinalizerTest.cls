/**
 * BookingConfirmationFinalizer tests: a crashed confirmation run fails the
 * bookings, releases tickets (freeing the unique keys) and seats.
 */
@isTest
private class BookingConfirmationFinalizerTest {
  @isTest
  static void handleFailureFailsBookingsAndReleasesSeats() {
    Fixture fixture = new Fixture(2);

    new BookingConfirmationFinalizer(new List<Id>{ fixture.booking.Id })
      .handleFailure(new List<Id>{ fixture.booking.Id }, 'simulated crash');

    Booking__c booking = [
      SELECT Status__c, Failure_Reason__c
      FROM Booking__c
      WHERE Id = :fixture.booking.Id
    ];
    Assert.areEqual('Failed', booking.Status__c);
    Assert.areEqual('simulated crash', booking.Failure_Reason__c);
    for (Ticket__c ticket : [
      SELECT Status__c, Flight_Seat_Key__c
      FROM Ticket__c
      WHERE Booking__c = :fixture.booking.Id
    ]) {
      Assert.areEqual('Failed', ticket.Status__c);
      Assert.isNull(ticket.Flight_Seat_Key__c);
    }
    Flight__c updated = [
      SELECT Seats_Available__c
      FROM Flight__c
      WHERE Id = :fixture.flight.Id
    ];
    Assert.areEqual(180, updated.Seats_Available__c);
  }

  @isTest
  static void handleFailureLeavesConfirmedTicketsAlone() {
    Fixture fixture = new Fixture(1);
    Ticket__c ticket = [
      SELECT Status__c
      FROM Ticket__c
      WHERE Booking__c = :fixture.booking.Id
    ];
    ticket.Status__c = 'Confirmed';
    ticket.Locator__c = 'A1B2C3';
    update ticket;

    new BookingConfirmationFinalizer(new List<Id>{ fixture.booking.Id })
      .handleFailure(new List<Id>{ fixture.booking.Id }, 'simulated crash');

    Ticket__c updated = [
      SELECT Status__c, Locator__c
      FROM Ticket__c
      WHERE Id = :ticket.Id
    ];
    Assert.areEqual('Confirmed', updated.Status__c);
    Assert.areEqual('A1B2C3', updated.Locator__c);
  }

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
