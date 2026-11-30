# UI (Lightning Web Components)

> Generated: 2026-11-29  
> Keyword: ui-lwc

## Overview

SkyBridge has two UI surfaces that share booking services:

1. **Flight Schedule Manager** — Lightning app: flight scheduling + country explorer on Home; **Ticket Sales** tab for agents (`ticketSalesConsole`, `bookingSource=Agent`).
2. **SkyBridge Experience site** — LWR Home embeds the same wizard for guests (`bookingSource=Portal`). See [experience-cloud.md](experience-cloud.md).

## Component tree

![LWC component tree](images/lwc-component-tree.png)

### Node Descriptions

| Node ID               | Label                        | Description                                                                                       |
| --------------------- | ---------------------------- | ------------------------------------------------------------------------------------------------- |
| `Home`                | Flight_Schedule_Manager_Home | HomePage FlexiPage (`home:desktopTemplateHeaderThreeColumns`); wired via app `actionOverrides`.   |
| `FE`                  | flightScheduler              | Route check → flights table → schedule form → publish status badge.                               |
| `FLP`                 | flightLocationPicker         | Two lean country explorers + swap; fires `locationschange` with origin/destination `CountryData`. |
| `CS1` / `CS2` / `CS3` | countrySearch                | Search input; `variant` = `full` (default) or `line`; fires `countryselect`.                      |
| `Chip1`…`Chip3`       | countryChip                  | Flag / name / ISO-2 chip; fires `change`.                                                         |
| `CE`                  | countryExplorer              | Container for search + profile; targets App/Home/Record/Experience; optional `recordId`.          |
| `CP`                  | countryProfile               | Renders cached country fields + Re-sync button.                                                   |
| `TSC`                 | ticketSalesConsole           | Multi-step ticket buy; `bookingSource` = `Agent` (FSM) or `Portal` (Experience).                  |
| `Sched`               | SchedulingController         | Apex for check/schedule/publish status.                                                           |
| `CCtrl`               | CountryController            | Apex for get-by-term, get-by-id, resync.                                                          |
| `BCtrl`               | BookingController            | Apex for bookable flights + confirm booking from the ticket wizard.                               |

## App shell

| Metadata                                            | Role                                                                                                                   |
| --------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------- |
| `applications/Flight_Schedule_Manager.app-meta.xml` | Standard nav app, formFactor Large                                                                                     |
| Tabs                                                | Home + Ticket Sales + Country Profile + Flight, Booking, Ticket, Aircraft, Airline, Airport, Crew, Integration objects |
| `flexipages/Ticket_Sales`                           | App page hosting `ticketSalesConsole` (Agent)                                                                          |
| `permissionsets/Flight_Scheduler_App_Access`        | Object CRUD/FLS, SchedulingController, SondaHub principal, ViewEncryptedData                                           |
| `permissionsets/Ticket_Sales_Access`                | Agent ticket sales FLS + BookingController                                                                             |

## Jest coverage

Each LWC under `lwc/*/__tests__/` is covered by `sfdx-lwc-jest` (`npm run test:unit`). LWC/Aura HTML is in `.prettierignore` because Prettier’s HTML formatter breaks LWC template bindings.

## Related files

| File                        | Purpose                             |
| --------------------------- | ----------------------------------- |
| `lwc/ticketSalesConsole/`   | Shared Agent / Portal ticket wizard |
| `lwc/flightScheduler/`      | Dispatcher scheduling UX            |
| `lwc/flightLocationPicker/` | Origin/destination picker           |
| `lwc/countryExplorer/`      | Country container                   |
| `lwc/countryProfile/`       | Country detail + resync             |
| `lwc/countrySearch/`        | Search control                      |
| `lwc/countryChip/`          | Compact country display             |

## Notes

- Experience guest buys are live on the SkyBridge site; CMS/media requires `Network.enableGuestFileAccess` (see [experience-cloud.md](experience-cloud.md)).
- Both ticket channels call `BookingService` / seat inventory — no duplicate saga logic.
- **Status UX:** Portal uses a **Refresh status** button (`getBookingStatusByIdempotencyKey` / `getBookingStatus`) because LWR does not support `lightning/empApi`. Agent subscribes to `Booking_Confirmed__e` / `Booking_Failed__e` when empApi is enabled, then does one status fetch. Outcome PEs are published by confirmation/intake queueables — not `BookingController`.
