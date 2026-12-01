# Data model

> Generated: 2026-11-28  
> Commit: prettier on openapi.yaml (`08ddd58`)  
> Keyword: data-model

## Overview

SkyBridge models a small airline/charter operator: country reference data, airports and airlines synced from SondaHub, aircraft with per-cabin capacities, flights with publish status, bookings and tickets with explicit seats, crew (schema only so far), and integration support objects for logs, session tokens, and API quota.

## Entity relationship diagram

![Data model ER diagram](images/data-model.png)

### Node Descriptions

| Node ID                  | Label               | Description                                                                         |
| ------------------------ | ------------------- | ----------------------------------------------------------------------------------- |
| `Account` / `Contact`    | Standard CRM        | Bookers and (optionally) passengers; `Booking__c.Booker__c` looks up Contact.       |
| `Country_Profile__c`     | Country Profile     | Cached REST Countries row; unique `ISO2__c`.                                        |
| `Airport__c`             | Airport             | IATA unique; lookup to Country Profile; hub `External_Id__c`.                       |
| `Airline__c`             | Airline             | Code unique; hub external id used when scheduling.                                  |
| `Aircraft__c`            | Aircraft            | Tail number unique; Economy/Business/First seat counts drive seat maps.             |
| `Flight__c`              | Flight              | Route, schedule, fare, seats; `Publish_Status__c` Draft/Pending/Published/Failed.   |
| `Booking__c`             | Booking             | Header: status, source, idempotency keys, pending modification, roll-up fare.       |
| `Ticket__c`              | Ticket              | MD child of Booking; one seat + locator per passenger; unique `Flight_Seat_Key__c`. |
| `Crew_Member__c`         | Crew Member         | Pilots/attendants; PII kept off Contact.                                            |
| `Crew_Assignment__c`     | Crew Assignment     | MD to Flight; junction to Crew Member.                                              |
| `Integration_Log__c`     | Integration Log     | Callout audit / dead-letter with masked payloads.                                   |
| `Integration_Session__c` | Integration Session | Encrypted Sonda session token singleton.                                            |
| `Integration_Quota__c`   | Integration Quota   | Monthly REST Countries call counters.                                               |

## Custom objects (summary)

| Object                   | OWD                  | Key fields                                                                                                                 |
| ------------------------ | -------------------- | -------------------------------------------------------------------------------------------------------------------------- |
| `Country_Profile__c`     | Public Read Only     | `ISO2__c`, currencies, languages, flag URL, `Last_Synced__c`, `Source_Status__c`                                           |
| `Airport__c`             | Public Read Only     | `IATA__c`, `Country__c`, geo, `External_Id__c`                                                                             |
| `Airline__c`             | Public Read Only     | `Code__c`, `Alliance__c`, `External_Id__c`                                                                                 |
| `Aircraft__c`            | Private              | `Tail_Number__c`, cabin capacities, `Home_Airport__c`, `Status__c`                                                         |
| `Flight__c`              | Public Read Only     | Number, airline, origin/dest, schedule, seats, fare, `Publish_Status__c`, `External_Id__c`                                 |
| `Booking__c`             | Private              | Status, Source, Idempotency keys, `Pending_Modification__c`, `Failure_Reason__c`, `Synced_With_Remote__c`, `Total_Fare__c` |
| `Ticket__c`              | Controlled by Parent | Cabin, Seat, `Flight_Seat_Key__c`, Locator, Fare, Previous_Seat/Cabin                                                      |
| `Crew_Member__c`         | Private              | Role, license, medical, type ratings                                                                                       |
| `Crew_Assignment__c`     | Controlled by Parent | Flight MD, Crew Member, duty window                                                                                        |
| `Integration_Log__c`     | Private              | Direction, pattern, operation, status, payloads                                                                            |
| `Integration_Session__c` | Private              | Provider, encrypted `Sonda_Token__c`, Version                                                                              |
| `Integration_Quota__c`   | Private              | Provider, Month, Calls_Used/Limit                                                                                          |

## Platform events

All use `PublishAfterCommit`.

| Event                               | Purpose                              | Fields                                        |
| ----------------------------------- | ------------------------------------ | --------------------------------------------- |
| `Booking_Requested__e`              | Saga ingress after Pending insert    | `Booking_Id__c`                               |
| `Booking_Modification_Requested__e` | Cancel / change cabin hub sync       | `Booking_Id__c`, `Action__c`                  |
| `Booking_Confirmed__e`              | Successful confirmation announcement | Booking id/number, locator count, total fare  |
| `Booking_Failed__e`                 | Failure announcement                 | Booking id/number, error code/message         |
| `Flight_Status_Changed__e`          | Ops status change (schema ready)     | Flight id/number, old/new status, delay, gate |

## Seat uniqueness

- Seat codes are derived across the whole aircraft: row = `index / 6 + 1`, letter A–F (`Constants.SEATS_PER_ROW`).
- Cabin ranges are contiguous: Economy, then Business, then First, sized by `Aircraft__c` capacity fields.
- `Ticket__c.Flight_Seat_Key__c` = `{flightId}|{seat}` (unique) is the last line of defense after `FOR UPDATE` on `Flight__c`.

## Cabins and fares

| Cabin    | Fare multiplier on `Base_Fare__c` | Sonda SOAP value |
| -------- | --------------------------------- | ---------------- |
| Economy  | 1.0                               | `economy`        |
| Business | 1.8                               | `business`       |
| First    | 2.5                               | `first`          |

Hub `premium` maps back to Economy in Salesforce. Apex helpers: `Constants.cabinToSonda` / `Constants.cabinFromSonda` (SOAP Title Case vs lowercase).

## Related files

| File                                                               | Purpose                             |
| ------------------------------------------------------------------ | ----------------------------------- |
| `force-app/main/default/objects/**`                                | Object and field metadata           |
| `force-app/main/default/classes/util/Constants.cls`                | Cabins, fares, staleness thresholds |
| `force-app/main/default/classes/services/SeatInventoryService.cls` | Seat map + lock                     |

## Notes

- `Flight__c.External_Id__c` stores `{localRecordId}-{sondaId}` because mock hub ids reset with the seed and the field is unique.
- Crew assignment validation rules and custom metadata for duty limits are not implemented yet.
