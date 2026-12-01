# Security

> Generated: 2026-11-29  
> Keyword: security

## Overview

SkyBridge separates object visibility (OWD), field access (permission sets), callout principals (External Credentials), and Apex sharing defaults. Secrets for REST Countries live in External Credentials; the SondaHub session token lives encrypted on `Integration_Session__c` and is never written to integration logs in clear form. The SkyBridge Experience guest buys tickets with a narrow guest permission set; seat inventory for that path uses justified system-mode DML.

## Organization-Wide Defaults

| Object                                                   | OWD                  |
| -------------------------------------------------------- | -------------------- |
| Booking__c                                               | Private              |
| Ticket__c                                                | Controlled by Parent |
| Aircraft__c                                              | Private              |
| Crew_Member__c                                           | Private              |
| Crew_Assignment__c                                       | Controlled by Parent |
| Integration_Log__c / Session / Quota                     | Private              |
| Flight__c / Airport__c / Airline__c / Country_Profile__c | Public Read Only     |

## Permission sets (in source)

| Permission set                | Grants (high level)                                                                                                                                                                                                                                                                                                                                                    |
| ----------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `Country_Explorer`            | Country_Profile__c CRUD + FLS + tab                                                                                                                                                                                                                                                                                                                                    |
| `Rest_Countries_Access`       | RestCountries external credential principal + UserExternalCredential read                                                                                                                                                                                                                                                                                              |
| `Flight_Scheduler_App_Access` | Flight/Airport/Airline CRUD + FLS, Integration_Log read/FLS, SchedulingController, ViewEncryptedData, SondaHub principal; expanded FLS for scheduler/REST flight paths                                                                                                                                                                                                 |
| `Booking_API_Access`          | Apex classes for REST router + booking/flight/country services; Booking/Ticket FLS (incl. Cabin, Previous_*, modification keys, `Failure_Reason__c`, `Synced_With_Remote__c`); Country_Profile__c read FLS; SondaHub **and** RestCountries principals; ViewEncryptedData; Integration_Log/Session. Assign to API users and Automated Process for PE→queueable callouts |
| `Ticket_Sales_Access`         | Agent ticket sales: Booking/Ticket/Flight read paths + BookingController                                                                                                                                                                                                                                                                                               |
| `SkyBridge_Guest_Booking`     | Guest Create/Read on Booking & Ticket only (guest license cannot take Booking Edit)                                                                                                                                                                                                                                                                                    |

## Experience Cloud guest access

| Control       | Detail                                                                                       |
| ------------- | -------------------------------------------------------------------------------------------- |
| Network       | `SkyBridge` Live; public Home; `enableGuestFileAccess=true` so guests can load CMS/media     |
| Guest profile | `SkyBridge Profile` / site guest user                                                        |
| Permsets      | `SkyBridge_Guest_Booking` + `Rest_Countries_Access` (via `assignSkyBridgeGuestBooking.apex`) |
| Do not assign | `Country_Explorer` — requires Country Profile Edit, rejected by Guest User License           |
| Inventory     | Guest booking confirms through `BookingService`; seat holds use system-mode DML              |

## Apex enforcement patterns

- Controllers and most services: `with sharing`
- Gateway: `inherited sharing` where appropriate
- User-mode SOQL/DML is the target pattern for interactive paths (`WITH USER_MODE` / `AccessLevel.USER_MODE`); integration writers may use justified system-mode paths
- Domain exceptions (`ValidationException`, `ConflictException`, `NotFoundException`, `SeatUnavailableException`, `IntegrationException`) map to HTTP status codes only in `BookingRestResource`

## Secrets and masking

| Secret                 | Storage                                                 |
| ---------------------- | ------------------------------------------------------- |
| REST Countries API key | External Credential (never in LWC)                      |
| Sonda session token    | `Integration_Session__c.Sonda_Token__c` (EncryptedText) |
| CI JWT private key     | GitHub Actions secret `SF_JWT_KEY`                      |
| Callout payloads       | `Masker` before `Integration_Log__c` write              |

## Inbound API auth

Partner/API clients authenticate with OAuth 2.0 against an External Client App, then call `/services/apexrest/skybridge/v1/*` as an integration user. Record access remains subject to that user’s sharing and FLS.

## Gaps / planned

- Tighten guest sharing criteria (v1 shares Published flights + Portal `Booking__c` + all Country/Airport/Aircraft/Airline via `SkyBridge_Guest_Read_*` guest rules; Secure Guest User Record Access requires these even for SYSTEM_MODE; Ticket follows Booking parent share)
- Criteria-based sharing rules for agents by office
- Richer Experience sharing sets / authenticated customer personas (v1 is guest buy only)
- Guest abuse protections and auth study (backlog BL-14 / BL-15)
- `SecurityUtil` helpers and systematic `System.runAs` proof tests for Customer / Agent / Dispatcher personas
- Custom permissions (`Can_Publish_Flight`, etc.) gating LWC buttons and Apex methods

## Related files

| File                                                              | Purpose                        |
| ----------------------------------------------------------------- | ------------------------------ |
| `permissionsets/*.permissionset-meta.xml`                         | FLS and class/principal access |
| `networks/SkyBridge.network-meta.xml`                             | Experience guest/CMS access    |
| `externalCredentials/`                                            | Callout auth                   |
| `namedCredentials/`                                               | Callout endpoints              |
| `classes/util/Masker.cls`                                         | Payload redaction              |
| `scripts/apex/post/assignBookingApiAccessToAutomatedProcess.apex` | Automation user access         |
| `scripts/apex/assignSkyBridgeGuestBooking.apex`                   | Guest permset assignment       |
