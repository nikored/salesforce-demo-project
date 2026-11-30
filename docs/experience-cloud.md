# Experience Cloud — SkyBridge site

> Generated: 2026-11-29  
> Keyword: experience-cloud

## Overview

SkyBridge’s public ticket channel is an **LWR Experience Cloud** site (**SkyBridge**, URL prefix `skybridge`). Guests buy tickets on Home via the shared `ticketSalesConsole` LWC (`bookingSource=Portal`). Employee ticket sales use the same component inside Flight Schedule Manager (`bookingSource=Agent`). Flight scheduling stays in the Lightning app only.

**Live URL (dev org):**  
https://orgfarm-1a87e4c0e0-dev-ed.develop.my.site.com/skybridge/

## What ships on the site

| Piece        | Detail                                                                                            |
| ------------ | ------------------------------------------------------------------------------------------------- |
| Template     | Build Your Own (LWR), enhanced                                                                    |
| Home         | `c:ticketSalesConsole` — route → bookable Published flights → cabin/bags/names → review → confirm |
| Theme header | CMS image **Skybridge Hero** (`dxp_base:image` on scoped header/footer)                           |
| Auth (v1)    | Public / guest browse + buy                                                                       |
| Apex path    | `BookingController` → `BookableFlightService` / `BookingService` (same saga as REST)              |

## Metadata in source

| Path                                                                   | Role                                                  |
| ---------------------------------------------------------------------- | ----------------------------------------------------- |
| `digitalExperiences/site/SkyBridge1/`                                  | Site bundle (views, routes, theme, branding)          |
| `digitalExperienceConfigs/SkyBridge1.digitalExperienceConfig-meta.xml` | Digital Experience config                             |
| `networks/SkyBridge.network-meta.xml`                                  | Network (Live; `enableGuestFileAccess` for CMS/media) |
| `sites/SkyBridge.site-meta.xml`                                        | Custom site                                           |
| `permissionsets/SkyBridge_Guest_Booking`                               | Guest Create/Read on Booking & Ticket                 |
| `scripts/apex/assignSkyBridgeGuestBooking.apex`                        | Assign guest booking + Rest Countries access          |

## Guest access checklist

1. Site **Live** / Active; Home page **Public**.
2. Preferences: guest browsing + **Let guest users view asset files, library files, and CMS content available to the site** (`Network.enableGuestFileAccess`). Without this, CMS images work in Builder but 404 for guests.
3. Guest permsets: `SkyBridge_Guest_Booking` + `Rest_Countries_Access` (do **not** assign `Country_Explorer` — guest license rejects Country Profile Edit).
4. After Builder changes: `sf community publish --name SkyBridge`.

## Channel split

| Channel              | Where                    | Component                     |
| -------------------- | ------------------------ | ----------------------------- |
| Ticket buys (public) | Experience site Home     | `ticketSalesConsole` · Portal |
| Ticket sales (agent) | FSM **Ticket Sales** tab | `ticketSalesConsole` · Agent  |
| Flight scheduling    | FSM Home                 | `flightScheduler`             |

## Related files

| File                                            | Purpose                             |
| ----------------------------------------------- | ----------------------------------- |
| `_AgentDocs/ExperienceCloud-SkyBridge-Setup.md` | Full setup / smoke runbook          |
| `lwc/ticketSalesConsole/`                       | Shared wizard                       |
| `classes/controllers/BookingController.cls`     | Aura-enabled booking entry          |
| `classes/services/BookableFlightService.cls`    | Bookable Published flights by route |

## Notes

- Seat allocation for guests uses system-mode inventory DML so guests do not need Flight Edit.
- Backlog: Experience auth study (BL-14), guest abuse protections (BL-15), seat pick / Contact lookup UX.
