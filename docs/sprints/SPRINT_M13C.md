# Sprint M1.3-C — Matrix, Summary, Habit, Focus, Countdown, Filter/Calendar Polish

## Goal

Continue V1.0 execution with three parallel workstreams:

- **Workstream E — Shell + Matrix + Summary + Weekly Review**: navigation rail entries, Eisenhower matrix, summary/weekly review.
- **Workstream F — Habit + Focus + Countdown**: full module UIs and CRUD.
- **Workstream H — Filter NOT/Nested + Calendar Context Menu**: filter editor improvements, calendar task chip context menu.

## Hard UI/UX acceptance gate

Testing must compare Veyra against the locally installed TickTick app and use `docs/acceptance/UIUX_SIMILARITY_RUBRIC.md`:

- Core surfaces ≥ 85%.
- Secondary surfaces ≥ 80%.
- Any dimension < 60% → REJECT.
- Any Blocker/Major → REJECT.

## Workstream E — Shell + Matrix + Summary

Write set:

- `Veyra/Views/ContentView.swift`
- `Veyra/Views/SidebarView.swift`
- `Veyra/Views/SidebarRailView.swift`
- `Veyra/Views/MatrixView.swift` (new)
- `Veyra/Views/SummaryView.swift`
- `Veyra/Views/WeeklyReviewView.swift` (new)
- `Veyra/Persistence/AppModel+MatrixSummary.swift` (new extension)
- `Veyra/Persistence/AppModel.swift` (only navigation cases/counts if needed)
- `Veyra/Resources/Localizable.xcstrings`
- `VeyraTests/M13CMatrixSummary/`

Tasks:

1. **Navigation**
   - Add rail icons and `SidebarSelection` cases for Matrix, Summary, Habit, Focus, Countdown.
   - Wire to `MatrixView`, `SummaryView`, `HabitView`, `FocusView`, `CountdownView` (F creates the module views).
   - Keep keyboard navigation and counts.
2. **Eisenhower Matrix**
   - 2×2 quadrants: Do / Schedule / Delegate / Delete (or urgent-important axes).
   - Drag tasks between quadrants.
   - Quadrant counts, empty states, add task.
   - Use existing `MatrixProfile`/`MatrixQuadrant` models; add CRUD in `AppModel+MatrixSummary.swift`.
3. **Summary / Weekly Review**
   - Stats: completed today/this week, overdue, upcoming, open tasks.
   - Recent completed list.
   - Weekly review: completed this week, overdue, upcoming, reflection note.
   - Empty states.
4. **Localization**
   - All new strings en + zh-Hans.

## Workstream F — Habit + Focus + Countdown

Write set:

- `Veyra/Views/HabitView.swift` (new)
- `Veyra/Views/HabitDetailView.swift` (new)
- `Veyra/Views/FocusView.swift` (new)
- `Veyra/Views/CountdownView.swift` (new)
- `Veyra/Persistence/AppModel+Modules.swift` (new extension)
- `Veyra/Models/HabitItem.swift`, `HabitCheckinItem.swift`, `FocusSessionItem.swift`, `CountdownItem.swift`
- `VeyraTests/M13CModules/`

Tasks:

1. **Habit**
   - List habits, add/edit/archive/delete.
   - Check-in/skip, streak, goal, frequency.
   - Habit detail with calendar/heatmap and check-in history.
   - Reminders optional.
2. **Focus / Pomodoro**
   - Pomodoro / stopwatch / countdown modes.
   - Start/pause/stop, break timer, link task.
   - Focus session history and stats.
   - Menu bar display optional.
3. **Countdown**
   - Add/edit/archive/delete countdown.
   - Days until/since, repeat yearly, icon/color.
   - List and detail.
4. **Localization**
   - All new strings en + zh-Hans.
5. **Navigation**
   - E wires `SidebarSelection.habit/focus/countdown` to your views; expose simple initializers.

## Workstream H — Filter NOT/Nested + Calendar Context Menu

Write set:

- `Veyra/Views/FilterEditorView.swift`
- `Veyra/Views/FilterEditorState.swift`
- `Veyra/Views/CalendarView.swift`
- `Veyra/Domain/FilterRule.swift`
- `Veyra/Domain/FilterCompiler.swift`
- `VeyraTests/M13CFilterCalendar/`

Tasks:

1. **Filter editor**
   - Add NOT toggle for conditions/groups.
   - Add nested group support (at least one level).
   - Validate and preview.
   - Do not break existing flat filters.
2. **Calendar task chip context menu**
   - Complete/reopen, due today/tomorrow, move to list, delete, open detail.
   - Works in month/week/3-day/day/agenda/year/multi-week.
3. **Localization**
   - Report new keys to E; E owns `Localizable.xcstrings`.
4. **Tests**
   - Unit tests for NOT/nested filter evaluation and calendar context actions.

## Build/test

- E owns `make generate` (new view files).
- F/H do not run `make generate`; F adds new files but E's generate will include them.
- All run:
  ```bash
  xcodebuild -project Veyra.xcodeproj -scheme Veyra -configuration Debug -derivedDataPath .build/DerivedData<letter> test
  ```
- Target: existing 507 tests + new tests, 0 failures.

## Testing role

Testing starts only after the coding PR is committed.

Testing must:

1. Run build/tests.
2. Add acceptance tests under `VeyraTests/Acceptance/M13C/`.
3. Compare Veyra against the locally installed TickTick app, read-only, same window size/language.
4. Score every core/secondary surface using `docs/acceptance/UIUX_SIMILARITY_RUBRIC.md`.
5. Write `docs/acceptance/TEST_REPORT_M13C.md` and `docs/acceptance/UIUX_COMPARISON_M13C.md`.
6. Any core surface < 85%, secondary < 80%, dimension < 60%, or Blocker/Major → REJECT.
