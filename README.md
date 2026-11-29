<div align="center">

# Veyra

**A local-first task manager for macOS.**
No accounts. No cloud sync. No AI. Just your data, on your machine.

[![Platform](https://img.shields.io/badge/platform-macOS%2014%2B-blue)](https://developer.apple.com/macos/)
[![Swift](https://img.shields.io/badge/Swift-6.0-orange?logo=swift)](https://swift.org)
[![UI](https://img.shields.io/badge/UI-SwiftUI%20%2B%20AppKit-purple)](https://developer.apple.com/xcode/swiftui/)
[![Persistence](https://img.shields.io/badge/persistence-SwiftData-green)](https://developer.apple.com/documentation/swiftdata)
[![Tests](https://img.shields.io/badge/tests-1%2C363%20passing-brightgreen)](docs/acceptance/README.md)
[![Languages](https://img.shields.io/badge/i18n-English%20%7C%20%E7%AE%80%E4%BD%93%E4%B8%AD%E6%96%87-success)](Veyra/Resources/Localizable.xcstrings)

[Overview](#overview) · [Features](#features) · [Getting started](#getting-started) · [Architecture](#architecture) · [Quality](#quality--testing) · [Documentation](#documentation) · [Roadmap](#roadmap) · [Clean room](#clean-room--license)

</div>

---

## Feature tour

> Every screen below is rendered from the **real app** with sample data — no mockups.

<table>
  <tr>
    <td width="50%" align="center"><img src="docs/assets/screenshots/01-tasks.png" alt="Tasks: four-pane layout"></td>
    <td width="50%" align="center"><img src="docs/assets/screenshots/02-calendar.png" alt="Calendar: month view"></td>
  </tr>
  <tr>
    <td align="center"><sub><b>Tasks</b> — rail · lists · task list · inspector</sub></td>
    <td align="center"><sub><b>Calendar</b> — month, week, day, agenda, drag to reschedule</sub></td>
  </tr>
  <tr>
    <td width="50%" align="center"><img src="docs/assets/screenshots/03-board.png" alt="Kanban board"></td>
    <td width="50%" align="center"><img src="docs/assets/screenshots/04-matrix.png" alt="Eisenhower matrix"></td>
  </tr>
  <tr>
    <td align="center"><sub><b>Board</b> — kanban columns with drag and drop</sub></td>
    <td align="center"><sub><b>Matrix</b> — Eisenhower quadrants, multiple profiles</sub></td>
  </tr>
  <tr>
    <td width="50%" align="center"><img src="docs/assets/screenshots/05-habits.png" alt="Habits"></td>
    <td width="50%" align="center"><img src="docs/assets/screenshots/06-focus.png" alt="Focus timer"></td>
  </tr>
  <tr>
    <td align="center"><sub><b>Habits</b> — streaks, check-ins, heatmap</sub></td>
    <td align="center"><sub><b>Focus</b> — pomodoro, countdown, stopwatch</sub></td>
  </tr>
  <tr>
    <td width="50%" align="center"><img src="docs/assets/screenshots/07-summary.png" alt="Summary and weekly review"></td>
    <td width="50%" align="center"><img src="docs/assets/screenshots/08-settings.png" alt="Settings"></td>
  </tr>
  <tr>
    <td align="center"><sub><b>Summary</b> — weekly review and statistics</sub></td>
    <td align="center"><sub><b>Settings</b> — nine pages, instant save</sub></td>
  </tr>
</table>

---

## Overview

Veyra is a native macOS task manager built with **Swift**, **SwiftUI** and **AppKit**, persisted with **SwiftData**. It is a clean-room reimagining of the workflow people love in TickTick — the four-pane layout, the list / board / calendar views, the recurrence engine, the habits and focus sessions — rebuilt from scratch for a machine that never needs a network connection.

| Principle | What it means in practice |
|---|---|
| **Local-first** | Every byte of user data lives in `~/Library/Application Support/Veyra`. Export, back up and restore on your own terms. |
| **Clean-room** | Behavior, layout and file-format compatibility only. No third-party code, icons, strings or assets. |
| **Bilingual** | English and Simplified Chinese ship together through a single String Catalog — no hardcoded strings. |
| **Native** | SwiftUI + AppKit, system fonts, SF Symbols, standard menus and keyboard shortcuts. |
| **Reversible** | Every destructive path has an undo, a snapshot, or both. |

---

## Features

### Tasks
- Tasks, subtasks (checklists), notes, tags, priorities, due dates, start dates, all-day flags.
- Full **recurrence engine**: daily / weekly / monthly / yearly, intervals, weekday and month-day rules, *"the Nth weekday of the month"*, count / until, `repeatFrom` 0-1-2, exceptions, series metadata.
- Soft delete with a Trash, restore, permanent delete, 30-day auto-clean.
- Undo / redo across create, edit, complete, move, delete and batch operations.

### Organization
- Lists, folders, sections (list grouping = board columns), tags, saved filters.
- Filter engine with recursive `all / any / not` AST, 10 fields × 13 matchers, nested groups, live preview.
- Search across titles, notes, tags and checklists.

### Views
- **List** and **Kanban board** with drag-and-drop.
- **Calendar**: year, month, week, multi-week, 3-day, day and agenda; drag to reschedule; current-time indicator.
- **Matrix** (Eisenhower quadrants) with multiple profiles.
- **Summary** and weekly review.

### Modules
- **Habits** — check-ins, skips, streaks, heatmaps, reminders, gallery.
- **Focus** — pomodoro, countdown, stopwatch, breaks, menu-bar timer, linked tasks.
- **Countdown** — recurring countdowns with icons and notes.
- **Notes** — Markdown editor with preview, tags, pinning, trash.
- **Templates** — save tasks as templates, apply with field-level control.
- **Attachments** — copy into the app container, preview, Quick Look, Finder reveal.

### Data
- **Backup / restore** to a single versioned `.veyra` JSON file with SHA-256 integrity, dry-run, three conflict strategies (replace / merge / skip duplicates) and an automatic pre-restore snapshot.
- **Export** to Markdown, CSV (16-column contract, UTF-8 BOM), iCal (VEVENT + VTODO + RRULE) and plain text — with a 20-line preview and Finder reveal.
- **Import** CSV and iCal with encoding detection, field mapping, conflict resolution and row-level error reports.
- **Share** a task as text or a rendered image card; **print** a task or a whole list with proper pagination.

### Shell
- Four-pane layout: module rail · list tree · content · inspector, with the inspector column reserved even when empty.
- Collapsible list tree that **keeps the module rail on screen**.
- Rail hover with dark tooltips; top-aligned primary modules and bottom-aligned trash/settings.
- Nine-page Settings window (General, Appearance, Notifications, Shortcuts, Calendar, Focus, Habit, Data, About) with instant save.
- URL scheme: `veyra://add?title=…` and `veyra://task/<uuid>`.
- Full keyboard shortcuts, English + 简体中文, light and dark appearance.

---

## Getting started

### Requirements

| Tool | Version |
|---|---|
| macOS | 14.0+ |
| Xcode | 26+ |
| Swift | 6.0 |
| [XcodeGen](https://github.com/yonaskolb/XcodeGen) | bundled in `.tools/` (git-ignored) |

### Build & run

```bash
make generate     # regenerate Veyra.xcodeproj from project.yml
open Veyra.xcodeproj
```

or from the command line:

```bash
make build         # generate + xcodebuild build
make test          # generate + xcodebuild test
```

### Package an installable build

```bash
tools/package-app.sh                 # DMG + ZIP into ~/Desktop/Veyra-Builds
tools/package-app.sh ~/Downloads     # or any output directory
```

The script builds `Release`, writes `Veyra-<version>-<commit>-<date>.dmg` and a `.zip`
next to it, and prints both paths. The app is **ad-hoc signed** (no Developer ID yet),
so a build that travelled through the internet needs Gatekeeper's blessing:

```bash
xattr -cr /Applications/Veyra.app    # or right-click → Open
```

### Test a single area

```bash
# Always kill a stale app instance first — a running Veyra blocks the test host.
pkill -9 -f "Veyra.app/Contents/MacOS/Veyra"

xcodebuild -project Veyra.xcodeproj -scheme Veyra -configuration Debug \
  -derivedDataPath .build/DerivedData \
  -only-testing:VeyraTests/ImportRoundTripTests test
```

> On this machine the full suite can stall after ~1,000 tests in one process (a `usernoted` / notification-center interaction). The workaround and the diagnosis live in [`docs/engineering/AGENT_WORKFLOW.md`](docs/engineering/AGENT_WORKFLOW.md) §15.

---

## Architecture

```
Veyra/
├── App/                 # @main, scenes, commands, URL routing
├── DesignSystem/        # colors, typography, radii, spacing, components
├── Domain/              # models, recurrence, filtering, sorting
├── Persistence/         # SwiftData container, stores, undo, backup/import
├── Services/            # reminders, export, import, share, URL scheme
├── Views/               # rail, sidebar, list, board, calendar, settings…
└── Resources/           # String Catalog, assets, entitlements
```

| Layer | Responsibility |
|---|---|
| **Views** | SwiftUI composition; no business rules beyond presentation state. |
| **Services** | Pure, testable logic: export/import, sharing, printing, URL parsing. |
| **Persistence** | SwiftData models, `AppModel` façade, undo stack, transactions. |
| **Domain** | Recurrence expansion, filter AST, sorting — independent of SwiftUI. |

Key design decisions are recorded as ADRs in [`docs/product/DECISIONS.md`](docs/product/DECISIONS.md).

---

## Quality & testing

- **1,363 tests, 0 failures** across unit, integration and acceptance suites.
- Every feature branch follows a strict **PM → Coding → Testing** loop: Coding opens a PR, Testing verifies independently against the PRD *and* the TickTick reference, and rejects on any Blocker/Major.
- UI/UX parity is scored per surface with a fixed rubric: **core ≥ 85 %**, **secondary ≥ 80 %**, any dimension < 60 % or any Blocker/Major is an automatic reject.
- Current scores: sidebar/rail **87.5 %**, task list **88.5 %**, task detail **88.0 %**, calendar **85.5 %**, board **89.0 %**, settings/import/export **83–85 %**.

| Gate | Tooling |
|---|---|
| Unit & integration | `XCTest` (`VeyraTests/`) |
| UI geometry & pixels | `ImageRenderer` offscreen rendering + pixel sampling + `NSLog` frames |
| Menus & toolbars | lldb reads of `NSToolbar.items`, AX menu dumps |
| Localization | `LocalizationAcceptanceTests` — every key in `en` + `zh-Hans` |

Full reports: [`docs/acceptance/README.md`](docs/acceptance/README.md).

---

## Documentation

All documentation lives under [`docs/`](docs/README.md) and is organised by audience:

| Path | Contents |
|---|---|
| [`docs/product/`](docs/product/) | Vision, PRD, requirements, gap analysis, roadmap, decision records |
| [`docs/design/`](docs/design/) | Design system, architecture, module technical designs, RE notes |
| [`docs/engineering/`](docs/engineering/) | Agent workflow, test strategy, clean-room audit |
| [`docs/sprints/`](docs/sprints/) | Sprint briefs with exit criteria |
| [`docs/acceptance/`](docs/acceptance/) | Per-round test reports and TickTick UI/UX comparisons |
| [`docs/research/`](docs/research/) | TickTick feature inventories, UI audit, data model, completeness reviews |
| [`docs/reverse-engineering/`](docs/reverse-engineering/) | REA static-analysis artifacts (raw JSON is git-ignored) |

---

## Roadmap

| Milestone | Scope | Status |
|---|---|---|
| M1.0 – M1.2 | Data foundation, task lifecycle, design system, reminders, recurrence | ✅ Merged |
| M1.3 | Filters, board, calendar parity, matrix, summary, habits, focus, countdown | ✅ Merged |
| M1.4 | Notes, templates, attachments, folders, sections | ✅ Merged |
| M1.5 | UI polish: four-pane composition, rail hover & alignment, collapsible tree | ✅ Merged |
| M1.6-A | JSON backup/restore, four export formats | ✅ Merged |
| M1.6-B1 | CSV / iCal import | ✅ Merged |
| M1.6-C | Task detail action menu parity | ✅ Merged |
| M1.6-B2 | Share, print list, URL scheme | 🔜 In review |
| M1.7-A | Nine-page Settings window | ✅ Merged |
| M1.7-B | Accessibility, onboarding, performance polish | ⏳ Planned |
| V1.0 RC | Signing, notarization, user guide | ⏳ Planned |

See [`docs/product/V1_ROADMAP.md`](docs/product/V1_ROADMAP.md) and [`docs/product/NEXT_STEPS.md`](docs/product/NEXT_STEPS.md).

---

## Contributing

Veyra is built by a three-role agent team, and the same separation applies to human contributors:

1. **PM** — scope, PRD, acceptance criteria, documentation.
2. **Coding** — implementation on a feature branch; opens a PR.
3. **Testing** — independent verification against the PRD, the UI/UX rubric and the TickTick reference; the only role allowed to mark a change as accepted.

Read [`docs/engineering/AGENT_WORKFLOW.md`](docs/engineering/AGENT_WORKFLOW.md) before opening a PR.

---

## Clean room & license

Veyra is an **independent, clean-room implementation**. It does not contain, and must never contain, code, icons, strings or assets taken from TickTick. Reverse-engineering notes in this repository describe data models and behavior only; raw analysis artifacts are excluded from version control. The audit checklist is in [`docs/engineering/CLEAN_ROOM_AUDIT.md`](docs/engineering/CLEAN_ROOM_AUDIT.md).

**License:** to be decided. Until it is finalized, no permission is granted to redistribute this software.
