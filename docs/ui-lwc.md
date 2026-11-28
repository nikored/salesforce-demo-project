# UI (Lightning Web Components)

> Generated: 2026-11-28  
> Commit: prettier on openapi.yaml (`08ddd58`)  
> Keyword: ui-lwc

## Overview

The shipping UI is the **Flight Schedule Manager** Lightning app for dispatchers. It hosts a Home FlexiPage with the flight scheduler (middle) and country explorer (left). Experience Cloud booking wizards and an employee Ticket Sales console are planned and will share Apex services.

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
| `Sched`               | SchedulingController         | Apex for check/schedule/publish status.                                                           |
| `CCtrl`               | CountryController            | Apex for get-by-term, get-by-id, resync.                                                          |

## App shell

| Metadata                                            | Role                                                                                                    |
| --------------------------------------------------- | ------------------------------------------------------------------------------------------------------- |
| `applications/Flight_Schedule_Manager.app-meta.xml` | Standard nav app, formFactor Large                                                                      |
| Tabs                                                | Home + Country Profile + Flight, Booking, Ticket, Aircraft, Airline, Airport, Crew, Integration objects |
| `permissionsets/Flight_Scheduler_App_Access`        | Object CRUD/FLS, SchedulingController, SondaHub principal, ViewEncryptedData                            |

## Jest coverage

Each LWC under `lwc/*/__tests__/` is covered by `sfdx-lwc-jest` (`npm run test:unit`). LWC/Aura HTML is in `.prettierignore` because Prettier’s HTML formatter breaks LWC template bindings.

## Related files

| File                        | Purpose                   |
| --------------------------- | ------------------------- |
| `lwc/flightScheduler/`      | Dispatcher scheduling UX  |
| `lwc/flightLocationPicker/` | Origin/destination picker |
| `lwc/countryExplorer/`      | Country container         |
| `lwc/countryProfile/`       | Country detail + resync   |
| `lwc/countrySearch/`        | Search control            |
| `lwc/countryChip/`          | Compact country display   |

## Notes

- Guest Experience Cloud access for public flight/country reads is a future security design item; booking requires authenticated users.
- Planned: `bookFlightWizard` (Experience) and `ticketSalesConsole` (employee app) on shared `BookingService`.
