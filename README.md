# MoonShine

[![CI](https://github.com/Ruslan-Mz/moonshine/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/Ruslan-Mz/moonshine/actions/workflows/ci.yml)

_Working name._ A macOS-first app to see, ask about and eventually run everything you plan — from today's next action to a lifetime horizon — on top of the tools you already use (OmniFocus, Obsidian, your calendars and an Excel hours workbook today, swappable tomorrow). A model first helps in phase 2, turning a dictated sentence into time entries you confirm; the AI assistant comes in a later phase (Ask): it will propose, and never silently change anything.

It is also a worked example of **shipping through coding agents and measuring the result**: every change starts from a spec, costly decisions are ADRs, and every pull request logs its numbers.

## Vision

- **See** everything in one place at any scale, from today to a lifetime horizon, across about twenty lines of life: music, languages, maths, body, work.
- **Know if you are really progressing:** honest date ranges for any project (a violin piece, a calisthenics progression, a language course) that drift when effort slips.
- **Plan across lines:** move min / normal / max effort per project and see what fits, and when.

More in [`docs/VISION.md`](docs/VISION.md) and [`docs/ROADMAP.md`](docs/ROADMAP.md).

![Today in Demo mode](docs/assets/today.png)

## Status

Phase 1, **See**, is built: a read-only macOS app with Today, Week, Lines and Line detail, the day's calendar beside Today, and links that open a task in OmniFocus or a note in Obsidian. It runs in Demo mode on invented data, or in Live mode on the owner's OmniFocus, Obsidian vault and calendars (chosen in Settings).

Phase 2, **Plan**, is under way, time first: the hours workbook (Excel) is imported into the store, and the Time view shows the week's hours per line beside its budget. Lines count logged hours as activity, and Line detail shows where a line comes from, its hours and its dated goals ahead.

The quarterly and year review, a slice beside the phases ([`docs/ROADMAP.md`](docs/ROADMAP.md), R1), is built. For a quarter it shows what happened to each of the quarter's artifacts; for a year, each year artifact with the quarter steps that serve it. Both show the lines over the period, with their hours beside the budget, and the setup of the next quarter or year with the questions this review should answer. Both are read-only: decisions are written in the quarter or year note in Obsidian ([`design/screens/quarterly-review.md`](design/screens/quarterly-review.md), [`design/screens/year-review.md`](design/screens/year-review.md)).

Next: Log by text, where a dictated or pasted sentence becomes time entries the owner confirms, then a timer ([`docs/specs/phase-2-plan.md`](docs/specs/phase-2-plan.md)).

MoonShine only reads OmniFocus, the vault, the calendars and the workbook; writing to the vault and OmniFocus comes with later phases (Write, Act).

| ![Time in Demo mode](docs/assets/time.png)                                  | ![Line detail in Demo mode](docs/assets/line-detail.png)                 |
| --------------------------------------------------------------------------- | ------------------------------------------------------------------------ |
| **Time**: the week's hours per line from the hours workbook, beside budgets | **Line detail**: where a line comes from, its hours and its goals ahead  |
| ![Week in Demo mode](docs/assets/week.png)                                  | ![Lines in Demo mode](docs/assets/lines.png)                             |
| **Week**: each day's tasks, with every line's rhythm and progress on top    | **Lines**: every line's state, budget, last eight weeks and next actions |

![The year review in Demo mode](docs/assets/review.png)

**Review**, Year mode: each year artifact with the quarter steps that serve it, and every line's hours by month beside its budget.

## Architecture

Ports and adapters: the domain and the UI never know which tool the data came from ([`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md), [ADR-0001](docs/adr/0001-own-domain-model-with-ports-and-adapters.md)).

```mermaid
flowchart LR
  subgraph Sources["Your tools (read-only)"]
    OF["OmniFocus"]
    OB["Obsidian vault"]
    EK["Calendars (EventKit)"]
    XL["Hours workbook (Excel)"]
  end
  subgraph Adapters
    OFA["OmniFocus adapter<br/>(JXA bridge)"]
    OBA["Obsidian reader"]
    CA["Calendar adapter"]
    XLA["Excel adapter<br/>(CoreXLSX)"]
    DB[("SQLite store<br/>(GRDB)")]
  end
  subgraph Core["MoonShineCore (pure Swift)"]
    P["Ports"]
    S["Domain + services"]
  end
  App["MoonShine for Mac<br/>(SwiftUI)"]

  OF -- read --> OFA
  OB -- read --> OBA
  EK -- read --> CA
  XL -- read --> XLA
  OFA --> P
  OBA --> P
  CA --> P
  XLA --> P
  P <-- "read / write" --> DB
  P --- S
  S --> App
```

The store is MoonShine's own: imports write to it, the workbook's hours included, and every view reads from it. Calendar events stay in memory and are never stored ([ADR-0012](docs/adr/0012-calendar-eventkit-read-only-per-device.md)).

## How this was built

Agents write the code; the owner directs and reviews. Each slice of work is planned against a spec, reviewed in a separate session, and logged with its size, review findings and time. Since 2026-10-17 a plan-critic agent also critiques the plan of every risky slice and of larger plain ones ([`CLAUDE.md`](CLAUDE.md) § Plans).

- [`CLAUDE.md`](CLAUDE.md): the rules the agents work by.
- [`docs/specs/`](docs/specs/): what each phase builds.
- [`docs/method/log.md`](docs/method/log.md): one row per pull request, with honest numbers: since P-ML one file per pull request in [`docs/method/slices/`](docs/method/slices/), before it one table per month.
- [`docs/method/forecast.md`](docs/method/forecast.md): how slice sizes are estimated and corrected by the measured size factor, which `node scripts/method/slices.mjs` computes.
- [`docs/method/calibration/`](docs/method/calibration/): trials of the plan critic.

## Decisions

Costly-to-reverse choices are Architecture Decision Records: the index, with each record's status, is [`docs/adr/README.md`](docs/adr/README.md).

## Build and run

Requirements: macOS 15 or newer, Xcode with Swift 6.3 or newer, [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`) and [Node.js](https://nodejs.org/) (`brew install node`), which runs the build's project check.

```sh
scripts/xcbuild.sh build
```

The script checks `project.yml`, generates `MoonShine.xcodeproj` with XcodeGen, pins the package versions and runs `xcodebuild`; run XcodeGen only through it. Then open `MoonShine.xcodeproj` and run the `MoonShineMac` scheme. Demo mode works without OmniFocus or a vault. The tests: `swift test --package-path MoonShineCore`, `swift test --package-path Adapters`, and `scripts/xcbuild.sh test` for the app (`scripts/xcbuild.sh summary` prints the newest result).

## Privacy

- Nothing from the owner's live sources (OmniFocus, the Obsidian vault, the calendar, the hours workbook, the local data folder) is committed.
- The fixtures and the Demo data are invented.
- A local pre-push guard checks commits and pull-request texts against a private deny-list. The guard in CI runs the same commit scan on every pull request, its branch name, title and body, and every push to `main`: it keeps a match off `main` and flags it on the pull request, but it cannot keep a pushed commit off GitHub (CLAUDE.md → Commands → Guard).
- The known, accepted exceptions are listed in the PUB row of [`docs/specs/phase-1-see.md`](docs/specs/phase-1-see.md).

## Licence and contributions

Copyright © 2026 Ruslan Mozhaev. Licensed under the GNU Affero General Public License v3.0 only ([`LICENSE`](LICENSE), [ADR-0008](docs/adr/0008-license-and-distribution.md)). Issues are welcome; code contributions need a CLA, which is not offered yet ([`CONTRIBUTING.md`](CONTRIBUTING.md)).
