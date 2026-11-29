# M1.7 Settings — REQ-SET-001…005

Settings is a single `Settings` scene window (`⌘,` / `Veyra → Settings…`) with a
six-page sidebar (9 pages total) and an instant-save form on the right.

- Default size: **640 × 480**, resizable, frame restored through
  `NSWindow.setFrameAutosaveName("veyra.settings.window")`.
- Sidebar rows: 16pt SF Symbol + 13pt label.
- Cards: 12pt continuous corner radius.
- Every page has content; there is no “No settings” placeholder.
- A search field at the top of the sidebar matches both `en` and `zh-Hans` titles
  plus synonyms, jumps to the page, and highlights the matching card
  (`SettingsSearchIndex`, REQ-SET-001 P1).

## Pages

| Order | Page | Content |
|---:|---|---|
| 1 | General | Language, 12/24-hour time, week start, default list, Restore Defaults… |
| 2 | Appearance | System/Light/Dark, 6 accents, Small/Standard/Large text |
| 3 | Notifications | Permission status, all-day time, timed lead, banner/none, sound, Dock badge source, test notification |
| 4 | Shortcuts | 18 shortcuts grouped by Global / Tasks / Navigation / View / Editing; double-click recording, conflict + reserved detection, per-entry and global reset |
| 5 | Calendar | Default view, week start (shared with General), show completed, read-only time zone |
| 6 | Focus | Focus / short break / long break durations, auto-start breaks, menu-bar readout |
| 7 | Habits | Default reminder time, default daily goal |
| 8 | Data | Export / backup / restore / CSV / iCal (moved from the old `SettingsView`) |
| 9 | About | Version, build, MIT license, update check, acknowledgements, diagnostics export |

## Settings keys

All new keys use the `veyra.settings.*` namespace. Defaults are applied when the
key is absent, so “reset” simply removes the key.

| Key | Default | Scope / wiring |
|---|---|---|
| `veyra.settings.appearance` | `system` | `system` / `light` / `dark`; applied to every scene (`preferredColorScheme`). |
| `veyra.settings.language` | `system` | `system` / `en` / `zh-Hans`; writes `AppleLanguages`, requires restart. |
| `veyra.settings.timeFormat` | `24` | `12` / `24`; task list, task detail and calendar time labels (`VeyraDateFormatting`). |
| `veyra.settings.weekStart` | `monday` | `sunday` / `monday` / `saturday`; `Calendar.veyraCurrent` drives month/week grids and weekday headers. |
| `veyra.settings.defaultList` | *(empty)* | UUID of a project, or empty for Inbox; seeds Quick Add’s project chip. |
| `veyra.settings.accent` | `indigo` | `indigo` / `blue` / `teal` / `green` / `orange` / `pink`; read by `VeyraTheme.accent` everywhere. |
| `veyra.settings.fontSize` | `standard` | `small` (0.9×) / `standard` (1.0×) / `large` (1.1×); applied via `VeyraFont.scaled` in list, detail, board and calendar. |
| `veyra.settings.notification.allDayMinutes` | `540` (09:00) | Minutes after midnight used by `ReminderService.fireDate` for all-day tasks. |
| `veyra.settings.notification.timedLeadMinutes` | `10` | Default offset applied to newly created timed tasks with a due date. |
| `veyra.settings.notification.style` | `banner` | `banner` / `none`; `none` suppresses scheduling. Banner vs. alert presentation is a System Settings → Notifications decision, not an app-level choice. |
| `veyra.settings.notification.sound` | `true` | Whether scheduled notifications and the test notification play a sound. |
| `veyra.settings.notification.badgeSource` | `today` | `today` / `open` / `none`; `DockBadge` updates the Dock tile. |
| `veyra.settings.calendar.defaultView` | `month` | `month` / `week` / `day` / `agenda`; initial `CalendarView` mode. |
| `veyra.settings.calendar.showCompleted` | `false` | Calendar task index includes completed tasks when on. |
| `veyra.settings.focus.pomodoroMinutes` | `25` | `FocusTimerCenter.focusMinutes`. |
| `veyra.settings.focus.shortBreakMinutes` | `5` | `FocusTimerCenter.breakMinutes`. |
| `veyra.settings.focus.longBreakMinutes` | `15` | `FocusTimerCenter.longBreakMinutes`; every 4th focus block earns a long break. |
| `veyra.settings.focus.autoStartBreak` | `true` | `FocusTimerCenter.autoStartBreak`. |
| `veyra.settings.focus.menuBar` | `false` | `FocusTimerCenter.menuBarEnabled`; menu-bar readout. |
| `veyra.settings.habit.reminderMinutes` | `540` (09:00) | Initial reminder time in the habit editor. |
| `veyra.settings.habit.dailyGoal` | `1` | Default target count for a new habit (`AppModel.addHabit`). |
| `veyra.settings.selectedTab` | `general` | Last selected settings page. |
| `veyra.settings.shortcuts.<id>` | *(absent)* | Per-shortcut override, canonical form e.g. `cmd+shift+n`. Absent = default. |
| `veyra.settings.shortcuts.revision` | `0` | Bumped on any shortcut edit so menu commands re-read their binding. |

## Reset scope

`SettingsReset.restoreDefaults(includeShortcuts:)` removes every key in
`SettingsKeys.resettable` plus `AppleLanguages`. It does **not** touch SwiftData,
and it keeps shortcut overrides unless `includeShortcuts: true` is passed (the
Shortcuts page’s “Restore All Defaults” confirms that separately). This satisfies
REQ-SET-005 AC-1: settings only, data untouched.

## Shortcuts

`ShortcutCatalog` is the single source of truth for the 18 menu-level shortcuts.
`ShortcutStore` resolves `UserDefaults` overrides, and `View.veyraShortcut` applies
the resulting `KeyboardShortcut` in `VeyraApp`, `CalendarView`, `TaskDetailView`
(`view.print`), `FilterEditorView` and `TemplateEditorView` (`edit.save`). Conflict
detection compares canonical storage strings; system-reserved combinations
(`⌘⌥Esc`, `⌘Space`, `⌘Tab`, screenshot shortcuts, `⌘Q`, `⌘⇧Q`, `⌘H`, `⌘M`) are
rejected.

Known gap: view-local sheet shortcuts (`Return` / `Esc`) remain system-standard and
are intentionally not remappable. The “Global” group contains app-level menu
shortcuts, not system-wide hotkeys, so no Accessibility permission is required.

## Diagnostics

`SettingsDiagnostics.report` writes environment metadata and **counts only**:
version, build, OS, locale, permission state, task count, project count, and the
non-sensitive settings above. It never includes task titles, notes, project names,
tags, attachment names or paths.

## Tests

`VeyraTests/M17Settings/` (51 tests):

- `M17SettingsTabTests` — nine tabs in order, symbols + localized titles, 640×480
  metrics, every page renders non-empty content.
- `M17SettingsStoreTests` — defaults, immediate persistence, default list, font
  scale, week start calendar, reset scope, key namespace.
- `M17SettingsLocalizationTests` — every new key in `en` + `zh-Hans`, Chinese copy
  is not English, keys resolve through `VeyraL10n`, dynamic enum keys exist.
- `M17SettingsShortcutTests` — catalog coverage, default conflicts, conflict
  detection, reserved combos, parse/display, single and global reset.
- `M17SettingsAccentTests` — six accents, WCAG AA contrast in light and dark.
- `M17SettingsNotificationTests` — all-day time reaches `ReminderService.fireDate`,
  default lead offsets, clamping.
- `M17SettingsFocusTests` — settings write through `FocusTimerCenter` and persist.
- `M17SettingsDiagnosticsTests` — no task/project content leaks, metadata present.
- `M17SettingsWiringTests` — time-format observation, print/save shortcut overrides,
  `⌘⇧Q` reserved, banner/none style, calendar observation, sidebar observation and
  settings search in both languages.
- `M17SettingsWindowTests` — 640×480 default frame and `NSWindow` frame autosave
  writes the changed size.
