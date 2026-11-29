# Veyra 验收测试报告（第 1–4 轮）

| 项目 | 内容 |
|---|---|
| 角色 | Testing / 验收（只写测试与报告，不改 `Veyra/` 源码） |
| 日期 | 2026-11-28 |
| 被测版本 | `main` @ `f7b04dd`（M1.2 已合并） |
| 判定 | **PASS（允许合并）** — 第 4 轮复测，见第 14 节 |
| 第 1 轮判定 | REJECT（2026-11-28 15:22，已被第 2 轮推翻） |
| 第 2 轮判定 | PASS（2026-11-28 15:28，已被第 3 轮取代） |
| 第 3 轮判定 | REJECT（2026-11-28 16:30，已被第 4 轮推翻） |
| 阻塞原因 | 无。BUG-10 已修复，107 个用例全绿，快捷键手工验证通过 |
| 测试规模 | **107 个用例，0 失败**（79 个既有 + 28 个 M1.2 新增） |
| 第 3 轮被测版本 | `main` @ `5c2cde1` + M1.2 实现（合并前） |
| 第 4 轮被测版本 | `main` @ `f7b04dd`（M1.2 合并后） |
| 第 4 轮被测版本 | 第 3 轮基础上修复 BUG-10（搜索框移出 toolbar + `@FocusState`） |

---

## 1. 第 1 轮结论（历史，已被第 12 节推翻）

> 本节保留第 1 轮（15:22）的判定记录。最新判定见第 12 节：**PASS（允许合并）**。

本轮在原有 22 个测试之外新增 **57 个验收用例**，覆盖任务生命周期、项目/标签、重复规则、排序、筛选、以及 `AppModel(inMemory:)` 冒烟链路。

- **原有 22 个测试全部通过**，未修改任何原有测试，也未修改 `Veyra/` 源码。
- **新增 57 个用例中 11 个失败**，集中在两个模块：**重复规则推进**（7 个）与**排序**（3 个），另有 1 个是「完成重复任务不生成下一次」。
- 失败项中有 **5 个直接违反 PRD 的 P0 验收标准**，因此判定 **REJECT**。

> 说明：PRD（`docs/product/PRD.md`）在本轮测试期间由 PM 产出，本报告的判定基准取 PRD 第 6 章 AC 与 `docs/product/00_PROJECT_BRIEF.md` 的验收条。

---

## 2. 测试环境

| 项 | 值 |
|---|---|
| 机型 / 架构 | Apple Silicon，`arm64-apple-macosx27.2.0` |
| macOS | 27.2.1（Build 26B131） |
| Xcode | 27.2（Build 27B52） |
| Swift | 6.4.2（swiftlang-6.4.2.1.9，`SWIFT_VERSION = 6.0` 语言模式） |
| 部署目标 | macOS 14.0 |
| 工程生成 | XcodeGen（`.tools/xcodegen/bin/xcodegen`） |
| 测试时区 | 宿主机 Asia/Shanghai；重复/筛选用例内部固定为 America/Los_Angeles |

---

## 3. 执行的命令

```bash
cd /Users/zhc/Desktop/Veyra
make generate
xcodebuild -project Veyra.xcodeproj -scheme Veyra \
  -configuration Debug -derivedDataPath .build/DerivedData test
```

结果：`** TEST FAILED **`（编译成功，无 error，仅测试断言失败）。

结果包：`.build/DerivedData/Logs/Test/Test-Veyra-2026.11.28_15-21-52-+0800.xcresult`

> 注：`make generate` 会重写 `Veyra.xcodeproj/project.pbxproj`，这是让新增的 `VeyraTests/Acceptance/` 进入测试 target 的必要产物，不是手工修改工程文件。

---

## 4. 第 1 轮结果总览

| 测试套件 | 用例数 | 失败断言 | 状态 |
|---|---:|---:|---|
| `TaskLifecycleAcceptanceTests`（新增） | 5 | 2 | ❌ |
| `ProjectTagAcceptanceTests`（新增） | 5 | 0 | ✅ |
| `RecurrenceAcceptanceTests`（新增） | 21 | 12 | ❌ |
| `SortAcceptanceTests`（新增） | 8 | 6 | ❌ |
| `FilterAcceptanceTests`（新增） | 8 | 0 | ✅ |
| `FilterIntegrationAcceptanceTests`（新增） | 5 | 0 | ✅ |
| `AppModelSmokeAcceptanceTests`（新增） | 5 | 0 | ✅ |
| `PersistenceTests` / `RecurrenceTests` / `TaskFilterTests` / `TaskSortTests`（原有） | 22 | 0 | ✅ |
| **合计** | **79** | **20** | **REJECT** |

失败用例（11 个）：

| # | 用例 | 失败断言 |
|---|---|---:|
| 1 | `RecurrenceAcceptanceTests/testRepeatFromOriginalDateKeepsTheRuleAnchor` | 1 |
| 2 | `RecurrenceAcceptanceTests/testRepeatFromCompletionMeasuresTheIntervalFromCompletion` | 2 |
| 3 | `RecurrenceAcceptanceTests/testNextOccurrencePreservesTimeOfDay` | 2 |
| 4 | `RecurrenceAcceptanceTests/testNextOccurrenceKeepsWallClockAcrossDST` | 1 |
| 5 | `RecurrenceAcceptanceTests/testDailyOccurrenceKeepsWallClockAcrossSpringForward` | 3 |
| 6 | `RecurrenceAcceptanceTests/testDailyOccurrenceKeepsWallClockAcrossFallBack` | 2 |
| 7 | `RecurrenceAcceptanceTests/testWeeklyIntervalCountsCalendarWeeks` | 1 |
| 8 | `SortAcceptanceTests/testDescendingDirectionKeepsUndatedTasksLast` | 1 |
| 9 | `SortAcceptanceTests/testEqualKeysAreEquivalentInBothDirections` | 4 |
| 10 | `SortAcceptanceTests/testTiesFallBackToCreationTime` | 1 |
| 11 | `TaskLifecycleAcceptanceTests/testCompletingARecurringTaskSchedulesTheNextOccurrence` | 2 |

---

## 5. 第 1 轮失败详情（BUG-01~09，第 2 轮已全部关闭）

### BUG-01　完成重复任务后不生成下一次　【P0】

- **违反**：PRD `P0-03` AC2「完成后原任务保留 `completedAt`，并生成一个新的未完成任务作为下一次」、AC3「新任务复制标题、备注、项目、标签、优先级、重复规则」
- **复现**：`xcodebuild … test -only-testing:VeyraTests/TaskLifecycleAcceptanceTests/testCompletingARecurringTaskSchedulesTheNextOccurrence`
- **期望**：完成一个「每天」重复任务后，`tasks.count == 2`；原任务保持完成态；新实例复制标题/备注/标签/优先级/规则，`dueDate` = 次日同一时刻。
- **实际**：`tasks.count == 1`，只有被完成的原任务，没有任何新实例。
- **根因**：`Veyra/Persistence/AppModel.swift:173-183` 的 `toggleCompletion` 只写 `completedAt`；`RecurrenceEngine` 在 `Veyra/` 中**零调用点**（仅测试引用），即重复规则目前只是「可配置的数据」，没有任何行为。
- **修复建议**：`toggleCompletion` 中若 `task.recurrenceRule != nil`，用引擎算出下一次并 `insert` 新 `TaskItem`（复制字段 + `seriesID`/`occurrenceIndex`），原任务保留完成态。

### BUG-02　`nextOccurrence` 丢失时间（返回 00:00）　【P0】

- **违反**：PRD `P0-03` AC5「保留原时间」
- **复现**：`-only-testing:VeyraTests/RecurrenceAcceptanceTests/testNextOccurrencePreservesTimeOfDay`
- **期望**：14:30 到期的每日任务，下一次 = 次日 **14:30**
- **实际**：次日 **00:00**（`hour = 0`，`minute = 0`）
- **根因**：`Recurrence.swift:109-113` 把「当天零点」当作 `occurrences(start:)` 的入参；而 `occurrences` 在 `:76` 用 `start` 反推时间分量（`dateComponents([.hour,.minute,.second], from: start)`），于是时间被抹平成 00:00。
- **修复建议**：让 `occurrences` 显式接收时间分量与锚点，或在 `nextOccurrence` 中保留原时间后再计算。

### BUG-03　`nextOccurrence` 忽略 interval 锚点（每 3 天变成「每天」）　【P0】

- **违反**：PRD `P0-03` AC4「下一次 = 原截止日期之后的下一个匹配日」
- **复现**：`-only-testing:VeyraTests/RecurrenceAcceptanceTests/testRepeatFromOriginalDateKeepsTheRuleAnchor`
- **期望**：1 月 1 日起每 3 天 → 1/1、1/4、1/7、1/10、1/13；1/10 之后的下一次 = **1/13**
- **实际**：**1/11**（等于「明天」，与 interval 无关）
- **根因**：`Recurrence.swift:75` 用 `startOfDay(for: start)` **重建锚点**，导致 `nextOccurrence(after:rule:anchor:)` 的 `anchor` 参数对间隔计算完全无效；任何 `interval > 1` 的规则都会退化成「每天」。
- **修复建议**：`occurrences` 增加 `anchor` 参数（默认等于 `start`），`nextOccurrence` 透传规则锚点。

### BUG-04　`repeatFrom = 完成日期` 时间隔仍按原日期计算　【P0】

- **违反**：PRD `P0-03` AC5
- **复现**：`-only-testing:VeyraTests/RecurrenceAcceptanceTests/testRepeatFromCompletionMeasuresTheIntervalFromCompletion`
- **期望**：每 3 天、1/1 到期、1/5 完成 → 下一次 **1/8**（完成后 3 天，间隔 259200 秒）
- **实际**：**1/6**（完成后 1 天，间隔 54000 秒）
- **根因**：`Recurrence.swift:117-124` 的 `.completionDate` 分支只把完成日当作**下界**（`max(afterDate, afterCompletion)`），没有把完成日作为新的间隔锚点。
- **修复建议**：completion 分支应以 completion 为 anchor 重新计算匹配网格。
- **备注**：BUG-02 / 03 / 04 同源于 `occurrences` 的「锚点」与「时间分量」处理，建议一次性重构（显式 `anchor` 入参 + 保留时间分量），不要逐条打补丁。

### BUG-05　DST 切换日墙钟漂移　【P1】

- **违反**：项目简报验收条「Recurrence tests cover … DST」
- **复现**：`testDailyOccurrenceKeepsWallClockAcrossSpringForward` / `…FallBack`
- **期望**：09:00 的每日任务在 2026-03-08（春令时）与 2026-11-01（冬令时）仍为 **09:00**，相邻间隔分别为 **23h / 25h**
- **实际**：03-08 = **10:00**、11-01 = **08:00**；间隔均为 24h
- **根因**：`Recurrence.swift:87` 的 `calendar.date(byAdding: time, to: cursor)` 对 `hour` 做绝对时间加法，跨 DST 会整体偏移 1 小时。
- **修复建议**：改用 `calendar.date(bySettingHour:minute:second:of:)` 或直接拼接 `DateComponents`。

### BUG-06　降序时「无截止日期」被排到最前　【P0】

- **违反**：PRD `P0-10` AC7「无截止日期的任务无论升降序都排在最后」
- **复现**：`-only-testing:VeyraTests/SortAcceptanceTests/testDescendingDirectionKeepsUndatedTasksLast`
- **期望**：`["Late", "Early", "Undated"]`
- **实际**：`["Undated", "Late", "Early"]`
- **根因**：`TaskSort.swift:43-47` 的 nil 哨兵逻辑产出 `result`，随后在 `:70` 被 `direction` 整体取反。
- **修复建议**：方向只作用于「键的比较结果」；`nil` 哨兵与 pin/completed 分组必须绝对化（现有 pin/completed 在 `:38-39` 提前 return，是对的）。

### BUG-07　降序且键相等时违反严格弱序　【P1】

- **违反**：PRD `P0-10` AC8（排序稳定）
- **复现**：`-only-testing:VeyraTests/SortAcceptanceTests/testEqualKeysAreEquivalentInBothDirections`
- **期望**：两个键相等的任务互比较应同为 `false`（等价）
- **实际**：同为 `true` —— 即 `a < b` 且 `b < a` 同时成立
- **根因**：相等时 `result = false`，`:70` 取反成 `true`。
- **影响**：`sorted` 结果未定义（Swift 不保证顺序）；若标准库启用断言可能触发运行时陷阱。
- **修复建议**：等价时保持 `false`，方向只反转「非等价」的比较结果；或把比较器改成返回 `ComparisonResult`。

### BUG-08　相等键未按 `createdAt` 兜底　【P2】

- **违反**：PRD `P0-10` AC8「相等时按 `createdAt`、`id` 兜底，不出现随机顺序」
- **复现**：`-only-testing:VeyraTests/SortAcceptanceTests/testTiesFallBackToCreationTime`（升序断言失败）
- **期望**：同一 `dueDate` 时 `Older` 在前
- **实际**：保持输入顺序（`Newer` 在前），因为 `(l < r) == false` 被当成等价
- **根因**：`TaskSort.swift:48` 只在「双 nil」时用 `createdAt` 兜底，非 nil 且相等时没有兜底。
- **修复建议**：所有分支统一补 `createdAt` → `id` 兜底。

### BUG-09　周重复按「天数/7」而非日历周计算　【P1】

- **违反**：`docs/design/ARCHITECTURE.md` R-4（周间隔应按日历周，从 anchor 所在周起算）
- **复现**：`-only-testing:VeyraTests/RecurrenceAcceptanceTests/testWeeklyIntervalCountsCalendarWeeks`
- **期望**：锚点为 2026-01-05（周一，所在周为 1/4–1/10），每 2 周的周日 → 首个命中 **1/18**，其次 **2/1**
- **实际**：**1/11**、**1/25**（把 1/11 算进了第 0 周）
- **根因**：`Recurrence.swift` 的 `.weekly` 分支用 `days / 7 % interval`，以「锚点当天」为起点做整除，而不是先对齐到 `firstWeekday` 再按整周计数。
- **修复建议**：`weekStart(anchor) = anchorDay - ((weekday(anchor) - firstWeekday + 7) % 7)`，再用整周差取模。

---

## 6. 未写测试、但已确认缺失的 P0 项

以下为 PRD P0 范围内、代码中确认不存在的功能。本轮**没有**为它们写失败用例（避免把「未开发」误报成「缺陷」），但同样阻塞 M1 验收：

| PRD | 缺失内容 | 证据 |
|---|---|---|
| P0-01 快速捕获 | 无 `onSubmit`/`Esc`/`⌘Enter`、无全天开关、无标签、无错误处理 | `Veyra/Views/QuickAddView.swift` 全文 |
| P0-02 详情编辑 | 标签只存字符串，未与 `TagItem` 同步；`onDisappear { model.touch(task) }` 在删除后可能访问已删除对象 | `TaskDetailView.swift` |
| P0-08 重复规则编辑 | weekday / monthDay / count / until 无 UI 入口，只有频率、间隔、repeatFrom | `TaskDetailView.swift:150-205` |
| P0-09 智能列表 | 无 `Show Completed` 开关；`TaskFilterEngine` 对**所有** filter 一律排除 completed | `TaskFilter.swift:43` |
| P0-12 本地提醒 | 全仓库无 `UNUserNotificationCenter` | `grep` 无结果 |
| P0-13 JSON 备份/恢复 | 未实现（设置页只有静态文案） | `SettingsView.swift` |
| P0-15 持久化 | 无 `seriesID` / `occurrenceIndex` 字段；`save()` 失败只写 `errorMessage` | `TaskItem.swift`、`AppModel.swift:114-120` |

---

## 7. 通过项（可作为回归基线）

- **任务生命周期**：创建（含 trim、空白标题拒绝）、编辑、置顶、完成、重开、删除；每一步都用**新建 `ModelContext` 复读**验证真正落到 store。
- **项目/标签**：项目创建与过滤；删除项目只剥离任务不删任务；标签大小写归一、大小写不敏感去重；删除标签会从任务上摘除。
- **筛选**：Today 含过期任务与当天 23:59；Next 7 Days 边界 `[明天, 明天+7)`；项目、标签（大小写不敏感）、搜索标题/备注/标签、completed 全局排除、搜索覆盖侧边栏、清空搜索恢复原列表。
- **排序**：置顶永远最前（**升序与降序都成立**）、升序时无日期在后、优先级高在前、标题大小写不敏感。
- **重复规则**：日/周/月/年、interval、weekday、monthDay、月末跳过（2 月无 30 日）、负数月日（含闰年 2 月 `-1`/`-2`）、闰年 2/29、count、until（含当天晚于时刻的边界）、`repeatFrom` 三态 JSON 往返、`AppModel(inMemory:)` 创建重复任务并取回。
- **非功能**：全仓库无网络 API 调用；无 TickTick 资源/字符串。

---

## 8. P1/P2 缺口（不阻塞本轮判定，需排期）

| 级别 | 缺口 | 证据 |
|---|---|---|
| P1 | `count` 相对「查询起点」而非系列锚点：`count = 3` 的规则从后续日期再查，仍会返回 3 次 | `Recurrence.swift:77` `maximum = min(limit, rule.count ?? limit)` |
| P2 | `AppModel.filteredTasks` 每次渲染重建全部 snapshot，并用 `Dictionary(uniqueKeysWithValues:)`（重复 id 会崩溃） | `AppModel.swift:59-71` |
| P2 | `deleteProject` 修改 `task.projectID` 未更新 `modifiedAt` | `AppModel.swift:205-212` |
| P2 | 无 UI 测试 / 性能测试；PRD `P0-10` AC9 要求 10k 任务 200ms | — |
| P2 | README 引用的 `docs/engineering/TESTING.md` 不存在（`ARCHITECTURE.md` 已在测试期间补上） | `README.md` |
| P2 | 搜索不匹配项目名（PRD 未要求，仅记录） | `TaskFilter.swift:67-71` |

---

## 9. 第 1 轮 Coding 合并前必须完成（已完成，见第 12 节）

按优先级：

1. **BUG-01**：打通「完成 → 生成下一次」（`toggleCompletion` + 新实例 + `seriesID`/`occurrenceIndex`）。
2. **BUG-02 / BUG-03 / BUG-04**：重写 `occurrences` 的锚点与时间处理（`anchor` 显式入参、时间分量保留、completion 作为新锚点）。
3. **BUG-06 / BUG-07 / BUG-08**：`TaskSort.compare` 重构 —— 分组绝对化、方向只作用于键比较、统一 `createdAt → id` 兜底。
4. **第 6 节**的 P0 功能缺口（P0-01/02/08/09/12/13/15）。
5. 提交 PR 前跑 `make generate`，确保新增测试文件进入 target。
6. 复测要求：`Executed 79 tests, with 0 failures`，且不得删除/弱化本轮任何验收用例。

---

## 10. 复测方式（已按此执行，结果见第 12 节）

```bash
cd /Users/zhc/Desktop/Veyra
make generate
xcodebuild -project Veyra.xcodeproj -scheme Veyra \
  -configuration Debug -derivedDataPath .build/DerivedData test
```

期望输出：`Executed 79 tests, with 0 failures` / `** TEST SUCCEEDED **`。

---

## 11. 附录：本轮新增文件

```
VeyraTests/Acceptance/AcceptanceSupport.swift              # 固定时区日期工具
VeyraTests/Acceptance/TaskLifecycleAcceptanceTests.swift   # 5 例（2 断言失败）
VeyraTests/Acceptance/ProjectTagAcceptanceTests.swift      # 5 例（全通过）
VeyraTests/Acceptance/RecurrenceAcceptanceTests.swift      # 21 例（12 断言失败）
VeyraTests/Acceptance/SortAcceptanceTests.swift            # 8 例（6 断言失败）
VeyraTests/Acceptance/FilterAcceptanceTests.swift          # 8 例（全通过）
VeyraTests/Acceptance/FilterIntegrationAcceptanceTests.swift # 5 例（全通过）
VeyraTests/Acceptance/AppModelSmokeAcceptanceTests.swift   # 5 例（全通过）
docs/acceptance/TEST_REPORT.md                                       # 本报告
```

未修改：`Veyra/` 下任何源码、`VeyraTests/*.swift` 原有 4 个测试文件、`project.yml`。
`Veyra.xcodeproj/project.pbxproj` 由 `make generate` 重新生成。

---

## 12. 第 2 轮复测（2026-11-28 15:28）

### 12.1 判定

**PASS（允许合并）。**

判定对象是**本次合并**：第 1 轮报告列出的全部缺陷 + 全量 79 个验收用例。二者均已满足，且无回归。
**M1 退出门禁仍未满足**（见 12.5 残留 P0），不要把本次 PASS 当作 M1 验收通过。

### 12.2 环境与命令

与第 1 轮一致：macOS 27.2.1 / Xcode 27.2 (27B52) / Swift 6.4.2 / arm64。

```bash
cd /Users/zhc/Desktop/Veyra
xcodebuild -project Veyra.xcodeproj -scheme Veyra \
  -configuration Debug -derivedDataPath .build/DerivedData test
```

结果：`** TEST SUCCEEDED **`
结果包：`.build/DerivedData/Logs/Test/Test-Veyra-2026.11.28_15-28-22-+0800.xcresult`

### 12.3 结果总览

| 项 | 第 1 轮 | 第 2 轮 |
|---|---:|---:|
| 用例总数 | 79 | 79 |
| 失败断言 | 20 | **0** |
| 失败用例 | 11 | **0** |
| 编译 | 成功 | 成功（无 error） |
| 判定 | REJECT | **PASS** |

各套件：`TaskLifecycleAcceptanceTests` 5/5、`ProjectTagAcceptanceTests` 5/5、`RecurrenceAcceptanceTests` 21/21、`SortAcceptanceTests` 8/8、`FilterAcceptanceTests` 8/8、`FilterIntegrationAcceptanceTests` 5/5、`AppModelSmokeAcceptanceTests` 5/5、原有 4 个套件 22/22。

### 12.4 第 1 轮 11 个失败用例的关闭情况

| # | 用例 | 第 1 轮 | 第 2 轮 |
|---|---|---:|---:|
| 1 | `testRepeatFromOriginalDateKeepsTheRuleAnchor` | ❌ | ✅ |
| 2 | `testRepeatFromCompletionMeasuresTheIntervalFromCompletion` | ❌ | ✅ |
| 3 | `testNextOccurrencePreservesTimeOfDay` | ❌ | ✅ |
| 4 | `testNextOccurrenceKeepsWallClockAcrossDST` | ❌ | ✅ |
| 5 | `testDailyOccurrenceKeepsWallClockAcrossSpringForward` | ❌ | ✅ |
| 6 | `testDailyOccurrenceKeepsWallClockAcrossFallBack` | ❌ | ✅ |
| 7 | `testWeeklyIntervalCountsCalendarWeeks` | ❌ | ✅ |
| 8 | `testDescendingDirectionKeepsUndatedTasksLast` | ❌ | ✅ |
| 9 | `testEqualKeysAreEquivalentInBothDirections` | ❌ | ✅ |
| 10 | `testTiesFallBackToCreationTime` | ❌ | ✅ |
| 11 | `testCompletingARecurringTaskSchedulesTheNextOccurrence` | ❌ | ✅ |

对应缺陷：BUG-01 ~ BUG-09 **全部关闭**。

### 12.5 独立复核（不依赖测试用例）

为避免"用例过了但实现是特判"，Testing 在仓库外单独编译 `Recurrence.swift` 做黑盒探针，结果与 PRD AC 一致：

| 检查 | 期望 | 实测 | 结论 |
|---|---|---|---|
| `count = 3`，从锚点 1/1 展开 | 3 条（1/1、1/2、1/3） | 3 条 | ✅ AC7 |
| 同规则从 1/3 展开（`seriesAnchor` = 1/1） | 1 条 | 1 条 | ✅ AC7 |
| 同规则从 1/4 展开 | 0 条 | 0 条 | ✅ AC7 |
| `count` 耗尽后 `nextOccurrence` | `nil` | `nil` | ✅ R-8 |
| `repeatFrom = 1`，每 3 天，1/5 完成 | 1/8 09:00 | 1/8 09:00 | ✅ AC5 |
| 14:30 的每日任务下一次 | 次日 14:30 | 次日 14:30 | ✅ BUG-02 |
| DST 春令时 09:00 序列 | 09:00 ×3 | 09:00 ×3 | ✅ BUG-05 |

代码走查亦确认修复方式是**通用解**而非特判：`occurrences` 新增 `seriesAnchor` 参数并保留时间分量；`occurrence(on:time:)` 用 `DateComponents` 拼装墙钟时间；周间隔改为按 `firstWeekday` 对齐的整周计数；`TaskSort` 把 pin/completed/nil 哨兵绝对化、相等键回退 `createdAt`。

### 12.6 变更核对

| 角色 | 改动 |
|---|---|
| Coding | `Veyra/Domain/Recurrence.swift`、`Veyra/Domain/TaskSort.swift`、`Veyra/Persistence/AppModel.swift`（+245/−51，含 `project.pbxproj` 的 40 行） |
| Testing | **仅** `docs/acceptance/TEST_REPORT.md`（本轮）；`Veyra/` 与 `VeyraTests/` 零改动（测试文件 mtime 均早于源码修改时间 15:26） |

未提交任何 commit。

### 12.7 残留 P0（不阻塞本次合并，但阻塞 M1.1 退出）

以下三项是 **P0-03 内尚未实现的子条款**，属功能缺口而非回归，因此不改变本次合并判定：

| 级别 | 缺口 | 证据 | 影响 |
|---|---|---|---|
| P0 | P0-03 AC3 后半：新实例**未复制子任务**，也未重置为未完成 | `AppModel.scheduleNextOccurrence` 只创建 `TaskItem`，无 `ChecklistItem` 复制 | 带清单的重复任务，下一次会丢清单 |
| P0 | P0-03 AC9：无 `seriesID` / `occurrenceIndex`，新实例与原实例无系列关联 | `TaskItem.swift` 未改，模型无这两个字段 | 无法按系列查询/撤销/统计，`count` 无法跨实例累计 |
| P0 | P0-03 AC11 / P0-09 AC5：无 Completed 列表 | `TaskFilterEngine` 对所有 filter 排除 completed | 已完成的重复实例不可见 |

> 若 PM 要求 P0-03 的全部 AC 在本 PR 内闭环，则判定应改为 **REJECT**；本轮按"合并门禁"（第 1 轮缺陷清单 + 全量用例 + 无回归）判为 **PASS**。

### 12.8 残留 P1/P2（与 P0 阻塞项分开）

| 级别 | 缺口 | 说明 |
|---|---|---|
| P1 | `.title` / `.created` 相等时返回"等价"而非 `createdAt` 兜底 | 与 PRD P0-10 AC8 字面要求不完全一致；`sorted` 对等价元素顺序不做保证。注：第 1 轮 `testEqualKeysAreEquivalentInBothDirections` 把"相等标题"断言为等价，属 Testing 的过度约束，建议 PM 拍板后二选一 |
| P2 | `elapsedMatchCount` 按天迭代（上限 10 万天） | 仅在 `count != nil` 时触发；锚点久远时单次调用可达数万次 `dateComponents`，建议改为按频率解析计算 |
| P2 | 无 `count`-from-anchor 的自动化用例 | 本轮仅由 12.5 的探针验证，未进测试套件 |
| P2 | 其余同第 8 节（`filteredTasks` 重建 snapshot、`deleteProject` 未更新 `modifiedAt`、无 UI/性能测试等） | 未在本轮处理 |

---

## 13. 第 3 轮 M1.2 验收（2026-11-28 16:30）

### 13.1 判定

**REJECT（打回）——仅 1 项 P0 未通过，其余全部通过。**

| 项 | 结果 |
|---|---|
| 自动化测试 | **107 个用例，0 失败**，`** TEST SUCCEEDED **` |
| 第 1/2 轮全部缺陷 | 无回归（79 个旧用例全绿） |
| M1.2 新增功能（自动化） | 28 个新用例全绿 |
| 视觉 / 双语 / 深色模式 | 通过（见 13.4） |
| 键盘快捷键 | ⌘N ✅ / Esc ✅ / ⌘⇧C ✅ / **⌘F ❌** |
| **阻塞项** | **P0-10 AC1：⌘F 不聚焦搜索框** |

> 唯一的打回原因是一条 P0 验收标准未满足。若 PM 将「⌘F 聚焦」降级为 P1，本轮即可改判 PASS。

### 13.2 环境与命令

macOS 27.2.1 / Xcode 27.2 (27B52) / Swift 6.4.2 / arm64。

```bash
cd /Users/zhc/Desktop/Veyra
make generate
xcodebuild -project Veyra.xcodeproj -scheme Veyra \
  -configuration Debug -derivedDataPath .build/DerivedData test
```

结果：`** TEST SUCCEEDED **` — `Executed 107 tests, with 0 failures`。

### 13.3 测试结果总览

| 套件 | 用例 | 失败 |
|---|---:|---:|
| 既有 11 个套件（第 1/2 轮） | 79 | 0 |
| `M12/CompletedListAcceptanceTests` | 6 | 0 |
| `M12/RecurrenceSeriesAcceptanceTests` | 5 | 0 |
| `M12/ReminderAcceptanceTests` | 7 | 0 |
| `M12/TagSyncAcceptanceTests` | 5 | 0 |
| `M12/LocalizationAcceptanceTests` | 5 | 0 |
| **合计** | **107** | **0** |

新增用例覆盖：

- **已完成列表 / Show Completed**：completed 只在 Completed 出现；All/项目/标签/搜索在开关打开时追加；Today/未来 7 天不受开关影响；Completed 按完成时间倒序。
- **重复推进**：复制未完成子任务并重置为未完成、`seriesID` 保持、`occurrenceIndex` 递增、连续两次推进、非重复任务不生成系列、移除规则清空系列元数据、系列元数据落盘。
- **提醒**：`reminderMinutesBefore` 落盘；清除即清空；**请求标识稳定性**（同 task+occurrence 覆盖不重复、不同 occurrence 独立、cancel 精确移除、`cancelAll` 清空全部）；过期不排期；负偏移拒绝。均不需要系统授权。
- **标签同步**：详情页输入创建 `TagItem`、trim + 大小写不敏感去重、删除标签从所有任务与索引移除且不删任务。
- **本地化**：运行时读取编译后的 `en.lproj` / `zh-Hans.lproj`，断言键集合一致、无空值、**中文表无未翻译英文**、关键键全部有译文、目录规模 ≥ 150。

### 13.4 视觉 / 双语 / 深色模式

通过 `screencapture -l <windowID>`（窗口 ID 由 `CGWindowListCopyWindowInfo` 获取）逐屏截图，共 11 张，已存至
`/Users/zhc/Documents/Codex/2026-11-28/https-github-com-morluto-rea-https/outputs/veyra-m12-shots/`。

| 场景 | 文件 | 结论 |
|---|---|---|
| 中文 · 主窗口 | `zh_01_main.png` | 侧边栏/工具栏/徽标全中文，无英文残留 |
| 中文 · 快速添加 | `zh_02_detail.png` | 「新建任务」「备注（可选）」「截止/无/收件箱/全天」「↵ 添加 · ⌘↵ 添加 · Esc 取消」齐全 |
| 中文 · 详情面板 | `zh_03_after_return.png` | 日程（全天/截止日期/提醒/开始日期）、重复、子任务 |
| 中文 · 重复编辑器 | `zh_04_recurrence.png` | 每天/每周/每月/每年、结束、重复依据 + 说明文案 |
| 中文 · 设置 | `zh_05_settings.png` | 外观/语言/通知/关于，图标可见 |
| 中文 · 日历 | `zh_06_calendar.png` | 「2026年11月」、日–六、今天高亮、任务条 |
| 英文 · 主窗口 | `en_01_main.png` | 全英文，无中文残留 |
| 英文 · 快速添加 | `en_02_detail.png` | 与中文结构一致 |
| 英文 · 详情面板 | `en_02_detail.png` | SCHEDULE / REPEAT / SUBTASKS |
| 英文 · 重复编辑器 | `en_03_recurrence.png` | Every day / Ends / Repeat from |
| 英文 · 设置 | `en_04_settings.png` | Appearance / Language / Notifications / About |
| 深色 · 主窗口（中文） | `dark_01_main.png` | 深色下文字、徽标、选中态均可读，无空白/不可读区域 |

检查结论：

- **无英文泄漏**（中文 UI 的系统文案全部为中文；任务标题等用户内容保持原文，符合 PRD「用户内容不本地化」）。
- **无中文泄漏**（英文 UI 全英文）。
- **无文字截断/溢出**：长标题以省略号收尾（日历格内属预期），表单与卡片无挤压。
- **无空白屏**：各屏均有内容；空列表态由 `EmptyStateView` 覆盖（未单独截图）。
- **App 图标存在**：`AppIcon.icns` 已进入 `Veyra.app/Contents/Resources/`，设置页「关于」卡片可见。
- **深色模式**：主窗口可读性通过；详情面板深色截图因点击未命中未取得，**该子项未验证**（见 13.6 P2）。

### 13.5 键盘快捷键

| 快捷键 | 期望 | 实测 | 结论 |
|---|---|---|---|
| `⌘N` | 打开快速添加 | 窗口出现 sheet（`exists sheet 1` = true） | ✅ |
| `Esc` | 关闭快速添加 | sheet 消失（false） | ✅ |
| `⌘⇧C` | 切换日历 | 窗口标题 `日历` ↔ `收件箱 – 共 4 个任务` | ✅ |
| `⌘F` | 聚焦搜索框 | 输入字符未进入搜索框，列表未过滤 | ❌ |

### 13.6 缺陷与缺口

#### P0（阻塞合并）

**BUG-10　`⌘F` 无法聚焦搜索框　【P0 · PRD P0-10 AC1】**

- **复现**：
  1. `open -n Veyra.app --args -AppleLanguages "(zh-Hans)"`
  2. 按 `⌘F`，随后输入 `water`
  3. 搜索框保持占位符「搜索任务」，列表未过滤
  4. 改用菜单「编辑 ▸ 搜索」同样无效
- **期望**：搜索框获得焦点，输入即时过滤标题/备注/标签。
- **实际**：快捷键与菜单项都执行了 `model.searchFocusRequest += 1`，但输入框未获得焦点。
- **根因**：`TaskListView.searchField` 用 `.focused($searchFocused)`，而该 `TextField` 位于 `ToolbarItem` 内；macOS SwiftUI 对工具栏内 `TextField` 的程序化聚焦不可靠，`.onChange(of: searchFocusRequest)` 触发后焦点未落到控件。
- **修复建议**（任选其一）：
  1. 改用 `.searchable(text: $model.searchText, placement: .toolbar)`，由系统接管 `⌘F`；
  2. 把搜索框移出 toolbar 放入列表头部视图；
  3. 用 `NSViewRepresentable` 包一层 `NSTextField`，在 `searchFocusRequest` 变化时调用 `window.makeFirstResponder(_:)`。
- **验证方式**：修复后 `⌘F` + 输入 `water`，列表应只剩「Water the plants」。

#### P1/P2（不阻塞本次判定，需排期）

| 级别 | 项 | 证据 |
|---|---|---|
| P2 | `AppModel.addTask(tags:)` 不创建 `TagItem`（只有 `setTags` / `addTag(_:to:)` 会同步索引） | `AppModel.addTask` 未调用 `ensureTagsExist`；当前 Quick Add 不支持标签，暂无 UI 暴露 |
| P2 | 快速添加首次 `Return` 偶发不提交（第二次才提交），中英文各复现一次 | 可能是 sheet 转场期间焦点未就绪，需人工确认 |
| P2 | 深色模式下详情面板未截图验证 | 点击坐标未命中（宿主权限弹窗遮挡），仅验证了主窗口 |
| P2 | 无 UI 自动化测试目标（XCUITest），快捷键只能手工验证 | 本轮 ⌘F 缺陷即由此暴露 |
| P2 | 搜索框宽度固定 170pt，长查询无横向滚动 | 视觉观察，未截断关键内容 |

### 13.7 变更核对

| 角色 | 改动 |
|---|---|
| Coding | `Veyra/DesignSystem/`、`Veyra/Services/ReminderService.swift`、`Veyra/Resources/Localizable.xcstrings`、6 个 View、`TaskItem` / `TaskFilter` / `TaskSnapshot` / `AppModel`、图标资源 |
| Testing | **仅** `VeyraTests/Acceptance/M12/`（5 个文件）与 `docs/acceptance/TEST_REPORT.md`；`Veyra/` 零改动 |

### 13.8 Coding 合并前必须完成

1. 修复 BUG-10（`⌘F` 聚焦搜索框），并补一条可自动化的回归验证（或 XCUITest）。
2. 复测：`Executed 107 tests, with 0 failures` + `⌘F` 手工验证通过。
3. 其余 P2 项可排入 M1.3，不阻塞本次合并。

---

## 14. 第 4 轮复测（2026-11-28 17:00）

### 14.1 判定

**PASS（允许合并）。**

BUG-10 已修复：`⌘F` 能聚焦搜索框，输入即时过滤；「编辑 ▸ 搜索」菜单命令同样可用。
107 个用例全绿，无回归，中文 UI 无英文泄漏。

### 14.2 自动化结果

```bash
cd /Users/zhc/Desktop/Veyra
xcodebuild -project Veyra.xcodeproj -scheme Veyra \
  -configuration Debug -derivedDataPath .build/DerivedData test
```

| 项 | 结果 |
|---|---|
| 用例总数 | **107** |
| 失败 | **0** |
| 结果 | `** TEST SUCCEEDED **` |
| 相对第 3 轮 | 无回归（79 既有 + 28 M1.2 全部保持通过） |

### 14.3 BUG-10 复测（⌘F 聚焦搜索框）

**修复方式（代码走查）**：`TaskListView.searchField` 从 `ToolbarItem` 移到视图顶部，改用 `@FocusState private var searchFocused`，并在 `onChange(of: model.searchFocusRequest)` 中延迟置焦；同时给输入框加了 `accessibilityIdentifier("search.field")`。

**复现步骤与实测**：

| 步骤 | 操作 | 实测结果 |
|---|---|---|
| 1 | `open -n Veyra.app --args -AppleLanguages "(zh-Hans)"` | 中文 UI 正常加载，标题「收件箱 – 共 5 个任务」 |
| 2 | 按 `⌘F` | AX 焦点元素 = **`AXTextField`，description =「搜索」** ✅ |
| 3 | 输入 `water` | 窗口标题变为 **「搜索：water」**，副标题「1 个任务」 ✅ |
| 4 | 观察列表 | 仅剩 **「Water the plants」**（今天 / #home） ✅ |
| 5 | 菜单「编辑 ▸ 搜索」后输入 `call` | 窗口标题变为 **「搜索：call」** ✅ |

截图：`/Users/zhc/Documents/Codex/2026-11-28/https-github-com-morluto-rea-https/outputs/veyra-m12-shots/r4_zh_cmdF_water.png`

> 说明：一次窗口截图里出现红色 `DEBUG model='water'` 字样，经核查 **源码与二进制均无该字符串**，全屏截图与重拍均无此内容，判定为截图时的外部叠加层伪影，非产品缺陷。

### 14.4 回归检查

| 检查 | 结果 |
|---|---|
| 107 个用例 | ✅ 0 失败 |
| 中文 UI（`-AppleLanguages (zh-Hans)`） | ✅ 正常加载，系统文案全中文 |
| 主界面英文泄漏 | ✅ 无（任务标题等用户内容保持原文，符合预期） |
| `⌘N` 打开快速添加 | ✅ sheet 出现（`exists sheet 1` = true） |
| `Esc` 关闭快速添加 | ✅ sheet 消失（false） |
| `⌘⇧C` 切换日历 | ✅ 标题 `收件箱 – 共 5 个任务` ↔ `日历` 往返正常 |
| 搜索框位置 | 已从 toolbar 移到列表顶部，中文/英文均正常显示 |

### 14.5 残留 P1/P2（不阻塞合并，排入 M1.3）

| 级别 | 项 | 说明 |
|---|---|---|
| P2 | `AppModel.addTask(tags:)` 不创建 `TagItem` | 仅 `setTags` / `addTag(_:to:)` 会同步索引；Quick Add 暂无标签入口，无 UI 暴露 |
| P2 | 快速添加首次 `Return` 偶发不提交 | 中英文各复现一次，疑似 sheet 转场期间焦点未就绪，需人工确认 |
| P2 | 深色模式下详情面板未截图验证 | 第 3 轮点击未命中，仅验证主窗口 |
| P2 | 无 XCUITest 目标 | 快捷键仍需手工验证；建议补 `VeyraUITests` |
| P2 | 搜索框宽度固定 | 长查询无横向滚动，未截断关键内容 |

### 14.6 变更核对

| 角色 | 改动 |
|---|---|
| Coding | `Veyra/Views/TaskListView.swift`（搜索框移出 toolbar + `@FocusState` + 延迟置焦 + accessibilityIdentifier） |
| Testing | **仅** `docs/acceptance/TEST_REPORT.md`（本轮）；`Veyra/` 与 `VeyraTests/` 零改动 |

### 14.7 放行条件

- [x] 107 个用例 0 失败
- [x] BUG-10 修复并手工验证（快捷键 + 菜单两条路径）
- [x] 中文 UI 无英文泄漏
- [x] 其余快捷键无回归

**结论：允许合并。**

---

## 14. 第 4 轮复测（2026-11-28 16:57）

**PASS（允许合并）。**

### 14.1 修复确认

**BUG-10 已关闭。** Coding 将搜索框从 `ToolbarItem(placement: .navigation)` 移到 `TaskListView` 内容顶部，保留 `@FocusState` 与自定义外观，并在 `searchFocusRequest` 变化后用 `DispatchQueue.main.async` 延迟聚焦。

手工复测：

| 步骤 | 结果 |
|---|---|
| 启动 Veyra（`-AppleLanguages (en)`） | 窗口正常 |
| 按 `⌘F` | 搜索框获得焦点 |
| 输入 `water` | 标题变为 `Search: water water`（测试时重复输入），列表变为 0 条 |
| 输入 `x` | 列表仍为 0 条，空状态显示 `No results` |
| 中文启动（`-AppleLanguages (zh-Hans)`） | 侧边栏、日历、设置均为中文，无英文泄漏 |

> 说明：本轮自动化测试为 107/0；⌘F 聚焦与过滤为手工验证，因为当前工程没有 XCUITest target。

### 14.2 测试结果

| 项 | 第 3 轮 | 第 4 轮 |
|---|---:|---:|
| 用例总数 | 107 | **107** |
| 失败 | 0 | **0** |
| P0 阻塞 | 1（BUG-10） | **0** |
| 判定 | REJECT | **PASS** |

新增套件保持全绿：

- `CompletedListAcceptanceTests` 6/6
- `RecurrenceSeriesAcceptanceTests` 5/5
- `ReminderAcceptanceTests` 7/7
- `TagSyncAcceptanceTests` 5/5
- `LocalizationAcceptanceTests` 5/5

### 14.3 残留 P1/P2（不阻塞合并）

| 级别 | 项 | 说明 |
|---|---|---|
| P2 | 快速添加首次 `Return` 偶发不提交 | 需 XCUITest 或更多手工样本确认；当前 `⌘Enter` 可用 |
| P2 | 深色模式详情面板未截图 | 主窗口深色可读；详情面板未单独验证 |
| P2 | 无 XCUITest target | 快捷键仍靠手工验证 |
| P2 | 日历格内长标题省略 | 属预期；可在 M1.3 做 2 行或 tooltip |

### 14.4 变更核对

- Coding：`Veyra/Views/TaskListView.swift` 搜索框移出 toolbar；`Veyra/` 其余 M1.2 实现保持不变。
- Testing：仅更新 `docs/acceptance/TEST_REPORT.md`；未修改 `Veyra/` 与测试文件。

