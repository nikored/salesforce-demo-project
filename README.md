# SkyBridge — Salesforce Flight Scheduling & Booking Demo

**Portfolio project.** SkyBridge is a mock airline platform built on Salesforce to show how I design and ship serious Salesforce solutions — not a production product for a real carrier.

It models a small airline or charter operator: dispatchers schedule flights, partners book through APIs, and destination country data is kept in sync with external services. The data and partner systems are demo/mock APIs; the craftsmanship on the Salesforce side is the point.

---

## What this project shows

This repo is meant to demonstrate practical skill across the Salesforce stack and modern delivery practices:

| Area | What you’ll find |
|------|------------------|
| **Salesforce development** | Custom objects, Lightning apps, Experience Cloud, permission sets, and an end-to-end booking domain |
| **Advanced Apex & Lightning Web Components** | Layered Apex, async workers, and interactive LWC for scheduling and country lookup |
| **Data access & models** | Thoughtful SOQL usage, searchable data (SOSL where it fits), and a clear custom data model |
| **REST & SOAP APIs** | Exposing booking APIs *and* consuming real public REST and SOAP examples from the internet |
| **Integrations & async work** | Patterns aligned with Salesforce integration guidance; Queueable, Schedulable, and related async processing |
| **Security & access control** | Object, field, and record-level accessibility enforced in design and Apex |
| **CI/CD** | GitHub Actions for LWC and Apex tests, quality gates, and deploy to an org (credentials as GitHub secrets) |
| **Code quality** | Pipelines that lint and analyze with **Salesforce Code Analyzer**, plus formatting and secret scanning |
| **Software engineering** | MVC-style layering (controllers, services as callable APIs, DAO, DTO), tests, and maintainable structure |
| **Scalability by design** | Caching, bulk-friendly processing, serialized external writes, quota guards, and async confirmation flows so the org stays healthy under load |
| **AI-assisted delivery** | Built with AI tooling for speed on boilerplate and exploration; **architecture and design decisions are mine** |

---

## Capabilities (what SkyBridge can do)

- **Schedule flights** — Dispatchers check routes, create local schedules, and publish flights to an external reservation mock (SOAP).
- **Book and manage trips** — Create, confirm, cancel, and change cabin via services and REST; confirmation runs asynchronously so the user isn’t blocked waiting on partner systems.
- **Hold seats safely** — Explicit seat allocation from aircraft cabin capacity so the same seat isn’t sold twice.
- **Explore destinations** — Country search and profiles (currencies, languages, flags, and more) backed by a cached REST Countries integration that respects free-tier limits.
- **Partner-ready APIs** — Inbound REST (`/skybridge/v1`) for bookings, flights, and countries; Postman collection available for OAuth-style testing.
- **Operator UI** — Lightning **Flight Schedule Manager** app with flight scheduler, country explorer, and agent ticket sales.
- **Public Experience site** — LWR **SkyBridge** site for guest ticket buys (`ticketSalesConsole`); same booking services as the internal app.
- **Reliable delivery** — Pull requests are validated (lint, analyzer, tests, check-only deploy); merges deploy to a connected org.

### Try the demo site

**SkyBridge (Experience Cloud):**  
https://orgfarm-1a87e4c0e0-dev-ed.develop.my.site.com/skybridge/

Setup and guest/CMS notes: [docs/experience-cloud.md](docs/experience-cloud.md).

---

## Documentation

Technical deep-dives (architecture, data model, booking saga, integrations, security, CI/CD, UI) live here:

**[docs/README.md](docs/README.md)** — start with the document index and diagrams.

---

## How to read this portfolio piece

1. Skim this page for the story and scope.
2. Open the [docs](docs/README.md) for diagrams and design rationale.
3. Browse `force-app/` for layered Apex (`controllers` → `services` → `dao` / `integration`) and LWC under `lwc/`.
4. Check `.github/workflows/` for how quality and deploy are automated.

---

## License

See [LICENSE](LICENSE).
