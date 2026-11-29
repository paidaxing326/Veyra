# Sprint M1.3-B — Filters, Calendar, Data Engine

## Goal

Continue V1.0 execution with three parallel workstreams:

- **Workstream C — Filter Editor & Won't Do UI**: visual filter builder, saved smart lists, Won't Do UI.
- **Workstream D1 — Calendar Year/Multi-week + Drag/Drop**: year and multi-week views, drag-to-reschedule.
- **Workstream D2 — Data Engine**: TaskTag join, RepeatException engine, trash auto-clean, project-group assignment, filter selection plumbing.

## Non-negotiable UI/UX acceptance rule

Testing must compare Veyra against the **locally installed TickTick app** (`/Applications/TickTick.app`), not only against documents.

Required comparison surfaces:

- Sidebar information architecture and density
- Task list row height, metadata chips, hover/selection states
- Task detail layout and grouping
- Calendar month/week/3-day/day/agenda/year/multi-week
- Filter/smart list editor
- Context menus and hover actions
- Trash view
- Dark mode and bilingual typography

Comparison is **behavioral and structural**, not pixel-copying:

- Compare information hierarchy, grouping, density, interaction flow, feedback, keyboard paths.
- Do **not** copy TickTick icons, illustrations, fonts, UI strings, colors, or code.
- Use read-only TickTick walkthrough; do not modify user data.
- Document differences and severity in `docs/acceptance/UIUX_COMPARISON_M13B.md`.

## Workstream C — Filter Editor & Won't Do UI

Write set:

- `Veyra/Views/` except `CalendarView.swift`
- `Veyra/DesignSystem/`
- `Veyra/App/VeyraApp.swift`
- `Veyra/Resources/Localizable.xcstrings`
- `VeyraTests/M13BFilter/`

Tasks:

1. **Filter editor sheet**
   - Name field.
   - Match all / match any.
   - Condition rows: field, matcher, value.
   - Add/remove condition.
   - Live preview count (`model.count(matching:)`).
   - Validation errors from `FilterCompiler.validate`.
   - Save creates/updates `FilterItem`; Cancel discards.
   - Edit existing filter; delete with confirmation.
2. **Sidebar filters section**
   - List `model.filters` with counts.
   - Add button.
   - Select filter → show filtered tasks.
   - Context menu: rename/edit/delete.
3. **Won't Do UI**
   - Context menu / hover action: "Won't Do".
   - Completed list shows Won't Do items with a "Reopen" action.
   - Won't Do cancels reminders (already in model).
4. **Localization**
   - All new strings in en + zh-Hans.
5. **Tests**
   - Unit tests for filter editor state/validation if feasible.
   - Do not edit models/persistence/domain/services.

## Workstream D1 — Calendar Year/Multi-week + Drag/Drop

Write set:

- `Veyra/Views/CalendarView.swift`
- `VeyraTests/M13BCalendar/`

Tasks:

1. **Year view**
   - 12 mini-month grids.
   - Task counts/dots per day.
   - Click month → month view.
2. **Multi-week view**
   - 2–4 weeks, default 2.
   - Week rows with day columns.
   - Task chips; current-time line.
3. **Drag/drop reschedule**
   - Drag task chip to another day.
   - Drop updates `dueDate` via `model.updateTask`.
   - Visual drop target feedback.
   - Undo works (one `⌘Z`).
4. **Navigation**
   - Previous/next/today per mode.
   - Keyboard arrows where practical.
5. **Tests**
   - Unit tests for date-range helpers if extracted.
   - Do not edit models/persistence/domain/services.

## Workstream D2 — Data Engine

Write set:

- `Veyra/Models/`
- `Veyra/Persistence/`
- `Veyra/Domain/`
- `Veyra/Services/`
- `VeyraTests/M13BData/`

Do not add new files if avoidable; put `TaskTag` in an existing model file or `VeyraSchema.swift`.

Tasks:

1. **TaskTag join**
   - `TaskTag` model (`taskID`, `tagName`, unique pair).
   - Sync with `TaskItem.tags` in `setTags`, `addTag`, `removeTag`, `deleteTag`.
   - Migration from existing string tags.
   - Tests.
2. **RepeatException engine**
   - `RepeatException` CRUD.
   - `exdate` skips a specific occurrence.
   - `override` moves one occurrence.
   - `split` splits the series from a date.
   - Recurrence occurrence queries respect exceptions.
   - Tests.
3. **Trash auto-clean**
   - `purgeTrash(olderThan:)` with default 30 days.
   - Called on launch/refresh without blocking UI.
   - Tests.
4. **ProjectGroup assignment**
   - Add `groupID: UUID?` to `ProjectItem`.
   - `moveProject(_:toGroup:)`, `ungroupedProjects`, `projects(in:)`.
   - Tests.
5. **Filter selection plumbing**
   - `SidebarSelection.filter(UUID)`.
   - `TaskFilter.savedFilter(UUID)`.
   - `AppModel.currentFilter`/`filteredTasks` handle saved filters.
   - Tests.

## Build/test

- Workstream C owns `make generate` at the end (it adds new view files).
- D1/D2 must not run `make generate`; new files from D2 should be avoided or placed in existing files.
- All workstreams run:
  ```bash
  xcodebuild -project Veyra.xcodeproj -scheme Veyra -configuration Debug -derivedDataPath .build/DerivedData<letter> test
  ```
- Target: existing 285 tests + new tests, 0 failures.

## Testing role

Testing starts only after the coding PR is committed.

Testing must:

1. Run build/tests.
2. Add acceptance tests under `VeyraTests/Acceptance/M13B/`.
3. **Compare Veyra UI/UX against the locally installed TickTick app**, using read-only walkthrough and screenshots.
4. Write `docs/acceptance/TEST_REPORT_M13B.md` with PASS/REJECT.
5. Write `docs/acceptance/UIUX_COMPARISON_M13B.md` with screen-by-screen differences and severity.
6. If any P0 requirement or UI/UX acceptance criterion is not met, verdict must be REJECT with exact repro.

## Hard UI/UX acceptance gate (added after user review)

UI/UX parity is a **P0 release gate**, not a nice-to-have.

### Definition of "material difference"

Any of these counts as a **Blocker/Major** difference and must cause REJECT:

1. **Information architecture** — different primary navigation, missing sections, different hierarchy.
2. **Layout** — materially different pane structure, row density, grouping, or spacing that changes scanning.
3. **Interaction flow** — different number/order of steps for the same job, missing hover/context actions, different drag/drop behavior.
4. **Feedback** — missing selection/hover/loading/empty/error states, or materially different visual feedback.
5. **Keyboard path** — missing shortcuts, different focus behavior, or keyboard traps.
6. **Calendar behavior** — missing modes, wrong time placement, missing current-time line, broken drag/drop.
7. **Bilingual typography** — clipping, overlapping, mixed-language leakage, unreadable contrast.
8. **Dark mode** — unreadable text, invisible selection, broken hierarchy.

### Testing procedure

For each surface, Testing must:

1. Open TickTick (`/Applications/TickTick.app`) read-only.
2. Open Veyra at the same window size and language.
3. Capture side-by-side screenshots.
4. Compare:
   - structure and hierarchy
   - density and spacing
   - grouping and labels
   - interaction flow
   - hover/selection/context menu behavior
   - empty/error states
   - keyboard path
5. Record differences in `docs/acceptance/UIUX_COMPARISON_M13B.md` with severity:
   - **Blocker** — cannot use the feature / wrong flow
   - **Major** — materially different experience
   - **Minor** — cosmetic, can be P2
6. Verdict:
   - Any **Blocker or Major** → **REJECT**
   - Only **Minor** → PASS with P2 backlog

### Clean-room reminder

Compare **behavior and structure**, not assets. Do not copy TickTick icons, illustrations, fonts, colors, UI strings, or code. The goal is "same job, same flow, same clarity", not pixel-identical branding.
