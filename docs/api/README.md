# SkyBridge inbound REST (`/skybridge/v1`)

> Generated: 2026-11-30  
> Keyword: skybridge-rest-api

Human-readable companion to [openapi.yaml](openapi.yaml) and [SkyBridge.postman_collection.json](SkyBridge.postman_collection.json). Implementation: `BookingRestResource` (`urlMapping=/skybridge/v1/*`).

## Base URL

```
https://{myDomain}.my.salesforce.com/services/apexrest/skybridge/v1
```

Auth: OAuth 2.0 via the Postman_Tests External Client App (`_AgentDocs/ExternalClientApp-Postman_Tests.md`). Assign `Booking_API_Access` (and related principals) to the integration user.

## Endpoints

| Method | Path | Service | Success |
|--------|------|---------|---------|
| `POST` | `/bookings` | `BookingService.createPendingBooking` | **202** Pending (+ `Idempotency-Key`); **200** on replay |
| `GET` | `/bookings/{bookingNumber}` | `BookingDao` + tickets | **200** status (+ `flightId` / `failureReason` when known) |
| `PATCH` | `/bookings/{bookingNumber}` | cancel / `changeCabin` | **200** local, **202** hub async |
| `POST` | `/flights` | `FlightSchedulingService.scheduleFlight` | **202** with `flightId` (publish continues async) |
| `GET` | `/flights` | `FlightSchedulingService.checkFlights` | **200** hub + local route flights |
| `GET` | `/countries/{iso2}` | `CountryProfileService.getByTerm` | **200** cached country brief |

### Query params (`GET /flights`)

| Param | Required | Notes |
|-------|----------|-------|
| `origin` | yes | ISO-2 country |
| `destination` | yes | ISO-2 country |
| `date` | no | `YYYY-MM-DD` |
| `cabin` | no | Economy / Business / First |
| `limit` | no | default 50, max 200 |

Hub-only rows return `recordId: null` and are not bookable via `POST /bookings` until a local `Flight__c` exists. Prefer `POST /flights` (or the scheduler UI) after a route check so airports exist locally.

### `PATCH /bookings` body

```json
{ "action": "cancel" }
```

```json
{ "action": "changeCabin", "cabin": "Business" }
```

Optional header: `Idempotency-Key` → `Booking__c.Modification_Idempotency_Key__c`.

## HTTP status map

| Exception / case | Status |
|------------------|--------|
| Validation / integration fault | **422** |
| `SeatUnavailableException` / `ConflictException` | **409** |
| `NotFoundException` | **404** |
| Bad path | **400** |
| Unhandled / unexpected DML | **500** |
| Create accepted | **202** |
| Idempotent replay / local cancel complete | **200** |

Domain exceptions stay domain-shaped until `BookingRestResource` translates them.

## Supporting types (Apex)

| Type | Role |
|------|------|
| `BookingRequestData` | `POST /bookings` body |
| `BookingPatchRequestData` | `PATCH /bookings` body (`action`, `cabin`) |
| `BookingStatusData` | Status payload (`bookingNumber`, tickets, `flightId`, `failureReason`, …) |
| `FlightScheduleRequestData` | `POST /flights` body |
| `FlightData` | Route-check / search rows (`recordId` set for local flights) |
| `ConflictException` / `NotFoundException` | Mapped to 409 / 404 |
| `Constants.cabinToSonda` / `cabinFromSonda` | Cabin case mapping for SOAP |

## Seed script

`scripts/apex/addTestData.apex` seeds a full mock org (countries, airports, airlines, aircraft, flights, bookings, tickets, crew) for manual REST/Postman exercises. Run:

```bash
sf apex run --file scripts/apex/addTestData.apex
```

## Related docs

| Doc | Focus |
|-----|-------|
| [../integrations.md](../integrations.md) | Credentials, gateway ops, inbound table |
| [../booking-saga.md](../booking-saga.md) | Create / confirm / PATCH cancel & cabin |
| [../flight-scheduling.md](../flight-scheduling.md) | Route check + schedule + publish |
| [../security.md](../security.md) | `Booking_API_Access` and OAuth user |
