# Veyra M1.6-D/E 验收报告（应用外壳：菜单栏 / Dock / 全局快捷键 / 命令面板 / Mini 窗口）

> 角色：Testing / Acceptance（独立于 Coding）
> 被测对象：**main @ `2c7fbae`**（已合并 `feature/m1.6-d-shell` + `feature/m1.6-e-palette` + 主控接入）
> 验收依据：`docs/sprints/SPRINT_M16D.md`（56 条 AC）、`docs/product/REQUIREMENTS_V1.md` §3.11 REQ-UX-001、`docs/acceptance/UIUX_SIMILARITY_RUBRIC.md`
> **结论：REJECT（打回）**
> 指定测试：**116 tests / 0 failures**；主窗口回归：**17 tests / 0 failures**；合计 **133 / 0**
> 全量：按指示未跑（本机 1000+ 条会卡死；只跑指定类与相关回归）

---

## 0. 结论摘要

外壳的视觉、数据层和大部分窗口行为已经到位，但**命令面板有 15/48 条命令是空操作**，这是 P0；另有菜单栏日历点击不定位、`⌘⇧N` 不是浮动 Quick Add 面板两个 P1。按「任一 P0/P1 → REJECT」打回。

| 模块 | 结论 | 关键原因 |
|---|---|---|
| 菜单栏面板 | **REJECT（P1）** | 三视图/360×480/完成/空态/打开主窗口基本通过；但点击日历日期不切换到日视图、不定位该日（`openCalendarDay` 忽略 `day`）；无 Esc/状态项隐藏提示/120ms 延迟 |
| 全局快捷键 | **REJECT（P1）** | Carbon 注册、`⌘⇧N` 迁移、失败回滚、设置重注册均通过；但 `⌘⇧N` 打开主窗口 sheet，不是 480×420 浮动面板 |
| Dock | **PASS（P2）** | 角标 today/open/none、含逾期、`99+`、右键严格三项均通过；「新建任务」复用 sheet 而非浮动面板（同 GH-11） |
| 命令面板 | **REJECT（P0）** | 48 条、560×420、模糊搜索、键盘、禁用态均通过；但 **15 条命令执行后无动作**（list/data/help/print/sort/weeklyReview） |
| Mini 窗口 | **PASS** | 280×420、默认置顶、今日任务、快速添加、打开主窗口、位置记忆、屏幕夹紧、单实例均通过 |
| 回归 | **PASS** | 主窗口四栏/导轨/侧栏折叠/任务详情菜单顺序 17/0；本地化门禁 5/5 |

**打回原因**：AC-CP-07（每条命令可执行，P0）、AC-SH2-07（日历日期跳转，P1）、AC-GH-11（Quick Add 面板，P1）。

---

## 1. 环境与命令

| 项 | 值 |
|---|---|
| 工作目录 | `/Users/zhc/Desktop/Veyra` |
| 分支 / commit | `main` / `2c7fbae` |
| 构建配置 | Debug |
| DerivedData | `.build/DerivedData` |
| TickTick | `/Applications/TickTick.app`（8.2.50），只读对比 |
| 截图 / CUA | 本机 `screencapture` / CUA 不可用；以代码审计 + 单测 + `ImageRenderer` 非空渲染取证 |

```bash
killall -9 usernoted 2>/dev/null || true
pkill -9 -f "Veyra.app/Contents/MacOS/Veyra"
cd /Users/zhc/Desktop/Veyra
make generate
xcodebuild -project Veyra.xcodeproj -scheme Veyra -configuration Debug \
  -derivedDataPath .build/DerivedData \
  -only-testing:VeyraTests/M16ShellMenuBarDataTests \
  -only-testing:VeyraTests/M16ShellGlobalHotkeyTests \
  -only-testing:VeyraTests/M16ShellDockMenuTests \
  -only-testing:VeyraTests/M16ShellDockBadgeTests \
  -only-testing:VeyraTests/M16ShellShortcutMigrationTests \
  -only-testing:VeyraTests/M16ShellLocalizationTests \
  -only-testing:VeyraTests/CommandPaletteCatalogTests \
  -only-testing:VeyraTests/CommandPaletteSearchTests \
  -only-testing:VeyraTests/CommandPaletteStateTests \
  -only-testing:VeyraTests/CommandPaletteContextTests \
  -only-testing:VeyraTests/MiniWindowTests \
  -only-testing:VeyraTests/M16PaletteLocalizationTests \
  -only-testing:VeyraTests/LocalizationAcceptanceTests test
```

`make generate`：退出码 0，`git status` 干净，幂等。

---

## 2. 测试结果

### 2.1 指定外壳范围（116 / 0）

| 类 | 用例数 | 失败 | 结果 |
|---|---:|---:|---|
| `M16ShellMenuBarDataTests` | 12 | 0 | ✅ |
| `M16ShellGlobalHotkeyTests` | 15 | 0 | ✅ |
| `M16ShellDockMenuTests` | 4 | 0 | ✅ |
| `M16ShellDockBadgeTests` | 7 | 0 | ✅ |
| `M16ShellShortcutMigrationTests` | 4 | 0 | ✅ |
| `M16ShellLocalizationTests` | 3 | 0 | ✅ |
| `CommandPaletteCatalogTests` | 13 | 0 | ✅ |
| `CommandPaletteSearchTests` | 13 | 0 | ✅ |
| `CommandPaletteStateTests` | 12 | 0 | ✅ |
| `CommandPaletteContextTests` | 11 | 0 | ✅ |
| `MiniWindowTests` | 14 | 0 | ✅ |
| `M16PaletteLocalizationTests` | 3 | 0 | ✅ |
| `LocalizationAcceptanceTests` | 5 | 0 | ✅ |
| **合计** | **116** | **0** | **TEST SUCCEEDED** |

### 2.2 主窗口回归（17 / 0）

`M15Round4RailParityTests` + `SidebarColumnMetricsTests` + `TaskDetailMenuModelTests`：**17 tests / 0 failures**。

**合计：133 / 0。** 测试全绿，但以下 P0/P1 没有被现有测试覆盖。

---

## 3. 逐 AC 结果

### 3.1 菜单栏（AC-SH2）

| AC | 要求 | 判定 | 证据 / 缺口 |
|---|---|---|---|
| AC-SH2-01 | 图标存在，template image，tooltip「Veyra」 | **PASS** | `MenuBarExtra("menubar.title", systemImage: "checklist")`；template 由 SF Symbol 提供 |
| AC-SH2-02 | 点击打开 360×480 popover；再次点击关闭；点击外部关闭 | **PASS（B 级）** | `MenuBarPanelView` `.frame(width: 360, height: 480)`；`MenuBarExtra` `.window` style 负责切换/外部关闭；未做 A 级点击实测 |
| AC-SH2-03 | 三视图可切换；默认今日；记住上次视图 | **PASS** | `MenuBarSection` 三态；`@AppStorage("veyra.menuBar.view")`；默认 `.today` |
| AC-SH2-04 | 今日行高 44；checkbox/标题/时间/优先级；逾期红色 | **PASS** | `MenuBarTaskRow` `.frame(height: 44)`；18pt checkbox、13pt 标题、11pt 时间、6pt 优先级点；逾期 `Color.red` |
| AC-SH2-05 | 勾选完成；主窗口同步；重复任务生成下一次 | **PARTIAL（P2）** | `model.toggleCompletion(task)` 可用；但行立即消失，未实现「保留 120ms 后移除」 |
| AC-SH2-06 | 点击行打开主窗口、选中任务、显示详情 | **PASS** | `AppWindowPresenter.openTask` → `showMainWindow` + `selection` + `selectedTaskID` |
| AC-SH2-07 | 日历迷你月；今天高亮；点击日期跳转主窗口日历日视图 | **FAIL（P1）** | `MenuBarCalendarView.selectDay` 调 `AppWindowPresenter.openCalendarDay(startOfDay)`，但该方法 `_ = day`，只设 `selection = .today` + `showingCalendar = true`，**不切换日视图、不定位该日** |
| AC-SH2-08 | 专注计时器；开始/暂停/继续；打开主窗口专注 | **PASS** | `MenuBarFocusView` 120pt 圆环、28pt 时间、主按钮；`openFocus` → `selection = .focus` |
| AC-SH2-09 | 底部「打开 Veyra」「快速添加」可用；快速添加打开 Quick Add | **PARTIAL（P1）** | footer 两按钮存在；快速添加走 `openQuickAdd`，但它是主窗口 sheet，不是浮动面板（见 AC-GH-11） |
| AC-SH2-10 | 三视图空态正确；无任务时快速添加可用 | **PASS** | `MenuBarTodayEmptyView` 32pt `sun.max` + 标题/副标题 + 快速添加；日历/专注无空态要求 |
| AC-SH2-11 | 深色模式可读；VoiceOver 标签完整 | **PARTIAL（P2）** | 颜色走 `VeyraTheme`；但任务行 label 只有标题，checkbox 无 `accessibilityValue`，状态项无 hint |
| AC-SH2-12 | 图标被系统隐藏/创建失败有提示；多显示器不越界 | **PARTIAL（P2）** | 使用 `MenuBarExtra`，未暴露 `NSStatusItem.isVisible` 警告/创建失败 `NSAlert`；多显示器由系统处理 |

### 3.2 命令面板（AC-CP）

| AC | 要求 | 判定 | 证据 / 缺口 |
|---|---|---|---|
| AC-CP-01 | `⌘⇧P` 打开/关闭；不叠加 | **PASS** | `CommandPaletteModifier` 隐藏 key-equivalent 按钮；`toggle()`；`CommandPalettePanelController` 单实例 |
| AC-CP-02 | 560×420；搜索框自动聚焦 | **PASS** | `CommandPalettePanelController.size = 560×420`；`onAppear` 异步 `searchFocused = true` |
| AC-CP-03 | 模糊搜索中文/英文/子序列；高亮匹配 | **PASS** | `CommandPaletteSearch` 权重/子序列/中文；`highlightedTitle` accent 高亮；13 条搜索测试通过 |
| AC-CP-04 | 分组顺序 任务/清单/导航/视图/模块/数据/窗口/帮助 | **PASS** | `CommandPaletteGroup.allCases` 顺序一致；`testGroupOrderMatchesTheSprint` 通过 |
| AC-CP-05 | ↑↓ 跳过禁用；Enter 执行；Esc 关闭 | **PASS** | `CommandPaletteState.moveDown/moveUp` 跳过 disabled；`execute()` disabled 返回 nil；`onKeyPress(.escape)` 关闭 |
| AC-CP-06 | `CommandCatalog` ≥30 条（本文件 48） | **PASS** | `testCatalogHasExactlyFortyEightCommands`；实际 48 条 |
| AC-CP-07 | 每条命令可执行；破坏性命令走确认 | **FAIL（P0）** | **15/48 条命令执行后无动作**：`list.new`、`list.newFolder`、`list.rename`、`list.archive`、`view.sortBy`、`view.printList`、`module.weeklyReview`、`data.export`、`data.importCSV`、`data.importICal`、`data.backup`、`data.restore`、`data.reveal`、`help.shortcuts`、`help.about`。`CommandPaletteContext.live` 发 `.veyraCommandPaletteHostAction`，但 `ContentView.handlePaletteHostAction` 对这些 case 走 `default: break` |
| AC-CP-08 | 禁用命令显示原因；Enter 无动作 | **PASS** | `disabledReasonKey`；`execute()` 对 disabled 返回 nil；`CommandPaletteContextTests` 覆盖 |
| AC-CP-09 | 无匹配空态 + 关键词建议 | **PASS** | `palette.empty.title` / `palette.empty.hint`；`testNoMatchReturnsEmptyArray` |
| AC-CP-10 | 深色可读；Reduce Motion 关闭动画 | **PASS（代码级）** | `.ultraThinMaterial`；`accessibilityDisplayShouldReduceMotion` 分支；未做 A 级截图 |
| AC-CP-11 | 执行后关闭；toast/错误提示正确 | **PARTIAL（P2）** | `executeSelected` 会关闭；但没有 toast/错误提示（如「已创建任务」「已导出」） |
| AC-CP-12 | VoiceOver 读名称/快捷键/禁用原因；键盘全流程 | **PARTIAL（P2）** | 行文本/快捷键/禁用原因可见；未做 A 级 VoiceOver 实测 |

### 3.3 Mini 窗口（AC-MW）

| AC | 要求 | 判定 | 证据 / 缺口 |
|---|---|---|---|
| AC-MW-01 | 280×420；默认置顶 `.floating` | **PASS** | `MiniWindowPlacement.size = 280×420`；`panel.level = .floating`；`testMiniWindowSizeIs280By420` |
| AC-MW-02 | 置顶按钮切换 `.floating`/`.normal`；状态持久化 | **PASS** | `MiniWindowPinPolicy`；`@AppStorage("veyra.miniWindow.alwaysOnTop")`；`testPinnedIsOnByDefaultAndToggles` |
| AC-MW-03 | 今日 + 逾期 active；排序正确 | **PASS** | `MiniWindowTodayFilter`；`testTodayFilterReturnsOverdueAllDayAndTimedActiveTasks` / `testSortsByDueDateThenPriorityDescending` |
| AC-MW-04 | 勾选完成；主窗口同步；重复任务生成下一次 | **PASS** | `onToggleComplete` → `model.toggleCompletion`；120ms 后移除；`testToggleCompletionFlipsTheTaskAndReturnsItsID` |
| AC-MW-05 | 快速添加 Enter 创建今天全天；清空；保持焦点 | **PASS** | `submitQuickAdd`；`onQuickAdd` → `model.addTask(dueDate: startOfToday, isAllDay: true)`；`quickAddFocused = true` |
| AC-MW-06 | 点击行打开主窗口、选中任务、显示详情 | **PASS** | `onOpenTask` → `selection` + `selectedTaskID` + `onOpenMainWindow` |
| AC-MW-07 | 单实例；重复打开只聚焦 | **PASS** | `MiniWindowController.shared`；`show` 已可见则 `makeKeyAndOrderFront` |
| AC-MW-08 | 位置记忆；屏幕断开/多显示器夹紧 | **PASS** | `MiniWindowPlacement.save` / `resolvedFrame` / `clamp`；`testClampKeepsTheWindowInsideTheVisibleFrame` |
| AC-MW-09 | 空态正确；无任务时快速添加可用 | **PASS** | `emptyState` 32pt `sun.max` + 标题/副标题；footer 输入可用 |
| AC-MW-10 | 深色可读；圆角/阴影符合规格 | **PASS（代码级）** | `cornerRadius: 12`、`hasShadow = true`、`VeyraTheme.windowBackground`；未做 A 级截图 |
| AC-MW-11 | 键盘可完成添加/完成/打开；VoiceOver 标签完整 | **PASS（代码级）** | 输入框 `onSubmit`、行 `Space`/`Return`、`Esc` 清空/隐藏；标签存在；未做 A 级 VoiceOver |
| AC-MW-12 | 主窗口隐藏/全屏时 Mini 仍可用；「打开主窗口」正确 | **PASS** | `collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]`；`onOpenMainWindow` → `showMainWindow` |

### 3.4 Dock（AC-DK）

| AC | 要求 | 判定 | 证据 / 缺口 |
|---|---|---|---|
| AC-DK-01 | 角标来源 today/open/none 可设置；默认 today | **PASS** | `BadgeSource` + `SettingsStore.badgeSource`；默认 `.today` |
| AC-DK-02 | today 含逾期 active | **PASS** | `DockBadge.count` 用 `due < endOfToday`；`testTodayIncludesOverdueAndExcludesTomorrow` |
| AC-DK-03 | open = 所有 active | **PASS** | `tasks.filter(isActive).count`；`testOpenCountsEveryActiveTask` |
| AC-DK-04 | none 不显示角标 | **PASS** | `label(for: 0) == nil`；`testNoneIsZero` |
| AC-DK-05 | 任务/设置/午夜/时区变化 ≤50ms 更新 | **PASS（代码级）** | `onReceive(model.$tasks)`、`NSCalendarDayChanged`、`NSSystemTimeZoneDidChange`、`onChange(of: badgeSource)` |
| AC-DK-06 | >99 显示 `99+`；0 显示 nil | **PASS** | `DockBadge.label`；`testBadgeLabelCapsAtNinetyNinePlus` / `testBadgeLabelIsNilAtZero` |
| AC-DK-07 | 右键严格三项：新建任务/打开今天/退出 | **PASS** | `DockMenuEntry.allCases` 三项；`testAppDelegateBuildsTheDockMenu` |
| AC-DK-08 | 三项动作正确；应用隐藏时仍可用 | **PARTIAL（P2）** | 新建任务/打开今天/退出动作均接线；但「新建任务」打开主窗口 sheet，不是浮动面板（同 GH-11） |

### 3.5 全局快捷键（AC-GH）

| AC | 要求 | 判定 | 证据 / 缺口 |
|---|---|---|---|
| AC-GH-01 | Carbon `RegisterEventHotKey` 注册两个热键；不请求辅助功能权限 | **PASS** | `GlobalHotkeyService` + `CarbonHotkeyRegistrar`；无 `CGEvent`/global monitor |
| AC-GH-02 | `⌘⇧N` 在任意应用打开 Quick Add 面板 | **PARTIAL（P1）** | 热键可用，但 `openQuickAdd` → `showMainWindow()` + `model.showingNewTask = true`，打开的是主窗口 sheet，不是浮动面板 |
| AC-GH-03 | `⌥⌘V` 显示/隐藏主窗口；隐藏不退出 | **PASS** | `AppWindowPresenter.toggleMainWindow`：可见且 active → `orderOut`；否则 `showMainWindow` |
| AC-GH-04 | Finder/Safari/全屏应用均可触发 | **PASS（代码级）** | Carbon 系统级热键；未做 A 级跨应用实测 |
| AC-GH-05 | 全屏应用中可用；面板可显示 | **PARTIAL（P1）** | Carbon 不依赖辅助功能；但 Quick Add 是主窗口 sheet，不是 `fullScreenAuxiliary` 面板（见 GH-11） |
| AC-GH-06 | 与内部快捷键冲突时 Settings 标红；允许覆盖 | **PASS** | `ShortcutCatalog` 含 `global.quickAdd` / `global.toggleMainWindow`；`conflictingEntries` 覆盖 |
| AC-GH-07 | 注册失败弹一次警告；Settings 显示错误 + 重试；回滚旧组合 | **PASS** | `GlobalHotkeyService.refresh` 回滚；`lastFailure`；`MenuBarPanelView` banner；15 条测试 |
| AC-GH-08 | 设置修改后 `shortcutRevision` 触发重新注册 | **PASS** | `VeyraApp.onChange(of: shortcutRevision)` → `GlobalHotkeyService.shared.refresh()` |
| AC-GH-09 | 不使用 `CGEvent`/`NSAddGlobalMonitorForEvents`；无辅助功能弹窗 | **PASS** | 代码审计：仅 Carbon `RegisterEventHotKey` |
| AC-GH-10 | 多显示器：窗口在鼠标屏幕；frame 夹紧 | **PARTIAL（P2）** | `showMainWindow` 未做 `NSScreen.visibleFrame` 夹紧；未按鼠标屏幕重定位 |
| AC-GH-11 | Quick Add 面板 480×420；Enter 创建；Esc 关闭；不重复创建 | **FAIL（P1）** | 没有 `QuickAddPanel`；`QuickAddView` 是 480×420 sheet，挂在主窗口上；不是 `level = .floating` / `canJoinAllSpaces` 面板 |
| AC-GH-12 | 睡眠/唤醒后热键仍可用；失败重试 | **PASS** | `suspend`/`resume`；`testSuspendUnregistersAndResumeRestores` |

---

## 4. 缺陷清单（含复现）

### 4.1 P0

#### D-01 15/48 条命令面板命令执行后无动作（AC-CP-07）

- **现象**：`⌘⇧P` 打开命令面板，搜索「新建清单 / 导出 / 关于 / 打印任务列表 / 每周回顾」等，按 Enter 后面板关闭，但什么都不发生。
- **复现**：
  1. `⌘⇧P`。
  2. 输入「新建清单」或「导出」。
  3. Enter。
  4. 观察：面板关闭，主窗口无反应。
- **涉及命令（15 条）**：`list.new`、`list.newFolder`、`list.rename`、`list.archive`、`view.sortBy`、`view.printList`、`module.weeklyReview`、`data.export`、`data.importCSV`、`data.importICal`、`data.backup`、`data.restore`、`data.reveal`、`help.shortcuts`、`help.about`。
- **代码**：`CommandPaletteContext.live` 对这些命令发 `.veyraCommandPaletteHostAction`（`CommandPaletteCatalog.swift:972-1049`）；`ContentView.handlePaletteHostAction` 只处理 `openTrash` / `toggleSidebar` / `setViewMode` / `setCalendarMode` / `showMiniWindow` / `toggleCommandPalette` / `toggleMainWindow` / `quickAdd`，其余 `default: break`（`ContentView.swift:228-253`）。
- **修复**：为每个 host action 接到现有入口（新建清单 sheet、导出 sheet、备份、恢复、Finder、关于页、打印列表、排序菜单、每周回顾），或从 48 条目录中移除未实现命令并同步 AC-CP-06。

### 4.2 P1

#### D-02 菜单栏日历点击日期不跳转日视图（AC-SH2-07）

- **现象**：菜单栏 → 日历 → 点击任意日期；主窗口打开日历，但仍是月视图，未定位到该日。
- **复现**：菜单栏图标 → 日历 → 点一个有任务的日期。
- **代码**：`MenuBarCalendarView.selectDay` 调 `AppWindowPresenter.openCalendarDay(startOfDay, model:)`（`MenuBarPanelView.swift:397-404`）；`openCalendarDay` 里 `_ = day`，只设 `model.selection = .today`、`model.showingCalendar = true`（`AppWindowPresenter.swift:101-106`）。
- **修复**：给 `CalendarView` 增加外部锚点/模式入口，`openCalendarDay` 设置 `mode = .day` 和 `anchor = day`，或通过通知/环境传递目标日期。

#### D-03 `⌘⇧N` 打开主窗口 sheet，不是浮动 Quick Add 面板（AC-GH-11）

- **现象**：在 Finder 按 `⌘⇧N`，Veyra 主窗口被激活并弹出 sheet；不是 480×420 浮动面板，不能跨 Space/全屏辅助显示。
- **复现**：切到 Finder → `⌘⇧N`。
- **代码**：`AppWindowPresenter.openQuickAdd` → `showMainWindow()` + `model.showingNewTask = true`（`AppWindowPresenter.swift:86-90`）；`ContentView` 用 `.sheet` 呈现 `QuickAddView`（`ContentView.swift:187-190`）。
- **修复**：新增 `QuickAddPanelController`（`NSPanel` 480×420、`.floating`、`canJoinAllSpaces`、`fullScreenAuxiliary`、`hidesOnDeactivate=false`），`openQuickAdd` 改为显示该面板；保留 Enter/Esc/不重复创建。

### 4.3 P2

| # | 问题 | 复现 | 代码 / 说明 |
|---|---|---|---|
| D-04 | 菜单栏使用 `MenuBarExtra(.window)` 而非 `NSStatusItem`/`NSPopover`；无 Esc 关闭、无状态项 hint、无隐藏/创建失败提示 | 菜单栏面板按 Esc；检查 VoiceOver；隐藏菜单栏图标 | `MenuBarPanelView` 无 `onExitCommand`；`MenuBarExtra` 不暴露 `NSStatusItem` |
| D-05 | 菜单栏今日勾选后行立即消失，未保留 120ms | 菜单栏 → 今日 → 勾选一条 | `MenuBarTaskRow` 直接 `model.toggleCompletion(task)`，无 delay |
| D-06 | `⌥⌘V` 多显示器未按鼠标屏幕/未夹紧 frame | 把主窗口拖到屏幕边缘/外接显示器，按 `⌥⌘V` | `AppWindowPresenter.showMainWindow` 未读 `NSScreen.visibleFrame` |
| D-07 | 命令面板执行后无 toast/错误提示 | 执行「新建任务」/「导出」 | `executeSelected` 只关闭面板，无 toast |
| D-08 | Dock「新建任务」打开主窗口 sheet，不是浮动面板 | Dock 右键 → 新建任务 | `DockMenuEntry.newTask` → `openQuickAdd`（同 D-03） |
| D-09 | 菜单栏无「通知未授权」提示 | 系统拒绝通知权限，打开菜单栏面板 | `MenuBarPanelView` 无 notification status banner |
| D-10 | 菜单栏无时区变化监听 | 系统切换时区 | `MenuBarPanelView` 无 `NSSystemTimeZoneDidChange` 监听 |
| D-11 | 菜单栏日历任务点全部 accent，未按项目色 | 多项目任务同一天 | `MenuBarCalendarDayCell` 固定 `VeyraTheme.accent` |
| D-12 | Mini 快捷键文档不一致：实现 `⌘⇧M`，SPRINT 命令表写 `⌃⌘M` | 查看 `window.mini` 命令 | 用户 brief 写 `⌘⇧M`，SPRINT §3.3.5 写 `⌃⌘M`；需 PM 统一 |
| D-13 | 菜单栏任务行 accessibility 不完整：只有标题；checkbox 无 value | VoiceOver 读取任务行 | `MenuBarTaskRow` `.accessibilityLabel(Text(task.title))`，无 due/priority/status/value |
| D-14 | 命令面板 `setCalendarMode` 忽略 mode，只打开日历 | 命令面板执行日历模式命令 | `ContentView.handlePaletteHostAction` `case .setCalendarMode: model.showingCalendar = true` 未使用参数 |
| D-15 | 命令面板无 A 级 VoiceOver/深色实测 | — | 代码级证据 |
| D-16 | 命令面板无 `Tab`/`⌘K` 可选快捷键 | — | 规格标 optional，不影响 AC |
| D-17 | 菜单栏面板尺寸/外部点击仅 B 级证据 | — | `MenuBarExtra` 由系统管理；未做 A 级点击 |

---

## 5. UI/UX 评分

详见 `docs/acceptance/UIUX_COMPARISON_M16DE.md`。整体相似度 **84.6%**；菜单栏 82.0%、命令面板 80.0%、Mini 90.0%、Dock 88.0%、全局快捷键 83.0%。命令面板「行为」2.0/5 = **40%**（15 条命令无动作），低于 60% 阈值；因此 UI/UX 也触发 REJECT。

---

## 6. 结论

**REJECT（打回）。**

- 指定 116/0 + 主窗口回归 17/0 = **133/0**；本地化门禁 5/5。
- **AC-CP-07（P0）**：15/48 条命令面板命令无动作。
- **AC-SH2-07（P1）**：菜单栏日历点击日期不跳转日视图/不定位。
- **AC-GH-11（P1）**：`⌘⇧N` 打开主窗口 sheet，不是 480×420 浮动 Quick Add 面板。
- 其余 P2 见 §4.3。

**第 2 轮准入条件**：

1. 修复 D-01：48 条命令全部可执行，或移除未实现命令并同步 AC-CP-06/规格。
2. 修复 D-02：菜单栏日历点击日期 → 主窗口日视图并定位该日。
3. 修复 D-03：`⌘⇧N` / Dock 新建任务 → 480×420 浮动 Quick Add 面板。
4. 处理 D-04…D-17 或明确列入 P2 backlog。
5. 指定外壳类 ≥116/0；主窗口回归 ≥17/0；本地化门禁 5/5。
6. UI/UX 次级面 ≥80%，任一维度 ≥60%。
