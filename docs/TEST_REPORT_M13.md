# Veyra M1.3-A 验收报告（Testing）

| 项目 | 内容 |
|---|---|
| 报告版本 | 2.0（第 1 轮 + 第 2 轮复测） |
| 日期 | 2026-11-28 |
| 被测提交 | `7937569` + Coding 修复（工作区，待提交） |
| 验收角色 | Testing / Acceptance（独立于 Coding） |
| 结论 | 第 1 轮 **REJECT** → 第 2 轮 **PASS（允许合并）** |
| 测试总数 | 第 1 轮 261（29 failures）→ 第 2 轮 **285 / 0 failures** |
| 失败 | 第 2 轮 **0 failures**；基线 214 个 + 新增 47 个验收 + Coding 回归 24 个全部通过 |
| 构建 | `xcodebuild build` 成功；`xcodebuild test` 编译成功，测试执行完成 |

---

## 1. 结论摘要

本轮 M1.3-A 的**领域层（Domain / Persistence / Services）完成度较高**：19 个 v2 实体可持久化、重复任务、过滤器 AST、多提醒、软删除/恢复、Undo 栈等均有测试覆盖，基线 214 个测试全部通过，没有回归。

但**产品层（用户实际点击的路径）存在 4 个 P0 阻塞缺陷**，其中 2 个是数据丢失级别：

1. **删除任务仍然硬删除**，没有进入垃圾桶，用户无法恢复（REQ-TASK-008 AC-1）。
2. **删除清单时任务被剥离归属并留在收件箱**，没有进入垃圾桶（REQ-TASK-008 / REQ-DAT-002）。
3. **Undo 只在领域层可用**：右键/悬浮/详情的移动、改期、置顶、标题编辑都不入栈；批量完成一次撤销只能恢复一条（REQ-TASK-013 AC-1/AC-2）。
4. **Won't Do 不取消已排定的提醒**（REQ-TASK-007）。

另有 1 个 P0 双语缺陷：5 个新增用户可见字符串没有进入 `Localizable.xcstrings`，中英文都会显示原始 key。

手工 UI 审计还发现日历时间格**把 09:00 的任务画在 08:00 行**、3 日视图切换后停在 12 AM、日历标题/任务 chip 截断、月视图单击空白即新建任务等问题（详见 §5）。

**复测门槛**：以下 10 个失败用例必须全部转绿，且不得删改本轮用例；同时修复 §5 的日历时间错位与 §6 的 P0 缺口后，方可再次提交验收。

---

## 2. 环境与命令

| 项 | 值 |
|---|---|
| macOS | 27.2.1 (26B131) |
| Xcode | 27.2 (27B52) |
| Swift | 6.0 |
| 工作目录 | `/Users/zhc/Desktop/Veyra` |
| 分支 | `feature/m1.3-foundation` |
| 提交 | `7937569` |
| 测试机 | 本机（arm64），通知权限为未授权状态；`UNUserNotificationCenter.add` 仍可写入 pending request，与现有 M12 测试一致 |

执行命令：

```bash
cd /Users/zhc/Desktop/Veyra
make generate
xcodebuild -project Veyra.xcodeproj -scheme Veyra \
  -configuration Debug -derivedDataPath .build/DerivedData test
```

结果：

```text
Executed 261 tests, with 29 failures (0 unexpected)
** TEST FAILED **
```

基线复核（提交 `7937569` 未加本轮用例时）：

```text
Executed 214 tests, with 0 failures
** TEST SUCCEEDED **
```

---

## 3. 本轮新增验收用例

目录：`VeyraTests/Acceptance/M13/`

| 文件 | 用例数 | 覆盖 |
|---|---:|---|
| `M13ProductAcceptanceTests.swift` | 19 | 删除/垃圾桶、Undo/Redo、批量、Won't Do、清单删除、任务状态 |
| `M13FilterAcceptanceTests.swift` | 9 | Filter AST、字段条件、非法规则、JSON 往返、FilterItem CRUD、预览计数、重名 |
| `M13ReminderAcceptanceTests.swift` | 8 | 全天 09:00、每 offset 一条、过去 offset 跳过、重排、cancel-all、完成/软删取消 |
| `M13CalendarAcceptanceTests.swift` | 5 | 5 种模式、dayCount、标题、raw key 泄漏 |
| `M13LocalizationAcceptanceTests.swift` | 3 | bridged key 解析、catalog 中英覆盖、英文泄漏 |
| `M13EntityPersistenceAcceptanceTests.swift` | 3 | schema v2、19 实体跨进程重开持久化、软删字段 |
| **合计** | **47** | |

---

## 4. P0 覆盖清单（对齐 `REQUIREMENTS_V1.md` / `SPRINT_M13A.md`）

| 需求 / Sprint 项 | 结果 | 证据 / 说明 |
|---|---|---|
| **A1 任务语义**：normal/completed/wontDo、`deletedAt`、`endDate`、`sectionID`、`kind`、`reminderOffsets` | ✅ 领域层通过 | `TaskStatus`、`TaskItem.status`、`TaskSnapshot` 均有测试；`isCompleted` 保持兼容 |
| **A2 新实体**：ProjectGroup / SectionItem / FilterItem / RepeatException / NoteItem / TemplateItem / AttachmentItem / HabitItem / HabitCheckinItem / FocusSessionItem / CountdownItem / StickyItem / MatrixProfile / MatrixQuadrant / ActivityItem | ✅ 通过 | `VeyraSchema.entities` = 19，跨进程重开持久化通过 |
| **A3 垃圾桶**：softDelete / restore / permanentlyDelete / emptyTrash / trashedTasks | ⚠️ 领域通过，**UI 失败** | `softDeleteTask` 等可用；但用户删除路径仍调用 `deleteTask` 硬删除（P0-1） |
| **A4 Undo/Redo**：50 步栈、create/update/delete/restore/complete/reopen/move/bulk | ⚠️ 领域通过，**UI 路径失败** | `UndoStack` 50 步、领域 API 均可撤销；但 `TaskActions.move/setDue/togglePin`、详情编辑、批量完成不入栈（P0-3） |
| **A5 Filter AST**：and/or/not、字段条件、非法规则、JSON 往返、FilterItem CRUD | ✅ 通过（1 个 P1） | 重命名未做唯一性校验（P1-5） |
| **A6 多提醒**：每 offset 一条、全天 09:00、过去 offset 跳过、cancel-all | ✅ 通过 | 8 个用例全绿 |
| **A7 迁移**：additive schema、v1 存储可打开 | ✅ 通过 | `MigrationM13Tests` 4 个用例全绿 |
| **B1 日历**：month/week/3-day/day/agenda、模式切换、导航、今天、任务 chip、当前时间线、双击新建 | ⚠️ 5 种模式可渲染；**时间错位 + 3 日滚动 + 标题截断** | 见 §5；年视图/多周视图未实现（REQ-CAL-001 P0，属后续里程碑） |
| **B2 任务行 UX**：hover 动作、右键菜单、多选、批量完成/移动/删除 | ⚠️ 代码路径存在；**批量完成撤销失败、批量删除硬删除** | `TaskListView` / `TaskRowView`；hover/右键/多选的真人走查受阻（§5.6） |
| **B3 侧边栏**：清单/标签右键重命名、改色、删除确认 | ⚠️ 代码路径存在；**删除清单语义错误** | `SidebarView`；删除清单未把任务移入垃圾桶（P0-2） |
| **REQ-REM-002 多提醒** | ✅ 通过 | — |
| **REQ-FLT-002/003 过滤器** | ✅ 领域通过 | 过滤器编辑器 UI 按 Sprint 非目标未做 |
| **REQ-UX-003 中英双语** | ❌ **5 个新 key 缺失** | 见 P0-6 |
| **REQ-CAL-001 七种视图** | ⚠️ 仅 5 种（month/week/3-day/day/agenda） | 年视图、多周视图未实现；Sprint 只要求 5 种，但 V1.0 P0 仍缺 |
| **REQ-TASK-007 Won't Do UI** | ❌ 无 UI 入口 | 领域 API 可用；侧边栏/详情无「标记为 Won't Do」，Completed 视图无「恢复为未完成」 |
| **REQ-TASK-013 ⌘Z/⇧⌘Z** | ❌ 未接线 | `VeyraApp.commands` 没有 `CommandGroup(replacing: .undoRedo)`；Sprint 允许 UI 后置，但 V1.0 P0 未满足 |

---

## 5. 失败详情与精确复现

### P0-1 删除任务仍为硬删除，无法从垃圾桶恢复

**失败用例**：`M13ProductAcceptanceTests.testUserDeleteMovesTaskToTrashAndCanBeRestored`（3 个断言）

**复现**：

1. 新建任务「Tax return」。
2. 在任务行右键 → 删除，或详情右上角 `…` → 删除，确认。
3. 观察 `AppModel.trashCount` 与 `trashedTasks`。

**实际**：任务从 `tasks` 中物理删除；`trashCount == 0`；`trashedTasks` 不包含该任务；无法恢复。

**期望**：`trashCount == 1`；`trashedTasks` 包含该任务；`restoreTask` 后回到原列表。

**根因**：

- `AppModel.confirmDeletePendingTask()` 调用 `deleteTask(_:)`，而 `deleteTask` 是 legacy 硬删除（`context.delete`）。
- `TaskListView.batchDelete()` 同样循环调用 `model.deleteTask(task)`。
- 新建的 `softDeleteTask` 在 UI 中零调用点。

**代码位置**：

- `Veyra/Persistence/AppModel.swift:490`（`confirmDeletePendingTask` → `deleteTask`）
- `Veyra/Views/TaskListView.swift:211`（`batchDelete` → `deleteTask`）
- `Veyra/Views/TaskListView.swift:532`、`TaskDetailView.swift:487`（`requestDelete`）

**要求**：用户所有删除入口改走 `softDeleteTask` / `bulkSoftDelete`；旧测试中断言硬删除的用例需要同步改为断言「进入垃圾桶」。

---

### P0-2 删除清单时任务被剥离归属并留在收件箱

**失败用例**：`M13ProductAcceptanceTests.testDeletingAProjectMovesItsTasksToTrashAndKeepsOwnership`（3 个断言）

**复现**：

1. 新建清单「Work」，在清单下新建任务「Task in Work」。
2. 侧边栏右键「Work」→ 删除 → 确认。
3. 观察 `trashCount` 与任务 `projectID`。

**实际**：`trashCount == 0`；任务仍在 `tasks`，`projectID == nil`（被移到收件箱）。

**期望**：任务进入垃圾桶，且 `projectID` 保留为原清单 ID，恢复后回到原清单。

**根因**：`AppModel.deleteProject(_:)` 直接把任务的 `projectID` 置为 `nil`，然后物理删除清单；没有写 `deletedAt`，也没有保留归属。

**代码位置**：`Veyra/Persistence/AppModel.swift:903-915`。

**要求**：删除清单时对任务执行软删除并保留 `projectID`；清单本身进入垃圾桶（或至少可撤销）；恢复时同时恢复清单与任务。

---

### P0-3 Undo/Redo 未覆盖用户实际操作路径

**失败用例**（5 个）：

| 用例 | 失败断言 |
|---|---|
| `testMoveFromTheContextMenuIsUndoable` | `canUndo == false`（移动后） |
| `testDetailTitleEditIsUndoable` | `canUndo == false`（改标题后） |
| `testDetailPinEditIsUndoable` | `canUndo == false`（置顶后） |
| `testHoverSetDueIsUndoable` | `canUndo == false`（改期后） |
| `testBatchCompleteFromTheBatchBarIsASingleUndoStep` | 批量完成产生 2 条 undo；一次撤销只恢复 1 条 |

**复现（移动）**：

1. 新建任务 A。
2. 右键 → 移动到清单 Work。
3. 按 ⌘Z（或检查 `model.canUndo`）。

**实际**：移动不入栈，`canUndo == false`；即使接上 ⌘Z 也无法撤销。

**复现（批量完成）**：

1. 新建 A、B。
2. 多选 A、B → 批量完成。
3. 撤销一次。

**实际**：只恢复 A 或 B 中的一条；另一条仍为完成。`undoCount` 增量为 2，不是 1。

**根因**：

- `TaskActions.move` / `setDue` / `togglePin` 直接改 `@Model` 后 `save()`，没有调用 `registerTaskChange`。
- `TaskDetailView` 的标题、备注、优先级、日期、清单、置顶都是直接 binding + `touch()`；`touch` 只保存，不入栈。
- `TaskActions.complete` 循环调用 `toggleCompletion`，每个任务各注册一条 undo；`AppModel.bulkSetCompleted` 已经实现了单条批量 undo，但 UI 没有使用。

**代码位置**：

- `Veyra/DesignSystem/Components.swift:528-621`（`TaskActions`）
- `Veyra/Views/TaskDetailView.swift:34-329`（直接 mutation + `touch`）
- `Veyra/Views/TaskListView.swift:259`（批量完成调用 `TaskActions.complete`）

**要求**：所有用户可感知的编辑都走 `AppModel.updateTask` / `moveTask` / `setReminder` / `bulkSetCompleted` 等已注册 undo 的 API；`touch` 不应作为编辑入口。

---

### P0-4 Won't Do 不取消已排定的提醒

**失败用例**：`M13ProductAcceptanceTests.testWonDoCancelsThePendingReminder`

**复现**：

1. 新建任务，截止时间为 24 小时后，提醒 offset `[0]`。
2. 手动调用 `ReminderService.schedule(...)` 排定提醒。
3. `model.setWontDo(true, for: task)`。
4. 查询 `UNUserNotificationCenter.current().pendingNotificationRequests()`。

**实际**：仍存在 `task.<uuid>.0.r0` 的 pending request。

**期望**：Won't Do 任务不再有任何 pending reminder（REQ-TASK-007「不触发提醒」）。

**根因**：`setWontDo` 只改状态，没有调用 `ReminderService.cancel` / `cancelAll`。

**代码位置**：`Veyra/Persistence/AppModel.swift:606-614`。

---

### P0-5（P1）过滤器重命名可产生重复名称

**失败用例**：`M13FilterAcceptanceTests.testFilterRenameCannotCreateDuplicateNames`

**复现**：

1. 新建过滤器 `Alpha`、`Beta`。
2. 把 `Beta` 重命名为 `Alpha`。

**实际**：出现两个 `Alpha`（大小写不敏感比较）。

**期望**：重命名被拒绝或自动改名（REQ-FLT-002「命名非空、唯一」）。

**根因**：`updateFilter(_:name:rule:)` 只做 trim/非空校验，没有像 `addFilter` 一样做大小写不敏感重名检查。

**代码位置**：`Veyra/Persistence/AppModel.swift:845-858`。

---

### P0-6 新增字符串未进入 String Catalog（中英双语泄漏）

**失败用例**：`M13LocalizationAcceptanceTests.testCatalogShipsTheNewSharedKeysInBothLanguages`（15 个断言）

**缺失 key（en 与 zh-Hans 都没有）**：

| Key | 使用位置 | 可见性 |
|---|---|---|
| `calendar.empty.title` | `CalendarView` 议程空状态 | 可见 |
| `calendar.empty.subtitle` | `CalendarView` 议程空状态 | 可见 |
| `calendar.moreTasks.format` | `MonthDayCell` `+N` 的 accessibilityLabel | 辅助功能 |
| `task.batch.selected.format` | `TaskListView` 导航副标题「N 项已选」 | 可见 |
| `task.batch.delete.confirm.message` | 批量删除确认弹窗正文 | 可见 |

**复现**：

1. 切换到日历 → Agenda，且 14 天内无任务 → 空状态显示原始 key。
2. 多选 ≥2 条任务 → 顶部批量条副标题显示原始 key。
3. 多选删除 → 确认弹窗正文显示原始 key。

**实际**：`Bundle.main.localizedString(forKey:value:table:)` 返回 key 本身；中英文都显示 `calendar.empty.title` 这类原始字符串。

**期望**：`en` / `zh-Hans` 均有对应文案。

**根因**：这些 key 通过 `String(localized:)` 使用，但 `Localizable.xcstrings` 未收录；`VeyraL10n` 桥只覆盖 `VeyraL10n.text` 调用点，不覆盖 `String(localized:)`。

**补充**：`calendar.viewMode` 也不在 catalog 中，但该 Picker 使用 `.labelsHidden()`，仅 accessibility label 通过桥接解析，属于 P2。

---

## 6. 手工 UI 审计（Launch + 截图）

审计方式：从 `.build/DerivedData/Build/Products/Debug/Veyra.app` 启动 Debug 构建，先备份用户数据库，再用空库创建测试任务，最后恢复用户数据库。未修改用户数据。

### 6.1 通过项

| 检查项 | 结果 |
|---|---|
| Month / Week / 3-Day / Day / Agenda 五种模式切换 | ✅ 均可渲染，无崩溃 |
| 周视图/日视图/3 日视图当前时间红线 | ✅ 可见（红线位于当天列、当前小时） |
| 周视图/日视图今天列高亮、今天按钮禁用 | ✅ |
| 全天任务在周/3 日/日视图顶部 all-day 行 | ✅ |
| 任务 chip 使用清单颜色、点击可选中任务 | ✅ |
| 深色模式 + 简体中文 | ✅ 侧边栏、任务列表、日历、工具栏均为中文，深色可读 |
| 英文 + 浅色模式 | ✅ |
| 空状态、搜索框、排序菜单 | ✅ |
| 切换模式 / 选中任务 / 滚动时间网格 | ✅ 未崩溃 |

### 6.2 手工审计发现的缺陷（未写成自动化用例）

#### P1-7 日历时间格把 09:00 任务画在 08:00 行

**复现**：

1. 新建任务「Audit task today」，截止时间今天 09:00。
2. 打开日历 → Week / 3 Days / Day。
3. 观察任务 chip 所在行。

**实际**：chip 出现在 **8 AM** 行；Agenda 视图显示 9:00 AM；详情显示 9:00 AM。

**期望**：Week/Day/3-Day 中 chip 应出现在 9 AM 行。

**根因**：`CalendarView.eventsByHour` 对没有 `startDate` 的任务使用 `dueDate - 30 分钟` 作为起点，于是 09:00 → 08:30 → 落入 8 点桶。对「只有截止时间」的任务，应直接用 `dueDate` 的小时。

**代码位置**：`Veyra/Views/CalendarView.swift:390-401`。

#### P2-8 切换到 3 Days 后停在 12 AM，而不是工作时间

**复现**：Week → 3 Days。**实际**：滚动位置在 12 AM 顶部；`scrollToWorkHours` 未生效。**期望**：打开时定位到 8 AM。  
**根因**：`onChange(of: mode)` 触发时新视图尚未完成布局，`proxy.scrollTo("hour.8")` 落空；`.onAppear` 也可能早于布局。

#### P2-9 日历标题被截断

- Week：`22 – November 28, ...`
- 3 Days：`28 – November 30...`
- Day：`Saturday, Novemb...`

**期望**：完整可读的日期范围（可换行或缩小字号，不应以 `...` 截断）。

#### P2-10 月视图任务 chip 文本截断

- `Audit task to...`
- `Audit all-day tomo...`

**期望**：至少显示完整标题或提供 tooltip；当前 `CalendarChip` 只有 `lineLimit(1)` 且列宽较窄。

#### P1-11 月视图单击空白立即新建任务

**复现**：月视图单击任意空白日期格（包括日期数字）→ 立即弹出「New Task」浮层。

**期望**：单击选中日期，**双击**才新建（REQ-CAL-006 AC-2「双击月视图某天 → 全天任务」）。当前 `MonthDayCell` 对整个 cell 使用 `onTapGesture(perform: onCreate)`，容易误触创建任务。

**代码位置**：`Veyra/Views/CalendarView.swift:530-540`（`MonthDayCell` 的 `onTapGesture`）。

### 6.3 UI 自动化受阻项（需真人复测）

CUA 可以完成点击、输入、切换模式，但**无法稳定触发 hover 与右键菜单**（应用在部分操作后不是 frontmost；合成右键/悬停未产生 `onHover` / `contextMenu`）。因此以下项目**只做了代码审计，未做真人走查**，不作为失败结论：

- 任务行 hover 动作条（完成 / 今天 / 明天 / 移动 / 删除）是否在 120ms 后出现、移出 200ms 后消失。
- 右键菜单的完成/重开、今天/明天、移动、复制、置顶、删除是否全部可用。
- 多选 `⌘-click` / `⇧-click` / `⌘A` / `Esc` 与批量条按钮。
- 侧边栏右键重命名/改色/删除确认弹窗的视觉与焦点行为。

代码路径确认存在：`TaskRowView.quickActionBar`、`TaskRowMenu`、`TaskListView.handleRowClick` / `batchBar`、`SidebarView` 的 `contextMenu` 与 `RenameSheet` / `ColorPickerSheet`。建议 Coding 修复后由真人或 XCUITest 补测。

---

## 7. 通过项与回归基线

- **基线 214 个测试全部通过**：任务 CRUD、完成/重开、重复任务（日/周/月/年、月末、闰年、count/until、DST）、排序严格弱序、过滤器、标签同步、提醒、双语 catalog 现有 key、已完成列表等均无回归。
- **本轮 47 个验收用例中 37 个通过**，包括：
  - 19 个实体跨进程持久化、schema v2、软删字段。
  - 软删除/恢复/永久删除/清空垃圾桶（领域 API）。
  - Undo 栈 50 步、create/update/move/complete/reopen/delete/restore/bulk 的领域撤销。
  - Filter AST 的 AND/OR/NOT、全部字段、非法规则、JSON 往返、FilterItem CRUD、预览计数、悬空引用。
  - 多提醒：每 offset 一条、全天 09:00、过去 offset 跳过、重排替换、cancel-all、完成/软删取消。
  - 5 种日历模式的可测试部分（模式顺序、dayCount、标题不泄漏 raw key）。
  - Won't Do 从普通列表隐藏、进入 Completed、可重开、不生成下一次。
- **没有修改 `Veyra/` 源码、现有测试、`project.yml` 或其他文档**；只新增 `VeyraTests/Acceptance/M13/` 与本报告。`project.pbxproj` 由 `make generate` 重新生成以纳入新测试文件。

---

## 8. 剩余 P1/P2 缺口（不阻塞本轮 REJECT，但需排期）

| ID | 缺口 | 优先级 | 说明 |
|---|---|---|---|
| P1-5 | 过滤器重命名可重名 | P1 | `updateFilter` 缺重名校验 |
| P1-7 | 日历 09:00 任务画在 08:00 行 | P1 | `eventsByHour` 的 `-30min` 逻辑 |
| P1-11 | 月视图单击空白即新建 | P1 | 应改为双击 |
| P2-8 | 3 Days 切换后停在 12 AM | P2 | `scrollToWorkHours` 时机 |
| P2-9 | 日历标题截断 | P2 | Week/3-Day/Day 标题 |
| P2-10 | 月视图任务 chip 截断 | P2 | `CalendarChip` 列宽/行数 |
| P2-12 | `calendar.viewMode` 未入 catalog | P2 | 仅 accessibility label，桥接已解析 |
| P2-13 | `TaskActions.duplicate` 未复制 `sectionID` / `endDate` / `kind` / `reminderOffsets` | P2 | REQ-TASK-009 AC-2 未要求全部字段，但语义上应复制 |
| P2-14 | `deleteSection` / `deleteFilter` 物理删除 | P2 | 实体有 `deletedAt`，但未软删 |
| P2-15 | `deleteProject` / `deleteTag` / `deleteSection` / `deleteFilter` 不入 Undo | P1 | REQ-TASK-013「任何破坏性操作都可撤销」 |
| P2-16 | `TaskItem.endDate` 未带入下一次重复实例 | P2 | 跨天任务重复后丢失时长 |
| P2-17 | 日历年视图 / 多周视图未实现 | P0（V1.0） | Sprint M1.3-A 非目标，但 REQ-CAL-001 AC-1 仍缺 2 种 |
| P2-18 | 无垃圾桶 UI、无 Won't Do UI、⌘Z 未接线 | P0（V1.0） | Sprint 允许 UI 后置；V1.0 前必须补齐 |
| P2-19 | 日历任务 chip 无右键菜单 | P0（V1.0） | REQ-CAL-005 要求打开/完成/改期/删除/复制链接 |
| P2-20 | 日历不支持拖拽排期 | P0（V1.0） | REQ-CAL-002，Sprint 非目标 |

---

## 9. 复测门槛（给 Coding）

1. 修复 P0-1：所有用户删除入口改走 `softDeleteTask` / `bulkSoftDelete`；删除确认文案改为「移入垃圾桶」；旧硬删除测试同步更新。
2. 修复 P0-2：删除清单时任务软删除并保留 `projectID`；清单可恢复或至少可撤销。
3. 修复 P0-3：`TaskActions` 与 `TaskDetailView` 全部改用已注册 undo 的 `AppModel` API；批量完成改用 `bulkSetCompleted`，一次撤销恢复全部。
4. 修复 P0-4：`setWontDo(true)` 调用 `ReminderService.cancelAll(taskID:)`；`syncReminders` 跳过 Won't Do。
5. 修复 P0-5：`updateFilter` 增加大小写不敏感重名拒绝。
6. 修复 P0-6：把 5 个缺失 key 加入 `Localizable.xcstrings`（en + zh-Hans），或改走 `VeyraL10n` 桥。
7. 修复 P1-7：`eventsByHour` 对无 `startDate` 的任务直接用 `dueDate` 小时。
8. 修复 P1-11：月视图单击选中、双击新建。
9. 修复 P2-8/9/10：3 Days 滚动到 8 AM、标题不截断、chip 可读。
10. 重新执行 `make generate` + `xcodebuild test`，要求 **261 tests, 0 failures**，且不得删改本轮 `VeyraTests/Acceptance/M13/` 用例。
11. 由真人或 XCUITest 补测 hover / 右键 / 多选 / 侧边栏弹窗。

---

## 10. 验收签署

| 角色 | 结论 |
|---|---|
| Testing / Acceptance | **REJECT（打回）** |
| 阻塞原因 | P0-1、P0-2、P0-3、P0-4、P0-6；另有 P1-7、P1-11 与多个 P2 |
| 允许合并 | **否** |
| 下一步 | Coding 修复 → 重新提交 PR → Testing 复测 |

---

## 11. 第 2 轮复测（2026-11-28）

### 11.1 复测范围

- 被测代码：Coding 在 `7937569` 基础上的修复（工作区未提交，待 Coding 提交 PR）。
- 测试代码：保留第 1 轮 `VeyraTests/Acceptance/M13/` 的 47 个用例，未删改；仅按新需求更新 1 个 M1.2 旧用例（见 §11.3）。
- 复测目标：**285 tests, 0 failures**，且 M1.3-A 范围内无 P0 阻塞。

### 11.2 测试结果

```bash
cd /Users/zhc/Desktop/Veyra
make generate
xcodebuild -project Veyra.xcodeproj -scheme Veyra \
  -configuration Debug -derivedDataPath .build/DerivedData test
```

```text
Executed 285 tests, with 0 failures (0 unexpected) in 6.801 (6.866) seconds
** TEST SUCCEEDED **
```

| 项 | 结果 |
|---|---|
| 总用例 | **285** |
| 失败 | **0** |
| 第 1 轮 10 个失败用例 | **全部转绿** |
| 基线 214 个测试 | 全部通过，无回归 |
| 构建警告/错误 | 无 error |

### 11.3 旧用例更新

`VeyraTests/Acceptance/ProjectTagAcceptanceTests.swift` 中：

- 删除：`testDeletingProjectDetachesTasksWithoutDeletingThem`（断言旧语义：任务回落收件箱、`projectID == nil`）。
- 新增：`testDeletingProjectMovesItsTasksToTrash`（M13 REQ-TASK-008：任务进入垃圾桶、保留 `projectID`、从普通列表消失）。

该用例已通过。未修改 `VeyraTests/Acceptance/M13/` 的 47 个验收用例，也未修改 `Veyra/` 源码。

### 11.4 已修复项确认

| 编号 | 缺陷 | 修复确认 |
|---|---|---|
| P0-1 | 删除任务硬删除 | `ContentView` 删除确认改走 `softDeleteTask`；`TaskListView.batchDelete` 改走 `TaskActions.delete` → `bulkSoftDelete`；`testUserDeleteMovesTaskToTrashAndCanBeRestored` 通过 |
| P0-2 | 删除清单剥离任务归属 | `deleteProject` 改为任务软删除并保留 `projectID`；`testDeletingAProjectMovesItsTasksToTrashAndKeepsOwnership` 通过 |
| P0-3 | Undo 未覆盖 UI 路径 | `TaskActions.setDue/togglePin/move/complete` 改走 `AppModel.updateTask` / `moveTask` / `bulkMove` / `bulkSetCompleted`；`UndoStack` 支持 coalescing；`testMoveFromTheContextMenuIsUndoable`、`testDetailTitleEditIsUndoable`、`testDetailPinEditIsUndoable`、`testHoverSetDueIsUndoable`、`testBatchCompleteFromTheBatchBarIsASingleUndoStep` 全部通过 |
| P0-4 | Won't Do 不取消提醒 | `setWontDo(true)` 调用 `ReminderService.cancel`；`testWonDoCancelsThePendingReminder` 通过 |
| P0-5 | 过滤器重命名可重名 | `updateFilter` 增加重名校验；`testFilterRenameCannotCreateDuplicateNames` 通过 |
| P0-6 | 5 个新 key 未入 catalog | `calendar.empty.title`、`calendar.empty.subtitle`、`calendar.moreTasks.format`、`task.batch.selected.format`、`task.batch.delete.confirm.message` 均已有 en + zh-Hans；`calendar.viewMode` 也已补齐；`testCatalogShipsTheNewSharedKeysInBothLanguages` 通过 |
| P1-7 | 09:00 任务画在 08:00 行 | `eventsByHour` / `ownedEvents` 改为无 `startDate` 时直接用 `dueDate` 小时；手工验证 Week 视图 chip 位于 9 AM 行 |
| P1-11 | 月视图单击即新建 | `MonthDayCell` 改为 `onTapGesture(count: 2)`；手工验证单击不再新建，双击打开 New Task 并预填日期 |
| P2-8 | 3 Days 停在 12 AM | `scrollToWorkHours` 改为 `DispatchQueue.main.async` 后滚动；代码确认，未做真人截图复测（P2，不阻塞） |

### 11.5 `ProjectTagAcceptanceTests` 254 秒问题排查

- 第 1 轮某次运行中该 suite 报告约 254 秒。
- 本轮完整套件中该 suite 实际耗时 **0.034 秒**（5 个用例）。
- 单独运行：

```bash
xcodebuild ... test -only-testing:VeyraTests/ProjectTagAcceptanceTests
# Executed 5 tests, with 0 failures in 0.031 seconds
```

- 未复现通知权限弹窗、死锁或 async 等待；该 suite 本身不调用 `UNUserNotificationCenter`。
- 结论：**一次性环境问题**（测试宿主启动/通知权限弹窗/前次残留进程），不是产品缺陷，不记 P1。建议 CI 中固定 `-derivedDataPath` 并清理残留 `Veyra` 进程。

### 11.6 UI 复测（手工）

审计方式同第 1 轮：备份用户数据库 → 空库启动 Debug 构建 → 验证 → 恢复用户数据库。用户 5 条任务已恢复，应用已重新启动。

| 检查项 | 结果 |
|---|---|
| 侧边栏出现 `Trash` 入口，点击进入垃圾桶视图 | ✅ |
| 垃圾桶空状态「Trash is empty / Deleted tasks stay here for 30 days.」 | ✅ |
| 删除确认改为「Move to Trash」 | ✅ |
| Edit 菜单出现 `Undo Add task` / `Redo Add task` | ✅ |
| `⌘Z` 撤销创建、`⌘⇧Z` 重做恢复 | ✅ |
| Week 视图 09:00 任务位于 **9 AM** 行 | ✅（第 1 轮在 8 AM 行，已修复） |
| 月视图单击空白不再新建；双击 Nov 29 打开 New Task，All-day 勾选、日期 2026/11/29 | ✅ |
| 5 个 localization key 中英均存在 | ✅ |
| 深色模式 / 中文 | 沿用第 1 轮验证，未回归 |

**仍存在的 P2（不阻塞合并）**：

- Week / 3 Days / Day 标题仍会截断为 `22 – November 28, 2...`（`minimumScaleFactor` 已调低但仍不足）。
- 月视图任务 chip 仍可能截断为 `· N...` / `Audit task to...`（列宽不足，`CalendarChip` 仅 1 行）。
- 这两项是第 1 轮 P2-9 / P2-10 的遗留，不影响功能正确性；建议在 M1.4 视觉打磨中处理。

### 11.7 第 2 轮结论

| 角色 | 结论 |
|---|---|
| Testing / Acceptance | **PASS（允许合并）** |
| 依据 | **285 tests, 0 failures**；M1.3-A 范围内 P0 已清零；P1-7 / P1-11 已手工确认；5 个 localization key 已补齐 |
| 允许合并 | **是** |
| 遗留 | P2-9 标题截断、P2-10 月视图 chip 截断；V1.0 后续 P0（年视图/多周视图、Won't Do UI、日历条目右键菜单、拖拽排期）按里程碑排期，不阻塞 M1.3-A 合并 |

> 说明：这里的 PASS 是 **M1.3-A PR 的验收结论**，不是 V1.0 整体完成声明。`GAP_ANALYSIS.md` / `REQUIREMENTS_V1.md` 中仍属于后续里程碑的 P0 项，继续由 PM 排期跟踪。
