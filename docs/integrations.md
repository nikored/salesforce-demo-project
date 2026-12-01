# Integrations

> Generated: 2026-11-28  
> Commit: prettier on openapi.yaml (`08ddd58`)  
> Keyword: integrations

## Overview

SkyBridge consumes two external systems and exposes one inbound REST API. Outbound traffic always goes through Named Credentials / External Credentials so secrets never live in Apex. The SondaHub session token is special: the hub is stateless and only persists writes for callers that replay `X-Sondahub-Session`.

## Country cache (REST Countries)

![Country cache flow](images/country-cache-flow.png)

### Node Descriptions

| Node ID                                   | Label                     | Description                                                        |
| ----------------------------------------- | ------------------------- | ------------------------------------------------------------------ |
| `Req`                                     | getByTerm                 | Entry from LWC / REST `GET /countries/{iso2}`.                     |
| `Cache`                                   | Country_Profile__c lookup | By ISO-2 or name via `CountryProfileDao`.                          |
| `Fresh`                                   | TTL check                 | Fresh if `Last_Synced__c` within 30 days.                          |
| `Callout`                                 | RestCountriesClient       | Named Credential callout.                                          |
| `Upsert`                                  | upsertByIso2              | Persist synced profile.                                            |
| `ServeCache` / `ServeLive` / `ServeStale` | Response modes            | Cache hit, fresh callout, or degrade gracefully.                   |
| `Resync`                                  | resync                    | Forces a callout ignoring TTL (errors surface; no stale fallback). |

### Credentials

| Metadata                                    | Role                                            |
| ------------------------------------------- | ----------------------------------------------- |
| `namedCredentials/RestCountries_NC`         | Callout endpoint                                |
| `externalCredentials/RestCountries_ExtCred` | Auth principal                                  |
| `permissionsets/Rest_Countries_Access`      | Grants principal + UserExternalCredential read  |
| CSP Trusted Site `Flags_CDN`                | `https://flags.restcountries.com` for LWC flags |

Quota object `Integration_Quota__c` is modeled for the 1,000 calls/month free tier; enforcement continues to mature alongside the client.

## SondaHub SOAP (Flights)

| Piece                                  | Role                                                                                                      |
| -------------------------------------- | --------------------------------------------------------------------------------------------------------- |
| `SondaFlightsSoapStub`                 | Hand-authored WSDL2Apex-style stub (List/Create for airports, airlines, flights, bookings; UpdateBooking) |
| `IFlightSoapGateway`                   | Interface for DI                                                                                          |
| `SondaFlightsGateway`                  | Only stub consumer: faults → `IntegrationException`, audit rows, session header                           |
| `SessionTokenStore`                    | Loads/stores encrypted token on `Integration_Session__c`                                                  |
| `namedCredentials/SondaHub_NC`         | `callout:SondaHub_NC/soap/flights`                                                                        |
| `externalCredentials/SondaHub_ExtCred` | Anonymous Custom-protocol principal (access via permsets)                                                 |

### Gateway operations used

| Method                                          | Used by                       |
| ----------------------------------------------- | ----------------------------- |
| `listAirports` / `listAirlines` / `listFlights` | Flight scheduling route check |
| `createFlight`                                  | FlightPublishQueueable        |
| `createBooking`                                 | BookingConfirmationQueueable  |
| `updateBooking`                                 | BookingModificationQueueable  |

### Session token rules

1. Read latest token from `Integration_Session__c` before callouts.
2. Send as HTTP header `X-Sondahub-Session` (and/or SOAP session header as implemented).
3. Buffer the newest returned token + log rows in memory; persist only via `SondaFlightsGateway.flush()` after callouts complete.
4. Serialize writers (single active publish/confirm/modify job) so two queueables cannot clobber each other’s tokens.

## Inbound REST

Base path: `/services/apexrest/skybridge/v1`. Router: `BookingRestResource`.

| Method | Path                        | Service                                            |
| ------ | --------------------------- | -------------------------------------------------- |
| POST   | `/bookings`                 | `BookingService.createPendingBooking`              |
| GET    | `/bookings/{bookingNumber}` | `BookingDao` + tickets                             |
| PATCH  | `/bookings/{bookingNumber}` | cancel / changeCabin (`BookingPatchRequestData`)   |
| POST   | `/flights`                  | `FlightSchedulingService.scheduleFlight`           |
| GET    | `/flights`                  | `FlightSchedulingService.checkFlights` (+ filters) |
| GET    | `/countries/{iso2}`         | `CountryProfileService.getByTerm`                  |

| Header / DTO                              | Role                                                                                        |
| ----------------------------------------- | ------------------------------------------------------------------------------------------- |
| `Idempotency-Key`                         | Create → `Booking__c.Idempotency_Key__c`; PATCH → `Modification_Idempotency_Key__c`         |
| `BookingRequestData`                      | `POST /bookings` body                                                                       |
| `BookingPatchRequestData`                 | `PATCH` body (`action`: cancel \| changeCabin, optional `cabin`)                            |
| `FlightScheduleRequestData`               | `POST /flights` body                                                                        |
| `ConflictException` / `NotFoundException` | HTTP **409** / **404** (plus `SeatUnavailableException` → 409, `ValidationException` → 422) |

Auth: OAuth 2.0 via External Client App (see `_AgentDocs/ExternalClientApp-Postman_Tests.md`). Spec: [api/openapi.yaml](api/openapi.yaml). Overview: [api/README.md](api/README.md). Postman: [api/SkyBridge.postman_collection.json](api/SkyBridge.postman_collection.json).

## Integration logging

`Integration_Log__c` stores direction, pattern, endpoint/operation, HTTP/fault codes, correlation id, retry count, and masked request/response payloads (`Masker` strips sensitive passenger data).

## Related files

| File                                          | Purpose                 |
| --------------------------------------------- | ----------------------- |
| `classes/controllers/BookingRestResource.cls` | Inbound HTTP router     |
| `classes/dto/BookingPatchRequestData.cls`     | PATCH body DTO          |
| `classes/dto/FlightScheduleRequestData.cls`   | POST /flights body      |
| `classes/util/ConflictException.cls`          | Domain → HTTP 409       |
| `classes/util/NotFoundException.cls`          | Domain → HTTP 404       |
| `classes/integration/RestCountriesClient.cls` | REST Countries client   |
| `classes/integration/SondaFlightsGateway.cls` | SOAP gateway            |
| `classes/integration/SessionTokenStore.cls`   | Token singleton         |
| `classes/util/Masker.cls`                     | Payload redaction       |
| `docs/api/openapi.yaml`                       | Inbound API contract    |
| `docs/api/README.md`                          | Human-readable API      |
| `scripts/apex/addTestData.apex`               | Org seed for REST demos |

## Notes

- Mermaid API diagrams for this documentation are generated via `https://api.mermaid.ai` (beta); do not treat that service as a production dependency of SkyBridge itself.
- Salesforce Connect / OData virtualization against SondaHub is researched in ProjectGoals but not implemented (session token cannot be carried).
