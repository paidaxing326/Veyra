# Veyra

Veyra is a local-first macOS task manager built with Swift and SwiftUI. It is a clean-room reimagining of the workflow people love in TickTick, with no accounts, no cloud sync, and no AI.

## Status

Project bootstrap. The MVP is being built by a multi-agent team:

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
- [`docs/REVERSE_ENGINEERING.md`](docs/REVERSE_ENGINEERING.md) — REA-based analysis notes

## License

To be decided. This repository currently contains original clean-room code and must not copy code, assets, or strings from TickTick.
