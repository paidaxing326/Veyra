# REA reverse-engineering notes — TickTick macOS 8.2.50

## Purpose and scope

This document records a **static, evidence-first** analysis of the locally installed TickTick macOS app with [REA](https://github.com/morluto/rea). The goal is to understand the local-first feature surface and data model well enough to build **Veyra**, a clean-room Swift reimplementation.

This is not a copy of TickTick. Veyra must not copy proprietary code, icons, fonts, strings, or the TickTick name. The analysis is limited to behavior, structure, and publicly documented semantics.

## Target facts

| Item | Value |
|---|---|
| Path | `/Applications/TickTick.app` |
| Version | 8.2.50 (build 926) |
| Bundle ID | `com.TickTick.task.mac` |
| Team ID | `75TY9UT8AY` |
| Architecture | Universal (x86_64 + arm64) |
| Size | 132 MB |
| Technology | Native Swift + Objective-C (not Electron) |
| Frameworks | 36 |
| Nib files | 429 |
| Localizations | 46 |
| Asset records | 2,692 |
| Encryption | `LC_ENCRYPTION_INFO` absent |
| Hardened runtime | Yes |
| `get-task-allow` | No |

## REA setup

REA is an open-source reverse-engineering toolchain: a CLI, an MCP server, and an agent skill. The analysis used:

```bash
npx -y rea-agents@6.10.1 <command> --json
```

Static commands used:

```bash
rea inspect-desktop-application /Applications/TickTick.app --json
rea inspect-macho /tmp/TickTick_arm64 --json
rea inspect-native-dispatch-metadata /tmp/TickTick_arm64 --max-records 20000 --json
rea inspect-signature /Applications/TickTick.app --json
rea inspect-binary-hardening /tmp/TickTick_arm64 --json
rea inspect-plist /Applications/TickTick.app --json
rea decode-interface-builder /Applications/TickTick.app --max-documents 20 --json
rea inspect-asset-catalog /Applications/TickTick.app --limit 100 --json
rea audit-release-exposure /Applications/TickTick.app --json
```

The raw JSON evidence is kept in `docs/reverse-engineering/raw/` and is git-ignored because some files are 10 MB or larger.

## What REA found

### 1. App inventory

`inspect-desktop-application` examined 1,993 directory entries and reported complete coverage within the scan. The app is a normal macOS bundle with `Contents/MacOS/TickTick`, `Contents/Frameworks`, `Contents/Resources`, and five plugin bundles:

- `TickTick.Widget.Extension.appex`
- `TickTick.WidgetConfiguration.Extension.appex`
- `TickTick.Intents.Extension.appex`
- `TickTickDockTilePlugIn.docktileplugin`
- `TickTick.Safari.Extension.appex`

### 2. Binary structure

`inspect-macho` on the arm64 slice reported:

- 126 load commands
- 105 dependencies
- 5 segments
- 62,341 function starts in the main executable
- 107,609 function starts across frameworks
- No encryption command
- Build metadata: macOS 12.0 minimum, macOS 27.0 SDK

The main executable is stripped of most local symbols, but frameworks export a large Swift symbol table. That is the most useful static surface.

### 3. Objective-C metadata

`inspect-native-dispatch-metadata` on the main arm64 slice reported:

| Facet | Count |
|---|---|
| Objective-C classes | 727 |
| Objective-C protocols | 68 |
| Objective-C ivars | 2,883 |
| Objective-C dispatch implementations | 4,711 |
| Swift declarations decoded | 0 |

The Swift zero is an REA limitation, not an absence of Swift: modern Swift generic/resilient metadata is not decoded by REA's current reader. Swift symbols are still recoverable with `nm` + `swift-demangle`, which is how `docs/reverse-engineering/symbols.md` was produced.

### 4. Local data model

`TTGRDBPod` contains 62 unique `CREATE TABLE` statements. The most relevant tables for a local-only app are:

| Area | Tables |
|---|---|
| Tasks | `ZTTTASK`, `ZTTCHECKLISTITEM`, `ZTTTASKUPDATESTATUS`, `ZTTREPEATINSTANCE`, `ZTTREMINDER` |
| Projects | `ZTTPROJECT`, `ZTTPROJECTGROUP`, `ZTTCOLUMN` |
| Tags | `ZTTTAG` |
| Filters | `ZTTFILTER` |
| Habits | `ZTTHABIT`, `ZTTHABITCHECKIN`, `ZTTHABITRECORD`, `ZTTHABITSECTION`, `ZTTHABITSETTINGS`, `ZTTHABITSKIP` |
| Focus | `ZTTPOMODORO`, `ZTTPOMOSETTINGS`, `ZTTTIMER` |
| Countdown | `ZTTCOUNTDOWN` |
| Attachments | `ZTTATTACHMENT` |
| Collaboration / sync (drop) | `ZTTTEAM`, `ZTTTEAMMATE`, `ZTTCOMMENT`, `ZTTCALSUBSCRIPTION*`, `ZTTUSER`, `ZTTUSERDOCUMENT`, `ZTTPUBLICUSERPROFILE` |
| AI / matrix (drop) | `ZTTTASKAIRECORD`, `tt_ai_conversation_summary`, `tt_matrix_profile*` |

The full key-table column list is in [`schema.md`](../reverse-engineering/schema.md). `ZTTTASK` alone has 51 columns; a local-only Veyra schema can drop the sync/team columns (`ZSYNCSTATUS`, `ZETAG`, `ZACCOUNTID`, `ZSERVERSTARTDATE`, `ZSERVERENDDATE`, `ZASSIGNEE`, `ZCLOSEDUSERID`, `ZCOMMENTCOUNT`, `ZTEAM*`) and keep the behavior fields.

### 5. Swift API surface

The frameworks export 53,792 Swift symbols. Key modules for a local-first clone:

| Module | What it tells us |
|---|---|
| `TTRecurrenceKit` | `TickRRule`, `RecurrenceGenerator`, `CustomDayIterator`, `MonthlyWorkDayIterator`, lunar/Hijri/Hebrew/Persian/Korean/Vietnamese iterators, `ForgettingCurveIterator` |
| `TTCalendarKit` | `TTPlainDate`, multiple calendar systems, `transform`, `isBefore`, `isAfter` |
| `TTFilterKit` | `QueryBuilder.generateSql()`, `and`, `or`, `where`, `join`, `limit`, `build` |
| `TickTickKit` | `TTTaskComparator` sort comparators, `TTPinyinSearchHelper.SearchResult`, `TTTaskNester`, `TTReminderManager`, `TTNotificationCenter` |
| `TTModelsPod` | `TaskRecurringAdapter`, `HabitRecurringAdapter`, `TaskAlarmingAdapter`, `ChecklistItemAlarmingAdapter` |
| `TTGRDBPod` | Local SQLite schema and migrations |
| `TTCoreDataPod` | Legacy CoreData schema |

A curated API list is in [`symbols.md`](../reverse-engineering/symbols.md).

### 6. UI and resources

`decode-interface-builder` decoded 20 nib documents into 1,150 graph nodes. The nibs are AppKit, not SwiftUI; they expose class names, object IDs, connections, and layout structure. `inspect-asset-catalog` found 4 catalogs and 2,692 records. These are useful for understanding screen structure, but Veyra must rebuild the UI and must not copy the assets.

### 7. Signature and runtime constraints

`inspect-signature` confirmed:

- App Store signing
- Hardened Runtime enabled
- App Sandbox enabled
- No `get-task-allow`

Consequence: LLDB/Frida runtime attach is blocked. REA's `observe_native_calls` cannot be used against the stock app. AX-based observation (`observe_native_ui`, `capture_native_ui_scenario`) may still work with Accessibility permission, but it observes UI only, not code.

## Provider status and limitations

REA's Ghidra provider was tested with:

- `JAVA_HOME=.tools/jdk-21.0.13.1+2/Contents/Home`
- `GHIDRA_INSTALL_DIR=.tools/ghidra_12.2_PUBLIC`

`rea doctor` reports:

- Ghidra 12.2 installation is recognized.
- `support/analyzeHeadless` is missing from the public zip.
- No matching native decompiler for `darwin/arm64` is present.
- JDK 21 is not accepted; REA wants a 64-bit full JDK 25+ for this Ghidra release.

Therefore:

- `rea analyze` and `rea search` fail with `provider_unavailable`.
- Decompilation is not available in this environment yet.
- Static inspection, symbol demangling, schema extraction, nib decoding, and asset inventory work.

To enable decompilation later, use Hopper, IDA, or a Ghidra build with the macOS arm64 native decompiler and JDK 25+. That is a toolchain task, not a Veyra code task.

## Implications for Veyra

1. **Data model can be designed from the schema plus the public Open API.** The official Dida365/TickTick Open API documents Task, Project, Habit, Tag, Focus, and Countdown fields. Veyra should use a clean local schema, not copy `ZTTTASK`.
2. **Recurrence is the hardest local algorithm.** `TTRecurrenceKit` shows the shape of the problem: RRULE plus repeat-from semantics, workday rules, month-end behavior, and multiple calendar systems. Veyra's MVP implements Gregorian daily/weekly/monthly/yearly rules and repeatFrom 0/1/2; lunar/Hijri/Hebrew/Persian/Korean/Vietnamese can be deferred.
3. **Smart filters are a query compiler.** `TTFilterKit.QueryBuilder.generateSql()` confirms that saved filters compile to SQL. Veyra can implement a small condition-tree-to-SQL compiler.
4. **Sorting is explicit.** `TTTaskComparator` exposes named comparators. Veyra can implement the same semantics with its own enum.
5. **Search is task/list/tag/project search.** `TTPinyinSearchHelper.SearchResult` shows the categories. Veyra can start with SQLite FTS5 + pinyin.
6. **UI must be rebuilt.** Nibs and assets are reference material only. Veyra uses SwiftUI + AppKit and its own design.
7. **Widgets and Siri are separate surfaces.** The app has widget, intents, dock tile, and Safari extension bundles. Veyra can add WidgetKit and AppIntents later.

## Evidence index

| File | Contents |
|---|---|
| `docs/reverse-engineering/schema.md` | Key table and column extract |
| `docs/reverse-engineering/symbols.md` | Demangled Swift API surface |
| `docs/reverse-engineering/raw/` | Raw REA JSON (git-ignored) |
| `docs/design/REVERSE_ENGINEERING.md` | This document |

## Responsible use

This analysis is for local learning and clean-room interoperability. Do not redistribute TickTick code, assets, strings, or the TickTick name. If Veyra is distributed, keep it clean-room and consult counsel for the applicable license and terms.
