# TickTick macOS 8.2.50 — Automation Surfaces

> Everything the app exposes **outside the main UI**: AppIntents, Siri, Shortcuts, AppleScript, URL schemes, Services, Widgets, Handoff, Safari extension, MCP/CLI. This is the highest-leverage surface for a local-first clone because it is cheap to reimplement and makes the app scriptable.

---

## 1. AppIntents (Shortcuts / Siri / Action button)

### 1.1 Declared in `Metadata.appintents/extract.actionsdata`

| Action | Discoverable | Opens app | Parameters | Notes |
|---|---|---|---|---|
| `TTAddTaskIntent` | yes | no | `title` (req), `taskType` (req: task/note), `desc`, `priority` (none/low/medium/high), `tag[]` (Tag entity), `project` (Project entity), `date` (none/today/tomorrow/nextMonday/nextMonth), `isAllDay`, `setReminder`, `startDate`, `endDate`, `editInApp` | Returns a Task entity. Summary: "Add ${title} to the ${project}". |
| `TTAddTasksIntent` | — | — | multiple titles | Bulk add. |
| `TTAddTaskToCalendarIntent` | — | — | task + calendar | Creates an event. |
| `TTViewTasksIntent` | yes | no | `project` (Unified List entity: list/tag/folder/smart list) | Returns `[Task]`. |
| `TTViewProjectIntent` | — | — | project | Opens a list. |
| `TTGetTasksFromListIntent` | — | — | list/tag/folder | Returns tasks for Shortcuts. |
| `TTOpenListIntent` | — | yes | list/smart list/tag/folder | Navigation. |
| `TTOpenCalendarIntent` | yes | yes | `type` (month/oneDay/week/agenda) | Opens a calendar view. |
| `TTCheckinHabitIntent` | — | — | habit | Checks in. |
| `TTStartPomoWithDurationIntent` | yes | no | `focusType` (pomodoro/stopwatch/timer), `pomoDuration`, `timer`, `task` | Starts focus. |
| `TTSimpleActionIntent` | — | — | — | Generic action. |
| `CheckTaskIntent` | no | no | `taskID` | Toggles/checks a task by ID. |
| `CheckChecklistItemIntent` | — | — | — | Checks a checklist item. |
| `CheckHabitIntent` | — | — | — | Checks a habit. |

### 1.2 Widget-configuration intents

`TTCalendarGridViewIntent`, `TTWeekViewIntent`, `TTHabitViewIntent`, `TTMatrixViewIntent`, `TTTaskListIntent`, `TTCountdownListIntent`, `TTSingleCountdownIntent`.

### 1.3 Entities (parameter pickers)

| Entity | Used for |
|---|---|
| `TTIntentTaskAppEntity` | pick a task |
| `TTIntentListAppEntity` | pick a normal list |
| `TTIntentFolderAppEntity` | pick a folder |
| `TTIntentTagAppEntity` | pick a tag |
| `TTIntentSmartListAppEntity` | pick a smart list/filter |
| `TTIntentTimerAppEntity` | pick a saved timer |
| `TTIntentUnifiedListAppEntity` | pick any of list/tag/folder/smart list |
| `TTSmartProjectTypeAppEntity` | pick a smart-project type |

### 1.4 Enums

| Enum | Values |
|---|---|
| `TTIntentPriorityAppEnum` | none, low, medium, high |
| `TTIntentDateAppEnum` | none, today, tomorrow, nextMonday, nextMonth |
| `TTIntentTaskTypeAppEnum` | task, note |
| `TTIntentTaskStatusAppEnum` | all, completed, inProgress, uncompleted, wontDo |
| `TTIntentFocusTypeAppEnum` | pomodoro, stopwatch, timer |
| `TTIntentCalendarTypeAppEnum` | month, oneDay, week, agenda |
| `TTIntentListTypeAppEnum` | smartProject, normalProject, folder, tag |
| `TTIntentFindTypeAppEnum` | list, tag, folder, task, note |
| `TTIntentFindContentAppEnum` | name, taskDate, status, priority |
| `TTIntentPomoDurationAppEnum` | duration_5 … duration_180 (per-minute cases) |

### 1.5 Siri phrase templates (`AppShortcuts.strings`)

```
Add a reminder to ${applicationName}
Please help me create a task for ${applicationName}
Adding a To-Do to ${applicationName}
Adding a Task to ${applicationName}
What needs to be done in ${applicationName} today
What tasks in ${applicationName} need to be done today
What's Next in ${applicationName}
See what needs to be done right away in ${applicationName}
See what's coming up in ${applicationName}
View today's ${applicationName}
View today's tasks in ${applicationName}
Open ${applicationName} ${type}
Open ${type} in ${applicationName}
Open ${applicationName} Calendar
Open Calendar in ${applicationName}
Please show the next task in ${applicationName}
Start Focus Timer in ${applicationName}
Start ${focusType} in ${applicationName}
Start Countdown in ${applicationName}
Complete ${habit} in ${applicationName}
Complete ${habit} from ${applicationName}
Punch in ${habit} from ${applicationName}
Record a to-do to ${applicationName}
```

---

## 2. AppleScript (`TickTick.sdef`)

The app is scriptable (`NSAppleScriptEnabled = true`, `OSAScriptingDefinition = TickTick.sdef`).

| Command | Parameters | Returns |
|---|---|---|
| `today tasks` | `from` (text, analytics tag) | JSON array of tasks |
| `next7days tasks` | `from` | JSON array of tasks |
| `tasks in` | direct parameter keywords, `from` | JSON array of tasks |
| `search tasks` | keywords, `from` | JSON array of tasks |
| `projects` | `from` | JSON array of projects |
| `start pomo` | duration (1–180), `from` | — |
| `add task` | `to list` (project id), `title`, `description`, `due date` (`yyyy-MM-dd'T'HH:mm:ssZ`), `is allday`, `priority` (0/1/3/5), `nlp`, `from` | boolean |
| `toggle task` | task id, `from` | boolean |

Standard suite (`open`, `close`, `save`, `print`, `quit`, `count`, `delete`, `duplicate`, `exists`, `make`, `move`) is also present.

---

## 3. URL schemes

| Scheme | Purpose | Evidence |
|---|---|---|
| `ticktick://` | Deep links into tasks/lists | `CFBundleURLSchemes` |
| `dida://` | Same, Chinese brand | `CFBundleURLSchemes` |
| `com.TickTick.task` | Bundle-id style URL | `CFBundleURLSchemes` |
| `com.ticktick.task` | Bundle-id style URL | `CFBundleURLSchemes` |

Universal links (associated domains): `dida365.com`, `ticktick.com`, `ia.dida365.com`, `ia.ticktick.com`, `www.dida365.com`, `www.ticktick.com`.

---

## 4. Services menu

| Item | Message | Send types |
|---|---|---|
| **Add to TickTick** | `addTaskWithText` | `NSStringPboardType` |

Select text in any app → app menu → Services → Add to TickTick → new task with that text.

---

## 5. Widgets (WidgetKit)

Extension: `TickTick.Widget.Extension.appex` (`com.apple.widgetkit-extension`).

| Widget | Intent | Content |
|---|---|---|
| Task list | `TTTaskListIntent` | Upcoming tasks from a chosen list/smart list |
| Calendar week | `TTWeekViewIntent` | Week grid of tasks/events |
| Calendar grid | `TTCalendarGridViewIntent` | Month grid |
| Habit | `TTHabitViewIntent` | Today's habits + check-in |
| Matrix | `TTMatrixViewIntent` | Quadrant tasks |
| Countdown | `TTCountdownListIntent` / `TTSingleCountdownIntent` | Countdown cards |
| AI assistant | `TTAIAssistantWidget` | Prompt/input widget |

---

## 6. Handoff / user activities

`NSUserActivityTypes` includes `NSUserActivityTypeBrowsingWeb` and `com.ticktick.handoff.view`, plus all intent types. This enables Handoff and "continue on another device".

---

## 7. Safari extension

`TickTick.Safari.Extension.appex` — a Safari content-blocker/web-extension style bundle with `content.js`. Its job is web clipping: save the current page as a task. Note: modern Safari requires the WebExtension API; verify it still works on the target macOS.

---

## 8. MCP / CLI

Labels exist for **MCP Servers** ("Use TickTick in ChatGPT, Claude, VS Code, and more") and a **CLI** ("Use TickTick from the terminal, or your own AI Agent"). No separate CLI binary was found in the bundle, so this is likely implemented in-process or shipped separately. **Unverified.**

---

## 9. Notification categories

| Category | Trigger |
|---|---|
| Task reminder | due date/time, all-day default, checklist item |
| Snooze | snooze action |
| Focus | pomo/break end, stopwatch auto-stop |
| Habit | habit reminder, goal achieved |
| Shared list | assignment, completion, reopen, won't-do, comment, mention |
| Team | invite, join, decline, removal, expiry |
| System | authorization expired, update available, database busy |

The app holds `com.apple.developer.usernotifications.time-sensitive`, so reminders can break through Focus modes.

---

## 10. What Veyra should copy (behaviour, not code)

Ranked by value/effort for a local-first app:

1. **AppIntents for add/view/complete** — makes Shortcuts and Siri work; pure local, no server.
2. **URL scheme** `veyra://task/<id>`, `veyra://add?title=…` — deep links and cross-app automation.
3. **Services menu item** "Add to Veyra" — trivial AppKit registration, huge utility.
4. **AppleScript suite** — read tasks, add task, toggle task; JSON output.
5. **WidgetKit** — today list, habit, countdown are the three that matter.
6. **Spotlight indexing** — `NSUserActivity` + CoreSpotlight.

Everything above is local-first and does not require an account or cloud.

