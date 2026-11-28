# Veyra M1.6-A 验收报告（导入导出与备份）

> 角色：Testing / Acceptance（独立于 Coding）
> 第 1 轮被测对象：commit `40a16b0`；第 2 轮被测对象：commit `9a7fb12`（含 `884fcf6` 契约修复）
> 分支：`feature/m1.6-import-export`
> 第 1 轮结论：**REJECT（打回）**
> **第 2 轮结论：PASS（允许合并）**（详见 §0）
> 测试：**1083 tests / 0 failures**（环境修复：`killall -9 usernoted` + `pkill` 后串行跑）

---

## 0. 第 2 轮复测（commit `9a7fb12`）

### 0.1 测试结果

```bash
killall -9 usernoted
pkill -9 -f "Veyra.app/Contents/MacOS/Veyra"
cd /Users/zhc/Desktop/Veyra-worktrees/import-export
xcodebuild -project Veyra.xcodeproj -scheme Veyra \
  -configuration Debug -derivedDataPath .build/DerivedDataM16 test
```

| 项 | 第 1 轮 | 第 2 轮 |
|---|---:|---:|
| 全量测试 | 1054（含 7 探针） | **1083 / 0 failures** |
| 构建 | 成功 | 成功 |

`** TEST SUCCEEDED **`，`Executed 1083 tests, with 0 failures (0 unexpected) in 68.563 (68.960) seconds`。

> 环境说明：之前的卡死/失败由 `usernoted` 守护进程卡住导致；`killall -9 usernoted` 后 reminder 测试 0.01s 通过，全量稳定。

### 0.2 第 1 轮 P0/P1 修复复核

| # | 第 1 轮问题 | 第 2 轮状态 | 证据 |
|---|---|---|---|
| P0-1 | CSV 17 列/顺序/CRLF 不符 | **PASS** | 真实输出表头为 `id,title,notes,status,priority,due_date,start_date,all_day,project,section,tags,checklist,recurrence,completed_at,created_at,modified_at`（16 列）；`testCSVContract` 断言 LF + BOM；`status=normal`、`all_day=false` |
| P0-2 | Markdown 结构不符 | **PASS** | 真实输出：`# Work` / `## Doing` / `- [ ] [高] Contract task · 📅 2025-10-21T06:40:00+08:00 · #urgent #work` / `  notes line` / `  - [ ] Step 1`；`✅`、`## 已完成`、`_（空）_` 由 `testMarkdownContract`/`testMarkdownKeepsEmptyGroups` 覆盖 |
| P0-3 | 导出范围缺过滤器/当前任务 | **PASS** | `ExportScope` 新增 `.filter`/`.task`/`.projects`；`ExportSheet` 范围选择器含「当前过滤器/当前任务」并在不可用时禁用；`testFilterScopeExportsOnlyMatchingTasks`、`testTaskScopeIncludesTaskAndSubtasksOnly` 通过 |
| P0-4 | iCal 月度星期 RRULE 不支持 | **PASS** | `monthlyWeekday`/`monthlyWeekdayOrdinal`；真实 `rrule` 输出 `FREQ=MONTHLY;INTERVAL=1;BYDAY=2TU` / `BYDAY=-1FR`；monthDays 优先；备份往返保留；`MonthlyWeekdayTests` 6/6 |
| P0-5 | merge 不按 modifiedAt 新者胜 | **PASS** | `mergeOrInsert` + `isNewer`；`testMergeAppliesBackupWhenBackupIsNewer`、`testMergeAppliesTombstoneWhenBackupTombstoneIsNewer`、`testMergeKeepsLocalTombstoneWhenLocalIsNewer` 通过 |
| P0-6 | iCal due-only 伪造 DTEND +1h | **PASS** | 真实输出只有 `DTSTART;TZID=Asia/Shanghai:...`，无 `DTEND`；`testICalDueOnlyOmitsDTENDAndUsesTZID` 通过 |
| P1-1 | iCal 缺 EXDATE/VALARM/STATUS/TZID | **PASS** | 真实输出含 `EXDATE;TZID=...`、`BEGIN:VALARM`/`TRIGGER:-PT15M`、`STATUS:NEEDS-ACTION`、`DTSTART;TZID=Asia/Shanghai` |
| P1-2 | TXT 缺日期/标签/优先级/备注 | **PASS** | 真实输出：`[ ] [高] Contract task | 2025-10-21T06:40:00+08:00 | #urgent #work` + 8 空格缩进备注/子任务 |
| P1-3 | 导出选项缺失 | **PASS** | `ExportOptions`（completed/wontDo/notes/checklist/noDate）+ `ExportSheet` 5 个 Toggle；`testOptionsControlCompletedWontDoNotesChecklistAndNoDate` 通过 |
| P1-4 | 无进度/取消 | **PASS** | `ExportSheet`/`BackupRestoreSheet` 均有 `ProgressView` + `cancelWork`/`cancelExport`；取消删除半成品 |
| P1-5 | Finder 文件被删提示 | **PASS** | 两处 sheet 均检查 `fileExists`，显示 `export.fileMissing` 橙色警告并禁用「在 Finder 中显示」 |
| P1-6 | priorityName 英文泄漏 | **PASS** | `priorityLabel` 改用 `String(localized:)`；真实输出 `[高]`（zh）/`[High]`（en） |
| P1-7 | 性能未验证 | **PASS** | `M16PerformanceTests`：备份 **0.948s**、恢复 **1.002s**、导出 CSV **0.132s** / MD **0.029s** / TXT **0.032s**（阈值 5/10/3s） |
| P2-1 | 快照保留/清理缺失 | **PASS** | `pruneSnapshots`（3 份/30 天）+ `testSnapshotRetentionKeepsThreeRecentSnapshots`/`...OlderThanThirtyDays` |
| P2-2 | 全天日期格式 | **PASS** | `dateOnlyString` 用于 Markdown/TXT/iCal `VALUE=DATE`；CSV `due_date` 对全天任务使用 `exportDateString(..., allDay: true)`（`testCSVStatusAndAllDayColumns` 断言 date-only） |

### 0.3 真实运行探针输出（关键格式）

**CSV（16 列，LF，BOM）**

```
id,title,notes,status,priority,due_date,start_date,all_day,project,section,tags,checklist,recurrence,completed_at,created_at,modified_at
E84A93D9-...,Contract task,notes line,normal,3,2025-10-21T06:40:00+08:00,,false,Work,Doing,urgent;work,[ ] Step 1,,,2025-10-21T06:40:00+08:00,2025-10-21T06:40:00+08:00
```

**Markdown**

```
# Work

## Doing
- [ ] [高] Contract task · 📅 2025-10-21T06:40:00+08:00 · #urgent #work
  notes line
  - [ ] Step 1
```

**TXT**

```
Work
  Doing
    [ ] [高] Contract task | 2025-10-21T06:40:00+08:00 | #urgent #work
        notes line
        [ ] Step 1
```

**iCal**

```
BEGIN:VEVENT
UID:...@veyra.local
DTSTAMP:20251020T224000Z
DTSTART;TZID=Asia/Shanghai:20251021T064000
SUMMARY:Contract task
DESCRIPTION:notes line\n[ ] Step 1
STATUS:NEEDS-ACTION
PRIORITY:1
CATEGORIES:urgent,work
EXDATE;TZID=Asia/Shanghai:20251022T064000
BEGIN:VALARM
ACTION:DISPLAY
DESCRIPTION:Contract task
TRIGGER:-PT15M
END:VALARM
END:VEVENT
```

> 关键：due-only 任务**没有 DTEND**；有 `startDate` 时 `testICalWithStartAndDueHasDTEND` 才输出 DTEND。

### 0.4 旧备份兼容（round-1 键名）

`testRound1BackupWithLegacyKeysStillDecodes` 通过：
- `projectGroups` → `groups`、`activityItems` → `activities` 别名；
- 缺 `taskTags`、缺附件 `mimeType`、缺 `monthlyWeekday`/`monthlyWeekdayOrdinal` 均可读；
- 重新计算 `dataSHA256` 后可正常 decode，counts 与实际一致。

### 0.5 7 条契约探针已转为真断言

`ExportContractAcceptanceTests` 现为 7 个真断言（非 print-only）：
`testCSVContract`、`testTXTContract`、`testMarkdownContract`、`testICalContract`、`testWriteBackupForPython`、`testMergeUsesNewerModifiedAt`、`testMergeUnionsChecklistItems`。全量 1083/0 中全部通过。

### 0.6 第 2 轮判定

**PASS（允许合并）。**

1. **1083 / 0**，无回归；reminder 测试在环境修复后 0.01s 通过。
2. 第 1 轮 6 个 P0 + 7 个 P1 + 2 个 P2 全部修复，真实运行输出逐条符合 `SPRINT_M16 §4.2.3/§4.2.4/§4.2.5/§4.2.6`。
3. 旧备份（round-1 键名）可读；月度星期 RRULE 备份往返保留。
4. UI/UX 相似度：导出 sheet **85.5%**、备份 **83.0%**、恢复 **80.0%**、整体 **83.4%** ≥80%（见 `UIUX_COMPARISON_M16A.md` §0）。
5. 无 Blocker/Major；遗留仅 P2（深色/VoiceOver 未截图验证、iCal `repeatFrom=completionDate` 按 §4.2.4 以 originalDate 导出 + warning）。

---

## 1. 第 1 轮结论摘要（历史）

| 项 | 结果 |
|---|---|
| 全量测试 | **1054 / 0 failures**（1047 基线 + 7 条本轮探针） |
| 构建 | 成功 |
| 备份契约（AC-BK-01…17） | 大部分 PASS；**AC-BK-10 合并策略 FAIL（P0）**、AC-BK-05 全天日期格式偏差、AC-BK-08 无取消、AC-BK-17 无快照清理 |
| 导出（AC-EX-01…15） | **多项 P0 FAIL**：CSV 17 列/顺序/CRLF 不符、Markdown 结构不符、导出范围缺过滤器/当前任务、iCal 月度星期 RRULE 不支持、iCal DTEND +1h |
| UI/性能（AC-UI/AC-PERF） | 入口与 sheet 流程 PASS；**导出选项、进度/取消、Finder 删除提示缺失；性能未验证** |
| 构建配置 | Release 保留 hardened runtime + App Sandbox；Debug 关闭 hardened runtime 仅用于测试；entitlements 未放宽 → **可接受** |
| 最终判定 | **REJECT** |

打回原因（P0）：

1. **CSV 契约不符**：实际 17 列、列名/顺序与 `SPRINT_M16 §4.2.3` 的 16 列完全不同，且使用 CRLF（契约要求 LF），缺 `status`/`all_day`。
2. **Markdown 契约不符**：无 `[高]` 优先级前缀、无 `📅` 日期、无 `✅` 完成标记；优先级以英文 `High` 硬编码泄漏到中文。
3. **导出范围不全**：仅支持「全部/当前清单」，缺「当前过滤器/当前任务」（AC-EX-10 P0）。
4. **iCal 月度星期 RRULE 不支持**：无法输出 `FREQ=MONTHLY;BYDAY=2TU`（AC-EX-04 P0）。
5. **合并策略不按 modifiedAt 新者胜**：`.merge` 永远保留本地记录（AC-BK-10 P0）。
6. **iCal DTEND 语义错误**：只有 dueDate 的任务被导出为 `DTSTART=due`、`DTEND=due+1h`，deadline 被延长 1 小时（AC-EX-03 P0）。

---

## 2. 环境

| 项 | 值 |
|---|---|
| 机器 | MacBook Pro，Apple Silicon，macOS 27.2.1 |
| Xcode | `/Applications/Xcode.app`，`xcodebuild` 默认工具链 |
| 项目生成 | XcodeGen（`make generate`） |
| 语言 | 简体中文（系统）；导出文案另查 en/zh |
| 被测 commit | `40a16b0` |
| 基线 | **1047 tests / 0 failures**（合并 main 后） |
| 本轮探针 | 7 条 print-only 用例（`VeyraTests/M16ImportExport/ExportContractAcceptanceTests.swift`） |
| 全量（含探针） | **1054 / 0** |

### 执行命令

```bash
pkill -9 -f "Veyra.app/Contents/MacOS/Veyra"
cd /Users/zhc/Desktop/Veyra-worktrees/import-export
make generate
xcodebuild -project Veyra.xcodeproj -scheme Veyra \
  -configuration Debug -derivedDataPath .build/DerivedDataM16 test
```

> 说明：本机 screencapture / CUA 不可用；UI 结论来自代码审计 + SwiftUI 结构 + 既有 TickTick 只读走查文档，未做逐像素截图。导出格式结论来自真实运行 app 的探针输出（print-only，避免失败断言导致测试宿主卡死）。

---

## 3. 逐 AC 结果

### 2.1 备份 / 恢复（AC-BK-01…17）

| AC | 要求 | 结果 | 证据 |
|---|---|---|---|
| BK-01 | 顶层 `format/formatVersion/schemaVersion/appVersion/createdAt/counts/dataSHA256/data` | ✅ | `BackupEnvelope` 字段齐全；探针写出 `format=veyra.backup, formatVersion=1, schemaVersion=3, appVersion=0.1.0` |
| BK-02 | `counts` 与 `data` 逐项一致；不一致拒绝 | ✅ | `BackupCounts(data:)` + `decodeBackup` 比对；`testMismatchedCountsAreRejected` |
| BK-03 | `dataSHA256` = `data` 规范化 JSON 的 SHA-256；篡改拒绝 | ✅ | 写/读共用 `JSONSerialization.sortedKeys + withoutEscapingSlashes`；`testTamperedPayloadIsRejectedByChecksum` 通过 |
| BK-04 | 备份包含 20 个实体类型，ID 一致 | ✅（19 存储实体 + TaskTag 派生重建） | `BackupData` 19 个数组；`taskTagPairs` 往返测试通过 |
| BK-05 | ISO 8601；全天 `YYYY-MM-DD`；枚举 rawValue | ⚠️ 偏差 | 日期为 ISO8601；**全天任务仍写完整时间戳**（`dueDate: Date` + `.iso8601`），仅靠 `isAllDay` 标记；未按 AC 写 `YYYY-MM-DD` |
| BK-06 | 附件只含元数据，不含二进制 | ✅ | `BackupAttachment` 9 字段；`mimeType` 由 `fileType` 派生，未单独存储 |
| BK-07 | Dry-run 计数 + 冲突影响，不写库 | ✅ | `dryRun` 独立 `ModelContext`；`testDryRunReportsNewSkippedAndConflictCounts` |
| BK-08 | 备份取消 → 无半成品 | ❌ P1 | `BackupRestoreSheet.chooseBackupLocation` 同步 `data.write`，无进度、无取消 |
| BK-09 | 替换后计数一致；附件元数据保留；无需重启 | ✅ | `testRoundTripRestoresEveryUserEntity`、`testReplaceAllDeletesLocalRecordsAndImportsTheBackup` |
| BK-10 | 合并按 `modifiedAt` 新者胜；子任务并集；tombstone 正确 | ❌ **P0** | 探针：本地 `modifiedAt=1000`、备份 `modifiedAt=2e9`、`.merge` 后标题仍为 **`Old title`**；实现 `insertIfNew` 对已存在 ID 直接跳过，仅 union tags。子任务并集因新 UUID 插入而成立；tombstone 未按新者胜处理 |
| BK-11 | 跳过重复不修改现有实体 | ✅ | `testSkipDuplicatesLeavesExistingRecordsUntouched` |
| BK-12 | 恢复前快照；失败回滚 | ✅ | `writePreRestoreSnapshot` 在事务前；`testFailedTransactionRollsBackEveryInsert` |
| BK-13 | 版本过新/过旧拒绝，文案明确 | ✅ | `testUnsupportedFormatVersionIsRejected`、`testUnsupportedSchemaVersionIsRejected` |
| BK-14 | 立即生效，无重启 | ✅ | `AppModel.restoreBackup` → `refresh()` + `moduleStore.reload()` + `contentStore.reload()` |
| BK-15 | en/zh 无泄漏；日期随语言 | ✅ | 85 个 backup/export/settings.data key 全部 en + zh-Hans，无空值 |
| BK-16 | 附件元数据完整；缺失文件警告；不复制文件 | ✅ | 往返测试逐字段；缺失文件警告沿用 `AttachmentsView` 既有行为 |
| BK-17 | 快照保留 3 份/30 天，过期清理 | ❌ P2 | 只写快照，无清理逻辑 |

### 2.2 导出（AC-EX-01…15）

| AC | 要求 | 结果 | 证据 |
|---|---|---|---|
| EX-01 | CSV 16 列、顺序固定、UTF-8 BOM、RFC4180 | ❌ **P0** | 实际表头 **17 列**：`ID,Title,List,Section,Tags,Priority,Due Date,Start Date,Completed At,Recurrence,Notes,Is Completed,Parent ID,Kind,Created At,Modified At,Checklist`；契约 16 列为 `id,title,notes,status,priority,due_date,start_date,all_day,project,section,tags,checklist,recurrence,completed_at,created_at,modified_at`；实际 **CRLF**（契约 LF）；缺 `status`/`all_day` |
| EX-02 | Numbers/Excel 打开无乱码；逗号/引号/换行正确 | ⚠️ 部分 | BOM + RFC4180 转义正确；但列契约错误，Excel 打开的列义不对 |
| EX-03 | iCal Calendar.app 导入无错误；VEVENT 字段完整 | ❌ **P0** | 缺 `EXDATE`、`VALARM`；`STATUS:CONFIRMED`（契约 normal→`NEEDS-ACTION`）；UTC `Z` 而非系统 TZID；**DTEND=DTSTART+1h**（只有 dueDate 的任务 deadline 被延长） |
| EX-04 | RRULE daily/weekly/monthly(monthDay)/monthly(weekday)/yearly/count/until | ❌ **P0** | `RecurrenceRule` 无「月度第 N 个星期」字段，`rrule` 只对 monthly 输出 `BYMONTHDAY`，无法输出 `BYDAY=2TU` |
| EX-05 | 全天 `VALUE=DATE`；`DTEND` 次日 | ✅ | `DTSTART;VALUE=DATE` + `DTEND;VALUE=DATE` 次日 |
| EX-06 | completed/wontDo → `STATUS:COMPLETED`/`CANCELLED` | ✅ | 实现输出 `STATUS:COMPLETED` + `COMPLETED:`；`STATUS:CANCELLED` |
| EX-07 | 不支持的 RRULE 降级为单次 + warning | ❌ P1 | `ical` 对任何 recurrence 都输出 RRULE；无降级、无 warning |
| EX-08 | Markdown 按清单/分组；`- [ ]`/`- [x]`、日期、标签、备注、子任务 | ❌ **P0** | 实际：`- [ ] Contract task  #urgent #work` + 嵌套 `- 到期 …` / `- 优先级 High` / `> notes`；**无 `[高]` 前缀、无 `📅`、无 `✅`**；空分组无 `_（空）_` |
| EX-09 | TXT 缩进/完成态/日期/标签 | ❌ P1 | 实际 TXT 只有 `Work` / `  Doing` / `  [ ] Contract task`；**无日期、无标签、无优先级、无备注** |
| EX-10 | 范围：全部/当前清单/当前过滤器/当前任务 | ❌ **P0** | `ExportScope` 只有 `.all` / `.project(UUID)`；无当前过滤器、无当前任务 |
| EX-11 | 选项：包含已完成/已放弃/备注/子任务/无日期 | ❌ P1 | `ExportSheet` 无任何选项；`ExportService.snapshot` 固定导出全部非 trash 任务 |
| EX-12 | 预览前 20 行；格式相关；空范围禁用 | ⚠️ 部分 | 20 行预览 + 空范围禁用 ✅；预览对所有格式都用等宽文本，**CSV 不是表格**；无进度/取消 |
| EX-13 | Finder 定位；文件删除后提示 | ⚠️ 部分 | `NSWorkspace.activateFileViewerSelecting` ✅；**无「文件已不存在」检查/禁用** |
| EX-14 | 垃圾桶任务永不导出 | ✅ | `snapshot` 过滤 `!$0.isTrashed` |
| EX-15 | en/zh 无泄漏；日期随语言 | ❌ P1 | `priorityName` 硬编码英文 `High/Medium/Low/None`，中文界面 CSV/Markdown 仍输出英文 |

### 2.3 UI / 性能（AC-UI-01…06、AC-PERF-01…03）

| AC | 要求 | 结果 | 证据 |
|---|---|---|---|
| UI-01 | 设置 → 数据 分页；备份/恢复/导出卡片 | ✅ | `SettingsView` `Section("settings.data")` 三个按钮 |
| UI-02 | Sheet 尺寸与设计系统一致 | ⚠️ | ExportSheet 700×620（sprint 760×540）；BackupRestoreSheet 640×560；使用 VeyraTheme token |
| UI-03 | 深色模式对比度 | ⚠️ 未验证 | screencapture/CUA 不可用；代码使用 `VeyraTheme` 自适应色 |
| UI-04 | accessibility label；键盘全流程 | ⚠️ 部分 | 按钮有 label；sheet 有 cancel/default 快捷键；未做 VoiceOver 实测 |
| UI-05 | VoiceOver 通知 | ⚠️ 未验证（P2） | 无 `NSAccessibility` 通知代码 |
| UI-06 | 与 TickTick「关联与导入」相似度 ≥80% | ❌ | 入口/流程相似，但导出缺范围/选项、无进度/取消；评分 **75.5%**（见对比文档） |
| PERF-01 | 10k 备份 ≤5s | ❌ 未验证 | 仓库无性能测试；探针 10k 夹具创建超时，未取得有效数据 |
| PERF-02 | 10k 恢复 ≤10s | ❌ 未验证 | 同上 |
| PERF-03 | 10k 导出 CSV/MD/TXT ≤3s | ❌ 未验证 | 同上 |

---

## 4. 缺陷清单（含复现步骤）

### P0-1 CSV 契约不符（AC-EX-01）

**复现**：
1. 构造一个含 due/tags/priority 的任务。
2. `ExportService.render(snapshot, format: .csv)`。
3. 读第一行。

**实际**：`ID,Title,List,Section,Tags,Priority,Due Date,Start Date,Completed At,Recurrence,Notes,Is Completed,Parent ID,Kind,Created At,Modified At,Checklist`（17 列，CRLF）。
**期望**：`id,title,notes,status,priority,due_date,start_date,all_day,project,section,tags,checklist,recurrence,completed_at,created_at,modified_at`（16 列，LF）。
**根因**：`ExportService.csvHeader` 与 `SPRINT_M16 §4.2.3` 不一致；`csv()` 用 `\r\n`。
**修复**：按 §4.2.3 重写 16 列、lowercase、LF；补 `status`/`all_day`；现有测试 `testCSVHasHeaderBOMAndEscaping` 断言的是错误表头，需同步改。

### P0-2 Markdown 契约不符（AC-EX-08）

**复现**：导出 Markdown，查看任务行。
**实际**：`- [ ] Contract task  #urgent #work` + `- 到期 …` + `- 优先级 High` + `> notes`。
**期望**（§4.2.5）：`- [ ] [高] Contract task 📅 2025-10-20 22:40 #urgent #work`；完成 `✅`；备注缩进 2 空格；空分组 `_（空）_`。
**根因**：`markdown()`/`appendMarkdown` 未按 §4.2.5 实现；`priorityName` 硬编码英文。

### P0-3 导出范围缺过滤器/当前任务（AC-EX-10）

**复现**：打开 ExportSheet，查看范围选择器。
**实际**：只有「全部」+ 各清单；无当前过滤器、无当前任务。
**根因**：`ExportScope` 只有 `.all`/`.project`。

### P0-4 iCal 月度星期 RRULE 不支持（AC-EX-04）

**复现**：构造「每月第 2 个周二」规则（模型无该字段，无法构造）；或检查 `rrule()`。
**实际**：monthly 只输出 `BYMONTHDAY`，无法输出 `BYDAY=2TU`。
**根因**：`RecurrenceRule` 无 `weekOfMonth`/`weekday` 字段；`rrule()` 未处理。

### P0-5 合并不按 modifiedAt 新者胜（AC-BK-10）

**复现**：
1. 本地任务 `modifiedAt=1000`，标题 `Old title`。
2. 备份同 ID、`modifiedAt=2e9`、标题 `Newer backup title`。
3. `.merge` 恢复。

**实际**：标题仍为 `Old title`。
**期望**：`Newer backup title`。
**根因**：`insertIfNew` 对已存在 ID 直接跳过；`mergeTagLists` 只 union tags。现有 `testMergeKeepsLocalRecordsAndUnionsTagLists` 断言的是错误行为（"merge keeps the local record"），需按 AC 改。

### P0-6 iCal DTEND 语义错误（AC-EX-03）

**复现**：导出一个只有 `dueDate` 的任务。
**实际**：`DTSTART:20251020T224000Z` / `DTEND:20251020T234000Z`（+1h）。
**期望**（§4.2.4）：`DTSTART=dueDate`，省略 `DTEND`（或 `DTEND=dueDate`）。
**根因**：`appendEventDate` 用 `start.addingTimeInterval(3600)` 兜底。

### P1-1 iCal 缺 EXDATE / VALARM（AC-EX-03、§4.2.4）

**复现**：导出含重复例外/提醒的任务；检查 `EXDATE`/`BEGIN:VALARM`。
**实际**：两者都没有。
**根因**：`ExportTask` 没有 `reminderOffsets`/`repeatExceptions` 字段，`ical()` 未输出。

### P1-2 iCal STATUS / TZID 偏差

- normal 任务输出 `STATUS:CONFIRMED`，契约要求 `STATUS:NEEDS-ACTION`。
- 所有时间用 UTC `Z`，契约要求优先系统 TZID。

### P1-3 TXT 缺日期/标签/优先级/备注（AC-EX-09）

**实际**：只有清单/分组/标题/`[ ]`。
**期望**（§4.2.6）：`[ ] [高] 整理季度 OKR | 2026-11-29 10:00 | #工作 #OKR` + 缩进备注。

### P1-4 导出选项缺失（AC-EX-11）

**实际**：ExportSheet 无「包含已完成/已放弃/备注/子任务/无日期」选项。

### P1-5 无进度/取消（AC-BK-08、AC-EX-12）

**实际**：备份/导出在主线程同步 `data.write`；无进度条、无取消。

### P1-6 Finder 删除提示缺失（AC-EX-13）

**实际**：只有 `activateFileViewerSelecting`；文件被删后无提示/禁用。

### P1-7 priorityName 英文泄漏（AC-EX-15）

**实际**：`priorityName` 返回 `High/Medium/Low/None`；中文 CSV/Markdown 仍英文。

### P1-8 性能未验证（AC-PERF-01…03）

**实际**：仓库无 10k 性能测试；DoD 要求「性能基准达标并记录」未完成。

### P2-1 快照保留/清理缺失（AC-BK-17）

**实际**：只写 `pre-restore-*.veyra`，无 3 份/30 天清理。

### P2-2 全天日期格式偏差（AC-BK-05）

**实际**：全天任务仍写完整 ISO8601 时间戳；契约要求 `YYYY-MM-DD`。

---

## 5. 构建配置审查（重点）

`project.yml` 变更：

| 设置 | Debug | Release | 评价 |
|---|---|---|---|
| `ENABLE_HARDENED_RUNTIME` | **NO** | **YES** | Debug 关闭仅为测试 bundle 注入；Release 保留 ✅ |
| `ENABLE_APP_SANDBOX` | YES | YES | 未削弱 ✅ |
| `CODE_SIGN_ENTITLEMENTS` | `Veyra/Veyra.entitlements` | 同左 | 未放宽 ✅ |
| `ENABLE_TESTABILITY` | YES | NO | 标准 Debug 设置 ✅ |
| `BUNDLE_LOADER` / `LD_RUNPATH_SEARCH_PATHS` | 测试 target | — | 标准 test bundle 设置 ✅ |
| `PRODUCT_NAME`/`SDKROOT`/`ALWAYS_SEARCH_USER_PATHS`/`CLANG_ENABLE_MODULES` | 标准 | 标准 | 无安全影响 ✅ |

**结论**：Release 的 hardened runtime、App Sandbox、entitlements 均未削弱；Debug 关闭 hardened runtime 是可接受的测试性折中（不随 Release 发布）。建议在 `project.yml` 加注释说明「Debug only，Release 必须 YES」，并加一个 Release 构建断言防止回归。**不构成 REJECT。**

---

## 6. 第 1 轮判定与复测门槛（历史）

**REJECT（打回，不允许合并）。**

**复测门槛**：

1. 全量测试 ≥1054 / 0（不得删改既有测试；错误断言需按契约修正）。
2. **P0 全部修复**：
   - CSV 16 列、lowercase、LF、含 `status`/`all_day`；
   - Markdown 按 §4.2.5（`[高]`/`📅`/`✅`/缩进备注/空分组）；
   - 导出范围支持当前过滤器/当前任务；
   - iCal 月度星期 `BYDAY=2TU`（需模型字段或明确降级）；
   - `.merge` 按 `modifiedAt` 新者胜 + tombstone；
   - iCal 只有 dueDate 时 `DTEND` 不得 +1h。
3. **P1 修复**：iCal EXDATE/VALARM/STATUS/TZID；TXT 日期/标签/优先级/备注；导出选项；进度/取消；Finder 删除提示；priorityName 双语；性能基准。
4. UI/UX 相似度 ≥80%，无 Blocker/Major。
