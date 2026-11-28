# Veyra — next steps

## M1.2 completed (2026-11-28)

- Completed list + Show Completed.
- Local reminders (`UNUserNotificationCenter`, due-date offsets, all-day 09:00, cancel/reschedule).
- Recurring completion copies incomplete subtasks and advances `seriesID` / `occurrenceIndex`.
- Recurrence editor: frequency, interval, weekday, month-day, count, until, repeat-from.
- Bilingual English + Simplified Chinese via String Catalog.
- Design system, custom sidebar/list/detail/calendar/quick add/settings, app icon, empty states, keyboard shortcuts.
- **107 tests passing**.
- `⌘F` search focus fixed by moving the search field out of the toolbar.

## P1 — M1.3 / M2

1. **JSON backup / restore** — versioned export/import with a dry-run and conflict handling.
2. **Quick Add tag entry** — add tags from Quick Add; today only detail editing creates tags.
3. **XCUITest target** — automate keyboard shortcuts and critical flows.
4. **Dark-mode detail screenshot** — visual QA coverage gap.
5. **Quick Add first `Return`** — investigate intermittent first-submit miss.
6. **Calendar chip density** — allow two-line titles or tooltip for long titles.
7. **Accessibility pass** — VoiceOver labels, focus order, reduce motion.
8. **Localization QA** — test both languages on a clean install; check pluralization and date formats.

## P2 — later

- WidgetKit, AppIntents / Shortcuts, menu bar quick add.
- CSV / iCal import/export.
- Habits, focus/pomodoro, countdown, attachments.
- Kanban / timeline views.
- GRDB migration if SwiftData query performance becomes a bottleneck.

## P1 — M1.2 / M2

- WidgetKit widget with App Group read-only snapshot.
- AppIntents / Shortcuts (add task, list today, complete task).
- CSV / iCal import and export.
- Menu bar quick add panel with global shortcut.
- Accessibility pass: VoiceOver labels, keyboard navigation, focus.
- Localization: Simplified Chinese first, then English.
- Settings: appearance, default project, first weekday, notification defaults.

## P2 — later

- Habits, focus/pomodoro, countdown.
- Attachments.
- Kanban / timeline views.
- GRDB migration if SwiftData query performance becomes a bottleneck.

## Reverse engineering

- Static REA analysis is complete for schema, symbols, nibs, assets, signature, and binary structure.
- Decompilation is blocked by the public Ghidra 12.2 zip: no `support/analyzeHeadless`, no `darwin/arm64` native decompiler, and REA wants JDK 25+ for that release.
- Next: use Hopper/IDA or a complete Ghidra build; decompile only the specific `TTRecurrenceKit` / `TTFilterKit` / `TTTaskComparator` functions that inform behavior.
