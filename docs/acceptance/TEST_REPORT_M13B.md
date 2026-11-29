# Veyra M1.3-B 验收报告（Testing）

| 项目 | 内容 |
|---|---|
| 报告版本 | 2.0（第 1 轮 + 第 2 轮复测） |
| 日期 | 2026-11-28 |
| 被测提交 | `0ca97b9` → 第 2 轮 `c08f93a`（`feature/m1.3-b-filters-calendar`） |
| 验收角色 | Testing / Acceptance（独立于 Coding） |
| 结论 | 第 1 轮 **REJECT** → 第 2 轮 **PASS（允许合并）** |
| 基线测试 | 第 1 轮 409/0 → 第 2 轮 **507 tests, 0 failures** |
| 本轮新增验收 | 第 1 轮 44 tests + 第 2 轮 Coding 回归用例 |
| 全量测试 | 第 2 轮 **507 tests, 0 failures** |
| UI/UX 门禁 | 第 1 轮 Major × 5 → 第 2 轮 **Minor only → PASS**（见 `docs/acceptance/UIUX_COMPARISON_M13B.md`） |

---

## 1. 结论摘要

M1.3-B 的**代码功能**完成度较高：

- 过滤器编辑器状态机、实时预览、保存/编辑/删除、侧边栏选择与计数均可用。
- Won't Do 的标记、重开、完成列表展示、提醒取消（标记时）均可用。
- 年视图 / 多周视图、日期范围计算、拖拽改期数学均有测试覆盖。
- TaskTag join、RepeatException exdate/override/split、垃圾桶 30 天自动清理、ProjectGroup 分配、saved filter 选择均有测试覆盖。
- 基线 409 个测试全部通过，无回归。

但**不能合并**，原因有三类：

1. **UI/UX 硬门禁未通过**：与 TickTick 只读对比发现 5 项 Major（侧边栏 IA、看板/列表、日历布局、Won't Do 入口、过滤器/标签顺序）。
2. **2 个 P0 代码缺陷**：
   - 启动/刷新时 Won't Do 任务仍可能被重新排定提醒。
   - 日历 `taskIndex` 直接遍历 `model.tasks`，垃圾桶任务仍会出现在日历中。
3. **1 个本地化覆盖缺口**：6 个日历模式/周数 key 只走 `VeyraL10n` 桥，未进入 `Localizable.xcstrings`，导致 12 个断言失败。

---

## 2. 环境与命令

| 项 | 值 |
|---|---|
| macOS | 27.2.1 (26B131) |
| Xcode | 27.2 (27B52) |
| Swift | 6.0 |
| 工作目录 | `/Users/zhc/Desktop/Veyra` |
| 分支 | `feature/m1.3-b-filters-calendar` |
| 提交 | `0ca97b9` |
| TickTick | `/Applications/TickTick.app`，只读走查，中文界面 |

执行命令：

```bash
cd /Users/zhc/Desktop/Veyra
make generate
xcodebuild -project Veyra.xcodeproj -scheme Veyra \
  -configuration Debug -derivedDataPath .build/DerivedData test
```

结果：

```text
Executed 453 tests, with 12 failures (0 unexpected) in 12.476 seconds
** TEST FAILED **
```

基线复核（未加本轮用例）：

```text
Executed 409 tests, with 0 failures
** TEST SUCCEEDED **
```

---

## 3. 本轮新增验收用例

目录：`VeyraTests/Acceptance/M13B/`

| 文件 | 用例数 | 覆盖 |
|---|---:|---|
| `M13BFilterEditorAcceptanceTests.swift` | 13 | 保存门禁、AND/OR、字段切换、锁定规则、损坏规则、保存/编辑/删除、实时预览、侧边栏计数 |
| `M13BWontDoAcceptanceTests.swift` | 5 | 标记/重开、普通列表隐藏、完成列表展示与排序、不生成下一次 |
| `M13BCalendarAcceptanceTests.swift` | 11 | 7 种模式、年/多周范围、导航、今天、拖拽改期数学（日/小时/全天/跨月） |
| `M13BDataEngineAcceptanceTests.swift` | 10 | TaskTag join、标签删除撤销、RepeatException exdate/override/split、垃圾桶清理、ProjectGroup、saved filter |
| `M13BLocalizationAcceptanceTests.swift` | 5 | 日历模式标题、过滤器/Won't Do key、日历 key catalog 覆盖、英文泄漏 |
| **合计** | **44** | 43 通过，1 个用例 12 个断言失败 |

---

## 4. P0 覆盖清单（对齐 `REQUIREMENTS_V1.md` / `SPRINT_M13B.md`）

| 需求 / Sprint 项 | 结果 | 证据 / 说明 |
|---|---|---|
| **C1 过滤器编辑器**：名称、All/Any、条件行、增删、实时预览、校验、保存/编辑/删除 | ✅ 通过 | 13 个用例全绿；`FilterEditorState` + `FilterEditorView` |
| **C2 侧边栏过滤器**：列表、计数、添加、选择、右键编辑/重命名/删除 | ✅ 通过 | `SidebarView` + `FilterSelectionIntegrationTests`；saved filter 选择与计数通过 |
| **C3 Won't Do UI**：右键/hover、完成列表 Reopen、提醒取消 | ⚠️ 部分通过 | 标记/重开/完成列表通过；**启动/刷新仍可能重新排定提醒（P0）** |
| **C4 本地化**：新字符串 en + zh-Hans | ❌ **失败** | 6 个日历 key 未入 catalog；12 个断言失败 |
| **D1 年视图**：12 mini-month、任务点、点击月份进入月视图 | ✅ 通过 | `CalendarLayout.yearMonths` + UI 截图 |
| **D1 多周视图**：2–4 周、默认 2、任务 chip、当前时间线 | ✅ 通过 | `multiWeekDays` + UI 截图 |
| **D1 拖拽改期**：拖到另一天、更新 dueDate、视觉反馈、一次 ⌘Z | ✅ 通过 | `CalendarLayout.reschedule` 11 个用例；`applyReschedule` 走 `updateTask` |
| **D1 导航**：前后/今天/键盘 | ✅ 通过 | `shiftedAnchor` / `containsToday` 测试 |
| **D2 TaskTag join**：taskID + tagName、唯一 pair、与 tags 同步、迁移 | ✅ 通过 | 10 个数据用例；标签删除撤销后 join 行恢复 |
| **D2 RepeatException**：exdate/override/split、查询尊重例外 | ✅ 通过 | `RepeatExceptionM13BTests` + 本轮验收 |
| **D2 垃圾桶自动清理**：`purgeTrash(olderThan:)`、默认 30 天、启动调用 | ✅ 通过 | `TrashAutoCleanM13BTests` + 本轮验收 |
| **D2 ProjectGroup**：`groupID`、move/ungrouped/projects(in:) | ✅ 通过 | `ProjectGroupM13BTests` + 本轮验收 |
| **D2 过滤器选择**：`SidebarSelection.filter`、`TaskFilter.savedFilter`、`currentFilter` | ✅ 通过 | `FilterSelectionM13BTests` + 本轮验收 |
| **REQ-FLT-002 条件构建器** | ⚠️ 部分通过 | 平铺 AND/OR 可用；**NOT/嵌套不能新建**（引擎支持，UI 只读保留） |
| **REQ-FLT-003 失效引用** | ⚠️ 部分通过 | 损坏规则降级空列表；失效清单/标签返回空；**侧边栏无警告角标** |
| **REQ-TASK-007 Won't Do** | ❌ **P0** | 无独立「已放弃」入口；启动提醒未排除 |
| **REQ-CAL-001 七种视图** | ✅ 通过 | `pickerCases` 含 7 种；年/多周已实现 |
| **REQ-CAL-002 拖拽排期** | ✅ 通过 | 日/小时/全天/跨月数学通过；UI drop target 已接 |
| **REQ-UX-003 中英双语** | ❌ **失败** | 6 个日历 key 仅桥接，未入 catalog |
| **UI/UX 硬门禁** | ❌ **REJECT** | 5 项 Major，见 §6 |

---

## 5. 失败详情与精确复现

### 5.1 本地化：6 个日历 key 未进入 String Catalog（12 个断言）

**失败用例**：`M13BLocalizationAcceptanceTests.testCalendarModeAndWeekCountKeysExistInBothLanguages`

**缺失 key（en 与 zh-Hans 都没有）**：

| Key | 用途 |
|---|---|
| `calendar.mode.year` | 年视图标题 |
| `calendar.mode.multiWeek` | 多周视图标题 |
| `calendar.weeks` | 多周周数选择器标签 |
| `calendar.weeks.2` | 2 周 |
| `calendar.weeks.3` | 3 周 |
| `calendar.weeks.4` | 4 周 |

**复现**：

```swift
let en = try table("en")
let zh = try table("zh-Hans")
XCTAssertNotNil(en["calendar.mode.year"]) // nil
XCTAssertNotNil(zh["calendar.mode.year"]) // nil
```

**实际**：这些 key 通过 `VeyraL10n.text(...)` 桥接显示，界面文案是中文/英文可读的；但 `Localizable.xcstrings` 没有 en/zh-Hans 条目，违反 DESIGN「String Catalog 100% 覆盖」规则。

**期望**：6 个 key 均有 en + zh-Hans 条目；或删除桥接、全部走 catalog。

**严重度**：P2（可见文案正确，但 catalog 覆盖不完整；若按双语硬门槛可升级为 P1）。

---

### 5.2 P0：启动/刷新时 Won't Do 任务仍会被排定提醒

**代码位置**：

- `Veyra/Persistence/AppModel.swift`：`scheduleReminderIfNeeded(for:)` 与 `scheduleReminder(for:)` 只判断 `!task.isCompleted`，没有判断 `task.status != .wontDo`。
- `syncReminders()` 遍历 `activeTasks`，其中包含 Won't Do 任务。

**复现**：

1. 新建任务，截止时间为未来 24 小时，提醒 offset `[0]`。
2. `model.setWontDo(true, for: task)`。
3. 重启应用（或调用 `model.syncReminders()`）。
4. 查询 `UNUserNotificationCenter.current().pendingNotificationRequests()`。

**实际**：Won't Do 任务重新获得 `task.<uuid>.0.r0` pending request。

**期望**：Won't Do 任务永远不应有 pending reminder（REQ-TASK-007「不触发提醒」）。

**证据**：本轮曾加入 `testSchedulingIgnoresAWontDoTask`，单独运行 31 秒后失败：

```text
XCTAssertTrue failed - REQ-TASK-007: a Won't Do task must not get a reminder on launch/refresh
```

为避免测试宿主被通知权限弹窗卡住，该用例未保留在最终套件中；缺陷仍以代码审计 + 隔离运行结果记录。

**修复建议**：`scheduleReminderIfNeeded` / `scheduleReminder` 增加 `task.status != .wontDo` 守卫；`syncReminders` 跳过 Won't Do；`setWontDo(true)` 已有的 cancel 逻辑保留。

---

### 5.3 P0：垃圾桶任务仍出现在日历中

**代码位置**：`Veyra/Views/CalendarView.swift` 的 `taskIndex`：

```swift
for task in model.tasks {
    if task.isCompleted && !model.showCompleted { continue }
    ...
}
```

`model.tasks` 包含软删除任务；`taskIndex` 没有过滤 `isTrashed`，也没有过滤 `status == .wontDo`。

**复现**：

1. 新建任务「Deleted task」，设置今天 09:00。
2. 右键删除 → 移入垃圾桶。
3. 打开日历月/周/3日/日/年/多周视图。

**实际**：任务 chip 仍出现在日历中（`taskIndex` 直接遍历 `model.tasks`）。

**期望**：垃圾桶任务不出现在任何普通视图（REQ-TASK-008 / REQ-DAT-002）；Won't Do 也不应出现在日历。

**修复建议**：`taskIndex` 改用 `model.activeTasks`，并增加 `task.status != .wontDo` 过滤。

**严重度**：P0（删除后仍可见，违反软删除语义）。

---

### 5.4 P1/P2：过滤器编辑器不能新建 NOT / 嵌套条件

**现状**：`FilterEditorState` 只支持平铺 AND/OR；`.not` 与嵌套规则在编辑已有过滤器时以 `lockedRule` 只读保留，无法新建。

**影响**：REQ-FLT-002 AC-2 的 NOT 语义在引擎层正确，但 UI 无法创建；REQ-FLT-002「嵌套最多 3 层」未实现。

**建议**：M1.4 增加条件组/NOT 行；或在 PRD 中明确 M1.0 只支持平铺条件。

---

### 5.5 P2：`CalendarMode.allCases` 仍只返回 5 种模式

**现状**：

```swift
static var allCases: [CalendarMode] { [.month, .week, .threeDay, .day, .agenda] }
static let pickerCases: [CalendarMode] = [.year, .month, .week, .multiWeek, .threeDay, .day, .agenda]
```

UI 使用 `pickerCases`，所以 7 种模式可见；但 `allCases` 语义不一致，未来任何 `ForEach(CalendarMode.allCases)` 都会漏掉年/多周。

**建议**：M1.3-B 已结束，把 `allCases` 恢复为完整 7 种，并更新旧的 M13 验收用例（本轮未改旧测试，遵守规则）。

---

## 6. UI/UX 对比摘要（硬门禁）

完整报告：[`docs/acceptance/UIUX_COMPARISON_M13B.md`](UIUX_COMPARISON_M13B.md)

| 严重度 | 数量 | 项目 |
|---|---:|---|
| Blocker | 0 | — |
| **Major** | **5** | 侧边栏 IA、任务列表/看板、日历布局、Won't Do 入口/完成列表、过滤器/标签顺序 |
| Minor | 8 | 密度、悬停/选中形态、垃圾桶位置、双语、键盘路径等 |
| 待复测 | 4 | TickTick 任务详情、过滤器编辑器、日历全部模式、深色模式 |

**门禁结论**：任何 Major → REJECT。本轮 **REJECT**。

**对比限制**：

- TickTick 过滤器是高级会员功能，本机未订阅，无法在不创建数据的前提下打开编辑器；仅比较了侧边栏入口与空状态。
- TickTick 日历视图切换控件为自定义 popup，CUA 无法稳定激活；已确认其主结构为「迷你月 + 清单侧栏 + 日程」，未逐一截图年/多周。
- TickTick 任务详情未打开，避免误触完成/删除；建议下一轮用测试账号/VM 补齐。
- 所有 TickTick 操作均为只读；未修改任何任务、清单、标签、过滤器或设置。Veyra 审计使用临时空库，用户 5 条任务已备份并恢复。

---

## 7. 通过项与回归基线

- **基线 409 个测试全部通过**：任务 CRUD、重复、提醒、排序、过滤器、标签、Undo、Trash、年/多周、数据引擎等无回归。
- **本轮 44 个新增验收用例中 43 个通过**，包括：
  - 过滤器编辑器保存门禁、AND/OR、字段切换、锁定/损坏规则、保存/编辑/删除、实时预览、侧边栏计数。
  - Won't Do 标记/重开、普通列表隐藏、完成列表展示与排序、不生成下一次。
  - 年/多周范围、7 种模式、导航、今天、拖拽改期数学（日/小时/全天/跨月）。
  - TaskTag join、标签删除撤销、RepeatException exdate/override/split、垃圾桶 30 天清理、ProjectGroup、saved filter。
  - 过滤器/Won't Do 本地化 key 的中英存在性与英文泄漏检查。
- **未修改 `Veyra/` 源码、现有测试、`project.yml` 或其他文档**；只新增 `VeyraTests/Acceptance/M13B/`、本报告与 `UIUX_COMPARISON_M13B.md`。`project.pbxproj` 由 `make generate` 重新生成以纳入新测试文件。

---

## 8. 剩余 P1/P2 缺口

| ID | 缺口 | 优先级 | 说明 |
|---|---|---|---|
| P0-1 | Won't Do 启动提醒 | P0 | `scheduleReminder` 缺 `status != .wontDo` 守卫 |
| P0-2 | 垃圾桶任务出现在日历 | P0 | `CalendarView.taskIndex` 未过滤 `isTrashed` |
| P0-3 | 侧边栏缺少「已放弃」入口 | P0（UI 门禁） | Won't Do 混在「已完成」 |
| P1-4 | 过滤器不能新建 NOT/嵌套 | P1 | REQ-FLT-002 AC-2 / 嵌套 3 层 |
| P1-5 | 日历标题/chip 截断 | P2 | Week/3-Day/Day 标题、月视图 chip |
| P1-6 | `CalendarMode.allCases` 只 5 种 | P2 | UI 用 `pickerCases`，语义不一致 |
| P1-7 | 日历任务 chip 无右键菜单 | P0（V1.0） | REQ-CAL-005，非 M1.3-B 范围 |
| P1-8 | 看板视图缺失 | P0（V1.0） | REQ-VIEW-003，UI 门禁 Major |
| P1-9 | 侧边栏缺「明天/摘要/已归档」 | P0（V1.0） | UI 门禁 Major |
| P2-10 | 6 个日历 key 未入 catalog | P2 | 本轮 12 个断言失败 |
| P2-11 | TickTick 详情/过滤器编辑器未对比 | 待复测 | 只读/Premium 限制 |

---

## 9. 复测门槛（给 Coding）

1. 修复 P0-1：`scheduleReminderIfNeeded` / `scheduleReminder` / `syncReminders` 跳过 Won't Do。
2. 修复 P0-2：`CalendarView.taskIndex` 使用 `activeTasks` 并排除 Won't Do。
3. 修复 P0-3：侧边栏增加独立「已放弃」入口，完成列表将 Won't Do 分组或分离。
4. 补齐 6 个日历 key 的 en + zh-Hans catalog 条目（P2-10）。
5. 处理 UI/UX Major：看板视图、侧边栏 IA（明天/摘要/已归档）、日历布局对齐或在 PRD 中明确记录差异。
6. 重新执行 `make generate` + `xcodebuild test`，目标 **453 tests, 0 failures**（在补齐 catalog 后）；不得删改本轮 `VeyraTests/Acceptance/M13B/` 用例。
7. 由真人/XCUITest 补测 TickTick 任务详情、过滤器编辑器、日历全部模式、深色模式。

---

## 10. 验收签署

| 角色 | 结论 |
|---|---|
| Testing / Acceptance | **REJECT（打回）** |
| 阻塞原因 | UI/UX Major × 5；P0 × 3；本地化 12 个断言失败 |
| 允许合并 | **否** |
| 下一步 | Coding 修复 → 重新提交 PR → Testing 复测（含 TickTick 只读对比） |

---

## 11. 第 2 轮复测（2026-11-28，commit `c08f93a`）

### 11.1 复测范围

- 被测代码：`c08f93a`（`feature/m1.3-b-filters-calendar`）。
- 测试代码：保留第 1 轮 `VeyraTests/Acceptance/M13B/` 的 44 个用例；Coding 另增 `WontDoReminderM13BTests`、`NewFiltersAndSelectionsM13BTests`、`SidebarArchivingTests` 等回归用例。
- 复测目标：**507 tests, 0 failures**，且上一轮 5 项 UI/UX Major 全部修复。

### 11.2 测试结果

```bash
cd /Users/zhc/Desktop/Veyra
make generate
xcodebuild -project Veyra.xcodeproj -scheme Veyra \
  -configuration Debug -derivedDataPath .build/DerivedData test
```

```text
Executed 507 tests, with 0 failures (0 unexpected) in 8.621 seconds
** TEST SUCCEEDED **
```

| 项 | 结果 |
|---|---|
| 总用例 | **507** |
| 失败 | **0** |
| 第 1 轮 12 个本地化断言 | **全部转绿** |
| 第 1 轮 P0（Won't Do 提醒、日历垃圾桶任务） | **已修复** |
| 基线 409 个测试 | 全部通过，无回归 |

### 11.3 上一轮问题修复确认

| 编号 | 上一轮问题 | 第 2 轮确认 |
|---|---|---|
| P0-1 | Won't Do 启动/刷新仍可能排定提醒 | ✅ `canScheduleReminders(for:)` 统一门禁；`scheduleReminderIfNeeded` / `scheduleReminder` / `syncReminders` 全部走该门禁；`WontDoReminderM13BTests` 12 个用例通过（含 async race、旧 occurrence、reopen） |
| P0-2 | 垃圾桶任务出现在日历 | ✅ `CalendarView.taskIndex` 改用 `model.activeTasks`；`isVisible` 排除 `isTrashed` 与 `status == .wontDo`；`CalendarLayoutTests.testTrashedTasksAreHiddenFromTheCalendar` / `testWontDoTasksAreHiddenFromTheCalendar` 通过 |
| P0-3 | 侧边栏缺少「已放弃」入口 | ✅ 底部终态现为「已完成 / 已放弃 / 垃圾桶」；`wontDoCount` 独立；`NewFiltersAndSelectionsM13BTests` 通过 |
| P2-10 | 6 个日历 key 未入 catalog | ✅ `calendar.mode.year`、`calendar.mode.multiWeek`、`calendar.weeks`、`.2/.3/.4` 均有 en + zh-Hans；本地化用例全绿 |
| Major-1 | 侧边栏 IA 缺少导轨/明天/摘要/已归档 | ✅ 已增加 `SidebarRailView`、明天、摘要、已归档清单；过滤器移到标签之前 |
| Major-2 | 看板视图缺失 | ✅ `BoardView` 已实现：列、卡片、添加列、重命名/删除列、拖拽移动；`分栏视图` 切换可用 |
| Major-3 | 日历非三栏 | ✅ `CalendarSidebar` 已实现：迷你月 + 清单勾选（全部/收件箱）+ 主日程；窄宽度自动折叠 |
| Major-4 | Won't Do 混在已完成 | ✅ 独立「已放弃」入口与计数；`TaskFilter.wontDo` 只匹配 abandoned |
| Major-5 | 过滤器/标签顺序相反 | ✅ 顺序改为 清单 → 过滤器 → 标签 → 已完成/已放弃/垃圾桶 |

### 11.4 UI/UX 第 2 轮对比摘要

完整报告：[`docs/acceptance/UIUX_COMPARISON_M13B.md`](UIUX_COMPARISON_M13B.md) §5。

| 严重度 | 数量 | 说明 |
|---|---:|---|
| **Blocker** | 0 | — |
| **Major** | **0** | 上一轮 5 项 Major 全部修复 |
| **Minor** | 8 | 导轨后续模块、智能清单措辞、看板卡片摘要/添加流程、日历措辞/间距、过滤器编辑器对比限制、深色模式/键盘路径待复测 |
| **待复测** | 3 | TickTick 任务详情、过滤器编辑器（Premium）、深色模式 |

**结论：PASS（允许合并）**。第 2 轮只剩余 Minor 与待复测项，没有 Blocker/Major。

### 11.5 剩余 P1/P2

| ID | 缺口 | 优先级 | 说明 |
|---|---|---|---|
| P1-4 | 过滤器不能新建 NOT/嵌套条件 | P1 | REQ-FLT-002 AC-2 的 NOT 仅引擎支持；编辑已有嵌套规则时只读保留 |
| P1-5 | 日历标题/chip 截断 | P2 | Week/3-Day/Day 标题、月视图 chip |
| P1-6 | `CalendarMode.allCases` 仍只 5 种 | P2 | UI 用 `pickerCases`，语义不一致；建议下一轮统一 |
| P1-7 | 日历任务 chip 无右键菜单 | P0（V1.0） | REQ-CAL-005，非 M1.3-B 范围 |
| P1-8 | 四象限/习惯/专注/摘要模块 | P1/P2（V1.0） | TickTick 导轨有这些模块；按里程碑排期 |
| P1-9 | 看板卡片备注摘要较弱 | P2 | TickTick 卡片显示备注摘要；Veyra 卡片主要显示标题 |
| P2-11 | TickTick 详情/过滤器编辑器未对比 | 待复测 | 只读/Premium 限制 |

### 11.6 第 2 轮结论

| 角色 | 结论 |
|---|---|
| Testing / Acceptance | **PASS（允许合并）** |
| 依据 | **507 tests, 0 failures**；上一轮 5 项 UI/UX Major 全部修复；仅剩余 Minor 与待复测项 |
| 允许合并 | **是** |
| 遗留 | P1/P2 见 §11.5；不阻塞 M1.3-B 合并 |

> 说明：PASS 是 **M1.3-B PR 的验收结论**，不是 V1.0 整体完成声明。四象限/习惯/专注/摘要、日历条目右键菜单、过滤器 NOT/嵌套编辑等继续由 PM 排期。
