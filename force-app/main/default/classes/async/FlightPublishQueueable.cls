/**
 * Publishes Pending Flight__c records to SondaHub via SOAP CreateFlight.
 *
 * Batched by design: one execution sweeps up to CHUNK_SIZE Pending flights
 * (the platform allows 100 callouts per transaction) and re-enqueues itself
 * while more remain. All callouts happen before any DML — outcomes are
 * collected in memory and written in one bulk update plus one log flush,
 * because a callout after uncommitted DML is rejected by the platform.
 *
 * Writers are serialized through enqueue(): only one publish job may be
 * active at a time. Besides saving queueable slots, this avoids the
 * SondaHub session-token race where two concurrent writers carry stale
 * tokens and one write vanishes (ProjectGoals §5.3, ADR candidate).
 *
 * Each flight is published in its own try/catch: one bad flight is marked
 * Failed without blocking the rest of the batch. Retry/back-off via
 * Transaction Finalizers is a planned follow-up (ProjectGoals §5.6).
 */
public class FlightPublishQueueable implements Queueable, Database.AllowsCallouts {
  @TestVisible
  private static final Integer CHUNK_SIZE = 50;

  /**
   * Enqueues a publish sweep unless one is already queued or running.
   */
  public static void enqueue() {
    Integer active = [
      SELECT COUNT()
      FROM AsyncApexJob
      WHERE
        ApexClass.Name = 'FlightPublishQueueable'
        AND Status IN ('Holding', 'Queued', 'Preparing', 'Processing')
    ];
    if (active == 0) {
      System.enqueueJob(new FlightPublishQueueable());
    }
  }

  public void execute(QueueableContext context) {
    FlightDao flightDao = new FlightDao();
    List<Flight__c> pending = flightDao.findPendingForPublish(CHUNK_SIZE);
    // BACKLOG: re-enable origin-home aircraft pre-check before callouts.
    // Set<Id> originsNeedingAircraft = new Set<Id>();
    // for (Flight__c flight : pending) {
    //   if (flight.Aircraft__c == null && flight.Origin_Airport__c != null) {
    //     originsNeedingAircraft.add(flight.Origin_Airport__c);
    //   }
    // }
    // Set<Id> originsWithAircraft = homeAirportsWithActiveAircraft(
    //   originsNeedingAircraft
    // );

    SondaFlightsGateway gateway = new SondaFlightsGateway();
    List<Flight__c> outcomes = new List<Flight__c>();
    for (Flight__c flight : pending) {
      outcomes.add(publishOne(gateway, flight));
    }
    flightDao.updatePublishOutcomes(outcomes);
    SondaFlightsGateway.flush();

    if (flightDao.hasPendingForPublish()) {
      System.enqueueJob(new FlightPublishQueueable());
    }
  }

  /**
   * Publishes one flight; any failure (SOAP fault or missing airline id) is
   * captured as a Failed outcome instead of breaking the batch.
   * BACKLOG: restore the origin-home aircraft pre-check (before callout) so a
   * blocked publish does not leave a SondaHub orphan — see Backlog.md.
   */
  private static Flight__c publishOne(
    SondaFlightsGateway gateway,
    Flight__c flight
  ) {
    try {
      // BACKLOG: re-enable — fail without callout when no origin-home aircraft.
      // if (
      //   flight.Aircraft__c == null &&
      //   (flight.Origin_Airport__c == null ||
      //   !originsWithAircraft.contains(flight.Origin_Airport__c))
      // ) {
      //   return new Flight__c(Id = flight.Id, Publish_Status__c = 'Failed');
      // }
      FlightData created = gateway.createFlight(toDraft(flight));
      return new Flight__c(
        Id = flight.Id,
        Publish_Status__c = 'Published',
        External_Id__c = correlationKey(flight.Id, created.externalId)
      );
    } catch (Exception e) {
      return new Flight__c(Id = flight.Id, Publish_Status__c = 'Failed');
    }
  }

  // BACKLOG: re-enable with the origin-home aircraft pre-check above.
  // private static Set<Id> homeAirportsWithActiveAircraft(Set<Id> airportIds) {
  //   Set<Id> withAircraft = new Set<Id>();
  //   for (
  //     Aircraft__c aircraft : new AircraftDao()
  //       .findActiveByHomeAirports(airportIds)
  //   ) {
  //     withAircraft.add(aircraft.Home_Airport__c);
  //   }
  //   return withAircraft;
  // }

  /**
   * SondaHub is a mock service whose created-record ids reset with the seed,
   * so the raw Sonda id is not unique over time and Flight__c.External_Id__c
   * is unique. The stored correlation key prefixes the local record Id:
   * unique per record, still traceable to the upstream id (mock-server
   * artifact, ProjectGoals §12; a real upstream would not need this).
   */
  @TestVisible
  private static String correlationKey(Id flightId, String sondaId) {
    return String.isBlank(sondaId) ? null : flightId + '-' + sondaId;
  }

  private static FlightData toDraft(Flight__c flight) {
    if (
      flight.Airline__r == null ||
      String.isBlank(flight.Airline__r.External_Id__c)
    ) {
      throw new IntegrationException(
        'Flight ' +
          flight.Flight_Number__c +
          ' has no airline with a SondaHub id.'
      );
    }
    FlightData draft = new FlightData();
    draft.flightNumber = flight.Flight_Number__c;
    draft.airlineId = flight.Airline__r.External_Id__c;
    draft.originIata = flight.Origin_Airport__r?.IATA__c;
    draft.destinationIata = flight.Destination_Airport__r?.IATA__c;
    draft.scheduledDeparture = flight.Scheduled_Departure__c;
    draft.scheduledArrival = flight.Scheduled_Arrival__c;
    draft.status = 'scheduled';
    draft.seatsTotal = flight.Seats_Total__c != null
      ? flight.Seats_Total__c.intValue()
      : null;
    draft.baseFare = flight.Base_Fare__c;
    return draft;
  }
}
