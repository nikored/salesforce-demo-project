/**
 * Recovery sweep for the booking saga (ProjectGoals §5.6 "30-minute cleanup
 * of stale Draft bookings", extended to the saga states):
 *
 * 1. Draft bookings older than STALE_DRAFT_AGE_HOURS were never submitted
 *    by their channel → Cancelled, seats released.
 * 2. Pending bookings older than STALE_PENDING_AGE_HOURS whose confirmation
 *    never completed → Failed, seats released, Booking_Failed__e published.
 * 3. Pending bookings older than STUCK_PENDING_AGE_MINUTES that never got a
 *    queueable slot (the guarded enqueue skips while a job is active) →
 *    re-enqueued; group 2 already claimed the older ones.
 *
 * The sweep is idempotent: re-running it over a clean set is a no-op.
 */
public class DraftExpirySchedulable implements Schedulable {
  public static final String JOB_NAME_ON_HOUR = 'SkyBridge Draft Expiry Sweep :00';
  public static final String JOB_NAME_HALF_HOUR = 'SkyBridge Draft Expiry Sweep :30';
  /** Top of the hour — System.schedule rejects step/list minute syntax. */
  public static final String CRON_ON_HOUR = '0 0 * * * ?';
  /** Half past the hour — pairs with CRON_ON_HOUR for a 30-minute cadence. */
  public static final String CRON_HALF_HOUR = '0 30 * * * ?';

  public void execute(SchedulableContext context) {
    sweep(Datetime.now());
  }

  /**
   * Idempotent post-deploy helper: aborts any prior SkyBridge draft-expiry
   * jobs, then schedules two hourly triggers (:00 and :30) for a 30-minute
   * cadence (ProjectGoals §5.6). Call from scripts/apex after deploy
   * (see scripts/apex/post/scheduleDraftExpiry.apex).
   *
   * @return Id of the :00 job (the :30 job is also registered).
   */
  public static Id scheduleDefault() {
    Set<String> names = new Set<String>{ JOB_NAME_ON_HOUR, JOB_NAME_HALF_HOUR };
    for (CronTrigger existing : [
      SELECT Id
      FROM CronTrigger
      WHERE CronJobDetail.Name IN :names
      WITH SYSTEM_MODE
    ]) {
      System.abortJob(existing.Id);
    }
    System.schedule(
      JOB_NAME_HALF_HOUR,
      CRON_HALF_HOUR,
      new DraftExpirySchedulable()
    );
    return System.schedule(
      JOB_NAME_ON_HOUR,
      CRON_ON_HOUR,
      new DraftExpirySchedulable()
    );
  }

  /**
   * The sweep itself, parameterized on "now" so tests can age the staleness
   * thresholds without backdating records.
   */
  @TestVisible
  private void sweep(Datetime now) {
    BookingDao bookingDao = new BookingDao();
    TicketDao ticketDao = new TicketDao();

    Set<Id> stalePendingIds = new Set<Id>();
    for (
      Booking__c booking : bookingDao.findStalePending(
        now.addHours(-Constants.STALE_PENDING_AGE_HOURS)
      )
    ) {
      stalePendingIds.add(booking.Id);
    }

    expire(
      bookingDao.findStaleDrafts(
        now.addHours(-Constants.STALE_DRAFT_AGE_HOURS)
      ),
      'Cancelled',
      ticketDao
    );
    expire(
      bookingDao.findStalePending(
        now.addHours(-Constants.STALE_PENDING_AGE_HOURS)
      ),
      'Failed',
      ticketDao
    );

    List<Id> reenqueue = new List<Id>();
    for (
      Booking__c booking : bookingDao.findStuckPending(
        now.addMinutes(-Constants.STUCK_PENDING_AGE_MINUTES)
      )
    ) {
      if (!stalePendingIds.contains(booking.Id)) {
        reenqueue.add(booking.Id);
      }
    }
    BookingConfirmationQueueable.enqueue(reenqueue);
  }

  /**
   * Flips a set of bookings to the terminal status, releases their tickets
   * (which also frees the (Flight, Seat) unique keys) and gives the seats
   * back to each flight under the inventory lock.
   */
  private static void expire(
    List<Booking__c> bookings,
    String status,
    TicketDao ticketDao
  ) {
    if (bookings.isEmpty()) {
      return;
    }
    Set<Id> bookingIds = new Set<Id>();
    for (Booking__c booking : bookings) {
      bookingIds.add(booking.Id);
    }
    List<Ticket__c> tickets = ticketDao.findByBookingIds(bookingIds);

    List<Booking__c> outcomes = new List<Booking__c>();
    List<Booking_Failed__e> events = new List<Booking_Failed__e>();
    for (Booking__c booking : bookings) {
      Booking__c outcome = new Booking__c(Id = booking.Id, Status__c = status);
      if (status == 'Failed') {
        outcome.Failure_Reason__c = 'The booking was never confirmed and has expired.';
        events.add(
          new Booking_Failed__e(
            Booking_Id__c = booking.Id,
            Booking_Number__c = booking.Name,
            Error_Code__c = 'ConfirmationTimeout',
            Error_Message__c = outcome.Failure_Reason__c
          )
        );
      }
      outcomes.add(outcome);
    }
    new BookingDao().updateOutcomes(outcomes);
    ticketDao.releaseTickets(tickets, status);

    Map<Id, Integer> countsByFlight = new Map<Id, Integer>();
    for (Ticket__c ticket : tickets) {
      Integer count = countsByFlight.containsKey(ticket.Flight__c)
        ? countsByFlight.get(ticket.Flight__c)
        : 0;
      countsByFlight.put(ticket.Flight__c, count + 1);
    }
    ISeatInventoryService seats = new SeatInventoryService();
    for (Id flightId : countsByFlight.keySet()) {
      seats.releaseSeats(flightId, countsByFlight.get(flightId));
    }
    if (!events.isEmpty()) {
      EventBus.publish(events);
    }
  }
}
