# SkyBridge Technical Documentation

> Generated: 2026-11-29  
> Project: **SkyBridge** — Salesforce DX flight scheduling and booking platform  
> API version: 68.0

SkyBridge is a portfolio Salesforce project that demonstrates layered Apex, LWC, Experience Cloud, REST and SOAP integrations, platform-event sagas, seat inventory, and GitHub Actions CI/CD against a real org.

## Document index

| Document | Contents |
|----------|----------|
| [Architecture](architecture.md) | Layered MVC, package layout, key principles |
| [Data model](data-model.md) | Custom objects, platform events, relationships, OWD |
| [Booking saga](booking-saga.md) | Create, confirm, cancel, change cabin, recovery |
| [Flight scheduling](flight-scheduling.md) | Route check, local schedule, publish queueable |
| [Integrations](integrations.md) | REST Countries, SondaHub SOAP, credentials, session token |
| [UI (LWC)](ui-lwc.md) | Lightning app, FlexiPage, component tree |
| [Experience Cloud](experience-cloud.md) | SkyBridge LWR site, guest ticket buys, CMS access |
| [CI/CD](ci-cd.md) | GitHub Actions validate, deploy, pre/post scripts |
| [Security](security.md) | Permission sets, credentials, Apex sharing mode |
| [API overview](api/README.md) | Human-readable `/skybridge/v1` catalog (bookings, flights, countries) |
| [API OpenAPI](api/openapi.yaml) | OpenAPI 3 contract for `/skybridge/v1` |
| [Postman](api/SkyBridge.postman_collection.json) | Collection for External Client App OAuth tests |

## Diagrams

Rendered PNGs (and matching `.mmd` sources) live under [`images/`](images/).

| Diagram | File |
|---------|------|
| Layered architecture | [architecture-layers.png](images/architecture-layers.png) |
| Data model (ER) | [data-model.png](images/data-model.png) |
| Booking confirmation saga | [booking-confirmation-saga.png](images/booking-confirmation-saga.png) |
| Booking modification flow | [booking-modification-flow.png](images/booking-modification-flow.png) |
| Flight publish flow | [flight-publish-flow.png](images/flight-publish-flow.png) |
| Country cache flow | [country-cache-flow.png](images/country-cache-flow.png) |
| Booking status states | [booking-status-states.png](images/booking-status-states.png) |
| CI/CD pipeline | [cicd-pipeline.png](images/cicd-pipeline.png) |
| LWC component tree | [lwc-component-tree.png](images/lwc-component-tree.png) |

## Quick facts

- **Inbound REST:** `@RestResource` `/skybridge/v1/*` → `BookingRestResource` — `POST/GET/PATCH /bookings`, `POST/GET /flights`, `GET /countries/{iso2}` (see [api/README.md](api/README.md))
- **Outbound REST:** REST Countries via Named Credential `RestCountries_NC`
- **Outbound SOAP:** SondaHub Flights via Named Credential `SondaHub_NC`
- **Experience site:** SkyBridge LWR — https://orgfarm-1a87e4c0e0-dev-ed.develop.my.site.com/skybridge/
- **Async patterns:** Queueable (+ Finalizer), Schedulable, Platform Events
- **Seat model:** Explicit allocation from `Aircraft__c` cabin capacities; unique `Ticket__c.Flight_Seat_Key__c`
- **Source layout:** `force-app/main/default/classes/{controllers,services,dao,dto,integration,async,util,tests}/`

## Related internal notes

Agent working notes (not product docs) live in `_AgentDocs/` (`ProjectGoals.md`, `currentState.md`, backlog, External Client App setup).
