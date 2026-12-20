# UNS Bridge Connector

[![Build AL App](https://github.com/alpamayo-solutions/Dynamics365-BC-UNS/actions/workflows/build.yml/badge.svg)](https://github.com/alpamayo-solutions/Dynamics365-BC-UNS/actions/workflows/build.yml)

A Microsoft Dynamics 365 Business Central extension that lets the **PREKIT shop floor Execution app**
run on Business Central production orders, the same way it runs on ERPNext.

```mermaid
flowchart LR
    BC["Business Central<br/>production orders, routing lines,<br/>work & machine centers"]
    EXT["UNS Bridge Connector<br/>(this extension, API alpamayo/shopfloor/v1.0)"]
    ADP["Execution app BC adapter<br/>(erp-bridge, ERP_KIND=businesscentral)"]
    APP["PREKIT Execution app<br/>operators, stations, machines"]
    BC --- EXT
    ADP -- "order book (read)" --> EXT
    ADP -- "step reports, person time, notes,<br/>moves, fine plan (write)" --> EXT
    APP <--> ADP
```

## What it does

| Direction | What | Where in BC |
|---|---|---|
| Read | Released and recently finished production orders, routing lines as **steps** (sequence, place, planned minutes, routing status), items | API pages |
| Read | **Place tree**: work center groups, work centers, machine centers | API pages |
| Read | **Plant clock**: time zone, production day start, shop calendars and shifts, where periods are cut, allowed posting dates | Shopfloor Execution Setup, shop calendars |
| Write | **Step reports** per period (shift, production day, or the whole step): output, scrap, setup and run time, where it ran; the final one finishes the step. Corrections revise a period. | Routing line fields; optionally output journal postings |
| Write | **Person time** per step (one row per time slice; revisions supersede, cancels cancel) | Execution Person Time |
| Write | **Operator notes** on a production order | Notes FactBox of the order |
| Write | **Step moves** (reroute a not-started step to another work or machine center) | Routing line Type / No. |
| Write | **Fine plan** per station (planned start/end, queue position) | Routing line fields, no rescheduling |
| BC side | **Hold** / **Release Hold** on a released production order | Released Production Order actions |

The full API contract, including the step id format and error semantics, is in
[docs/execution-app-contract.md](docs/execution-app-contract.md).

## Posting: off by default

**Shopfloor Execution Setup → Post Output** decides what a step report does:

| Post Output | Effect |
|---|---|
| Off (default) | The report is recorded (Step Reports) and summed on the routing line (Execution Finished, output, scrap). Nothing is posted; inventory, capacity and costing are untouched. |
| On | Each report also posts one output journal line, exactly as the standard Production Journal would: output and scrap quantity, setup and run time, on the period's production date; Finished = yes on the step's final report. The routing status then becomes Finished; on the last operation the output is booked to inventory and backward-flushed components are consumed. |

**Interim Output** (None / Calendar Day / Production Day / Shift) makes the Execution app report a step that runs
across periods at the end of each period, not only at its finish. A correction of a period posts the difference
on that period's date. With Post Output on, corrections that lower output already posted on the last operation,
or that fall outside the allowed posting dates, are not possible.

**Plant clock**: Time Zone and Production Day Starts At decide every posting date, journal time and production
date, whatever time zone the integration user has. Shifts come from the shop calendars (a work center's own; a
machine center uses its work center's; Plant Shop Calendar for plant-wide reports). **Person Time Split** tells
the Execution app where to cut person time.

In both modes Business Central records a report even before earlier operations are done (the shop floor
reports what happened: a shift lead may start a later step first) and refuses reports on held orders.

## Install and upgrade

- Business Central 26 (2025 release wave 1) or later, Cloud or on-premises.
- Upload `alpamayo_UNS Bridge Connector_<version>.app` in **Extension Management**.
- Upgrading from 2.0 works in place. 2.1 replaces the `stepFinishes` API by `stepReports`; the 2.0 Step Finish
  table is obsolete, its rows stay readable for administrators. Set Time Zone and Production Day Starts At in
  Shopfloor Execution Setup after the upgrade (the setup takes the time zone of the first user who opens it).
- Upgrading from 1.x works in place. The 1.x execution tables are obsolete since 2.0 and their data is
  deleted during the upgrade; nothing from 1.x is carried over.
- Permission sets:
  - **ALP Shopfloor Exec** for the Execution app's integration user (Entra app), next to the standard
    set every user needs (*D365 BASIC*). With Post Output on,
    the user also needs the standard rights to post output journals (for example *D365 MFG, EDIT*).
  - **ALP Shopfloor View** for read-only users, **ALP Shopfloor Admin** for whoever maintains the setup.

## Repository layout

| Path | Content |
|---|---|
| `app/` | The extension (AL project, `app/app.json` holds the version) |
| `test/` | The test app (AL test codeunits, run in a BC container in CI) |
| `docs/` | API contract and plans |
| `dev/bridge` | Dev CLI and Streamlit GUI to call the API against a sandbox or container |

## Development

### Compile locally (macOS / Linux)

The AL compiler from the VS Code AL extension runs on .NET 10:

```bash
dotnet ~/.vscode/extensions/ms-dynamics-smb.al-<version>/bin/alc.dll \
  /project:app /packagecachepath:app/.alpackages /out:build/app.app \
  /analyzer:<same bin>/Microsoft.Dynamics.Nav.CodeCop.dll \
  /analyzer:<same bin>/Microsoft.Dynamics.Nav.UICop.dll \
  /analyzer:<same bin>/Microsoft.Dynamics.Nav.PerTenantExtensionCop.dll
```

Symbols for `app/.alpackages` come from *AL: Download symbols* in VS Code. The test app additionally needs
the test library symbols (Library Assert, Tests-TestLibraries and their dependencies) in `test/.alpackages`.

### Run tests

Tests need a Business Central service tier, which runs only on Windows. CI (`.github/workflows/build.yml`)
creates a BC 26 container with BcContainerHelper, installs the last 2.0 release, upgrades it to the build,
then publishes and runs the test app. To do the same on a Windows machine, run the steps of that workflow
in PowerShell.

### Release

See [RELEASING.md](RELEASING.md).
