# Sprint M1.6-D/E — 应用外壳（Shell）

> 版本：1.0
> 日期：2026-11-29
> 基线：`main` `b6f753b`（M1.5 全部 + M1.6-A/B1/B2/C + M1.7-A 已合并，1363 tests / 0 failures）
> 角色：PM（产品规格）/ Coding（实现）/ Testing（验收）
> 唯一依据：本文件 + `docs/product/REQUIREMENTS_V1.md` §3.11 REQ-UX-001 + `docs/product/UX_FLOWS.md` §0.1 / §2 / §12 / §13 + `docs/design/DESIGN.md`
> 交付分期：**M1.6-D**（菜单栏 + 全局快捷键 + Dock）与 **M1.6-E**（命令面板 + Mini 窗口），可并行。

---

## 0. 文档定位与术语

### 0.1 定位

- 本文件是 M1.6-D/E 的**唯一产品与功能依据**。Coding 不得自行增减范围；Testing 按本文件 AC 编号逐条验收。
- 与 `REQUIREMENTS_V1.md` 冲突时，以本文件为准（本文件是执行细则）；与 `docs/acceptance/UIUX_SIMILARITY_RUBRIC.md` 冲突时，以 Rubric 为准。
- 本文件只覆盖 REQ-UX-001 的外壳部分：**命令面板 + Mini 窗口 + 菜单栏 + Dock + 全局快捷键**。
- AppIntents / AppleScript / Services / Widget / 菜单栏快速添加之外的能力属于后续自动化冲刺，不在本文件范围。

### 0.2 术语中英对照

| 中文 | English | 说明 |
|---|---|---|
| 菜单栏 | Menu bar | `NSStatusItem` + `NSPopover` |
| 状态项 | Status item | 菜单栏右侧的 Veyra 图标 |
| 命令面板 | Command palette | `⌘⇧P` 打开的模糊搜索命令列表 |
| Mini 窗口 | Mini window | 280×420 的常驻今日任务小窗 |
| 全局快捷键 | Global hotkey | 任意应用可用的系统级热键 |
| Carbon 热键 | Carbon hotkey | `RegisterEventHotKey`，不需要辅助功能权限 |
| Dock 角标 | Dock badge | `NSApp.dockTile.badgeLabel` |
| Dock 菜单 | Dock menu | 右键 Dock 图标的三项菜单 |
| 置顶 | Always on top | `NSWindow.Level.floating` |
| 模糊搜索 | Fuzzy search | 子序列匹配 + 权重排序 |

---

## 1. 背景、目标与退出标准

### 1.1 背景

Veyra 的主窗口已经完整，但“随时可达”还缺三件事：

1. **菜单栏**：不打开主窗口也能看今天、看日历、开始专注。
2. **全局快捷键**：在任何应用里一键捕获任务、一键显示/隐藏主窗口。
3. **命令面板 / Mini / Dock**：不记得快捷键时能搜命令；只想看今天时用小窗；Dock 角标与右键菜单覆盖最常用入口。

TickTick 的对应能力是菜单栏常驻面板、Dock 角标/菜单、全局快速添加；Veyra 不做云端，只做本地等价能力。

### 1.2 目标

1. **菜单栏三视图**：今日任务 / 日历 / 专注；点击任务可打开主窗口并选中；可直接完成今天任务。
2. **全局快捷键**：默认 `⌘⇧N` 快速添加、`⌥⌘V` 显示/隐藏主窗口；任意应用可用；设置可改；Carbon 方案不需要辅助功能权限。
3. **命令面板**：`⌘⇧P` 打开；560×420；模糊搜索；分组；键盘导航；**≥30 条命令**（本文件列 48 条）。
4. **Mini 窗口**：280×420；可置顶；今日任务；快速添加；与主窗口联动。
5. **Dock**：角标来源可选（今天/未完成/无）；右键菜单三项（新建任务/打开今天/退出）。

### 1.3 成功指标（可量化）

| 指标 | 目标 | 测量方式 |
|---|---:|---|
| 菜单栏三视图可用 | **100%** | 今日/日历/专注逐项截图 + 交互 |
| 菜单栏面板打开延迟 | **≤100ms** | 点击到首帧 |
| 全局快捷键注册成功率 | **100%**（无冲突时） | 启动日志 + 手工触发 |
| 全局快捷键任意应用可用 | **100%** | 在 Finder/Safari/全屏应用中触发 |
| 命令面板尺寸 | **560×420** | 窗口 frame 断言 |
| 命令面板命令数 | **≥30**（本文件 48） | `CommandCatalog.all.count` |
| 命令面板过滤延迟 | **≤50ms** | 10k 次过滤基准 |
| Mini 窗口尺寸 | **280×420** | 窗口 frame 断言 |
| Mini 置顶 | **默认开** | `level == .floating` |
| Mini 完成今天任务 | **100%** | 勾选后主窗口同步 |
| Dock 角标更新延迟 | **≤50ms** | 任务变化到 `badgeLabel` |
| Dock 右键菜单 | **3 项** | `applicationDockMenu` 断言 |
| 全量测试 | **1363 + 新增，0 failures** | `xcodebuild test` |
| 外壳 UI/UX 相似度 | **≥85%**，无维度 <60% | Rubric 对比 TickTick 菜单栏/Dock |

### 1.4 非目标（明确不做）

| 能力 | 处理 | 理由 |
|---|---|---|
| AppIntents / Shortcuts / AppleScript / Services / Widget | **后续自动化冲刺** | 与外壳解耦；单独验收 |
| 云同步 / 账号 | **不做** | 本地优先 |
| 菜单栏文本模式 / 自定义图标 | **不做** | 本轮只做模板图标 + 面板 |
| 多个 Mini 窗口 | **不做** | 单实例，避免状态分裂 |
| 菜单栏面板内编辑任务详情 | **不做** | 面板只做查看/完成/跳转 |
| 命令面板执行任意 AppleScript | **不做** | 安全边界 |
| Dock 角标显示通知数量 | **不做** | 只做任务数 |
| 全局快捷键录屏/辅助功能权限 | **不做** | Carbon 方案不需要 |

---

## 2. 范围总览与交付分期

### 2.1 Workstream 与估算

| Workstream | 内容 | 覆盖项 | 交付 | 预估 |
|---|---|---|---|---:|
| **D1 — 菜单栏** | `NSStatusItem`、三视图 popover、任务联动、空态、深色 | SHE-09 | M1.6-D | 2 人日 |
| **D2 — 全局快捷键** | Carbon 注册、⌘⇧N / ⌥⌘V、设置可改、冲突/失败 | SHE-03 | M1.6-D | 2 人日 |
| **D3 — Dock** | 角标来源、计数、右键三项、更新时机 | SHE-10 | M1.6-D | 1 人日 |
| **E1 — 命令面板** | 560×420、模糊搜索、分组、键盘、48 条命令 | SHE-18 | M1.6-E | 3 人日 |
| **E2 — Mini 窗口** | 280×420、置顶、今日任务、快速添加、联动 | SHE-02 | M1.6-E | 2 人日 |
| **E3 — QA/修复** | 验收、回归、缺陷修复 | 全部 | D/E | 2 人日 |

**合计**：12 人日；D 与 E 可并行，约 1.5 周；单人约 2.5 周。

### 2.2 交付分期

#### M1.6-D（进行中）— 菜单栏 + 全局快捷键 + Dock

- 菜单栏三视图：今日任务 / 日历 / 专注。
- 全局快捷键：`⌘⇧N` 快速添加、`⌥⌘V` 显示/隐藏主窗口；Carbon；设置可改。
- Dock：角标（今天/未完成/无）+ 右键三项（新建任务/打开今天/退出）。

**退出标准（M1.6-D）**

- [ ] AC-SH2-01…12、AC-DK-01…08、AC-GH-01…12 的 P0/P1 通过。
- [ ] 菜单栏三视图可用；面板打开 ≤100ms。
- [ ] 全局快捷键在 Finder / Safari / 全屏应用中可用；注册失败有明确提示。
- [ ] Dock 角标来源正确；>99 显示 `99+`；右键三项可用。
- [ ] 全量 `1363 + 新增`，0 failures。

#### M1.6-E（进行中，可与 D 并行）— 命令面板 + Mini 窗口

- 命令面板：560×420；模糊搜索；分组；键盘导航；48 条命令。
- Mini 窗口：280×420；置顶；今日任务；快速添加；主窗口联动。

**退出标准（M1.6-E）**

- [ ] AC-CP-01…12、AC-MW-01…12 的 P0/P1 通过。
- [ ] 命令面板 ≥30 条命令可执行；过滤 ≤50ms。
- [ ] Mini 可置顶、可完成今天任务；单实例；位置记忆。
- [ ] 全量 `1363 + 新增`，0 failures。

### 2.3 依赖与顺序

1. **D2 先行**：`HotKeyManager` 与 `ShortcutCatalog` 扩展是 D1/E 的入口基础。
2. **D1/D3 可并行**：菜单栏与 Dock 都依赖 `AppModel` / `DockBadge`，互不阻塞。
3. **E1/E2 可并行**：命令面板与 Mini 都依赖 `MainWindowRouter` / `QuickAddPanelController`。
4. **D/E 可并行**：共享 `AppModel`、`MainWindowRouter`、`VeyraTheme`。
5. **QA 在 Coding 提交 PR 后开始**；Testing 独立于 Coding。

---

## 3. 逐项规格

### 3.1 菜单栏面板（SHE-09）

#### 3.1.1 用户故事

- 作为用户，我要**不打开主窗口就能看到今天任务**，这样在写代码/写作时不会打断心流。
- 作为用户，我要**点菜单栏图标直接看日历/开始专注**，这样不用切换窗口。
- 作为用户，我要**在菜单栏里勾选完成任务**，这样小事不用进主窗口。
- 作为用户，我要**点击任务跳到主窗口对应任务**，这样需要编辑时一步到位。
- 作为用户，我要**菜单栏图标被系统隐藏时有提示**，这样不会以为功能坏了。

#### 3.1.2 结构与入口

| 项 | 规格 |
|---|---|
| 状态项 | `NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)` |
| 图标 | SF Symbol `checklist`，`isTemplate = true`；深浅色自动适配 |
| Tooltip | `Veyra` |
| 点击 | 切换 `NSPopover`；再次点击关闭 |
| Popover | 360×480；`behavior = .transient`；`animates = true`；圆角 12pt；阴影 |
| 材质 | `NSVisualEffectView` `.menu` / `.hudWindow`；深色用 `.hudWindow` |
| 关闭 | 点击面板外、`Esc`、切换视图后点其他应用 |
| 单实例 | 一个 `MenuBarController`；重复点击不叠加 |
| 默认视图 | 今日；记住上次视图（`veyra.menuBar.view`） |

#### 3.1.3 三视图

**头部（44pt）**

- 左：`Veyra` 标识（12pt semibold）。
- 中/右：分段控件 `今日 / 日历 / 专注`，选中 accent；3 段等宽。
- 头部下 1pt 分隔线。

**今日视图**

| 项 | 规格 |
|---|---|
| 列表 | 今日到期 + 已逾期（active，未完成/未放弃/未删除） |
| 排序 | 逾期在前；再按 due date 升序；再按 priority 降序 |
| 行高 | **44pt** |
| 行内容 | 18pt checkbox · 13pt 标题（1 行，超出 `…`）· 11pt 时间 · 优先级色点 |
| 逾期 | 时间红色（`VeyraTheme.danger`）；标题不加删除线 |
| 已完成 | 不在今日视图显示（完成即消失） |
| 点击行 | 打开主窗口、选中任务、显示详情；popover 关闭 |
| 点击 checkbox | 直接完成/重开；行保留 120ms 后移除；主窗口同步 |
| 空态 | 32pt `sun.max` 图标 + 「今天没有任务」13pt semibold + 「享受这份清爽」11pt + 「快速添加」按钮 |
| 最大高度 | 340pt；超出滚动；滚动条自动隐藏 |

**日历视图**

| 项 | 规格 |
|---|---|
| 迷你月 | 7 列 × 6 行；单元格 44×40pt |
| 星期表头 | 周一…周日（跟随 `weekStart` 设置）；10pt secondary |
| 日期 | 12pt；今天 accent 圆；选中日 accent 描边 |
| 任务点 | 每天最多 3 个 3pt 点（项目色）；超过显示 `+N` |
| 导航 | `‹` / `›` 月份；`今天` 按钮 |
| 点击日期 | 主窗口切换到日历日视图并定位该日；popover 关闭 |
| 点击任务点 | 不单独响应；点击日期后再选任务 |
| 空月 | 正常显示空格；无空态插画 |

**专注视图**

| 项 | 规格 |
|---|---|
| 计时 | 120pt 圆环；剩余 28pt monospaced；模式 11pt secondary |
| 状态 | 未开始 / 运行 / 暂停 / 休息 |
| 按钮 | 主按钮 `开始` / `暂停` / `继续`（28pt 高）；次按钮 `打开专注` |
| 未开始 | 圆环 25:00；`开始` 直接开始 25 分钟番茄 |
| 运行 | 每秒刷新；菜单栏面板关闭后计时继续（`FocusTimerCenter.shared`） |
| 点击 `打开专注` | 主窗口切到专注模块；popover 关闭 |
| 空态 | 无（专注视图始终有计时器） |

**底部（44pt）**

- 左：`打开 Veyra`（主窗口；若隐藏则显示）。
- 右：`快速添加`（`⌘⇧N`）；打开全局 Quick Add 面板；popover 关闭。
- 中间：今日剩余数（如 `3 项`）；无任务时隐藏。

#### 3.1.4 与主窗口联动

| 场景 | 行为 |
|---|---|
| 主窗口可见 | `NSApp.activate(ignoringOtherApps: true)`；`makeKeyAndOrderFront`；选中任务 |
| 主窗口隐藏 | 显示主窗口；恢复上次 frame；选中任务 |
| 主窗口最小化 | `deminiaturize`；选中任务 |
| 主窗口全屏 | `NSApp.activate`；切换到 Veyra 的 Space；选中任务 |
| 任务在清单 | `model.selection = .project(id)`；`selectedTaskID = task.id` |
| 任务在收件箱 | `model.selection = .inbox`；`selectedTaskID = task.id` |
| 任务已删除 | 不选中；显示「任务已不存在」；刷新列表 |
| 主窗口不存在 | `MainWindowRouter.show()` 创建/显示；再选中 |

#### 3.1.5 键盘与无障碍

- Popover 打开后，`Tab` 在分段控件/列表/底部按钮间移动；`Space` 完成聚焦行；`Enter` 打开聚焦行；`Esc` 关闭。
- 分段控件可用 `←` `→` 切换（SwiftUI Picker 原生）。
- 状态项 `accessibilityLabel`：「Veyra 菜单栏，按钮」；`accessibilityHint`：「打开今日任务、日历或专注」。
- 任务行 label：`标题, 截止 时间, 优先级, 未完成`；checkbox `accessibilityValue`：`已完成/未完成`。
- VoiceOver 朗读视图切换；空态标题/副标题可读。

#### 3.1.6 边界与错误态

| 场景 | 行为 |
|---|---|
| 菜单栏图标被系统隐藏 | 启动时 `statusItem.isVisible = true`；若仍 false，Settings → 通用显示警告「菜单栏图标被系统隐藏，请减少菜单栏图标或重新登录」；诊断导出记录 `statusItemVisible=false` |
| `NSStatusItem` 创建失败 | 弹一次 `NSAlert`：「无法创建菜单栏图标」；主窗口/Dock 仍可用 |
| 无今日任务 | 空态；快速添加按钮可用 |
| 标题超长 | 1 行 `…`；tooltip 显示全文 |
| 时间/时区变化 | 监听 `NSSystemTimeZoneDidChange`；刷新列表 |
| 通知未授权 | 面板仍可用；底部显示「通知未授权」提示，点击打开系统设置 |
| 多显示器 | popover 在状态项所在屏幕；主窗口在鼠标所在屏幕 |
| 全屏应用 | 状态项不可见；全局快捷键仍可用 |

---

### 3.2 全局快捷键（SHE-03）

#### 3.2.1 用户故事

- 作为用户，我要在**任何应用**按 `⌘⇧N` 立即捕获任务，这样不用切到 Veyra。
- 作为用户，我要按 `⌥⌘V` **显示/隐藏主窗口**，这样在写代码时快速查看任务。
- 作为用户，我要**修改全局快捷键**，这样不和我的其他工具冲突。
- 作为用户，我要**注册失败时知道原因并能重试**，这样不会以为快捷键坏了。

#### 3.2.2 默认键位与冲突处理

| 命令 | 默认 | 作用域 | 说明 |
|---|---|---|---|
| 快速添加 | **`⌘⇧N`** | 全局 | 打开 Quick Add 浮动面板 |
| 显示/隐藏主窗口 | **`⌥⌘V`** | 全局 | 可见且 key → 隐藏；否则显示 |

**冲突迁移（必须实现）**

- 现有 `navigation.calendarNewTask` 默认是 `⌘⇧N`，与全局快速添加冲突。
- 本冲刺把 `navigation.calendarNewTask` 默认改为 **`⌘⌥N`**。
- 迁移规则：
  - 用户没有为 `navigation.calendarNewTask` 写入 override → 使用新默认 `⌘⌥N`。
  - 用户已写入 override → 保留 override；若 override 仍是 `⌘⇧N`，Settings 显示冲突，用户自行解决。
- `ShortcutCatalog` 新增两条 `.global` 条目：
  - `global.quickAdd` / `cmd+shift+n`
  - `global.toggleMainWindow` / `opt+cmd+v`
- `ShortcutStore.conflictingEntries` 必须把这两条纳入冲突检测。

#### 3.2.3 Carbon 方案（不需要辅助功能权限）

**为什么用 Carbon**

- `RegisterEventHotKey` 是系统级热键 API，**不需要** `AXIsProcessTrusted` / 辅助功能权限。
- 不使用 `CGEvent.tapCreate`、`NSAddGlobalMonitorForEvents`（两者需要辅助功能权限）。
- 不使用 `NSEvent.addLocalMonitorForEvents`（只在 Veyra 激活时有效）。

**实现骨架**

```swift
import Carbon.HIToolbox

@MainActor
final class HotKeyManager {
    static let shared = HotKeyManager()

    private var refs: [UInt32: EventHotKeyRef] = [:]
    private var actions: [UInt32: () -> Void] = [:]
    private var handlerRef: EventHandlerRef?

    struct Registration {
        let id: UInt32
        let combo: ShortcutCombo
        let action: () -> Void
    }

    func register(_ registration: Registration) throws {
        let modifiers = carbonModifiers(registration.combo)
        let keyCode = try carbonKeyCode(registration.combo.key)
        var hotKeyID = EventHotKeyID(signature: "Veyr".utf8.reduce(OSType(0)) { $0 << 8 | OSType($1) }, id: registration.id)
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(
            modifiers,
            keyCode,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &ref
        )
        guard status == noErr, let ref else {
            throw HotKeyError.registrationFailed(status)
        }
        refs[registration.id] = ref
        actions[registration.id] = registration.action
    }

    func unregisterAll() {
        for (_, ref) in refs { UnregisterEventHotKey(ref) }
        refs.removeAll()
        actions.removeAll()
    }

    /// Called on the main actor by the Carbon event handler.
    func dispatch(id: UInt32) {
        actions[id]?()
    }
}
```

- 键码：`kVK_ANSI_N = 45`、`kVK_ANSI_V = 9`。
- 修饰键：`cmdKey | shiftKey`、`cmdKey | optionKey`。
- 事件：`InstallEventHandler(GetApplicationEventTarget(), callback, 1, &eventSpec, nil, &handlerRef)`；`eventSpec = [kEventClassKeyboard, kEventHotKeyPressed]`。
- 回调必须切回 `MainActor` 执行 UI 动作：从 `EventRef` 取 `kEventParamDirectObject` → `EventHotKeyID` → `HotKeyManager.shared.dispatch(id:)`。

#### 3.2.4 行为规格

**快速添加 `⌘⇧N`**

1. 任意应用触发 → `NSApp.activate(ignoringOtherApps: true)`。
2. 显示 `QuickAddPanel`（480×420），复用 `QuickAddView` 的内容；`dismiss` 由面板控制器接管（不依赖主窗口 sheet）。
3. 面板 `level = .floating`；`collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]`；可拖动；圆角 12pt。
4. 若面板已可见 → 仅聚焦标题；不重复创建。
5. `Enter` 创建任务并关闭；`Esc` 关闭；点击面板外关闭（`hidesOnDeactivate = false` 不适用；用 `NSPanel` + 本地监听）。
6. 创建成功 → 主窗口列表刷新；若主窗口可见，选中并显示详情。
7. 创建失败（空标题）→ 面板抖动/提示；不关闭。

**显示/隐藏主窗口 `⌥⌘V`**

1. 主窗口可见且 key → `orderOut`；不退出应用。
2. 主窗口隐藏/最小化/不在当前 Space → `NSApp.activate`；`show()`；恢复 frame；`makeKeyAndOrderFront`。
3. 只有 Mini 窗口可见 → 显示主窗口（不隐藏 Mini）。
4. 应用隐藏 → `activate` 并显示主窗口。
5. 多显示器 → 主窗口在鼠标所在屏幕；frame 越界则夹紧到 `NSScreen.visibleFrame`。

**全屏应用**

- Carbon 热键仍触发；`NSApp.activate` 切换 Space；Quick Add 面板 `canJoinAllSpaces` + `fullScreenAuxiliary`，可出现在全屏应用之上（若系统允许）。
- 若 macOS 拒绝跨 Space 显示，则先切换到 Veyra Space，再显示面板；测试记录实际行为。

#### 3.2.5 设置可改

- `Settings → 快捷键` 新增两条 `.global` 条目，标记「系统级」badge。
- 修改后 `ShortcutStore.set` → `shortcutRevision + 1` → `HotKeyManager.refresh()`：
  1. `unregisterAll()`；
  2. 读取 `ShortcutStore.combo(for:)`；
  3. 重新 `register`；
  4. 失败 → 回滚到上一个可用组合，并显示错误。
- `SettingsShortcutsView` 的 `globalHint` 文案需更新：
  - 旧：「Global group contains app-level menu shortcuts… no Accessibility permission」
  - 新：「Global 组包含应用级菜单快捷键；⌘⇧N 与 ⌥⌘V 是系统级热键，不需要辅助功能权限。」

#### 3.2.6 冲突与失败提示

| 场景 | 行为 |
|---|---|
| 组合被其他应用占用 | `RegisterEventHotKey` 返回 `OSStatus != noErr`；弹一次 `NSAlert`：「全局快捷键注册失败，可能被其他应用占用」；Settings 行显示红色错误 + 「重试」 |
| 与 Veyra 内部快捷键冲突 | `ShortcutStore.conflictingEntries` 非空；Settings 显示冲突；允许覆盖但标红 |
| 系统保留组合 | `ShortcutCombo.reserved` 拒绝；不写入 |
| 修改后注册失败 | 回滚到上一个组合；显示错误；不丢键 |
| 睡眠/唤醒 | Carbon 注册通常保留；监听 `NSWorkspace.didWakeNotification`，失败则重试 |
| 应用重启 | 启动时注册；失败提示一次 |
| 辅助功能权限 | **不需要**；不得弹辅助功能权限请求 |

#### 3.2.7 边界与错误态

| 场景 | 行为 |
|---|---|
| 全屏应用 | 热键可用；面板/主窗口按 §3.2.4 |
| 多显示器 | 主窗口/Quick Add 在鼠标屏幕；frame 夹紧 |
| 应用隐藏 | 热键激活并显示 |
| 无主窗口 | `MainWindowRouter.show()` 创建 |
| 快速添加面板已开 | 聚焦，不重复 |
| 主窗口在另一个 Space | `activate` + `makeKeyAndOrderFront`；必要时切换 Space |
| 注册失败 | 主窗口/菜单栏/Dock 仍可用；命令面板仍可用 |

---

### 3.3 命令面板（SHE-18）

#### 3.3.1 用户故事

- 作为用户，我要按 `⌘⇧P` 搜命令，这样不记得快捷键也能完成操作。
- 作为用户，我要**模糊搜索**（中文/英文/子序列），这样输入“打印”或“print”都能找到。
- 作为用户，我要**键盘上下选择、Enter 执行、Esc 关闭**，这样手不离键盘。
- 作为用户，我要**禁用命令有原因提示**，这样不会以为按钮坏了。
- 作为用户，我要**没有结果时有提示**，这样知道换关键词。

#### 3.3.2 窗口与视觉

| 项 | 规格 |
|---|---|
| 窗口 | `NSPanel`，**560×420**，不可缩放 |
| 样式 | 无标题栏；圆角 12pt；阴影；`backgroundColor = .clear`；`isOpaque = false` |
| 层级 | `level = .floating`；`collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]` |
| 材质 | `NSVisualEffectView` `.hudWindow` / `.menu`；深色适配 |
| 搜索框 | 52pt 高；13pt；占位「输入命令…」；左侧 `magnifyingglass`；自动聚焦 |
| 列表 | 行高 **36pt**；分组头 **24pt**；最多 10 行可见；滚动 |
| 底部 | 32pt；`↑↓ 导航 · ↵ 执行 · esc 关闭`；右侧显示「N 条命令」 |
| 位置 | 主窗口居中；多显示器时鼠标屏幕居中 |
| 动画 | 120ms 淡入；Reduce Motion 关闭 |

#### 3.3.3 搜索与排序

- 匹配字段：本地化命令名（`titleKey`）、英文回退名、命令 ID 的分词（如 `task.newTask` → `task new`）。
- 规则：
  1. 大小写不敏感；
  2. 去掉 diacritics；
  3. 子序列匹配（`pt` 可匹配 `Print Task List`）；
  4. 中文按字符子序列（`打印` 可匹配 `打印任务列表`）；
  5. 权重：精确 100 > 前缀 80 > 单词开头 60 > 子串 40 > 子序列 20；
  6. 同分按分组顺序 → 命令 ID 字典序；
  7. 空查询显示全部（按分组顺序）。
- 高亮：匹配片段 `foregroundColor = accent`；不改变字号。
- 禁用命令仍显示，透明度 0.45；右侧显示禁用原因（如「需要选中任务」）。

#### 3.3.4 键盘导航

| 键 | 行为 |
|---|---|
| `⌘⇧P` | 打开/关闭命令面板 |
| `↑` / `↓` | 移动选择；跳过禁用行 |
| `Enter` | 执行选中命令；关闭面板 |
| `Esc` | 关闭；不执行 |
| `Tab` | 在搜索框/列表/底部间移动（可选） |
| `⌘K` | 聚焦搜索框（可选） |
| `Space` | 不执行；避免误触 |

#### 3.3.5 命令清单（48 条，≥30）

> 说明：`快捷键` 为默认值；`—` 表示无全局/菜单绑定。命令 ID 是稳定字符串，Testing 用 ID 断言。

**任务（11）**

| # | id | 名称（中/英） | 分组 | 快捷键 | 可用条件 |
|---:|---|---|---|---|---|
| 1 | `task.newTask` | 新建任务 / New Task | 任务 | `⌘N` | 始终 |
| 2 | `task.quickAdd` | 快速添加 / Quick Add | 任务 | `⌘⇧N`（全局） | 始终 |
| 3 | `task.complete` | 完成所选任务 / Complete Task | 任务 | `Space`（列表） | 选中任务 |
| 4 | `task.reopen` | 重新打开所选任务 / Reopen Task | 任务 | — | 选中已完成任务 |
| 5 | `task.wontDo` | 标记为“不做” / Won't Do | 任务 | `⌘⇧W` | 选中未完成任务 |
| 6 | `task.delete` | 删除所选任务 / Delete Task | 任务 | `⌘⌫` | 选中任务 |
| 7 | `task.duplicate` | 复制所选任务 / Duplicate Task | 任务 | `⌘D` | 选中任务 |
| 8 | `task.pin` | 置顶/取消置顶 / Pin Task | 任务 | — | 选中任务 |
| 9 | `task.moveToInbox` | 移到收件箱 / Move to Inbox | 任务 | — | 选中任务 |
| 10 | `task.moveToToday` | 今天到期 / Due Today | 任务 | — | 选中任务 |
| 11 | `task.moveToTomorrow` | 明天到期 / Due Tomorrow | 任务 | — | 选中任务 |

**清单（5）**

| # | id | 名称（中/英） | 分组 | 快捷键 | 可用条件 |
|---:|---|---|---|---|---|
| 12 | `list.new` | 新建清单… / New List… | 清单 | — | 始终 |
| 13 | `list.newFolder` | 新建文件夹… / New Folder… | 清单 | — | 始终 |
| 14 | `list.rename` | 重命名当前清单… / Rename List… | 清单 | — | 选中清单 |
| 15 | `list.archive` | 归档当前清单 / Archive List | 清单 | — | 选中清单 |
| 16 | `list.showCompleted` | 显示/隐藏已完成 / Show Completed | 清单 | `⌘⇧H` | 始终 |

**导航（8）**

| # | id | 名称（中/英） | 分组 | 快捷键 | 可用条件 |
|---:|---|---|---|---|---|
| 17 | `nav.today` | 前往今天 / Go to Today | 导航 | `⌘T` | 始终 |
| 18 | `nav.inbox` | 收件箱 / Inbox | 导航 | `⌘1` | 始终 |
| 19 | `nav.upcoming` | 未来 7 天 / Next 7 Days | 导航 | `⌘3` | 始终 |
| 20 | `nav.all` | 全部任务 / All Tasks | 导航 | `⌘4` | 始终 |
| 21 | `nav.completed` | 已完成 / Completed | 导航 | — | 始终 |
| 22 | `nav.trash` | 垃圾桶 / Trash | 导航 | — | 始终 |
| 23 | `nav.search` | 搜索任务… / Search Tasks… | 导航 | `⌘F` | 始终 |
| 24 | `nav.calendar` | 日历 / Calendar | 导航 | `⌘⇧C` | 始终 |

**视图（4）**

| # | id | 名称（中/英） | 分组 | 快捷键 | 可用条件 |
|---:|---|---|---|---|---|
| 25 | `view.toggleSidebar` | 显示/隐藏侧边栏 / Toggle Sidebar | 视图 | `⌘⇧S` | 始终 |
| 26 | `view.sortBy` | 排序方式… / Sort By… | 视图 | — | 列表表面 |
| 27 | `view.printList` | 打印任务列表… / Print Task List… | 视图 | `⌘P` | 有可打印任务 |
| 28 | `view.appearance` | 切换浅色/深色 / Toggle Appearance | 视图 | — | 始终 |

**模块（8）**

| # | id | 名称（中/英） | 分组 | 快捷键 | 可用条件 |
|---:|---|---|---|---|---|
| 29 | `module.notes` | 打开笔记 / Open Notes | 模块 | — | 始终 |
| 30 | `module.templates` | 管理模板 / Manage Templates | 模块 | — | 始终 |
| 31 | `module.matrix` | 四象限 / Eisenhower Matrix | 模块 | — | 始终 |
| 32 | `module.habits` | 习惯 / Habits | 模块 | — | 始终 |
| 33 | `module.focus` | 专注 / Focus | 模块 | — | 始终 |
| 34 | `module.countdown` | 倒数日 / Countdown | 模块 | — | 始终 |
| 35 | `module.summary` | 摘要 / Summary | 模块 | — | 始终 |
| 36 | `module.weeklyReview` | 每周回顾 / Weekly Review | 模块 | — | 始终 |

**数据（6）**

| # | id | 名称（中/英） | 分组 | 快捷键 | 可用条件 |
|---:|---|---|---|---|---|
| 37 | `data.export` | 导出任务… / Export Tasks… | 数据 | `⇧⌘E` | 始终 |
| 38 | `data.importCSV` | 导入 CSV… / Import CSV… | 数据 | — | 始终 |
| 39 | `data.importICal` | 导入 iCal… / Import iCal… | 数据 | — | 始终 |
| 40 | `data.backup` | 立即备份… / Back Up Now… | 数据 | `⌘⇧B` | 始终 |
| 41 | `data.restore` | 从备份恢复… / Restore from Backup… | 数据 | — | 始终 |
| 42 | `data.reveal` | 在 Finder 中显示数据 / Reveal Data in Finder | 数据 | — | 始终 |

**窗口（4）**

| # | id | 名称（中/英） | 分组 | 快捷键 | 可用条件 |
|---:|---|---|---|---|---|
| 43 | `window.main` | 显示/隐藏主窗口 / Toggle Main Window | 窗口 | `⌥⌘V`（全局） | 始终 |
| 44 | `window.mini` | 显示 Mini 窗口 / Show Mini Window | 窗口 | `⌃⌘M` | 始终 |
| 45 | `window.commandPalette` | 命令面板 / Command Palette | 窗口 | `⌘⇧P` | 始终 |
| 46 | `window.settings` | 设置… / Settings… | 窗口 | `⌘,` | 始终 |

**帮助（2）**

| # | id | 名称（中/英） | 分组 | 快捷键 | 可用条件 |
|---:|---|---|---|---|---|
| 47 | `help.shortcuts` | 键盘快捷键 / Keyboard Shortcuts | 帮助 | `⌘⇧/` | 始终 |
| 48 | `help.about` | 关于 Veyra / About Veyra | 帮助 | — | 始终 |

**合计 48 条**：任务 11 + 清单 5 + 导航 8 + 视图 4 + 模块 8 + 数据 6 + 窗口 4 + 帮助 2。

**命令实现约定**

- `CommandCatalog` 是唯一命令清单；`CommandPaletteModel` 只负责过滤/选择/执行。
- 命令 ID 与 `ShortcutCatalog` 不要求一一对应；快捷键列优先读 `ShortcutStore.combo(for:)`，未收录显示 `—` 或系统标准（如 `⌘,`）。
- 禁用条件由 `CommandContext` 提供：`selectedTask`、`selectedList`、`isListSurface`、`hasPrintableTasks`。
- 破坏性命令（删除/放弃）仍走现有确认对话框；命令面板不绕过确认。
- 执行后关闭面板；显示 toast（如「已创建任务」「已导出」）；失败显示错误弹窗。

#### 3.3.6 边界与错误态

| 场景 | 行为 |
|---|---|
| 无匹配 | 「没有匹配的命令」+ 「试试“打印”或“备份”」 |
| 全部禁用 | 仍显示；Enter 无动作；VoiceOver 读禁用原因 |
| 查询超长 | 截断到 100 字符；不崩溃 |
| 执行失败 | 关闭面板；显示错误；不改变选择 |
| 面板已打开 | 再按 `⌘⇧P` 关闭；不叠加 |
| 主窗口全屏 | 面板 `canJoinAllSpaces` + `fullScreenAuxiliary`；可显示 |
| 多显示器 | 鼠标屏幕居中 |
| 深色模式 | `.hudWindow` 材质；对比度 ≥4.5:1 |
| Reduce Motion | 无淡入动画 |

---

### 3.4 Mini 窗口（SHE-02）

#### 3.4.1 用户故事

- 作为用户，我要一个**常驻小窗只看今天**，这样在主窗口之外也能看到今日任务。
- 作为用户，我要**置顶 Mini**，这样写代码时它不会被遮住。
- 作为用户，我要**在 Mini 里直接勾选完成**，这样不用切窗口。
- 作为用户，我要**在 Mini 底部快速添加今天任务**，这样随手记一条。
- 作为用户，我要**点击任务跳到主窗口详情**，这样需要编辑时一步到位。

#### 3.4.2 窗口与视觉

| 项 | 规格 |
|---|---|
| 窗口 | `NSPanel`，**280×420**，不可缩放 |
| 样式 | 无标题栏；圆角 12pt；阴影；`backgroundColor = .clear`；`isOpaque = false` |
| 置顶 | 默认开；`level = .floating`；关闭后 `.normal` |
| 行为 | `isMovableByWindowBackground = true`；`hidesOnDeactivate = false` |
| 空间 | `collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]` |
| 位置 | 主屏幕右上角，距顶/右 16pt；记忆 frame |
| 单实例 | `MiniWindowController.shared`；重复打开只显示/聚焦 |
| 关闭 | 隐藏窗口，不退出应用 |

#### 3.4.3 内容

**头部（44pt）**

- 左：`今天` 13pt semibold + 剩余数 11pt secondary。
- 右：置顶按钮（`pin.fill` / `pin`，18pt）+ 关闭按钮（`xmark`，18pt）。
- 头部下 1pt 分隔线。

**列表（最大 300pt）**

| 项 | 规格 |
|---|---|
| 范围 | 今日到期 + 已逾期（active） |
| 排序 | 逾期在前；due date 升序；priority 降序 |
| 行高 | **40pt** |
| 行内容 | 16pt checkbox · 13pt 标题（1 行 `…`）· 11pt 时间 · 优先级点 |
| 逾期 | 时间红色 |
| 完成 | 勾选后 120ms 移除；主窗口同步 |
| 点击行 | 打开主窗口、选中任务、显示详情；Mini 保持 |
| 空态 | 32pt `sun.max` + 「今天没有任务」+ 「享受这份清爽」 |
| 滚动 | 超出 300pt 滚动；滚动条自动隐藏 |

**底部（48pt）**

- `TextField`：「添加任务…」；13pt；圆角 8pt；背景 `Color.primary.opacity(0.05)`。
- `Enter`：创建任务（due = 今天，`isAllDay = true`，默认清单）；清空；保持焦点。
- 空标题 `Enter`：无动作；不关闭。
- `Esc`：有文本 → 清空；无文本 → 隐藏 Mini。
- 右侧 `plus.circle.fill` 按钮：与 Enter 等价。
- 底部下方 4pt：`打开主窗口` 11pt secondary；点击显示主窗口。

#### 3.4.4 与主窗口联动

| 场景 | 行为 |
|---|---|
| Mini 勾选完成 | `AppModel.toggleCompletion`；主窗口列表/详情同步；重复任务生成下一次 |
| Mini 点击行 | 主窗口显示；`selectedTaskID = task.id`；`selection = task.projectID.map { .project($0) } ?? .inbox` |
| 主窗口修改任务 | Mini 自动刷新（同一 `AppModel`） |
| 主窗口删除任务 | Mini 移除该行 |
| 主窗口隐藏 | Mini 仍可见；「打开主窗口」显示主窗口 |
| 主窗口全屏 | Mini 仍可置顶显示（`fullScreenAuxiliary`） |
| 任务被永久删除 | Mini 移除；不选中 |

#### 3.4.5 键盘与无障碍

- 打开 Mini → 快速添加输入框聚焦。
- `Tab` 在输入框/列表/置顶/关闭间移动；`Space` 完成聚焦行；`Enter` 打开聚焦行；`Esc` 清空/隐藏。
- 置顶按钮 label：「置顶 Mini 窗口」/「取消置顶」；关闭 label：「关闭 Mini 窗口」。
- 任务行 label：标题、时间、优先级、完成状态；checkbox `accessibilityValue`。
- VoiceOver 朗读「今天 N 项」。

#### 3.4.6 边界与错误态

| 场景 | 行为 |
|---|---|
| 无今日任务 | 空态；快速添加可用 |
| 标题超长 | 1 行 `…`；tooltip 全文 |
| 任务很多 | 滚动；不卡顿（100 条 <100ms） |
| 显示器断开 | frame 夹紧到 `NSScreen.visibleFrame`；不消失 |
| 多显示器 | 记忆 frame；若屏幕不存在则回主屏右上 |
| 置顶关闭 | 降到 `.normal`；仍为独立窗口 |
| Mini 已开 | 菜单命令再次触发 → 显示/聚焦，不重复 |
| 主窗口不存在 | 「打开主窗口」创建主窗口 |

---

### 3.5 Dock（SHE-10）

#### 3.5.1 用户故事

- 作为用户，我要 **Dock 角标显示今天还要做多少**，这样不打开应用也知道。
- 作为用户，我要**选择角标来源**（今天/未完成/无），这样不被数字打扰。
- 作为用户，我要**右键 Dock 新建任务/打开今天/退出**，这样最常用操作一步完成。

#### 3.5.2 角标来源

| 来源 | 计数规则 | 默认 |
|---|---|---|
| `today` | active 任务中 `dueDate <= 今天结束`（**含逾期**） | ✅ |
| `open` | 所有 active 任务（未完成/未放弃/未删除） | — |
| `none` | 不显示角标 | — |

- active = `!isCompleted && !isTrashed && status != .wontDo`。
- 计数上限：>99 → `99+`；0 → `nil`。
- 更新时机：
  - 启动；
  - 任务新增/完成/重开/删除/恢复/永久删除；
  - due date 变化；
  - 设置 `badgeSource` 变化；
  - 午夜（`NSCalendarDayChanged`）；
  - 时区变化（`NSSystemTimeZoneDidChange`）。
- 设置页现有 `badgeSource` 直接复用；不新增设置。

#### 3.5.3 右键菜单（三项）

| 顺序 | 菜单项 | 行为 | 图标 |
|---:|---|---|---|
| 1 | 新建任务 | 打开 Quick Add 面板（480×420） | `plus.circle` |
| 2 | 打开今天 | 显示主窗口；`selection = .today` | `sun.max` |
| 3 | 退出 Veyra | `NSApp.terminate(nil)` | `power` |

- `AppDelegate.applicationDockMenu(_:)` 返回 `NSMenu`；三项固定顺序。
- 应用隐藏时菜单仍可用；「新建任务」会激活应用并显示面板。
- 不显示分隔线；不添加其他项（严格三项）。

#### 3.5.4 边界与错误态

| 场景 | 行为 |
|---|---|
| 角标 0 | `badgeLabel = nil` |
| 角标 >99 | `99+` |
| 设置为 `none` | 无角标；右键菜单仍可用 |
| 应用隐藏 | 右键菜单可用；退出仍终止 |
| 主窗口不存在 | 「打开今天」创建主窗口 |
| 菜单栏模式共存 | 两者独立；不互相隐藏 |
| 午夜 | 刷新 today 计数 |

---

## 4. UI/UX 规格

### 4.1 视觉令牌

| 面 | 尺寸 | 背景 | 圆角 | 间距 |
|---|---|---|---|---|
| 菜单栏 popover | 360×480 | `windowBackground` + `.menu` material | 12pt | 16pt |
| 命令面板 | 560×420 | `.hudWindow` material | 12pt | 16pt |
| Mini 窗口 | 280×420 | `windowBackground` | 12pt | 12pt |
| Quick Add 面板 | 480×420 | `windowBackground` | 12pt | 16pt |
| 菜单栏任务行 | 44pt | 透明 | 8pt hover | 8pt |
| 命令面板行 | 36pt | 透明 | 6pt selected | 8pt |
| Mini 任务行 | 40pt | 透明 | 8pt hover | 8pt |

- 颜色全部走 `VeyraTheme`：`accent`、`accentSoft`、`danger`、`separator`、`textSecondary`。
- 深色模式：不反色；面板材质跟随 `effectiveAppearance`；正文对比度 ≥4.5:1。
- 状态项图标为 template image；系统自动适配深浅色。
- 动效：面板 120ms 淡入；选中 120ms；Reduce Motion 关闭。
- 焦点环：2pt accent；所有可交互控件可见。

### 4.2 键盘可达性

| 面 | 路径 |
|---|---|
| 菜单栏 | 状态项点击 → `Tab` 到分段/列表 → `↑↓` 选择 → `Space` 完成 → `Enter` 打开 → `Esc` 关闭 |
| 命令面板 | `⌘⇧P` → 输入 → `↑↓` → `Enter` → `Esc` |
| Mini | `⌃⌘M` → 输入框 → `Enter` 添加 → `Tab` 到列表 → `Space` 完成 → `Esc` 隐藏 |
| Dock | 右键 → `↑↓` → `Enter` |
| 全局 | `⌘⇧N` / `⌥⌘V` 在任意应用 |

### 4.3 VoiceOver

- 状态项：`Veyra 菜单栏，按钮`；hint「打开今日任务、日历或专注」。
- 菜单栏任务行：`标题, 截止 今天 10:00, 高优先级, 未完成`。
- 命令面板行：`名称, 快捷键, 禁用原因`。
- Mini：`今天 3 项`；置顶按钮 `置顶 Mini 窗口`；关闭 `关闭 Mini 窗口`。
- Dock 菜单项：系统朗读菜单标题。

---

## 5. 边界与错误态总表

| 场景 | 影响 | 处理 |
|---|---|---|
| 菜单栏图标被系统隐藏 | 面板不可达 | 启动时 `isVisible = true`；仍 false → Settings 警告 + 诊断 |
| `NSStatusItem` 创建失败 | 菜单栏不可用 | 弹一次警告；主窗口/Dock/快捷键仍可用 |
| 热键注册失败 | 全局快捷键不可用 | 弹一次警告；Settings 错误 + 重试；命令面板仍可用 |
| 热键冲突 | 组合不确定 | Settings 冲突提示；允许覆盖但标红；失败回滚 |
| 全屏应用 | 状态项不可见 | 热键可用；面板/主窗口按 Space 规则 |
| 多显示器 | 窗口越界/错屏 | frame 夹紧；面板/Quick Add 在鼠标屏幕 |
| 通知未授权 | 提醒不弹 | 菜单栏仍可用；提示「通知未授权」 |
| 睡眠/唤醒 | 热键可能失效 | 监听唤醒；重试注册 |
| 命令面板无结果 | 用户迷路 | 空态 + 关键词建议 |
| Mini 显示器断开 | 窗口消失 | 夹紧到 `visibleFrame` |
| Dock 角标 0/>99 | 显示异常 | nil / `99+` |
| 主窗口不存在 | 跳转失败 | `MainWindowRouter.show()` 创建 |

---

## 6. 双语文案 key 表

| key | en | zh-Hans |
|---|---|---|
| `menubar.title` | Veyra | Veyra |
| `menubar.view.today` | Today | 今日 |
| `menubar.view.calendar` | Calendar | 日历 |
| `menubar.view.focus` | Focus | 专注 |
| `menubar.open` | Open Veyra | 打开 Veyra |
| `menubar.quickAdd` | Quick Add | 快速添加 |
| `menubar.todayCount` | %d today | 今天 %d 项 |
| `menubar.empty.today.title` | No tasks today | 今天没有任务 |
| `menubar.empty.today.subtitle` | Enjoy the calm. | 享受这份清爽。 |
| `menubar.calendar.today` | Today | 今天 |
| `menubar.focus.start` | Start | 开始 |
| `menubar.focus.pause` | Pause | 暂停 |
| `menubar.focus.resume` | Resume | 继续 |
| `menubar.focus.open` | Open Focus | 打开专注 |
| `menubar.notificationsDenied` | Notifications are off. | 通知未授权。 |
| `menubar.hidden.title` | Menu bar icon is hidden | 菜单栏图标被隐藏 |
| `menubar.hidden.message` | Reduce menu bar icons or sign out and back in. | 请减少菜单栏图标，或重新登录。 |
| `hotkey.registrationFailed` | Global shortcut registration failed | 全局快捷键注册失败 |
| `hotkey.registrationFailed.message` | The shortcut may be in use by another app. | 快捷键可能被其他应用占用。 |
| `hotkey.retry` | Retry | 重试 |
| `hotkey.systemLevel` | System-wide | 系统级 |
| `hotkey.noAccessibility` | No Accessibility permission required. | 不需要辅助功能权限。 |
| `palette.title` | Command Palette | 命令面板 |
| `palette.placeholder` | Type a command… | 输入命令… |
| `palette.noResults` | No matching commands | 没有匹配的命令 |
| `palette.noResults.hint` | Try “print” or “backup”. | 试试“打印”或“备份”。 |
| `palette.footer` | ↑↓ navigate · ↵ run · esc close | ↑↓ 导航 · ↵ 执行 · esc 关闭 |
| `palette.count` | %d commands | %d 条命令 |
| `palette.group.task` | Tasks | 任务 |
| `palette.group.list` | Lists | 清单 |
| `palette.group.navigation` | Navigation | 导航 |
| `palette.group.view` | View | 视图 |
| `palette.group.module` | Modules | 模块 |
| `palette.group.data` | Data | 数据 |
| `palette.group.window` | Window | 窗口 |
| `palette.group.help` | Help | 帮助 |
| `palette.disabled` | Unavailable | 不可用 |
| `mini.title` | Today | 今天 |
| `mini.pin` | Keep Mini on top | 置顶 Mini 窗口 |
| `mini.unpin` | Stop keeping Mini on top | 取消置顶 |
| `mini.close` | Close Mini window | 关闭 Mini 窗口 |
| `mini.quickAdd` | Add a task… | 添加任务… |
| `mini.openMain` | Open main window | 打开主窗口 |
| `mini.empty.title` | No tasks today | 今天没有任务 |
| `mini.empty.subtitle` | Enjoy the calm. | 享受这份清爽。 |
| `dock.newTask` | New Task | 新建任务 |
| `dock.openToday` | Open Today | 打开今天 |
| `dock.quit` | Quit Veyra | 退出 Veyra |
| `dock.badge.today` | Today | 今天 |
| `dock.badge.open` | Open | 未完成 |
| `dock.badge.none` | None | 无 |

---

## 7. 验收清单（AC 编号，Testing 直接引用）

> 优先级：P0 = 阻塞合并；P1 = 本轮必须通过；P2 = 可带已知问题合并但需记录。
> 测试层级：U = 单元，I = 集成，UI = 界面，L = 本地化，P = 性能。

### 7.1 菜单栏（AC-SH2）

| AC | 陈述 | 层级 | 优先级 |
|---|---|---|---|
| AC-SH2-01 | 菜单栏图标存在，template image，tooltip「Veyra」 | UI | P0 |
| AC-SH2-02 | 点击图标打开 360×480 popover；再次点击关闭；点击外部关闭 | UI | P0 |
| AC-SH2-03 | 三视图 今日/日历/专注 可切换；默认今日；记住上次视图 | UI | P0 |
| AC-SH2-04 | 今日视图行高 44pt；checkbox/标题/时间/优先级正确；逾期红色 | UI | P0 |
| AC-SH2-05 | 今日视图勾选完成任务；主窗口同步；重复任务生成下一次 | I | P0 |
| AC-SH2-06 | 今日视图点击行打开主窗口、选中任务、显示详情 | I | P0 |
| AC-SH2-07 | 日历视图迷你月渲染；今天高亮；点击日期跳转主窗口日历日视图 | UI | P1 |
| AC-SH2-08 | 专注视图显示计时器；开始/暂停/继续可用；打开主窗口专注 | UI | P1 |
| AC-SH2-09 | 底部「打开 Veyra」「快速添加」可用；快速添加打开 Quick Add 面板 | UI | P0 |
| AC-SH2-10 | 三视图空态正确；无任务时快速添加可用 | UI | P1 |
| AC-SH2-11 | 深色模式可读；VoiceOver 标签完整 | UI/L | P1 |
| AC-SH2-12 | 图标被系统隐藏/创建失败有提示；多显示器不越界 | I | P1 |

### 7.2 命令面板（AC-CP）

| AC | 陈述 | 层级 | 优先级 |
|---|---|---|---|
| AC-CP-01 | `⌘⇧P` 打开/关闭命令面板；不叠加 | UI | P0 |
| AC-CP-02 | 窗口 560×420；搜索框自动聚焦 | UI | P0 |
| AC-CP-03 | 模糊搜索支持中文/英文/子序列；高亮匹配 | U | P0 |
| AC-CP-04 | 分组顺序 任务/清单/导航/视图/模块/数据/窗口/帮助 | U | P1 |
| AC-CP-05 | `↑↓` 跳过禁用行；`Enter` 执行；`Esc` 关闭 | UI | P0 |
| AC-CP-06 | `CommandCatalog` ≥30 条命令（本文件 48 条） | U | P0 |
| AC-CP-07 | 每条命令可执行；破坏性命令走确认 | I | P0 |
| AC-CP-08 | 禁用命令显示原因；Enter 无动作 | UI | P1 |
| AC-CP-09 | 无匹配时显示空态 + 关键词建议 | UI | P1 |
| AC-CP-10 | 深色模式可读；Reduce Motion 关闭动画 | UI | P1 |
| AC-CP-11 | 执行后关闭面板；toast/错误提示正确 | I | P1 |
| AC-CP-12 | VoiceOver 读名称/快捷键/禁用原因；键盘全流程 | UI/L | P1 |

### 7.3 Mini 窗口（AC-MW）

| AC | 陈述 | 层级 | 优先级 |
|---|---|---|---|
| AC-MW-01 | Mini 窗口 280×420；默认置顶 `.floating` | UI | P0 |
| AC-MW-02 | 置顶按钮切换 `.floating`/`.normal`；状态持久化 | UI | P0 |
| AC-MW-03 | 显示今日 + 逾期 active 任务；排序正确 | I | P0 |
| AC-MW-04 | 勾选完成；主窗口同步；重复任务生成下一次 | I | P0 |
| AC-MW-05 | 底部快速添加：Enter 创建今天全天任务；清空；保持焦点 | I | P0 |
| AC-MW-06 | 点击行打开主窗口、选中任务、显示详情 | I | P0 |
| AC-MW-07 | 单实例；重复打开只聚焦 | UI | P1 |
| AC-MW-08 | 位置记忆；屏幕断开/多显示器夹紧 | I | P1 |
| AC-MW-09 | 空态正确；无任务时快速添加可用 | UI | P1 |
| AC-MW-10 | 深色模式可读；圆角/阴影符合规格 | UI | P1 |
| AC-MW-11 | 键盘可完成添加/完成/打开；VoiceOver 标签完整 | UI/L | P1 |
| AC-MW-12 | 主窗口隐藏/全屏时 Mini 仍可用；「打开主窗口」正确 | I | P1 |

### 7.4 Dock（AC-DK）

| AC | 陈述 | 层级 | 优先级 |
|---|---|---|---|
| AC-DK-01 | 角标来源 today/open/none 可设置；默认 today | I | P0 |
| AC-DK-02 | today 计数含逾期 active 任务 | U | P0 |
| AC-DK-03 | open 计数 = 所有 active 任务 | U | P0 |
| AC-DK-04 | none 不显示角标 | I | P0 |
| AC-DK-05 | 任务变化/设置变化/午夜/时区变化后 ≤50ms 更新 | I | P1 |
| AC-DK-06 | >99 显示 `99+`；0 显示 nil | U | P1 |
| AC-DK-07 | 右键菜单严格三项：新建任务/打开今天/退出 | UI | P0 |
| AC-DK-08 | 三项动作正确；应用隐藏时仍可用 | I | P0 |

### 7.5 全局快捷键（AC-GH）

| AC | 陈述 | 层级 | 优先级 |
|---|---|---|---|
| AC-GH-01 | Carbon `RegisterEventHotKey` 注册两个热键；不请求辅助功能权限 | I | P0 |
| AC-GH-02 | `⌘⇧N` 在任意应用打开 Quick Add 面板 | I | P0 |
| AC-GH-03 | `⌥⌘V` 显示/隐藏主窗口；隐藏不退出 | I | P0 |
| AC-GH-04 | Finder/Safari/全屏应用中均可触发 | I | P0 |
| AC-GH-05 | 全屏应用中 `⌘⇧N` / `⌥⌘V` 可用；面板可显示 | I | P1 |
| AC-GH-06 | 与 Veyra 内部快捷键冲突时 Settings 标红；允许覆盖 | UI | P1 |
| AC-GH-07 | 注册失败弹一次警告；Settings 显示错误 + 重试；回滚旧组合 | I | P0 |
| AC-GH-08 | 设置修改后 `shortcutRevision` 触发重新注册 | I | P0 |
| AC-GH-09 | 不使用 `CGEvent`/`NSAddGlobalMonitorForEvents`；无辅助功能弹窗 | U | P0 |
| AC-GH-10 | 多显示器：窗口在鼠标屏幕；frame 夹紧 | I | P1 |
| AC-GH-11 | Quick Add 面板 480×420；Enter 创建；Esc 关闭；不重复创建 | UI | P0 |
| AC-GH-12 | 睡眠/唤醒后热键仍可用；失败重试 | I | P2 |

---

## 8. 测试点

### 8.1 单元测试（`VeyraTests/M16Shell/`）

- `HotKeyManager`：注入 Carbon 注册函数，验证 modifiers/keyCode/id；注册失败抛错；unregisterAll；重复注册。
- `ShortcutCatalog`：新增 `global.quickAdd`/`global.toggleMainWindow`；`navigation.calendarNewTask` 默认迁移；冲突检测包含两条全局。
- `CommandCatalog`：48 条；分组顺序；无重复 ID；禁用条件；快捷键映射。
- `CommandPaletteFilter`：空查询/前缀/子串/子序列/中文/英文；排序稳定；禁用过滤。
- `DockBadge`：today 含逾期、open 全量、none、99+、0；设置变化。
- `MiniWindowTodayFilter`：今日+逾期、排序、完成过滤。
- `MenuBarPanelViewModel`：三视图切换、今日计数、选中任务。
- `MainWindowRouter`：显示/隐藏/最小化/全屏/多显示器夹紧（可测部分）。

### 8.2 集成 / UI 测试

- 菜单栏：点击图标 → popover；三视图切换；完成今天任务；点击行跳主窗口；空态。
- 命令面板：`⌘⇧P`；输入「打印」/「print」/「备份」；↑↓/Enter/Esc；禁用命令；无结果。
- Mini：打开/关闭；置顶；完成；快速添加；点击行；单实例；位置。
- Dock：角标来源切换；计数；右键三项；动作。
- 全局快捷键：Finder/Safari/全屏应用；`⌘⇧N`/`⌥⌘V`；设置修改；冲突；失败。
- 深色/双语/VoiceOver：菜单栏、面板、Mini、Dock 菜单。

### 8.3 性能

- 菜单栏打开 ≤100ms；命令面板过滤 ≤50ms；Mini 渲染 ≤100ms；Dock 角标 ≤50ms；热键注册 ≤50ms。
- 100 条今日任务滚动 60fps；10k 任务不影响主窗口。

---

## 9. 里程碑与估算

| 里程碑 | 内容 | 预估 | 退出标准 |
|---|---|---:|---|
| M1.6-D1 | 菜单栏三视图 + 联动 + 空态 | 2 人日 | AC-SH2-01…12 |
| M1.6-D2 | Carbon 热键 + 设置 + 冲突/失败 | 2 人日 | AC-GH-01…12 |
| M1.6-D3 | Dock 角标 + 右键三项 | 1 人日 | AC-DK-01…08 |
| M1.6-E1 | 命令面板 + 48 条命令 | 3 人日 | AC-CP-01…12 |
| M1.6-E2 | Mini 窗口 + 联动 | 2 人日 | AC-MW-01…12 |
| M1.6-D/E QA | 验收/修复/回归 | 2 人日 | 全量 1363+ 新增，0 failures |

**合计**：12 人日；D/E 并行约 1.5 周；单人约 2.5 周。

---

## 10. 风险与缓解

| 风险 | 影响 | 概率 | 缓解 |
|---|---|---|---|
| Carbon 热键被其他应用占用 | 全局快捷键不可用 | 中 | 明确错误 + 重试 + 设置可改；命令面板兜底 |
| `⌘⇧N` 与日历新建冲突 | 快捷键歧义 | 高 | 迁移 `navigation.calendarNewTask` 到 `⌘⌥N`；冲突检测 |
| 菜单栏图标被系统隐藏 | 面板不可达 | 中 | 启动检测 + Settings 警告 + 诊断；Dock/快捷键兜底 |
| Popover 焦点/键盘问题 | 无法操作 | 中 | `Tab`/`Space`/`Enter` 测试；VoiceOver 走查 |
| 命令面板命令过多/性能 | 搜索卡顿 | 低 | 48 条；过滤 ≤50ms；分组；索引 |
| Mini 置顶遮挡 | 干扰其他应用 | 中 | 默认置顶但可关；位置记忆；关闭即隐藏 |
| Dock 角标来源语义 | 计数不符预期 | 中 | 明确 today 含逾期；设置页说明；测试覆盖 |
| 全屏/多显示器 | 面板/窗口不可见 | 中 | `canJoinAllSpaces` + `fullScreenAuxiliary`；frame 夹紧；手工矩阵 |
| 辅助功能权限误解 | 用户拒绝 | 低 | Carbon 不需要权限；文案明确 |

---

## 11. 开放问题（PM 决策）

| # | 问题 | 建议 | 状态 |
|---|---|---|---|
| Q1 | 菜单栏默认视图？ | **今日**；记住上次视图 | 待确认 |
| Q2 | `navigation.calendarNewTask` 迁移到 `⌘⌥N`？ | **是**；无 override 用户自动迁移 | 待确认 |
| Q3 | Dock today 是否含逾期？ | **含逾期**；更符合角标直觉 | 待确认 |
| Q4 | Mini 默认位置？ | **主屏右上角 16pt**；记忆 frame | 待确认 |
| Q5 | 命令面板命令集 48 条是否合适？ | **是**；≥30 即可，48 覆盖主流程 | 待确认 |
| Q6 | 菜单栏图标用 `checklist` 还是 `calendar.badge.clock`？ | **`checklist`**；更代表任务 | 待确认 |
| Q7 | Quick Add 面板尺寸？ | **480×420**；复用现有 QuickAddView | 待确认 |
| Q8 | Dock 角标 >99 显示 `99+`？ | **是** | 待确认 |

---

## 12. Definition of Done

- [ ] AC-SH2-01…12、AC-CP-01…12、AC-MW-01…12、AC-DK-01…08、AC-GH-01…12 的 P0/P1 通过；P2 有记录。
- [ ] 全量测试 `1363 + 新增`，0 failures。
- [ ] 菜单栏三视图可用；面板打开 ≤100ms；图标隐藏有提示。
- [ ] 全局快捷键在任意应用可用；注册失败有明确提示；设置可改；无辅助功能权限弹窗。
- [ ] 命令面板 560×420；≥30 条命令可执行；过滤 ≤50ms；键盘/VoiceOver 通过。
- [ ] Mini 280×420；默认置顶；可完成今天任务；单实例；位置记忆。
- [ ] Dock 角标来源正确；>99 `99+`；右键严格三项。
- [ ] 深色/双语/VoiceOver 全部通过；外壳 UI/UX 相似度 ≥85%，无 Blocker/Major。
- [ ] 文档：`docs/acceptance/TEST_REPORT_M16D.md`、`docs/acceptance/UIUX_COMPARISON_M16D.md`、`docs/product/NEXT_STEPS.md`。

---

## 13. 附录：设置键与兼容

| Key | 默认 | 说明 |
|---|---|---|
| `veyra.menuBar.enabled` | `true` | 是否创建状态项 |
| `veyra.menuBar.view` | `today` | `today` / `calendar` / `focus` |
| `veyra.miniWindow.frame` | *(absent)* | `{{x,y},{w,h}}` 字符串；缺失用主屏右上 |
| `veyra.miniWindow.alwaysOnTop` | `true` | `true` / `false` |
| `veyra.settings.shortcuts.global.quickAdd` | *(absent)* | 缺省 `cmd+shift+n` |
| `veyra.settings.shortcuts.global.toggleMainWindow` | *(absent)* | 缺省 `opt+cmd+v` |
| `veyra.settings.shortcuts.navigation.calendarNewTask` | *(absent)* | 新默认 `cmd+opt+n` |

**兼容性**

- 新增键均有默认值；旧用户升级后：
  - 菜单栏默认启用；
  - Mini 默认不打开；
  - `navigation.calendarNewTask` 无 override 时自动迁移到 `⌘⌥N`；
  - 全局热键启动时注册；失败不阻塞启动。
- 不修改 SwiftData schema；不迁移任务数据。
