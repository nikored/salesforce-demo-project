/**
 * Data access for Ticket__c. All SOQL/DML for the object lives here. Channel
 * inserts run in user mode; confirmation outcomes and seat releases run in
 * system mode (integration bookkeeping, FlightDao convention).
 */
public inherited sharing class TicketDao {
  private static final String FIELDS = 'Id, Name, Booking__c, Flight__c, Passenger__c, Cabin__c, Seat__c, Previous_Seat__c, Previous_Cabin__c, Fare__c, Bags__c, Locator__c, Status__c, External_Id__c, Flight_Seat_Key__c, Passenger_First_Name__c, Passenger_Last_Name__c, Flight__r.Flight_Number__c';
  private static final String CONFIRM_FIELDS = 'Id, Booking__c, Flight__c, Cabin__c, Seat__c, Fare__c, Bags__c, Status__c, Locator__c, External_Id__c, Previous_Seat__c, Previous_Cabin__c, Passenger_First_Name__c, Passenger_Last_Name__c, Flight__r.Flight_Number__c, Flight__r.External_Id__c, Booking__r.Name, Booking__r.Pending_Modification__c';

  public List<Ticket__c> findByBookingIds(Set<Id> bookingIds) {
    if (bookingIds == null || bookingIds.isEmpty()) {
      return new List<Ticket__c>();
    }
    return Database.query(
      'SELECT ' +
        FIELDS +
        ' FROM Ticket__c WHERE Booking__c IN :bookingIds WITH SYSTEM_MODE'
    );
  }

  /**
   * Pending tickets of the given bookings, oldest booking first — the work
   * list of BookingConfirmationQueueable. Includes the flight correlation
   * data needed to build the SondaHub draft.
   */
  public List<Ticket__c> findPendingForConfirmation(Set<Id> bookingIds) {
    if (bookingIds == null || bookingIds.isEmpty()) {
      return new List<Ticket__c>();
    }
    return Database.query(
      'SELECT ' +
        CONFIRM_FIELDS +
        ' FROM Ticket__c WHERE Status__c = \'Pending\'' +
        ' AND Booking__c IN :bookingIds' +
        ' WITH SYSTEM_MODE ORDER BY Booking__c, Name'
    );
  }

  /**
   * Seat codes held by active tickets (Pending or Confirmed) on a flight.
   * Cancelled and Failed tickets release their seat by exclusion, and their
   * Flight_Seat_Key__c is nulled by releaseTickets so the physical seat can
   * be sold again under the unique guard.
   */
  public Set<String> findOccupiedSeats(Id flightId) {
    Set<String> seats = new Set<String>();
    for (
      Ticket__c ticket : Database.query(
        'SELECT Seat__c FROM Ticket__c WHERE Flight__c = :flightId' +
          ' AND Status__c IN (\'Pending\', \'Confirmed\')' +
          ' AND Seat__c != null WITH SYSTEM_MODE'
      )
    ) {
      seats.add(ticket.Seat__c);
    }
    return seats;
  }

  public List<Ticket__c> insertTickets(List<Ticket__c> records) {
    Database.insert(records, AccessLevel.USER_MODE);
    return records;
  }

  /**
   * Intake insert from BookingIntakeQueueable. System mode so guest Portal
   * buys never perform Ticket DML in the Experience user context.
   */
  public List<Ticket__c> insertTicketsForAutomation(List<Ticket__c> records) {
    Database.insert(records, AccessLevel.SYSTEM_MODE);
    return records;
  }

  /**
   * Bulk write of confirmation outcomes (locator, external id, status).
   */
  public void updateOutcomes(List<Ticket__c> outcomes) {
    if (outcomes == null || outcomes.isEmpty()) {
      return;
    }
    Database.update(outcomes, AccessLevel.SYSTEM_MODE);
  }

  /**
   * Releases tickets: flips the status and clears the (Flight, Seat) unique
   * key so the seat re-enters the allocatable pool. Seat release on the
   * flight counter itself is SeatInventoryService's job, under a lock.
   */
  public void releaseTickets(List<Ticket__c> tickets, String status) {
    if (tickets == null || tickets.isEmpty()) {
      return;
    }
    List<Ticket__c> releases = new List<Ticket__c>();
    for (Ticket__c ticket : tickets) {
      releases.add(
        new Ticket__c(
          Id = ticket.Id,
          Status__c = status,
          Flight_Seat_Key__c = null
        )
      );
    }
    Database.update(releases, AccessLevel.SYSTEM_MODE);
  }
}
