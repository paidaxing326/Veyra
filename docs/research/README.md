# TickTick static research — index

Static, clean-room analysis of **TickTick for macOS 8.2.50 (build 926)**, used as the parity baseline for Veyra V1.0. Nothing here copies code, icons, fonts, images or long UI text; only short labels, class names, table names and behaviour descriptions are recorded as evidence.

| File | What it is | Size |
|---|---|---|
| `TICKTICK_STATIC_INVENTORY.md` | Method, evidence levels, domain taxonomy, **596-row feature inventory**, plus settings / menus / shortcuts / empty states / errors / onboarding / notifications / import-export / widgets / unknowns | ~138 KB |
| `ticktick_static_features.csv` | The same 596 rows as CSV, for traceability into the Veyra backlog | ~106 KB |
| `TICKTICK_SCREEN_INVENTORY.md` | All **430 unique nib documents** (433 files) mapped to screens, with a top-level surface list and a module map | ~54 KB |
| `TICKTICK_AUTOMATION.md` | AppIntents, Siri phrases, entities/enums, AppleScript, URL schemes, Services, Widgets, Handoff, Safari extension, MCP/CLI | ~9 KB |

## Headline numbers

- **596 features** across **29 domains**.
- **510 High / 80 Medium / 6 Low** confidence.
- Sources: 3,598 localization keys per language, 430 unique nibs, 1,597 `TT*` classes, 62 local SQLite tables, 6 AppIntents actions + 11 intents-extension actions, 9 entities, 10 enums.
- Deliberately **Cut for Veyra** (recorded, not faked): `Account` (20), `Collab` (15), `AI` (15).

## How to use

1. PM: turn each row into a Veyra backlog item with status `Done / Partial / Missing / Cut`.
2. Engineering: read the `Data model hints` column and `docs/reverse-engineering/schema.md` before touching the SwiftData model.
3. Testing: use the `UI/UX notes` column as the behaviour contract; every High-confidence row should have a test.
4. Design: use `TICKTICK_SCREEN_INVENTORY.md` §2 as the screen list, then re-design per `docs/design/DESIGN.md`.
