# Architecture

> Generated: 2026-11-28  
> Commit: prettier on openapi.yaml (`08ddd58`)  
> Keyword: architecture-layers

## Overview

SkyBridge follows a layered MVC-style Apex architecture. UI and REST entry points stay thin: they parse input, translate errors to Aura/HTTP responses, and delegate to services. Services own business rules and orchestration. DAOs own SOQL/DML. Gateways wrap external callouts behind interfaces so tests can inject stubs and mocks.

Salesforce is the planning and CRM system of record for flights, bookings, and tickets. SondaHub is the external reservation mock (SOAP) for seats, locators, and published flights. REST Countries supplies destination country metadata, cached locally to respect a tight free-tier quota.

## Layered architecture

![Layered architecture](images/architecture-layers.png)

### Node Descriptions

| Node ID                                           | Label                              | Description                                                                                               |
| ------------------------------------------------- | ---------------------------------- | --------------------------------------------------------------------------------------------------------- |
| `LWC`                                             | LWC UI                             | Dispatcher Lightning components under `force-app/main/default/lwc/` (flight scheduler, country explorer). |
| `REST`                                            | REST API                           | Apex REST router `BookingRestResource` at `/skybridge/v1/*`.                                              |
| `FutureUX`                                        | Experience ticket buys / FSM sales | Planned UX: Experience `buyTicketsWizard` + FSM `ticketSalesConsole` (same `BookingService`).             |
| `CountryCtrl`                                     | CountryController                  | `@AuraEnabled` controller for country search, profile load, and resync.                                   |
| `SchedCtrl`                                       | SchedulingController               | `@AuraEnabled` controller for route check, schedule, and publish status.                                  |
| `RestRes`                                         | BookingRestResource                | HTTP verb router for bookings, flights, and countries.                                                    |
| `CountrySvc`                                      | CountryProfileService              | Cache-first country lookups with 30-day TTL and stale fallback.                                           |
| `FlightSvc`                                       | FlightSchedulingService            | Route check against SondaHub and local `Flight__c` insert + publish enqueue.                              |
| `BookingSvc`                                      | BookingService                     | Pending booking intake, cancel, change cabin; publishes platform events.                                  |
| `SeatSvc`                                         | SeatInventoryService               | FOR UPDATE seat allocation from aircraft cabin maps.                                                      |
| `CountryDao` … `AircraftDaoN`                     | DAO layer                          | All SOQL/DML for custom objects; no business rules.                                                       |
| `RestClient`                                      | RestCountriesClient                | HTTP client for REST Countries Named Credential.                                                          |
| `SoapGw`                                          | SondaFlightsGateway                | Sole consumer of the SOAP stub; session token + audit logs.                                               |
| `SessionStore`                                    | SessionTokenStore                  | Singleton persistence of SondaHub session token in `Integration_Session__c`.                              |
| `FlightPub` / `BookConf` / `BookMod` / `DraftExp` | Async workers                      | Queueables and schedulable for publish, confirm, modify, recovery.                                        |
| `RestCountries` / `SondaHub`                      | External systems                   | Public demo APIs consumed by the org.                                                                     |

## Package layout

```
force-app/main/default/
├── applications/          Flight_Schedule_Manager
├── classes/
│   ├── async/             Queueable, Finalizer, Schedulable
│   ├── controllers/       Aura + REST
│   ├── dao/
│   ├── dto/
│   ├── integration/       Gateways, stub, session store
│   ├── services/          Business logic + trigger handlers
│   ├── tests/
│   └── util/              Exceptions, Constants, Masker
├── externalClientApps/    OAuth External Client Apps (CI / Postman)
├── externalCredentials/   RestCountries_ExtCred, SondaHub_ExtCred
├── flexipages/            Home FlexiPage
├── lwc/                   country*, flight*
├── namedCredentials/      RestCountries_NC, SondaHub_NC
├── objects/               Custom objects + platform events
├── permissionsets/
├── tabs/
└── triggers/              Logic-less; handlers in services/
```

## Design principles

1. **Interfaces at boundaries** — `IBookingService`, `IFlightSchedulingService`, `ISeatInventoryService`, `IFlightSoapGateway`, `IRestCountriesClient`; `@TestVisible` constructors inject stubs.
2. **Callouts before DML** — queueables collect outcomes in memory, then one bulk write + `SondaFlightsGateway.flush()`.
3. **Serialized writers** — publish/confirm/modify queueables guard on active `AsyncApexJob` rows so Sonda session tokens do not race.
4. **DTOs at every edge** — `CountryData`, `FlightData`, `BookingRequestData`, `BookingStatusData`, etc.
5. **One trigger per object** — `FlightTrigger`, `BookingRequestedTrigger`, `BookingModificationTrigger` delegate to handlers.
6. **Exceptions stay domain-shaped until the controller** — `ValidationException` → 422, `ConflictException` / `SeatUnavailableException` → 409, `NotFoundException` → 404.

## Key components

- `BookingRestResource` — inbound REST orchestration entry
- `BookingService` / `SeatInventoryService` — booking + inventory
- `FlightSchedulingService` / `FlightPublishQueueable` — schedule + publish
- `CountryProfileService` / `RestCountriesClient` — country cache
- `SondaFlightsGateway` / `SessionTokenStore` — SOAP + session replay

## Related files

| File                                                                 | Purpose                              |
| -------------------------------------------------------------------- | ------------------------------------ |
| `force-app/main/default/classes/controllers/BookingRestResource.cls` | REST router                          |
| `force-app/main/default/classes/services/BookingService.cls`         | Booking orchestration                |
| `force-app/main/default/classes/integration/SondaFlightsGateway.cls` | SOAP gateway                         |
| `sfdx-project.json`                                                  | Package dir + API 68.0               |
| `package.json`                                                       | npm scripts (Prettier, ESLint, Jest) |

## Notes

- Experience Cloud ticket buys (`buyTicketsWizard`) and Flight Schedule Manager employee ticket sales (`ticketSalesConsole`) are planned; both reuse `BookingService` without duplicating seat or saga logic. Flight booking stays in FSM (`flightScheduler`) — there is no separate Ticket Sales app.
- Custom metadata types `Integration_Setting__mdt` / `Crew_Rule__mdt` are designed but not yet in source.
