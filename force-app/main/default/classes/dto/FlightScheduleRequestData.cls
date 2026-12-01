/**
 * Body for POST /skybridge/v1/flights — schedules a local Flight__c (Pending
 * publish) the same way as SchedulingController.scheduleFlight.
 */
public class FlightScheduleRequestData {
  public String originIata;
  public String destinationIata;
  public String flightNumber;
  public String airlineId;
  public Datetime departure;
  public Decimal baseFare;
  public Integer seatsTotal;
}
