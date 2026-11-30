/**
 * Allocates explicit seats from the flight's Aircraft cabin capacities.
 *
 * The seat map is a single contiguous range across the aircraft: Economy
 * seats first, then Business, then First, each sized by the matching
 * Aircraft capacity field. A seat code is rendered from the seat's index
 * across the whole aircraft (row = index / 6 + 1, letter A-F), so codes are
 * unique per flight — the (Flight, Seat) uniqueness guard depends on it.
 *
 * Concurrency: allocateSeats locks the Flight__c row FOR UPDATE, so two
 * bookers serialize on the flight and cannot compute the same free seat;
 * Seats_Available__c is decremented in the same locked transaction. The
 * Ticket__c.Flight_Seat_Key__c unique field is the last line of defense if
 * anything ever slips past the lock.
 */
public with sharing class SeatInventoryService implements ISeatInventoryService {
  private static final Set<String> BOOKABLE_STATUSES = new Set<String>{
    'Scheduled',
    'Delayed',
    'Boarding'
  };

  private final FlightDao flightDao;
  private final TicketDao ticketDao;

  public SeatInventoryService() {
    this(new FlightDao(), new TicketDao());
  }

  @TestVisible
  private SeatInventoryService(FlightDao flightDao, TicketDao ticketDao) {
    this.flightDao = flightDao;
    this.ticketDao = ticketDao;
  }

  public List<String> allocateSeats(Id flightId, String cabin, Integer count) {
    if (flightId == null) {
      throw new ValidationException('A flight is required.');
    }
    if (
      String.isBlank(cabin) ||
      !Constants.CABIN_FARE_MULTIPLIERS.containsKey(cabin)
    ) {
      throw new ValidationException(
        'Cabin must be one of: ' + String.join(Constants.CABIN_ORDER, ', ')
      );
    }
    if (count == null || count <= 0) {
      throw new ValidationException('At least one seat is required.');
    }

    // System-mode lock/update: seat counters are inventory bookkeeping, and
    // Experience guest licenses cannot take Edit on Flight__c via permset.
    Flight__c flight = flightDao.lockByIdForAutomation(flightId);
    if (flight == null) {
      throw new SeatUnavailableException(
        'The flight does not exist or is not visible.'
      );
    }
    assertBookable(flight);

    List<Integer> cabinRange = cabinRange(flight, cabin);
    Set<String> occupied = ticketDao.findOccupiedSeats(flight.Id);
    List<String> allocated = new List<String>();
    for (
      Integer index = cabinRange[0];
      index < cabinRange[1] &&
      allocated.size() < count;
      index++
    ) {
      String seat = seatCode(index);
      if (!occupied.contains(seat)) {
        allocated.add(seat);
      }
    }
    if (allocated.size() < count) {
      throw new SeatUnavailableException(
        cabin + ' cabin is full on flight ' + flight.Flight_Number__c + '.'
      );
    }

    Integer available = flight.Seats_Available__c != null
      ? flight.Seats_Available__c.intValue()
      : 0;
    if (available < count) {
      throw new SeatUnavailableException(
        'Flight ' + flight.Flight_Number__c + ' is sold out.'
      );
    }
    flight.Seats_Available__c = available - count;
    flightDao.updateSeatCountForAutomation(flight);
    return allocated;
  }

  public void releaseSeats(Id flightId, Integer count) {
    if (flightId == null || count == null || count <= 0) {
      return;
    }
    Flight__c flight = flightDao.lockByIdForAutomation(flightId);
    if (flight == null) {
      return;
    }
    Integer available = flight.Seats_Available__c != null
      ? flight.Seats_Available__c.intValue()
      : 0;
    Integer total = flight.Seats_Total__c != null
      ? flight.Seats_Total__c.intValue()
      : available;
    flight.Seats_Available__c = Math.min(available + count, total);
    flightDao.updateSeatCountForAutomation(flight);
  }

  private static void assertBookable(Flight__c flight) {
    if (!BOOKABLE_STATUSES.contains(flight.Status__c)) {
      throw new SeatUnavailableException(
        'Flight ' +
          flight.Flight_Number__c +
          ' is ' +
          flight.Status__c +
          ' and cannot be booked.'
      );
    }
    if (
      flight.Scheduled_Departure__c != null &&
      flight.Scheduled_Departure__c <= Datetime.now()
    ) {
      throw new SeatUnavailableException(
        'Flight ' + flight.Flight_Number__c + ' has already departed.'
      );
    }
    if (flight.Aircraft__c == null) {
      throw new SeatUnavailableException(
        'Flight ' +
          flight.Flight_Number__c +
          ' has no aircraft assigned, so no seat map exists.'
      );
    }
  }

  /**
   * [start, end) index range of the cabin within the aircraft seat map.
   */
  private static List<Integer> cabinRange(Flight__c flight, String cabin) {
    Integer economy = capacity(flight.Aircraft__r.Economy_Seats__c);
    Integer business = capacity(flight.Aircraft__r.Business_Seats__c);
    Integer first = capacity(flight.Aircraft__r.First_Class_Seats__c);

    Integer start = 0;
    for (String current : Constants.CABIN_ORDER) {
      Integer size = current == 'Economy'
        ? economy
        : (current == 'Business' ? business : first);
      if (current == cabin) {
        if (size <= 0) {
          throw new SeatUnavailableException(
            'This aircraft has no ' + cabin + ' seats.'
          );
        }
        return new List<Integer>{ start, start + size };
      }
      start += size;
    }
    throw new ValidationException('Unknown cabin: ' + cabin);
  }

  private static Integer capacity(Decimal fieldValue) {
    return fieldValue != null ? fieldValue.intValue() : 0;
  }

  @TestVisible
  private static String seatCode(Integer index) {
    Integer row = index / Constants.SEATS_PER_ROW + 1;
    String letter = 'ABCDEF'
      .substring(
        Math.mod(index, Constants.SEATS_PER_ROW),
        Math.mod(index, Constants.SEATS_PER_ROW) + 1
      );
    return String.valueOf(row) + letter;
  }
}
