# Veyra

Veyra is a local-first macOS task manager built with Swift and SwiftUI. It is a clean-room reimagining of the workflow people love in TickTick, with no accounts, no cloud sync, and no AI.

## Status

**M0 complete; M1.2 design + system capabilities complete.**

- macOS 14+ SwiftUI + AppKit app with SwiftData persistence.
- Task / project / tag / subtask models.
- Recurrence engine with interval, weekday/month-day, count/until, and TickTick-style `repeatFrom` 0/1/2.
- Completed list, Show Completed, local reminders, recurring subtask copy, series metadata.
- Bilingual English + Simplified Chinese via String Catalog.
- Custom design system, app icon, empty states, keyboard shortcuts, month calendar, quick add, settings.
- **107 tests passing** (79 original/acceptance + 28 M1.2 tests).
- REA-based reverse-engineering notes in `docs/REVERSE_ENGINEERING.md`.

The MVP is built by a three-role agent team:

- **PM / product** — scope, PRD, acceptance criteria, documentation.
- **Coding** — Swift implementation on feature branches.
- **Testing / acceptance** — builds, tests, and rejects changes that do not meet the PRD.

## Requirements

- macOS 14.0+
- Xcode 26+
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) (a local copy is kept in `.tools/`, which is git-ignored)

## Getting started

```bash
make generate
open Veyra.xcodeproj
```

or:

```bash
make build
make test
```

## Documentation

- [`docs/PRD.md`](docs/PRD.md) — product requirements and MVP scope
- [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) — technical design
- [`docs/TESTING.md`](docs/TESTING.md) — test strategy and acceptance gates
- [`docs/TEST_REPORT.md`](docs/TEST_REPORT.md) — current acceptance verdict
- [`docs/REVERSE_ENGINEERING.md`](docs/REVERSE_ENGINEERING.md) — REA-based analysis notes
- [`docs/AGENT_WORKFLOW.md`](docs/AGENT_WORKFLOW.md) — PM / Coding / Testing workflow
- [`docs/NEXT_STEPS.md`](docs/NEXT_STEPS.md) — prioritized backlog
- [`docs/DESIGN.md`](docs/DESIGN.md) — design system and screen specs

## License

To be decided. This repository currently contains original clean-room code and must not copy code, assets, or strings from TickTick.
