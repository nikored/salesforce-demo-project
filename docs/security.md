# Security

> Generated: 2026-11-28  
> Commit: prettier on openapi.yaml (`08ddd58`)  
> Keyword: security

## Overview

SkyBridge separates object visibility (OWD), field access (permission sets), callout principals (External Credentials), and Apex sharing defaults. Secrets for REST Countries live in External Credentials; the SondaHub session token lives encrypted on `Integration_Session__c` and is never written to integration logs in clear form.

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

| Permission set                | Grants (high level)                                                                                                                                     |
| ----------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `Country_Explorer`            | Country_Profile__c CRUD + FLS + tab                                                                                                                     |
| `Rest_Countries_Access`       | RestCountries external credential principal + UserExternalCredential read                                                                               |
| `Flight_Scheduler_App_Access` | Flight/Airport/Airline CRUD + FLS, Integration_Log read/FLS, SchedulingController, ViewEncryptedData, SondaHub principal                                |
| `Booking_API_Access`          | Booking/Ticket FLS (incl. Cabin), SondaHub principal, ViewEncryptedData, Integration_Log/Session; assign to Automated Process for PE→queueable callouts |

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

- Criteria-based sharing rules for agents by office
- Dedicated Community / Experience Cloud sharing sets for customers
- `SecurityUtil` helpers and systematic `System.runAs` proof tests for Customer / Agent / Dispatcher personas
- Custom permissions (`Can_Publish_Flight`, etc.) gating LWC buttons and Apex methods

## Related files

| File                                                              | Purpose                        |
| ----------------------------------------------------------------- | ------------------------------ |
| `permissionsets/*.permissionset-meta.xml`                         | FLS and class/principal access |
| `externalCredentials/`                                            | Callout auth                   |
| `namedCredentials/`                                               | Callout endpoints              |
| `classes/util/Masker.cls`                                         | Payload redaction              |
| `scripts/apex/post/assignBookingApiAccessToAutomatedProcess.apex` | Automation user access         |
