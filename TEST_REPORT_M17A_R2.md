# Veyra M1.7-A 第 2 轮验收报告（设置窗口九分页）

> 角色：Coding（自测回报，供 Testing 复验）
> 被测对象：`feature/m1.7-settings`（基于第 1 轮 `060d657` / 报告 `85f3164`）
> 验收依据：`docs/REQUIREMENTS_V1.md` §3.10 REQ-SET-001…005、`docs/M17_SETTINGS.md`
> 结论：**D-01…D-04 必修项已修复；指定 56 tests / 0 failures；相关回归 100 tests / 0 failures。**

## 1. 测试结果

| 范围 | 用例数 | 失败 | 结果 |
|---|---:|---:|---|
| 8 个既有 M17Settings 类 | 36 | 0 | ✅ |
| `M17SettingsWiringTests`（本轮新增） | 13 | 0 | ✅ |
| `M17SettingsWindowTests`（本轮新增） | 2 | 0 | ✅ |
| `LocalizationAcceptanceTests` | 5 | 0 | ✅ |
| **指定范围合计** | **56** | **0** | **TEST SUCCEEDED** |
| Reminder / Focus / TaskDetail / InlineAdd / CalendarLayout 回归 | 100 | 0 | ✅ |
| **本轮合计** | **156** | **0** | **TEST SUCCEEDED** |

命令（只跑指定类，未跑全量）：

```bash
cd /Users/zhc/Desktop/Veyra-worktrees/settings
make generate
xcodebuild -project Veyra.xcodeproj -scheme Veyra -configuration Debug \
  -derivedDataPath .build/DerivedDataSET \
  -only-testing:VeyraTests/M17SettingsTabTests \
  -only-testing:VeyraTests/M17SettingsStoreTests \
  -only-testing:VeyraTests/M17SettingsLocalizationTests \
  -only-testing:VeyraTests/M17SettingsShortcutTests \
  -only-testing:VeyraTests/M17SettingsDiagnosticsTests \
  -only-testing:VeyraTests/M17SettingsAccentTests \
  -only-testing:VeyraTests/M17SettingsNotificationTests \
  -only-testing:VeyraTests/M17SettingsFocusTests \
  -only-testing:VeyraTests/M17SettingsWiringTests \
  -only-testing:VeyraTests/M17SettingsWindowTests \
  -only-testing:VeyraTests/LocalizationAcceptanceTests test
```

## 2. 必修项修复

### D-01（P1）时间格式不作用于现有视图 — **FIXED**

- `TaskListView` / `TaskDetailView` / `CalendarView` 均新增
  `@AppStorage(SettingsKeys.timeFormat)`，切换 12/24 后触发重绘。
- 时间文本统一走 `VeyraDateFormatting.time/dateTime`（列表、详情、日历时间槽）。
- 断言：`M17SettingsWiringTests.testTimeFormatProducesDifferentOutput`、
  `testTaskListDetailAndCalendarObserveTimeFormat`（Mirror 校验三视图均订阅
  `_timeFormat`）。

### D-02（P1）`view.print` / `edit.save` 覆盖不生效 — **FIXED**

- `TaskDetailView` 打印改为 `.veyraShortcut("view.print", default: "cmd+p", revision:)`。
- `FilterEditorView` / `TemplateEditorView` 保存改为
  `.veyraShortcut("edit.save", default: "cmd+s", revision:)`。
- 三处均新增 `@AppStorage(shortcutRevision)`，修改后立即重算。
- `⌘⇧Q` 加入 `ShortcutCombo.reserved`。
- 断言：`testPrintAndSaveOverridesChangeTheResolvedShortcut`（旧值 → 新值）、
  `testPrintAndSaveViewsObserveShortcutRevision`、`testCmdShiftQIsReserved`。
- 额外修复：`ShortcutCombo` 现在把 `alt` 规范化为 `opt`，避免手写
  `cmd+alt+x` 被解析成 `cmd+x`。

### D-03（P1/P2）通知样式 banner / alert 无差别 — **FIXED**

- `NotificationStyle` 改为 `.banner` / `.none` 两项，删除 `.alert`。
- 样式行新增说明：「横幅与提醒的显示方式由系统设置 → 通知决定」，
  并提供「打开系统设置」按钮。
- `ReminderService` 只区分 `none` 与非 `none`；切换到 `none` 时清除 pending，
  切回横幅时 `syncReminders()` 重新调度。
- 断言：`testNotificationStyleIsBannerOrNoneOnly`。

### D-04（P2）日历「显示已完成」不重绘 — **FIXED**

- `CalendarView` 新增 `@AppStorage(calendarShowCompleted)`，`taskIndex` 直接读该值。
- 断言：`testCalendarViewObservesShowCompletedAndDefaultView`。

### 设置搜索（P1）— **FIXED**

- 新增 `SettingsSearchIndex`：覆盖九个分页标题 + 40 余个关键设置项，
  同时匹配 `en` / `zh-Hans` 标题与同义词。
- 设置窗口侧栏顶部搜索框：输入即过滤，点击结果跳转分页并高亮对应卡片；
  高亮 2.5 秒后自动清除，`ScrollViewReader` 滚动到卡片。
- 断言：`testSearchMatchesEnglishAndChineseKeywords`、
  `testSearchFindsEveryPageTitleInBothLanguages`、
  `testSearchEntriesHaveUniqueIDsAndResolve`。

## 3. 其它 P2 处理

| # | 问题 | 处理 |
|---|---|---|
| D-05 | Sidebar 不观察 accent/fontSize | `SidebarRow` 新增 `@AppStorage(accent/fontSize)`；`VeyraApp` 在 accent/fontSize 变化时 `model.objectWillChange.send()`，使不可修改的 `SidebarRailView` / `SidebarView` 一起重绘。断言 `testSidebarRowObservesAccentAndFontSize`。 |
| D-06 | 设置搜索 | 已实现，见上。 |
| D-07 | `⌘⇧Q` 未保留 | 已加入 reserved。 |
| D-08 | 全局快捷键辅助功能权限提示 | 明确说明「全局」组是应用菜单级快捷键，不是系统级热键，无需辅助功能权限（`settings.shortcuts.globalHint`）。 |
| D-09 | 窗口 640×480 / 尺寸记忆缺 A 级实测 | 新增 `SettingsWindowMetrics.defaultFrame(in:)` 与 `M17SettingsWindowTests`：断言 640×480 居中 frame；真实 `NSWindow.setFrameAutosaveName` + `saveFrame` 后 UserDefaults 记录 720×560。 |
| D-10 | 日历默认视图只作用于初始化 | `CalendarView` 新增 `@AppStorage(calendarDefaultView)`，`onChange` 立即切换 `mode`。断言 `testCalendarViewObservesShowCompletedAndDefaultView`。 |
| D-11 | 权限未决定时测试按钮必然失败 | `NotificationTestAvailability.canSend`：未决定/拒绝时禁用测试按钮并提示先授权。断言 `testNotificationTestAvailability`。 |
| D-12 | timedLead 变更不影响已有任务 | UI 增加「仅作为新任务默认值，已有任务的提醒不变」说明。 |

## 4. 仍未解决 / Backlog

- **更新检查**：没有配置 feed URL，按钮走失败分支并显示「暂时无法检查更新」，不阻塞。
- **通知样式**：banner/alert 的差别已明确交给系统设置；App 侧只保留横幅/无。
- **快捷键**：弹窗内 `Return` / `Esc` 仍是系统标准行为，未纳入重映射。
- **设置搜索**：只覆盖设置项标题与同义词，不做全文模糊/拼音搜索。
- **A 级视觉**：本机 `screencapture` / CUA 不可用，视觉仍以代码审计 + `ImageRenderer` 非空渲染为证据。

## 5. 结论

必修 D-01…D-04 与设置搜索全部修复并有对应断言；指定 56/0，相关回归 100/0。建议进入第 2 轮复验。
