# Veyra — next steps

## P0 — M1.1 exit blockers

These are the remaining acceptance gaps found by Testing after the recurrence/sorting fixes:

1. **Copy subtasks when a recurring task completes**
   - Current: `scheduleNextOccurrence` creates the next `TaskItem` but does not copy `ChecklistItem` rows.
   - Target: copy incomplete subtasks, reset them to incomplete, and preserve order.
2. **Add `seriesID` / `occurrenceIndex`**
   - Current: recurrence is chained implicitly by copying `recurrenceRule`.
   - Target: add fields with a SwiftData migration; use them for series editing and "completed series" UI.
3. **Completed list**
   - Current: `TaskFilterEngine.matches` excludes completed tasks everywhere.
   - Target: add a "Completed" smart list and a "Show Completed" toggle.
4. **Local reminders**
   - Current: no `UNUserNotificationCenter` scheduling.
   - Target: schedule reminders from `dueDate` / reminder offsets; handle repeat instances and app launch.
5. **Recurrence editor completeness**
   - Current UI only exposes frequency, interval, and repeat-from.
   - Target: weekday picker, month-day picker, count, until.
6. **JSON backup / restore**
   - Current: no export/import.
   - Target: versioned JSON backup with a restore dry-run and conflict handling.
7. **Tag sync**
   - Current: task tags are strings; `TagItem` is separate.
   - Target: keep `TagItem` in sync when task tags change; delete/update behavior.
8. **Quick add keyboard UX**
   - Current: sheet with buttons.
   - Target: Enter to add, Esc to cancel, ⌘Enter, all-day toggle.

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
