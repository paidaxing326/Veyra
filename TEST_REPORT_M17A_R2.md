# Veyra M1.7-A 第 2 轮验收报告（设置窗口九分页）

> 角色：Testing / Acceptance（独立于 Coding）
> 被测对象：commit **`68289c3`**（分支 `feature/m1.7-settings`）
> 验收依据：`docs/REQUIREMENTS_V1.md` §3.10 REQ-SET-001…005、`docs/M17_SETTINGS.md`、`docs/UIUX_SIMILARITY_RUBRIC.md`
> **结论：PASS（允许合并）**
> 指定测试：**56 tests / 0 failures**；额外回归：**155 tests / 0 failures**（覆盖 Coding 所称 100 条回归的超集）
> 全量：按指示未跑（本机 1000+ 条会卡死；只跑指定类与相关回归）

---

## 0. 结论摘要

第 1 轮的 4 个缺陷 + P2 均已闭环：

| 项 | 第 1 轮 | 第 2 轮 | 判定 |
|---|---|---|---|
| D-01 时间格式不作用于现有视图 | TaskList/Detail/Calendar 未观察 timeFormat | 三视图新增 `@AppStorage(timeFormat)`；切换 12/24 触发重绘 | ✅ |
| D-02 `view.print` / `edit.save` 覆盖不生效 | 两处硬编码 `⌘P` / `⌘S` | 三处改为 `.veyraShortcut`；`⌘⇧Q` 已保留 | ✅ |
| D-03 通知样式 banner / alert 无差别 | 只有 `none` 生效 | 改为「横幅 / 无」两项，并说明由系统设置决定 | ✅ |
| D-04 日历「显示已完成」不重绘 | CalendarView 未观察 | 新增 `@AppStorage(calendarShowCompleted)`；taskIndex 直接读 | ✅ |
| D-05 Sidebar/Rail 不观察 accent/fontSize | 无观察 | `SidebarRow` 新增 `@AppStorage`；`VeyraApp` 变化时 `objectWillChange.send()`；Rail 观察 model | ✅ |
| D-06 设置搜索 | 未实现 | `SettingsSearchIndex` + 侧栏搜索框 + 跳转高亮 | ✅ |
| D-09 窗口 640×480 / 尺寸记忆 | 仅常量测试 | `defaultFrame(in:)` + `NSWindow.setFrameAutosaveName` 单测 | ✅ |
| 全局本地化门禁 | 5/5 | 5/5 | ✅ |

UI/UX 相似度 **91.3%**，全部次级面 ≥80%，无 <60% 维度。**PASS（允许合并）**，仅余 P2 测试/打磨项。

---

## 1. 环境与命令

| 项 | 值 |
|---|---|
| 工作目录 | `/Users/zhc/Desktop/Veyra-worktrees/settings` |
| 分支 / commit | `feature/m1.7-settings` / `68289c3` |
| 构建配置 | Debug |
| DerivedData | `.build/DerivedDataSET` |
| TickTick | `/Applications/TickTick.app`（8.2.50），只读对比 |
| 截图 / CUA | 本机 `screencapture` / CUA 不可用；以代码审计 + 单测 + `ImageRenderer` 非空渲染取证 |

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
  -only-testing:VeyraTests/M17SettingsWindowTests \
  -only-testing:VeyraTests/M17SettingsWiringTests \
  -only-testing:VeyraTests/LocalizationAcceptanceTests test
```

`make generate`：退出码 0，`git status` 干净，幂等。

---

## 2. 测试结果

### 2.1 指定范围（56 / 0）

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
| `M17SettingsWindowTests` | 2 | 0 | ✅ |
| `M17SettingsWiringTests` | 13 | 0 | ✅ |
| `LocalizationAcceptanceTests` | 5 | 0 | ✅ |
| **合计** | **56** | **0** | **TEST SUCCEEDED** |

### 2.2 额外回归（155 / 0）

为确认 Coding 所称的 100 条回归，额外跑了更宽的回归集合：

`CalendarLayoutTests`、`TaskDetailActionsTests`、`M16LocalizationTests`、`AttachmentActionTests`、`TaskDetailMenuModelTests`、`InlineAddContextTests`、`FocusModuleTests`、`MultipleReminderM13Tests`、`ReminderAcceptanceTests`、`M13ReminderAcceptanceTests`、`FocusAcceptanceTests`、`WontDoReminderM13BTests`。

结果：**155 tests / 0 failures**，`** TEST SUCCEEDED **`。

> 说明：Coding 报的 156 = 56 指定 + 100 回归；本轮指定 56/0，额外回归 155/0（超集），合计 **211/0**。

---

## 3. 逐项复核

### 3.1 D-01 时间格式立即重绘 — PASS

- `TaskListView` / `TaskDetailView` / `CalendarView` 均新增 `@AppStorage(SettingsKeys.timeFormat)`。
- 时间文本统一走 `VeyraDateFormatting.time/dateTime`；列表、详情、日历时间槽均使用。
- 断言：`testTimeFormatProducesDifferentOutput`、`testTaskListDetailAndCalendarObserveTimeFormat`（Mirror 校验三视图均订阅 `_timeFormat`）。
- 说明：Mirror 断言证明「已观察」，不是像素级「重绘前后不同」；代码路径正确，记 P2 测试缺口。

### 3.2 D-02 打印 / 保存快捷键覆盖 — PASS

- `TaskDetailView` 打印改为 `.veyraShortcut("view.print", default: "cmd+p", revision: shortcutRevision)`。
- `FilterEditorView` / `TemplateEditorView` 保存改为 `.veyraShortcut("edit.save", default: "cmd+s", revision: shortcutRevision)`。
- 三处均新增 `@AppStorage(shortcutRevision)`；修改后立即重算。
- `⌘⇧Q` 已加入 `ShortcutCombo.reserved`。
- `ShortcutCombo` 把 `alt` 规范化为 `opt`，手写 `cmd+alt+x` 不会退化为 `cmd+x`。
- 断言：`testPrintAndSaveOverridesChangeTheResolvedShortcut`、`testPrintAndSaveViewsObserveShortcutRevision`、`testCmdShiftQIsReserved`。

### 3.3 D-03 通知样式 — PASS

- `NotificationStyle` 改为 `.banner` / `.none` 两项，删除 `.alert`。
- 样式行新增说明：「横幅与提醒的显示方式由系统设置 → 通知决定」，并提供「打开系统设置」按钮。
- `ReminderService` 只区分 `none` 与非 `none`；`none` 清 pending，切回横幅 `syncReminders()`。
- `NotificationTestAvailability.canSend`：未决定/拒绝时禁用测试按钮并提示先授权。
- 断言：`testNotificationStyleIsBannerOrNoneOnly`、`testNotificationTestAvailability`。

### 3.4 D-04 日历「显示已完成」 — PASS

- `CalendarView` 新增 `@AppStorage(calendarShowCompleted)`；`taskIndex` 直接读该值。
- `CalendarView` 新增 `@AppStorage(calendarDefaultView)`；`onChange` 立即切换 `mode`。
- 断言：`testCalendarViewObservesShowCompletedAndDefaultView`、`testCalendarDefaultViewMapsToEveryMode`。

### 3.5 D-05 Sidebar / Rail 立即刷新 — PASS

- `SidebarRow` 新增 `@AppStorage(accent)` / `@AppStorage(fontSize)`。
- `VeyraApp` 在 accent / fontSize 变化时 `model.objectWillChange.send()`，使不可修改的 `SidebarRailView` / `SidebarView` 一起重绘。
- 断言：`testSidebarRowObservesAccentAndFontSize`。
- 说明：`SidebarRow` 仍使用固定 13pt 字号（规格只要求字体大小影响列表/详情/日历），因此「刷新」成立，但侧栏字号不随设置缩放；按 P2 记录。

### 3.6 D-06 设置搜索 — PASS

- 新增 `SettingsSearchIndex`：九个分页标题 + 40 余个关键设置项，同时匹配 `en` / `zh-Hans` 标题与同义词。
- 设置窗口侧栏顶部搜索框：输入即过滤，点击结果跳转分页并高亮对应卡片；高亮 2.5 秒后自动清除，`ScrollViewReader` 滚动到卡片。
- 断言：`testSearchMatchesEnglishAndChineseKeywords`、`testSearchFindsEveryPageTitleInBothLanguages`、`testSearchEntriesHaveUniqueIDsAndResolve`。
- 说明：跨页搜索时 `SettingsPageLayout` 只在 `onChange(of: highlightKey)` 滚动；若新页面首次出现时 highlight 已设置，`onChange` 可能不触发，高亮仍生效但可能不滚动到卡片。按 P2 记录，建议补 `onAppear` 滚动。

### 3.7 D-09 窗口 640×480 + 尺寸记忆 — PASS

- `SettingsWindowMetrics.defaultFrame(in:)` 生成居中 640×480 frame。
- `SettingsWindowConfigurator` 设置 `window.minSize = 640×480`，`setFrameAutosaveName("veyra.settings.window")`；首启无 saved frame 时设 640×480。
- `M17SettingsWindowTests`：
  - `testDefaultFrameIsSixFortyByFourEighty`：640×480 居中。
  - `testFrameAutosavePersistsChangedSize`：真实 `NSWindow.setFrameAutosaveName` + `saveFrame` 后 UserDefaults 记录 720×560。
- 说明：测试覆盖 save，不覆盖「新窗口 restore」；`setFrameAutosaveName` 由 AppKit 负责，按 P2 记录。

### 3.8 本地化门禁 — PASS

`LocalizationAcceptanceTests` **5/5**；`M17SettingsLocalizationTests` **4/4**。新增 key 均有 en/zh。

---

## 4. UI/UX 评分

权重：IA 15%、布局 15%、流程 20%、视觉 15%、键盘 10%、行为 10%、双语 10%、空态 5%。

| 面 | IA | 布局 | 流程 | 视觉 | 键盘 | 行为 | 双语 | 空态 | 加权 | 阈值 | 判定 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|
| 设置窗口 / 侧栏 | 5.0 | 4.5 | 5.0 | 4.5 | 4.5 | 4.5 | 5.0 | 4.5 | **93.0%** | ≥80% | ✅ |
| 通用 | 4.5 | 4.5 | 4.5 | 4.5 | 4.5 | 4.5 | 5.0 | 4.5 | **91.0%** | ≥80% | ✅ |
| 外观 | 5.0 | 4.5 | 5.0 | 4.5 | 4.5 | 4.5 | 5.0 | 4.5 | **93.0%** | ≥80% | ✅ |
| 通知 | 4.5 | 4.5 | 4.5 | 4.5 | 4.5 | 4.0 | 5.0 | 4.5 | **89.5%** | ≥80% | ✅ |
| 快捷键 | 4.5 | 4.5 | 4.5 | 4.5 | 4.5 | 4.5 | 5.0 | 4.5 | **91.0%** | ≥80% | ✅ |
| 日历 | 4.5 | 4.5 | 4.5 | 4.5 | 4.5 | 4.5 | 5.0 | 4.5 | **91.0%** | ≥80% | ✅ |
| 专注 | 4.5 | 4.5 | 4.5 | 4.5 | 4.5 | 4.5 | 5.0 | 4.5 | **91.0%** | ≥80% | ✅ |
| 习惯 | 4.5 | 4.5 | 4.5 | 4.5 | 4.5 | 4.5 | 5.0 | 4.5 | **91.0%** | ≥80% | ✅ |
| 数据 | 4.5 | 4.5 | 4.5 | 4.5 | 4.5 | 4.5 | 5.0 | 4.5 | **91.0%** | ≥80% | ✅ |
| 关于 | 4.5 | 4.5 | 4.5 | 4.5 | 4.5 | 4.5 | 5.0 | 4.5 | **91.0%** | ≥80% | ✅ |
| **整体** | — | — | — | — | — | — | — | — | **91.3%** | ≥80% | ✅ |

最低 3 个维度：通知行为 4.0/5（80%，样式交给系统）、设置窗口布局 4.5/5（90%）、各页布局 4.5/5（90%）。无 <60% 维度。

---

## 5. P2 backlog（不阻塞合并）

1. D-01 测试用 Mirror 证明「已观察」，未做真实视图重绘前后像素对比；建议补 `ImageRenderer`/`NSHostingView` 前后对比。
2. D-02 测试校验 storage string 与 `shortcutRevision` 观察，未做真实 key event；建议补 UI 测试。
3. D-06 跨页搜索首次出现时 `onChange(of: highlightKey)` 可能不触发滚动；高亮仍生效。建议 `SettingsPageLayout.onAppear` 补一次 `proxy.scrollTo`。
4. D-05 `SidebarRow` 观察 fontSize 但仍用固定 13pt；规格只要求列表/详情/日历，侧栏不缩放可接受，建议在文档注明。
5. D-09 测试覆盖 autosave save，不覆盖新窗口 restore；`setFrameAutosaveName` 由 AppKit 负责。
6. 设置搜索只覆盖标题与同义词，不做全文模糊/拼音搜索。
7. `SettingsWindowConfigurator` 真实 `NSWindow` 首启 640×480 未做 A 级实测；当前为 `NSWindow` 组件级单测。
8. `⌘⇧Q` 已保留；`⌘⇧Q` 之外的系统保留组合（如 `⌘⌥⇧Esc`）未逐项覆盖，建议补表驱动测试。

---

## 6. 结论

**PASS（允许合并）。**

- 指定 56/0；额外回归 155/0（覆盖 Coding 所称 100 条的超集）；全局本地化门禁 5/5。
- D-01…D-06、D-09 均已修复并有对应断言；UI/UX 91.3%，全部次级面 ≥80%，无 <60% 维度。
- 仅余 P2 测试/打磨项，不阻塞合并。
