# Veyra — Project Brief

## Product

Veyra is a **local-first macOS task manager** in the spirit of TickTick. It is a clean-room Swift/SwiftUI reimplementation, not a decompiled clone. No accounts, no cloud sync, no AI, no payments, no team collaboration.

## MVP scope

- Tasks with title, notes, due date, start date, all-day flag, priority, and completion state.
- Projects (lists) and project groups (folders).
- Tags.
- Subtasks / checklist items.
- Recurrence: daily, weekly, monthly, yearly; interval, weekday/month-day rules, count/until; TickTick-style repeat-from semantics (original date, completion date, calendar default).
- Local reminders via UserNotifications.
- Month calendar view and task list view.
- Search and basic filters (today, upcoming, project, tag, priority).
- CSV / iCal / JSON import and export (stretch for MVP).
- macOS 14+, SwiftUI + AppKit hybrid, SwiftData persistence.

## Non-goals

- Accounts, OAuth, cloud sync, conflict resolution.
- Team collaboration, comments, assignments.
- AI assistant or server-side processing.
- Subscriptions, payments, premium gating.
- Third-party calendar account binding.
- Copying TickTick code, icons, fonts, strings, or name.

## Acceptance bar

- `xcodebuild build` succeeds for the `Veyra` scheme on macOS 14+.
- `xcodebuild test` passes for domain and persistence tests.
- A user can create, edit, complete, delete, filter, and search tasks without an account or network.
- Recurrence tests cover interval, weekday, month-end, leap year, DST, and repeat-from variants.
- No network calls in the app target.
- No copied TickTick assets or strings.

## Team workflow

- PM owns `docs/` product requirements and acceptance criteria.
- Coding owns `Veyra/` source on feature branches and opens a PR.
- Testing owns `VeyraTests/` acceptance tests and the test report; testing starts after coding submits the PR and may reject it.
