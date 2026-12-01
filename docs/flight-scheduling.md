# Flight scheduling

> Generated: 2026-11-28  
> Commit: prettier on openapi.yaml (`08ddd58`)  
> Keyword: flight-scheduling

## Overview

Dispatchers use the Flight Schedule Manager Lightning app (or REST `POST /flights`) to inspect a route on SondaHub and schedule a new local `Flight__c`. The SOAP `CreateFlight` write runs asynchronously in `FlightPublishQueueable` so the interactive transaction never hits the callout-after-DML limit.

## Publish flow

![Flight publish flow](images/flight-publish-flow.png)

### Node Descriptions

| Node ID | Label                   | Description                                                                |
| ------- | ----------------------- | -------------------------------------------------------------------------- |
| `UI`    | flightScheduler LWC     | Home-page parent: route check → datatable → schedule form → Pending badge. |
| `SC`    | SchedulingController    | Aura-enabled façade over `FlightSchedulingService`.                        |
| `FS`    | FlightSchedulingService | Callouts first for route check; local insert + enqueue for schedule.       |
| `GW`    | SondaFlightsGateway     | ListAirports / ListAirlines / ListFlights / CreateFlight.                  |
| `Hub`   | SondaHub                | Mock SOAP flights service.                                                 |
| `DAO`   | FlightDao / AirportDao  | Cache-through airports/airlines; insert and publish outcome updates.       |
| `Q`     | FlightPublishQueueable  | Chunked publish (50), re-enqueue while Pending remain; single active job.  |

## Route check (`checkFlights`)

1. Resolve first SondaHub airport for origin and destination ISO-2 countries.
2. Call `listAirlines` and `listFlights(originIata, destIata)` — all callouts before DML.
3. Append locally Scheduled + Published flights for the route (hub never echoes them back).
4. Upsert airports/airlines into Salesforce (cache-through).

REST equivalent: `GET /flights?origin=&destination=` with optional `date`, `cabin`, `limit`.

## Schedule (`scheduleFlight`)

Requires airports already known locally (run a route check first).

Creates `Flight__c` with:

- `Status__c = Scheduled`
- `Publish_Status__c = Pending`
- arrival = departure + 2 hours (default)
- `Seats_Total__c` / `Seats_Available__c` (default 180)
- airline lookup by SondaHub numeric external id

Then `FlightPublishQueueable.enqueue()`.

REST: `POST /flights` → **202** with `flightId` (usable immediately in `POST /bookings`).

## Publish queueable details

| Concern         | Behavior                                                   |
| --------------- | ---------------------------------------------------------- |
| Chunk size      | 50 flights per execution                                   |
| Isolation       | Per-flight try/catch; one failure does not block the batch |
| Serialization   | Only one active `FlightPublishQueueable` job               |
| Correlation key | `External_Id__c = {localId}-{sondaId}`                     |
| Flush           | `SondaFlightsGateway.flush()` once per execution           |

`FlightTrigger` / `FlightTriggerHandler` support additional flight-side automation (status-related); publish itself is driven by the queueable after insert.

## Related files

| File                                                         | Purpose                                              |
| ------------------------------------------------------------ | ---------------------------------------------------- |
| `classes/services/FlightSchedulingService.cls`               | Route check + schedule                               |
| `classes/dto/FlightScheduleRequestData.cls`                  | REST `POST /flights` body                            |
| `classes/dto/FlightData.cls`                                 | Route-check / search DTO (`recordId` for local rows) |
| `classes/controllers/BookingRestResource.cls`                | REST `GET/POST /flights`                             |
| `classes/async/FlightPublishQueueable.cls`                   | SOAP CreateFlight batch                              |
| `classes/controllers/SchedulingController.cls`               | LWC Apex API                                         |
| `lwc/flightScheduler/`                                       | Dispatcher UI                                        |
| `applications/Flight_Schedule_Manager.app-meta.xml`          | Lightning app                                        |
| `flexipages/Flight_Schedule_Manager_Home.flexipage-meta.xml` | Home layout                                          |

## Notes

- Origin-home aircraft pre-check before publish is intentionally disabled (backlog); orphans on the hub are possible if publish succeeds then local rules fail.
- Airport-level picking in the UI is planned; today the first hub airport per country is used.
