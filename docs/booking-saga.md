# Booking saga

> Generated: 2026-11-28  
> Commit: prettier on openapi.yaml (`08ddd58`)  
> Keyword: booking-saga

## Overview

Booking create and hub confirmation use an async saga: validate and allocate seats locally, insert `Booking__c` / `Ticket__c` as Pending, publish `Booking_Requested__e`, return **202**, then confirm each ticket against SondaHub via `BookingConfirmationQueueable`. Cancel and cabin change use a second event (`Booking_Modification_Requested__e`) when the booking is already Confirmed on the hub.

Idempotency is first-class: create uses `Idempotency-Key` → `Booking__c.Idempotency_Key__c`; modifications use `Modification_Idempotency_Key__c`.

## Booking status lifecycle

![Booking status states](images/booking-status-states.png)

### Node Descriptions

| Node ID           | Label            | Description                                                                         |
| ----------------- | ---------------- | ----------------------------------------------------------------------------------- |
| `Draft`           | Draft            | Reserved for channel intake not yet submitted; expired by `DraftExpirySchedulable`. |
| `Pending`         | Pending          | Local seats held; awaiting or in hub confirmation.                                  |
| `Confirmed`       | Confirmed        | All tickets confirmed with locators.                                                |
| `PartiallyFailed` | Partially Failed | Mixed ticket outcomes after confirmation.                                           |
| `Failed`          | Failed           | All tickets failed or stale Pending swept.                                          |
| `Cancelled`       | Cancelled        | Local cancel (Draft/Pending) or hub cancel after Confirmed.                         |

## Confirmation saga (sequence)

![Booking confirmation saga](images/booking-confirmation-saga.png)

### Node Descriptions

| Node ID  | Label                        | Description                                                                              |
| -------- | ---------------------------- | ---------------------------------------------------------------------------------------- |
| `Client` | API Client                   | OAuth client calling Apex REST.                                                          |
| `REST`   | BookingRestResource          | Parses JSON, idempotency, HTTP mapping.                                                  |
| `BS`     | BookingService               | Allocates seats, inserts rows, publishes PE.                                             |
| `Seat`   | SeatInventoryService         | Locks flight, picks free seats, decrements availability.                                 |
| `DAO`    | BookingDao / TicketDao       | Persist booking and tickets; later apply outcomes.                                       |
| `PE`     | Booking_Requested__e         | After-commit platform event carrying `Booking_Id__c`.                                    |
| `Trig`   | BookingRequestedTrigger      | Thin trigger → `BookingRequestedTriggerHandler`.                                         |
| `Q`      | BookingConfirmationQueueable | Up to 90 CreateBooking callouts, then bulk DML.                                          |
| `GW`     | SondaFlightsGateway          | SOAP CreateBooking + session replay.                                                     |
| `Hub`    | SondaHub SOAP                | External mock reservation system.                                                        |
| `Fin`    | BookingConfirmationFinalizer | On unhandled queueable crash: fail bookings, release seats, publish `Booking_Failed__e`. |

## Modification flow

![Booking modification flow](images/booking-modification-flow.png)

### Node Descriptions

| Node ID                    | Label                        | Description                                                                 |
| -------------------------- | ---------------------------- | --------------------------------------------------------------------------- |
| `Start`                    | PATCH entry                  | `PATCH /skybridge/v1/bookings/{bookingNumber}`.                             |
| `Replay`                   | Idempotency replay           | Known `Modification_Idempotency_Key__c` returns current status.             |
| `LocalCancel`              | Local cancel                 | Draft/Pending: cancel without hub call (200).                               |
| `MarkCancel` / `MarkCabin` | Stash pending action         | Sets `Pending_Modification__c` and publishes PE (202).                      |
| `ModQ`                     | BookingModificationQueueable | SOAP `UpdateBooking` then local outcome write.                              |
| `AllocNew`                 | Cabin re-seat                | Allocates new cabin seats; stores `Previous_Seat__c` / `Previous_Cabin__c`. |

### Cancel rules

| Current status               | Behavior                              |
| ---------------------------- | ------------------------------------- |
| Draft / Pending              | Local cancel + seat release → **200** |
| Confirmed / Partially Failed | PE + queueable hub update → **202**   |
| Cancelled / Failed           | **409** Conflict                      |
| Other                        | **409** Conflict                      |

### Change cabin rules

- Requires Confirmed booking and all Confirmed tickets.
- Single-flight bookings only.
- New seats allocated before PE; old seats released locally; hub sync via `UpdateBooking`.

## Recovery: DraftExpirySchedulable

Two cron jobs (`:00` and `:30`) via `DraftExpirySchedulable.scheduleDefault()` (post-deploy script).

| Sweep         | Threshold  | Action                                           |
| ------------- | ---------- | ------------------------------------------------ |
| Stale Draft   | 24 hours   | Cancel + release seats                           |
| Stale Pending | 24 hours   | Fail + release seats + `Booking_Failed__e`       |
| Stuck Pending | 15 minutes | Re-enqueue confirmation (lossy enqueue recovery) |

## REST surface (booking)

| Method | Path                        | Result                          |
| ------ | --------------------------- | ------------------------------- |
| POST   | `/bookings`                 | 202 Pending (+ Idempotency-Key) |
| GET    | `/bookings/{bookingNumber}` | 200 status + tickets            |
| PATCH  | `/bookings/{bookingNumber}` | 200 local / 202 async           |

Status payloads may include `flightId` and `failureReason` once known (`BookingStatusData`). Full `/skybridge/v1` catalog (flights + countries too): [api/README.md](api/README.md). Schemas: [api/openapi.yaml](api/openapi.yaml).

## Related files

| File                                                              | Purpose                             |
| ----------------------------------------------------------------- | ----------------------------------- |
| `classes/controllers/BookingRestResource.cls`                     | REST create / status / PATCH        |
| `classes/dto/BookingPatchRequestData.cls`                         | PATCH cancel / changeCabin body     |
| `classes/services/BookingService.cls`                             | Intake + modification orchestration |
| `classes/async/BookingConfirmationQueueable.cls`                  | Hub CreateBooking batch             |
| `classes/async/BookingConfirmationFinalizer.cls`                  | Crash cleanup                       |
| `classes/async/BookingModificationQueueable.cls`                  | Hub UpdateBooking                   |
| `classes/async/DraftExpirySchedulable.cls`                        | Recovery sweeps                     |
| `triggers/BookingRequestedTrigger.trigger`                        | PE → enqueue                        |
| `triggers/BookingModificationTrigger.trigger`                     | PE → enqueue                        |
| `scripts/apex/post/scheduleDraftExpiry.apex`                      | Post-deploy schedule                |
| `scripts/apex/post/assignBookingApiAccessToAutomatedProcess.apex` | Permset for Automated Process       |

## Notes

- Confirmation enqueue is intentionally lossy while a job is active; the 15-minute stuck sweep recovers skipped bookings.
- Ticket ↔ SondaHub booking is 1:1 (one CreateBooking callout per ticket).
- `Booking_API_Access` must be assigned to Automated Process so PE → queueable callouts can use the SondaHub external credential principal.
- LWC status: Agent listens to `Booking_Confirmed__e` / `Booking_Failed__e` via empApi (filter `Idempotency_Key__c`); Portal cannot subscribe on LWR and uses manual Refresh against `BookingController` status methods. Controller does not publish outcome events.
