# Veyra M1.7-A 验收报告（设置窗口九分页）

> 角色：Testing / Acceptance（独立于 Coding）
> 被测对象：commit **`060d657`**（分支 `feature/m1.7-settings`）
> 验收依据：`docs/REQUIREMENTS_V1.md` §3.10 REQ-SET-001…005、`docs/M17_SETTINGS.md`、`docs/UIUX_SIMILARITY_RUBRIC.md`
> **结论：REJECT（打回）**
> 测试：指定 8 个 M17Settings 类 + `LocalizationAcceptanceTests`，**41 tests / 0 failures**
> 全量：按指示未跑（本机 1000+ 条会卡死；只跑指定类）

---

## 0. 结论摘要

九个分页、640×480、即时保存、尺寸记忆、双语、诊断日志隐私、恢复默认范围这些主路径都做对了；但「设置真正生效」仍有 2 个 P1 缺口，REQ-SET-002/003/004 不能全部判 PASS：

| REQ | 结论 | 关键原因 |
|---|---|---|
| REQ-SET-001 | **PARTIAL（P1 缺口）** | 九个分页、640×480、即时保存、尺寸记忆均实现；但「搜索设置项（P1）」未实现 |
| REQ-SET-002 | **FAIL（P1）** | 时间格式写入后，任务列表 / 任务详情 / 日历的现有时间标签不会重绘；日历「显示已完成」未被 `CalendarView` 观察；强调色/字体大小对 Sidebar 未观察 |
| REQ-SET-003 | **FAIL（P1/P2）** | 通知样式 `banner` / `alert` 实际无差别，只有 `none` 生效；其余权限/默认提醒/声音/角标/测试通知均通过 |
| REQ-SET-004 | **FAIL（P1）** | 18 条都可编辑，但 `view.print` 与 `edit.save` 两条覆盖没有接线，改了不会生效；`⌘⇧Q` 未列入系统保留 |
| REQ-SET-005 | **PASS** | 恢复默认只删 `veyra.settings.*`（可选包含快捷键），不动 SwiftData；关于页信息、诊断日志隐私均通过 |

**打回原因**：REQ-SET-002 AC-2/AC-3（设置生效）与 REQ-SET-004 AC-2（修改后立即生效）不成立。

---

## 1. 环境与命令

| 项 | 值 |
|---|---|
| 工作目录 | `/Users/zhc/Desktop/Veyra-worktrees/settings` |
| 分支 / commit | `feature/m1.7-settings` / `060d657` |
| 构建配置 | Debug |
| DerivedData | `.build/DerivedDataSET` |
| TickTick | `/Applications/TickTick.app`（8.2.50），只读对比 |
| 截图 / CUA | 本机 `screencapture` / CUA 不可用；以代码审计 + 41 条单测 + `ImageRenderer` 非空渲染取证 |

```bash
killall -9 usernoted 2>/dev/null || true
pkill -9 -f "Veyra.app/Contents/MacOS/Veyra"
cd /Users/zhc/Desktop/Veyra-worktrees/settings
make generate
xcodebuild -project Veyra.xcodeproj -scheme Veyra -configuration Debug \
  -derivedDataPath .build/DerivedDataSET \
  -only-testing:VeyraTests/M17SettingsAccentTests \
  -only-testing:VeyraTests/M17SettingsDiagnosticsTests \
  -only-testing:VeyraTests/M17SettingsFocusTests \
  -only-testing:VeyraTests/M17SettingsLocalizationTests \
  -only-testing:VeyraTests/M17SettingsNotificationTests \
  -only-testing:VeyraTests/M17SettingsShortcutTests \
  -only-testing:VeyraTests/M17SettingsStoreTests \
  -only-testing:VeyraTests/M17SettingsTabTests \
  -only-testing:VeyraTests/LocalizationAcceptanceTests test
```

`make generate`：退出码 0，`git status` 干净，幂等。

---

## 2. 测试结果

| 类 | 用例数 | 失败 | 结果 |
|---|---:|---:|---|
| `M17SettingsAccentTests` | 4 | 0 | ✅ |
| `M17SettingsDiagnosticsTests` | 3 | 0 | ✅ |
| `M17SettingsFocusTests` | 2 | 0 | ✅ |
| `M17SettingsLocalizationTests` | 4 | 0 | ✅ |
| `M17SettingsNotificationTests` | 3 | 0 | ✅ |
| `M17SettingsShortcutTests` | 8 | 0 | ✅ |
| `M17SettingsStoreTests` | 8 | 0 | ✅ |
| `M17SettingsTabTests` | 4 | 0 | ✅ |
| `LocalizationAcceptanceTests` | 5 | 0 | ✅ |
| **合计** | **41** | **0** | **TEST SUCCEEDED** |

说明：41/0 只证明「已覆盖的契约」通过；以下缺口没有被现有测试覆盖，因此不能据此判 PASS。

---

## 3. 逐 REQ 验收

### 3.1 REQ-SET-001 设置窗口信息架构

| AC | 要求 | 判定 | 证据 / 缺口 |
|---|---|---|---|
| AC-1 | 九个分页均可打开 | **PASS** | `SettingsTab.allCases` 顺序为 通用/外观/通知/快捷键/日历/专注/习惯/数据/关于；`M17SettingsTabTests.testNineTabsInRequiredOrder` 通过；每页 `ImageRenderer` 非空 |
| AC-2 | 修改即时保存 | **PASS** | 全部使用 `@AppStorage` / `UserDefaults`；`M17SettingsStoreTests.testValuesPersistImmediately` 通过 |
| AC-3 | 窗口尺寸可调且记忆 | **PASS（B 级证据）** | `SettingsWindowMetrics` 640×480；`SettingsWindowView` min/ideal 640×480；`SettingsWindowConfigurator` `setFrameAutosaveName("veyra.settings.window")`，首启无 frame 时设 640×480；测试只断言常量，未做真实窗口 frame/重启恢复的 A 级实测 |
| 交互流程 3 | 搜索设置项（P1） | **FAIL（P1）** | 全仓无设置搜索入口；`grep -rn "search" Veyra/Views/Settings` 只有快捷键 `global.search` |

**REQ-SET-001 结论：PARTIAL（P1 缺口：设置搜索未做）。**

### 3.2 REQ-SET-002 外观、语言、字体、时间格式、周起始日

| AC | 要求 | 判定 | 证据 / 缺口 |
|---|---|---|---|
| AC-1 | 三种外观模式全 UI 正确 | **PASS** | `VeyraApp` 与 `SettingsWindowView` 都用 `preferredColorScheme` 观察 `veyra.settings.appearance`；system/light/dark 三态 |
| AC-2 | 语言切换重启后全 UI 无英文泄漏 | **PASS（门禁）** | `VeyraApp` 观察 `language` 并写入 `environment(\.locale)`；`LocalizationAcceptanceTests` 5/5；重启提示已实现 |
| AC-3 | 周起始日影响月/周视图与过滤器 | **PASS（月/周视图）** | `CalendarView` `@AppStorage(weekStart)` + `Calendar.veyraCurrent`；`M17SettingsStoreTests.testCalendarUsesWeekStartPreference` 通过。过滤器侧未见 `veyraCurrent` 使用，按 P2 记录 |
| 交互 1 | 外观三模式、强调色 6 色、字体大小三档 | **部分通过** | 6 色与对比度测试通过；字体大小在 TaskList/Detail/Board/Calendar 通过 `@AppStorage(fontSize)` 重绘；但 `SidebarView` 不观察 accent/fontSize，侧栏强调色/字体不会立即更新（P2） |
| 交互 3 | 时间格式 12/24 小时 | **FAIL（P1）** | `VeyraDateFormatting` 读取 `SettingsStore.timeFormat`，但 `TaskListView` / `TaskDetailView` / `CalendarView` 都没有 `@AppStorage(SettingsKeys.timeFormat)`；在设置里切换 12/24 后，主窗口现有时间标签不会重绘，直到其他状态变化或重启 |
| 交互 3 | 周起始日 周日/周一/周六 | **PASS** | `CalendarView` 观察并重算 |
| 边界 | 字体大小影响列表/详情/日历 | **PASS（主视图）** | `VeyraFont.scaled` 已用于 TaskList/Detail/Board/Calendar；Sidebar 未覆盖，按 P2 |

**REQ-SET-002 结论：FAIL（P1）。** 时间格式未真正生效；日历「显示已完成」未被观察（见 3.3/缺陷 D-04）；强调色/字体对 Sidebar 未观察（P2）。

### 3.3 REQ-SET-003 通知设置

| AC | 要求 | 判定 | 证据 / 缺口 |
|---|---|---|---|
| AC-1 | 权限状态准确 | **PASS** | `SettingsNotificationsView` 读 `model.notificationStatus`，`.task` 刷新；授权/拒绝/未决定三态 + 打开系统设置 |
| AC-2 | 默认提醒生效 | **PASS** | `ReminderService.fireDate` 读 `SettingsStore.allDayReminderMinutes`；`defaultReminderOffsets` 读 `timedReminderLead`；`M17SettingsNotificationTests` 3/3 |
| AC-3 | 通知样式：横幅/提醒/无 | **FAIL（P1/P2）** | `ReminderService` 只在 `notificationStyle == .none` 时抑制调度；`banner` 与 `alert` 没有任何行为差异，UI 的选择是空设置 |
| AC-3 | 声音开关 | **PASS** | `content.sound = notificationSoundEnabled ? .default : nil` |
| AC-3 | 角标来源 | **PASS** | `DockBadge.update` 读 `badgeSource`；`VeyraApp` 观察 `badgeSource` |
| AC-3 | 发送测试通知 | **PASS（权限已授权时）** | `ReminderService.scheduleTest()` 1 秒触发；未决定权限时按钮仍可用但返回 failed（P2） |
| 边界 | 拒绝权限时所有提醒开关禁用 | **PASS** | 默认/行为两张卡片 `.disabled(isDenied)` |

**REQ-SET-003 结论：FAIL（P1/P2）。** 权限/默认提醒/声音/角标/测试通知通过；通知样式 banner vs alert 未生效。

### 3.4 REQ-SET-004 快捷键设置

| AC | 要求 | 判定 | 证据 / 缺口 |
|---|---|---|---|
| AC-1 | 快捷键列表完整 | **PASS** | `ShortcutCatalog.entries` 18 条，覆盖 Global / Tasks / Navigation / View / Editing 五组；`M17SettingsShortcutTests.testCatalogCoversAllDomainsAndHasUniqueIDs` 通过 |
| AC-2 | 修改后立即生效并持久化 | **FAIL（P1）** | 18 条中 16 条通过 `veyraShortcut` 接线；`view.print` 与 `edit.save` 只在目录里，没有接线：打印仍是 `TaskDetailView` 硬编码 `⌘P`，保存仍是 `FilterEditorView` / `TemplateEditorView` 硬编码 `⌘S`。改这两条不会生效 |
| AC-3 | 冲突检测准确 | **PASS** | `ShortcutStore.usage` / `conflictingEntries`；UI 冲突行标红，`useAnyway` 允许覆盖；`M17SettingsShortcutTests.testConflictDetection` 通过 |
| 交互 2 | 双击录入、冲突高亮并要求确认 | **PASS** | `SettingsShortcutsView` 双击进入 `ShortcutRecorder`；冲突弹 `confirmationDialog`；保留组合弹 alert |
| 交互 3 | 恢复默认只影响当前条目；全部恢复需确认 | **PASS** | 每条覆盖存在时显示重置按钮；`resetAll` 有二次确认；`testResetSingleKeepsOtherOverrides` / `testResetAllClearsEveryOverride` 通过 |
| 边界 | 系统保留组合禁止 | **部分通过** | `⌘⌥Esc`、`⌘Space`、`⌘Tab`、截图组合、`⌘Q`、`⌘H`、`⌘M` 已拒绝；**`⌘⇧Q`（注销）未列入**（P2） |
| 边界 | 全局快捷键需辅助功能权限提示 | **FAIL（P2）** | 未实现权限提示；当前「全局」组实际是 App 菜单快捷键，不是系统级热键，建议 PM 确认是否适用 |

**REQ-SET-004 结论：FAIL（P1）。** 两条快捷键覆盖不生效；`⌘⇧Q` 未保留；辅助功能提示缺失。

### 3.5 REQ-SET-005 默认值、重置与关于

| AC | 要求 | 判定 | 证据 / 缺口 |
|---|---|---|---|
| AC-1 | 重置范围正确 | **PASS** | `SettingsReset.restoreDefaults(includeShortcuts:)` 只删 `SettingsKeys.resettable` + `AppleLanguages`；默认保留快捷键覆盖；不触碰 SwiftData；`testResetRemovesSettingsButKeepsShortcutsAndData` 通过 |
| AC-2 | 关于页信息准确 | **PASS** | 版本/构建号来自 Bundle；MIT 许可、更新检查、致谢、诊断导出均在；`UpdateChecker` 失败不阻塞 |
| AC-3 | 诊断日志不含隐私内容 | **PASS** | `SettingsDiagnostics.report` 只含版本/系统/locale/权限/任务数/项目数/非敏感设置；`M17SettingsDiagnosticsTests` 3/3，含 `SECRET-TITLE/NOTE/PROJECT` 反向断言 |

**REQ-SET-005 结论：PASS。**

---

## 4. 缺陷清单（含复现）

### 4.1 P1

#### D-01 时间格式切换不作用于现有任务列表/详情/日历

- **现象**：设置 → 通用 → 时间格式从 24 小时改为 12 小时，关闭设置；主窗口任务列表/详情/日历中的时间仍是 24 小时，直到某个无关状态变化或重启才更新。
- **复现**：
  1. 打开一个有截止时间的任务，记下列表中的时间格式。
  2. `⌘,` → 通用 → 时间格式选「12 小时」。
  3. 关闭设置，观察任务列表/详情/日历。
- **代码**：`TaskListView` 只观察 `fontSize` / `accent`（`TaskListView.swift:5-7`）；`TaskDetailView` 同样（`TaskDetailView.swift:3-5`）；`CalendarView` 观察 `fontSize` / `accent` / `weekStart` / `shortcutRevision`（`CalendarView.swift:386-390`），都没有 `timeFormat`。
- **修复**：在这三个视图加 `@AppStorage(SettingsKeys.timeFormat)`，或引入统一的 `SettingsObservable` 让 `VeyraDateFormatting` 变化触发全局重绘。

#### D-02 `view.print` / `edit.save` 快捷键覆盖不生效

- **现象**：设置 → 快捷键 → 把「打印」改成 `⌘⌥P`，关闭设置；`⌘P` 仍打印，`⌘⌥P` 无反应。把「保存」改成其他组合，FilterEditor/TemplateEditor 里的 `⌘S` 仍是原行为。
- **复现**：修改上述两条快捷键后，在对应界面按新组合/旧组合。
- **代码**：`ShortcutCatalog` 有 `view.print` / `edit.save`（`SettingsShortcuts.swift:163,167`），但全仓只有目录引用；`TaskDetailView.swift:824` 硬编码 `.keyboardShortcut("p", modifiers: .command)`；`FilterEditorView.swift:424`、`TemplateEditorView.swift:468` 硬编码 `.keyboardShortcut("s", modifiers: .command)`。
- **修复**：把这两处改为 `.veyraShortcut("view.print", ...)` / `.veyraShortcut("edit.save", ...)`；或从目录移除这两条，避免「可编辑但不生效」。

#### D-03 通知样式 banner / alert 无差别

- **现象**：设置 → 通知 → 通知样式在「横幅」和「提醒」之间切换，测试通知的表现完全一样；只有「无」会抑制通知。
- **复现**：分别选 banner / alert，点「发送测试通知」；观察系统通知样式。
- **代码**：`ReminderService.schedule` 只判断 `SettingsStore.notificationStyle != .none`（`ReminderService.swift:139`）；没有使用 `banner` / `alert`。
- **修复**：若 macOS 不允许 App 选择横幅/提醒，应在 UI 中说明或移除该选项；若要通过 `UNNotificationCategory` 实现，则补相应 category/action 配置。

### 4.2 P2

| # | 问题 | 复现 | 代码 / 说明 |
|---|---|---|---|
| D-04 | 日历「显示已完成」切换后当前日历不重绘 | 设置 → 日历 → 打开「显示已完成」；日历仍按旧值显示，直到其他状态变化 | `CalendarView.taskIndex` 读 `SettingsStore.calendarShowsCompleted`（`CalendarView.swift:430`），但视图没有 `@AppStorage(calendarShowCompleted)` |
| D-05 | Sidebar 不观察 accent/fontSize，强调色/字体变化不立即反映到侧栏 | 改强调色/字体大小；主列表变化，侧栏选中色/字体可能不变 | `SidebarView` 无 `@AppStorage(accent/fontSize)`；`ContentView` 也没有 |
| D-06 | 设置搜索未实现（REQ-SET-001 P1） | 设置窗口无搜索框 | 全仓无设置搜索 |
| D-07 | `⌘⇧Q` 未列入系统保留组合 | 快捷键页录入 `⌘⇧Q`，被接受 | `ShortcutCombo.reserved` 只含 `⌘Q`，没有 `⌘⇧Q`（注销） |
| D-08 | 全局快捷键辅助功能权限提示未实现 | 录入全局组快捷键，无权限提示 | `SettingsShortcutsView` 无权限检查/提示；当前「全局」组是菜单快捷键，建议 PM 确认是否适用 |
| D-09 | 窗口 640×480 / 尺寸记忆只有常量级测试，无真实窗口 A 级验证 | 现有测试只断言 `SettingsWindowMetrics` 常量 | `M17SettingsTabTests.testWindowMetricsAreSixFortyByFourEighty`；建议补 `NSWindow` frame/autosave 测试 |
| D-10 | 日历默认视图只作用于初始化，当前日历不随设置切换 | 设置 → 日历 → 默认视图从月改周；当前日历仍是月视图，重开才变 | `CalendarView` `@State mode = SettingsStore.calendarDefaultView.calendarMode`（`CalendarView.swift:393`） |
| D-11 | 通知权限「未决定」时测试按钮可用但必然失败 | 全新安装，权限未决定，点「发送测试通知」→ 显示失败 | `SettingsNotificationsView.sendTest` 未先请求权限；`scheduleTest` 直接返回 false |
| D-12 | `timedLead` 变更不触发 `syncReminders` | 改「提前量」后，已有任务的提醒不变 | 设计上是「新任务默认值」，建议在 UI 说明「仅对新任务生效」 |

---

## 5. UI/UX 摘要

详见 `docs/UIUX_COMPARISON_M17A.md`。整体相似度 **89.0%**，全部次级面 ≥80%，无 <60% 维度；设置窗口的 IA、分组卡片、间距、对齐、深色模式均达到 TickTick 对齐水平。UI/UX 本身不构成打回原因；打回原因是功能 AC 的 P1 缺口。

---

## 6. 结论

**REJECT（打回）。**

- 41/0；REQ-SET-001（主路径）、REQ-SET-005 通过；REQ-SET-002/003/004 有 P1 缺口。
- 必须修复：
  1. D-01 时间格式对现有 TaskList/Detail/Calendar 生效。
  2. D-02 `view.print` / `edit.save` 快捷键接线，或从目录移除。
  3. D-03 通知样式 banner/alert 给出真实行为或移除该选项。
  4. D-04 日历「显示已完成」观察并重绘。
- 建议修复：
  5. D-05 Sidebar 观察 accent/fontSize。
  6. D-06 设置搜索（P1）。
  7. D-07 `⌘⇧Q` 保留。
  8. D-10 日历默认视图即时切换或明确「下次打开生效」。
  9. D-11 未决定权限时先请求再测试。

**第 2 轮准入条件**：指定 8 个类 ≥41/0；全局本地化门禁 5/5；D-01…D-04 修复并补对应断言；UI/UX 次级面 ≥80%、任一维度 ≥60%。
