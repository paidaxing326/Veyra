# Sprint M1.3-A — Data Foundation + Calendar/Selection UX

## Goal

Start V1.0 execution with two parallel, disjoint workstreams:

- **Workstream A — Data Foundation**: schema v2 core entities, task status/trash, undo/redo, filter AST, multiple reminders, repeat exceptions.
- **Workstream B — Calendar & Selection UX**: week/day/3-day/agenda calendar views, current-time indicator, calendar + new task, task-row hover actions, context menus, multi-select and batch actions.

## Non-goals for this sprint

- No cloud/account/sync/AI/payment/collaboration.
- No pixel-level copying of TickTick assets, strings, or code.
- No new XCUITest target yet.
- No filter editor UI (data model + AST only; UI in a later sprint).
- No habit/focus/countdown UI (models only in Workstream A).

## Workstream A — files

`Veyra/Models/`, `Veyra/Persistence/`, `Veyra/Domain/`, `Veyra/Services/`, `VeyraTests/M13/`.

### A1. Task semantics

- `TaskStatus`: normal=0, completed=2, wontDo=-1.
- Add `deletedAt`, `endDate`, `sectionID`, `kind` (text/note/checklist), `reminderOffsets: [Int]`.
- Keep `completedAt` in sync with status; preserve existing `isCompleted` behavior.
- Add `RepeatException` model with `kind`: exdate / override / split.

### A2. New entities

Minimum viable models:

- `ProjectGroup` (folder)
- `SectionItem` (list section / kanban column)
- `FilterItem` (smart list, condition JSON)
- `RepeatException`
- `NoteItem`
- `TemplateItem`
- `AttachmentItem`
- `HabitItem`, `HabitCheckinItem`
- `FocusSessionItem`
- `CountdownItem`
- `StickyItem`
- `MatrixProfile`, `MatrixQuadrant`
- `ActivityItem` (optional if time)

All with stable UUID IDs, timestamps, and soft-delete where relevant.

### A3. Trash

- `softDeleteTask`, `restoreTask`, `permanentlyDeleteTask`, `emptyTrash`, `trashedTasks`.
- `deletedAt` excluded from normal lists.
- Undo for delete/restore.

### A4. Undo/Redo

- `UndoManager` with a 50-step stack.
- Actions: create, update, delete/restore, complete/reopen, move, bulk edit.
- `⌘Z` / `⇧⌘Z` wiring can be UI later; domain/persistence first.
- Tests for stack behavior and state restoration.

### A5. Filter AST

- `FilterRule`: and/or/not, field conditions (project, tag, priority, status, due date, title, notes).
- `FilterCompiler` to an in-memory predicate.
- `FilterItem` CRUD and JSON persistence.
- Tests for evaluation, invalid rules, and round-trip.

### A6. Multiple reminders

- `reminderOffsets: [Int]` (minutes before due).
- `ReminderService` schedules one notification per offset with stable identifiers.
- All-day tasks at 09:00.
- Cancel all on complete/delete.
- Tests for identifier stability, past offsets, and cancel-all.

### A7. Migration

- Additive SwiftData schema changes with defaults.
- Test in-memory schema creation and CRUD.
- If possible, test opening a v1 store with v2 schema; otherwise document migration path.

## Workstream B — files

`Veyra/Views/CalendarView.swift`, `Veyra/Views/TaskListView.swift`, `Veyra/Views/SidebarView.swift`, `Veyra/Views/ContentView.swift`, `Veyra/Views/TaskDetailView.swift`, `Veyra/DesignSystem/Components.swift`.

### B1. Calendar views

- Month (existing), Week, Day, 3-Day, Agenda.
- View mode picker in the calendar header.
- Week/day/3-day time grid with hour labels.
- Current-time red line in week/day/3-day.
- Task chips use project color; all-day tasks in an all-day row.
- Clicking a task selects it; clicking empty space can create a task at that date.
- Navigation: previous/next/today; keyboard arrows where practical.

### B2. Task row UX

- Hover reveals quick actions: complete, due today, due tomorrow, move, delete.
- Context menu: complete/reopen, move to project, duplicate, pin, delete.
- Multi-select with Shift/Cmd; batch complete, batch move, batch delete.
- Keep existing keyboard navigation and empty states.

### B3. Sidebar

- Add context menu for tasks/lists/tags.
- Keep existing design system; no new assets.

## Acceptance gates

- `xcodebuild build` succeeds.
- `xcodebuild test` passes: existing 107 + new tests.
- No crashes in calendar view switching or multi-select.
- No regression in task CRUD, recurrence, reminders, bilingual UI.
- Workstream B must not edit models/persistence/domain; Workstream A must not edit views.
- Both workstreams must not run `make generate` at the same time; A owns project regeneration.

## Testing role

Testing starts only after the coding PR is committed. Testing must verify against:

- `docs/product/GAP_ANALYSIS.md`
- `docs/product/REQUIREMENTS_V1.md`
- `docs/product/UX_FLOWS.md`
- `docs/design/DESIGN.md`
- `docs/product/PRD.md`

Testing may reject the PR with exact repro; coding fixes and resubmits until Testing passes.
