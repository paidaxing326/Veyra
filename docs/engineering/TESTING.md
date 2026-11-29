# Veyra 测试策略与验收门禁

| 项目 | 内容 |
|---|---|
| 文档版本 | 0.2.0 |
| 日期 | 2026-11-28 |
| 状态 | M1.2 执行版 |
| 代码基线 | commit `3c505b3` |
| 当前测试 | 79 个用例全部通过（第 2 轮复测 PASS），见 `docs/acceptance/TEST_REPORT.md` 第 12 节 |
| 新增门禁 | §3.10 视觉与体验验收、§3.11 双语验收（M1.2 起生效） |

> 本文档是 **Coding → Testing 交接** 的唯一判定依据。Testing 不接受“我本地试过了”作为通过理由；只接受可复现的证据。

---

## 1. 测试目标与原则

### 1.1 目标

1. 每个 P0 用户故事都有可自动或可手工复现的验收证据。
2. 重复任务的边界语义被测试矩阵固定，不靠“看起来对”。
3. 数据不丢：删除、迁移、崩溃、导入导出都有测试。
4. 发布前能证明：无网络、无 TickTick 资产/字符串、无 P0 缺陷。
5. 测试本身可维护：命名清晰、fixture 可复用、不依赖系统时区。

### 1.2 原则

- **行为优先**：测试用户可观察的行为，不测试私有实现细节。
- **独立验证**：Testing 不信任 Coding 的自述，必须自己跑。
- **左移**：Coding 必须提交单元测试；Testing 负责验收/UI/回归。
- **可复现**：固定时区、固定“现在”、固定日历；避免 `Date.now` 导致 flaky。
- **失败可诊断**：失败信息包含输入、期望、实际、测试 ID。
- **不放过 P0**：P0 失败即拒绝，不允许“带病合并”。

---

## 2. 现状基线

### 2.1 已有测试

| 文件 | 测试数 | 覆盖 |
|---|---|---|
| `VeyraTests/RecurrenceTests.swift` | 9 | 日/周/月、月末、倒数日、count、until、repeatFrom 1/2 |
| `VeyraTests/TaskFilterTests.swift` | 5 | Today 含过期、项目、标签大小写、搜索、排除 completed |
| `VeyraTests/TaskSortTests.swift` | 4 | 置顶、due 升序、优先级、标题 |
| `VeyraTests/PersistenceTests.swift` | 4 | 增/查/完成、项目/标签、子任务、删除 |
| `VeyraTests/Acceptance/*.swift`（新增） | 57 | 任务生命周期、项目/标签、重复、排序、筛选、AppModel 冒烟 |
| 合计 | 79 | **全部通过**（第 2 轮复测，2026-11-28） |
| `VeyraUITests/`（M1.2 待建） | — | 双语 UI 走查、键盘、空状态、视觉回归 |
| `VisualRegressionTests`（M1.2 待建） | — | Light/Dark × en/zh-Hans 截图基线 |

### 2.2 当前验收基线（2026-11-28，第 2 轮）

- `make generate` + `xcodebuild test`：编译成功，**79/79 通过**，判定 **PASS（允许合并）**。
- 第 1 轮的 9 个缺陷（BUG-01~09）全部关闭；`Recurrence` / `TaskSort` / `scheduleNextOccurrence` 已修复。
- **M1.1 已验收通过**；残留 P0 转入 M1.2：子任务复制（P0-03 AC3）、`seriesID`/`occurrenceIndex`（AC9）、Completed 列表（P0-09 AC5）。
- **M1.2 新增 P0**：P0-17 视觉设计系统、P0-18 双语与本地化（此前完全没有测试）。
- 详细证据见 `docs/acceptance/TEST_REPORT.md` 第 12 节。

### 2.3 已知缺口

| 缺口 | 风险 | M1 动作 |
|---|---|---|
| 无 UI 测试目标 | P0 用户流靠手工 | 新增 `VeyraUITests` |
| 无迁移测试 | 升级丢数据 | V1 fixture + V2 启动 |
| 无通知测试 | 提醒不送达 | Mock scheduler + 签名构建手工 |
| 无导入导出测试 | 备份不可用 | round-trip |
| 无性能测试 | 10k 任务卡顿 | measure + Instruments |
| 无 clean-room 检查 | 法律风险 | grep + 审计清单 |
| 无崩溃测试 | 数据丢失 | 强制退出脚本 |
| 排序比较器缺陷 | 顺序不稳定 | 先修再测 |
| 重复 count/until 缺陷 | 多生成/少生成 | 先修再测 |
| 无 accessibility identifiers | UI 测试无法定位 | M1.2 全量补 |
| 无视觉/设计验收 | 界面各写一套，深色模式未验证 | 新增 §3.10；截图基线 |
| 无双语测试 | 中文界面可能英文泄漏/截断 | 新增 §3.11；两种语言各跑一遍 |
| 无空状态测试 | 空视图可能白屏 | 纳入 §3.10.4 |
| 无 `seriesID` 迁移测试 | 系列数据丢失 | M1.2-C 迁移 fixture |

### 2.4 环境要求

- macOS 14+（建议 14.7 与 15.x 各一台/一个 runner）。
- Xcode 26+。
- Swift 6。
- `make generate` 使用 `.tools/xcodegen/bin/xcodegen`。
- 测试时区固定为 `America/Los_Angeles` 或 `Asia/Shanghai`，不在测试中依赖系统时区。

---

## 3. 测试分层

### 3.1 测试金字塔

```
        ┌──────────────┐
        │  UI 验收 10% │  XCUITest：P0 用户流
        ├──────────────┤
        │ 集成 20%     │  SwiftData/Repository/导入导出/通知 mock
        ├──────────────┤
        │ 单元 70%     │  Domain：重复/筛选/排序/智能筛选
        └──────────────┘
```

### 3.2 Domain 单元测试

**范围**：

- `RecurrenceEngine`：所有频率、间隔、weekday、monthDay、count、until、repeatFrom、DST、全天、闰年、月末。
- `TaskFilterEngine` / `TaskQueryEngine`：所有 scope、组合条件、completed、search token。
- `TaskSort`：所有 option、direction、pin、completed、nil、稳定 tie-break。
- `SmartFilter`（P1）：条件树编译、非法输入。
- `HabitStreak`（P2）：连续天数、补打卡、时区。

**规则**：

- 不启动 `AppModel`，不依赖 SwiftData。
- 不使用 `Date.now`；所有“现在”由参数传入。
- 使用固定 `Calendar` 和 `TimeZone`。
- 表驱动测试：一个方法覆盖多组输入，失败信息包含 case ID。
- 每个边界用例至少一个断言；不允许只测 happy path。

**覆盖率目标**：Domain 行覆盖 ≥ 80%。

**示例**：

```swift
func testMonthlyDay31SkipsShortMonths() {
    let rule = RecurrenceRule(frequency: .monthly, interval: 1, monthDays: [31])
    let dates = engine.occurrences(start: date(2026, 1, 31), rule: rule, limit: 3)
    XCTAssertEqual(dates.map { calendar.component(.month, from: $0) }, [1, 3, 5])
}
```

### 3.3 Persistence 集成测试

**范围**：

- CRUD：创建、读取、更新、删除。
- 关系：项目删除→任务移到 Inbox；标签重命名→任务同步；父任务删除→子任务级联。
- 重复：完成后生成下一次；`count`/`until` 终止；`seriesID` 一致。
- 软删除（P1）：废纸篓、恢复、自动清理。
- 导入导出：JSON round-trip；合并/替换；损坏文件。
- 迁移：V1 → V2。
- 通知：mock scheduler 的 schedule/cancel 调用。

**规则**：

- 使用 `AppModel(inMemory: true)` 或临时文件容器；不污染用户数据。
- 每个测试独立容器；测试结束清理。
- 迁移测试必须用真实文件容器（in-memory 无法模拟迁移）。
- 所有 `try` 都 `XCTAssertNoThrow` 或 `catch { XCTFail }`。

**覆盖率目标**：Persistence ≥ 70%。

### 3.4 Application 层测试

**范围**：

- `AppModel` 的状态变化：selection、search、sort、showCompleted。
- CRUD 方法：参数校验、空标题、重复标签、错误处理。
- 重复完成：调用 service、更新 series、创建新实例。
- 通知重调度：完成/删除/改规则。
- 备份：导出/导入调用。

**规则**：

- 用 `MockTaskStore` / `MockNotificationScheduler`。
- 不测 UI；只测状态与命令。
- `@MainActor` 测试用 `@MainActor final class ... XCTestCase`。

### 3.5 UI 验收测试

**目标**：覆盖 P0 用户流，验证“用户真的能完成任务”，而不是验证某个函数。

**新增 target**：

```yaml
VeyraUITests:
  type: bundle.ui-testing
  platform: macOS
  sources: [VeyraUITests]
  dependencies:
    - target: Veyra
```

**启动参数**：

```swift
app.launchArguments = ["-uitest", "-resetStore", "-disableNotifications", "-fixedLocale", "en"]
```

- `-uitest`：关闭动画、使用固定 seed、显示测试标识。
- `-resetStore`：每次启动用空库。
- `-disableNotifications`：不弹权限。
- `-fixedLocale`：固定语言/时区。

**必须覆盖的流程**：

| 测试 | 步骤 | 断言 |
|---|---|---|
| `testCreateTaskViaQuickAdd` | `⌘N` → 输入标题 → Enter | 列表出现任务；详情打开 |
| `testCompleteTask` | 点圆圈 | 标题划线；从未完成列表消失 |
| `testCompleteRecurringTaskCreatesNext` | 创建每日重复 → 完成 | 原任务进 Completed；新任务 due = 明天 |
| `testDeleteTaskConfirmation` | 详情 → Delete → 取消/确认 | 取消不删；确认后列表/详情关闭 |
| `testFilterToday` | 造今天/明天/过期任务 → Today | 只显示今天+过期 |
| `testSearchTask` | `⌘F` → 输入关键词 | 只显示匹配任务 |
| `testSortByPriority` | 排序菜单 → Priority | 高优先级在前 |
| `testCalendarShowsTasks` | 打开日历 | 今天格子有任务条 |
| `testTagFilter` | 侧边栏点标签 | 只显示含标签任务 |
| `testProjectAssignment` | 详情选项目 | 侧边栏项目下出现任务 |
| `testExportImport` | 设置 → 导出 → 删除 → 导入 | 任务恢复 |
| `testAccessibilityIdentifiers` | 遍历关键控件 | identifier 存在且可点击 |
| `testCompletedSmartList` | 完成任务 → 点 Completed | 任务出现在 Completed，按完成时间倒序，分组正确 |
| `testShowCompletedToggle` | `⌘⇧H` | 未完成任务在前，末尾追加 Completed 分组 |
| `testRecurringSubtaskCopy` | 带子任务重复任务 → 完成 | 新实例含未完成子任务，顺序一致 |
| `testSeriesOccurrenceIndex` | 完成重复任务 3 次 | `seriesID` 一致，`occurrenceIndex` 递增 |
| `testRecurrenceEditorWeekday` | 选 weekly → 选周一/周三 | 摘要显示 "on Mon and Wed" / "周一和周三" |
| `testRecurrenceEditorUntil` | Ends → On date | `until` 写入；摘要显示日期 |
| `testQuickAddKeyboard` | `⌘N` → 输入 → `⌘Enter` | 保存且面板保持打开 |
| `testEmptyStates` | 清空各视图 | 9 个空状态均出现且文案正确 |
| `testChineseNoLeak` | `-AppleLanguages (zh-Hans)` 启动 → 全屏遍历 | 无英文 UI 字符串（用户内容除外） |
| `testEnglishNoChinese` | `-AppleLanguages (en)` 启动 → 全屏遍历 | 无中文字符串 |
| `testNoTruncationBothLanguages` | 两种语言 + `xLarge` | 无截断/溢出 |

**规则**：

- 每个 P0 故事至少一个 UI 测试；复杂故事（重复、删除）至少两个。
- 使用 accessibility identifier，不依赖坐标。
- 失败时自动截图并附加到 xcresult。
- UI 测试不依赖真实通知权限；通知用 mock。
- 不在 UI 测试里 sleep 固定时间；用 `waitForExistence(timeout:)`。
- 稳定性：同一测试连续跑 3 次必须全绿；否则先修 flaky 再合。

### 3.6 性能测试

**基准场景**：

| 场景 | 数据量 | 指标 | 目标 |
|---|---|---|---|
| 冷启动 | 10k tasks | 启动到可交互 | < 1.5s |
| 全量加载 | 10k tasks | `refresh()` | < 300ms |
| 筛选+排序 | 10k tasks | 计算 | < 200ms |
| 搜索 | 10k tasks | 输入到结果 | < 150ms |
| 日历月切换 | 10k tasks | 渲染 | < 100ms |
| 重复生成 | 1 series × 1000 次 | `occurrences` | < 50ms |
| 50k tasks | 50k | 筛选/排序 | < 300ms（M2） |

**方法**：

- `XCTestCase.measure(metrics: [XCTClockMetric()])`。
- 生成器：`TaskFactory.make(count: 10_000, seed: 42)`。
- 在 Release 配置下测；Debug 数据仅作参考。
- Instruments：Time Profiler、Allocations、SwiftData fetch。
- 记录基线到 `docs/performance/<date>.md`；回归 > 20% 视为失败。

### 3.7 探索性测试

- 每个 PR 至少 30 分钟探索，按“任务创建→重复→删除→备份”主链路。
- 使用测试 charter：
  - “尝试让重复任务多生成/少生成。”
  - “尝试删除正在编辑的任务。”
  - “尝试导入损坏的 JSON。”
  - “尝试在 DST 当天创建 02:30 的重复任务。”
  - “尝试用键盘完成所有操作。”
- 发现的问题进入 bug 列表，按严重级别处理。

### 3.8 回归测试

- 每次 merge 前：全量 unit + persistence + UI。
- 每次 release 前：全量 + 性能 + 崩溃 + 导入导出 + clean-room。
- 修复 P0/P1 后：受影响模块 + 全量 UI 冒烟。
- 不允许“只跑我改的测试”作为合并依据。

### 3.9 Clean-room 审计测试

**自动化检查**：

```bash
# 1. 商标/字符串
grep -RniE "ticktick|dida365|滴答清单" \
  --exclude-dir=.git --exclude-dir=.build --exclude-dir=.tools .

# 2. 网络
grep -RniE "URLSession|URLRequest|NWConnection|Network|Alamofire|socket" Veyra/

# 3. 资产
find Veyra/Resources -type f | sort

# 4. 私有 API
grep -RniE "private API|spi:|objc_msgSend" Veyra/
```

**人工检查**：

- 图标/字体/颜色是否与 TickTick 官方资产高度相似。
- UI 文案是否逐字相同（尤其按钮、提示、空状态）。
- 数据库表名/列名是否照抄 `ZTTTASK`。
- 是否包含 nib/strings 文件。
- License 文件是否齐全。

**发布门槛**：任何一项不通过，禁止发布。

### 3.10 视觉与体验验收（M1.2 新增，P0-17）

> Testing **只验收、不改代码**。视觉缺陷与功能缺陷同级处理：影响可读性/可操作性的判 P0，风格不一致判 P1，像素级偏差判 P2。

**方法**：

| 方法 | 用途 |
|---|---|
| 截图基线 | Light/Dark × en/zh-Hans × 1180×720 / 900×560，共 8 组；与 `docs/design-baseline/` 对比 |
| Accessibility Inspector | 对比度、label、identifier、焦点环 |
| `grep` 审查 | 硬编码颜色、魔法数字、裸字符串 |
| 人工走查 | 层级、留白、对齐、空状态 |
| 代码审查 | 是否复用 `VeyraTheme` / 组件库 |

#### 3.10.1 视觉层级（D-01 ~ D-08）

| ID | 检查项 | 方法 | 判定 |
|---|---|---|---|
| D-01 | 静止状态列表无卡片/色块，只有文字与细线 | 截图 | P0 |
| D-02 | 每行 ≤ 2 行标题、≤ 3 chip，其余 `+N` | 构造 5 标签任务 | P0 |
| D-03 | 全应用仅一种强调色；语义色只用于优先级/状态 | 取色 | P1 |
| D-04 | 圆角全部来自令牌（4/6/7/8/10/16/20/999） | 代码审查 | P1 |
| D-05 | 无硬编码 hex / `Color.red` / 魔法数字（`VeyraColor` 除外） | `grep` | P0 |
| D-06 | 字号/字重/行高符合 `DESIGN.md` §2.6 | 截图 + 审查 | P1 |
| D-07 | 图标 13–14pt、`textSecondary`，选中才 accent | 截图 | P1 |
| D-08 | 破坏性操作不在主层级，均需二次确认 | 走查 | P0 |

#### 3.10.2 深色模式（D-09 ~ D-14）

| ID | 检查项 | 判定 |
|---|---|---|
| D-09 | 无纯黑背景（`#000000`）、无纯白文字（`#FFFFFF` 作正文） | P0 |
| D-10 | 层次靠色阶 + 描边，无浅色阴影残留 | P1 |
| D-11 | 强调色文字 `#8B8BF0`、填充 `#5F5FDA`，两者不混用 | P1 |
| D-12 | 语义色使用 dark 变体 | P0 |
| D-13 | 切换外观无需重启，全部界面正确重绘 | P0 |
| D-14 | Increase Contrast 下分隔线仍可见 | P1 |

#### 3.10.3 键盘（D-15 ~ D-22，与 A11Y-09~14 互补）

| ID | 检查项 | 判定 |
|---|---|---|
| D-15 | `⌘N` / `⌘⇧N` / `⌘F` / `⌘1–5` / `Space` / `⌘⌫` / `⌘⇧H` / `⌥⌘S` / `⌘⇧I` / `⇧⌘C` / `⌘,` 全部生效 | P0 |
| D-16 | 快捷键与 Help 菜单一致 | P1 |
| D-17 | 焦点环 2pt 可见，未被关闭 | P0 |
| D-18 | 删除后焦点落到下一行；空列表落到侧边栏 | P0 |
| D-19 | `Esc` 关闭任何弹层，无键盘陷阱 | P0 |
| D-20 | `Tab` 顺序与视觉顺序一致 | P1 |
| D-21 | 列表内 `↑↓` 移动不跳出行 | P1 |
| D-22 | Quick Add 内 `Enter` / `⌘Enter` / `Esc` / `Tab` 行为正确 | P0 |

#### 3.10.4 空状态（D-23 ~ D-26）

| ID | 检查项 | 判定 |
|---|---|---|
| D-23 | 9 个空视图全部有符号 + 标题 + 说明 +（至多一个）动作 | P0 |
| D-24 | 文案与 `DESIGN.md` §4.9 一致（含中文） | P1 |
| D-25 | 空状态动作可点且有 label | P0 |
| D-26 | 窄窗口（900×560）下不溢出 | P1 |

#### 3.10.5 悬停与选中（D-27 ~ D-30）

| ID | 检查项 | 判定 |
|---|---|---|
| D-27 | 行 hover 出现 `hoverFill` 圆角底色 | P1 |
| D-28 | 选中行 `accentTint` + 标题 `.medium`，且与系统高亮不叠加 | P1 |
| D-29 | 侧边栏选中态图标/文字变 accent | P1 |
| D-30 | hover 不引起布局位移（无 1px 抖动） | P1 |

#### 3.10.6 动效（D-31 ~ D-34）

| ID | 检查项 | 判定 |
|---|---|---|
| D-31 | 无自动播放/循环动画 | P0 |
| D-32 | Reduce Motion 下降级为 crossfade | P0 |
| D-33 | Reduce Transparency 下材质替换为不透明 | P0 |
| D-34 | 交互动画 ≤ 0.4s | P1 |

#### 3.10.7 可访问性（A11Y-01 ~ A11Y-28）

逐条见 `DESIGN.md` 第 10 章。Testing 用 Accessibility Inspector + XCUITest + 人工 VoiceOver 三种方式验证；任一 A11Y 项失败即 REJECT。

#### 3.10.8 组件一致性（D-35 ~ D-38）

| ID | 检查项 | 判定 |
|---|---|---|
| D-35 | `SidebarRow` / `SectionHeader` / `TaskRow` / `CheckboxButton` / `PriorityIndicator` / `TagPill` / `EmptyStateView` / `WeekdayPicker` 全部存在且被使用 | P0 |
| D-36 | 不存在重复实现（同一控件在两个页面各写一份） | P1 |
| D-37 | 组件在 Light/Dark 下均正确 | P1 |
| D-38 | 组件在 `xLarge` 字号下不溢出 | P1 |

### 3.11 双语验收（M1.2 新增，P0-18）

**原则**：英文与简体中文**同为第一语言**。中文界面出现英文 UI 字符串、英文界面出现中文字符串、文本被截断，均判 **P0**。

#### 3.11.1 覆盖率与构建（L-01 ~ L-05）

| ID | 检查项 | 判定 |
|---|---|---|
| L-01 | `Localizable.xcstrings` 中 `en` / `zh-Hans` 覆盖率 100% | P0 |
| L-02 | 构建无 "missing translation" 警告 | P0 |
| L-03 | `Info.plist` 声明 `CFBundleLocalizations = [en, zh-Hans]` | P0 |
| L-04 | 代码中无裸英文 UI 字面量（`grep` 白名单复核） | P1 |
| L-05 | 无 `String(format:)` 处理复数、无 `task(s)` | P0 |

#### 3.11.2 无泄漏（L-06 ~ L-10）

| ID | 检查项 | 方法 | 判定 |
|---|---|---|---|
| L-06 | 中文界面无英文 UI 字符串 | `-AppleLanguages (zh-Hans)` 全屏遍历 | P0 |
| L-07 | 英文界面无中文字符串 | `-AppleLanguages (en)` 全屏遍历 | P0 |
| L-08 | 菜单栏 / 右键菜单 / tooltip / 错误提示 / 空状态 / 通知 全部已翻译 | 逐项截图 | P0 |
| L-09 | 用户内容（任务标题等）不被翻译 | 创建中文标题后在英文界面查看 | P1 |
| L-10 | 品牌名 Veyra、快捷键符号（⌘N）不翻译 | 走查 | P1 |

#### 3.11.3 截断与溢出（L-11 ~ L-14）

| ID | 检查项 | 判定 |
|---|---|---|
| L-11 | 两种语言 × 两档窗口尺寸下无截断/溢出 | P0 |
| L-12 | `xLarge` 字号下无截断（标题不缩字号、按钮可缩 0.85） | P0 |
| L-13 | 长英文任务名（80 字符）与长中文名（40 字）均正确两行截断 | P1 |
| L-14 | 侧边栏长清单名不挤压计数 | P1 |

#### 3.11.4 日期/数字格式（L-15 ~ L-19）

| ID | 检查项 | 判定 |
|---|---|---|
| L-15 | `周五 14:30` vs `Fri 14:30` | P0 |
| L-16 | `2027年1月12日` vs `Jan 12, 2027` | P0 |
| L-17 | 相对日期 `昨天` / `yesterday`、`逾期 2 天` / `Overdue 2d` | P0 |
| L-18 | 计数 `12 个任务` vs `12 tasks`，单复数正确 | P0 |
| L-19 | 数字等宽（`monospacedDigit`） | P2 |

#### 3.11.5 中文排版（L-20 ~ L-24）

| ID | 检查项 | 判定 |
|---|---|---|
| L-20 | 中文正文行高 ≥ 1.4 | P1 |
| L-21 | 无逐字换行（标题在词/短语边界断行） | P1 |
| L-22 | 全角标点不出现在行首 | P1 |
| L-23 | 中英混排有半角空格（"按 ⌘N 新建"） | P2 |
| L-24 | 无中文加字距 / 无 `.uppercased()` 用于 UI | P1 |

#### 3.11.6 语言设置（L-25 ~ L-28）

| ID | 检查项 | 判定 |
|---|---|---|
| L-25 | 设置 → General → Language 有 `System` / `English` / `简体中文` | P0 |
| L-26 | 选 `System` 跟随 macOS，无需重启 | P0 |
| L-27 | 选 `English` / `简体中文` 提示"需要重启"，重启后生效 | P0 |
| L-28 | 切换语言后所有界面（含菜单栏）一致 | P0 |

#### 3.11.7 自动化方法

```swift
// 中文
app.launchArguments = ["-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN", "-resetStore", "-uitest"]
// 英文
app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-resetStore", "-uitest"]
```

- 每个 P0 UI 用例在两种语言下各跑一次（参数化，不复制代码）。
- 截图基线按 `locale` + `appearance` + `windowSize` 命名：`zh-Hans_light_1180x720.png`。
- 文本截断检测：`XCUITest` 断言关键 label 的 `frame` 不越界，配合人工截图复核。

**设计缺陷分级**：

| 级别 | 判据 | 示例 |
|---|---|---|
| P0 | 不可读/不可操作/信息丢失 | 对比度 < 3:1、键盘陷阱、中文界面英文泄漏、文本截断丢失关键词、深色模式看不清 |
| P1 | 影响体验但可完成 | 层级混乱、间距不一致、空状态缺失、选中态不明显 |
| P2 | 打磨问题 | 像素偏差、文案风格、图标大小 1pt 差异 |

---

## 4. 重复规则测试矩阵

> 这是 M1 最关键的测试资产。每个用例都要有稳定 ID，失败时报告 ID。
>
> **状态列说明**：下表“现状”是 M0 基线；M1 验收套件已经覆盖的用例及失败项，以 `docs/acceptance/TEST_REPORT.md` 第 5 节和本文 2.2 为准。不要把“缺测试”和“测试失败”混为一谈。

### 4.1 频率与间隔

| ID | 规则 | 起点 | 期望 | 现状 |
|---|---|---|---|---|
| REC-001 | daily, interval=1 | 2026-01-01 | 1/1、1/2、1/3 | ✅ |
| REC-002 | daily, interval=2 | 2026-01-01 | 1/1、1/3、1/5 | ✅ |
| REC-003 | daily, interval=3 | 2026-01-01 | 1/1、1/4、1/7 | ✅ `testDailyIntervalThreeDays` |
| REC-004 | weekly, weekdays=[2,4,6] | 2026-01-01 | 1/2、1/5、1/7 | ✅ |
| REC-005 | weekly, interval=2, weekdays=[2] | 2026-01-01 | 1/5、1/19 | ✅ `testWeeklyIntervalSkipsAlternateWeeks` |
| REC-006 | weekly, weekdays=[] | 2026-01-01 | 默认 anchor weekday | ❌ 缺 |
| REC-007 | monthly, day=15 | 2026-01-15 | 1/15、2/15、3/15 | ✅ |
| REC-008 | monthly, day=31 | 2026-01-31 | 1/31、3/31、5/31 | ✅ |
| REC-009 | monthly, day=-1 | 2026-01-01 | 1/31、2/28、3/31 | ✅ |
| REC-010 | monthly, day=-2 | 2026-01-01 | 1/30、2/27、3/30 | ✅ `testNegativeMonthDaysInLeapFebruary` |
| REC-011 | monthly, interval=2, day=15 | 2026-01-15 | 1/15、3/15、5/15 | ❌ 缺 |
| REC-012 | yearly, month=2, day=29 | 2024-02-29 | 2024、2028、2032 | ✅ `testYearlyRuleSkipsNonLeapYears` |
| REC-013 | yearly, month=12, day=31 | 2026-12-31 | 每年 12/31 | ❌ 缺 |
| REC-014 | yearly, interval=2 | 2026-01-01 | 2026、2028 | ❌ 缺 |

### 4.2 Count / Until

| ID | 规则 | 期望 | 现状 |
|---|---|---|---|
| REC-020 | count=1 | 只有 1 次 | ❌ 缺 |
| REC-021 | count=3 | 只有 3 次 | ⚠️ 从查询起点算 |
| REC-022 | count=0 | 无 | ✅ |
| REC-023 | until=2026-01-05 00:00，occurrence 09:00 | 包含 1/5 | ❌ 被排除 |
| REC-024 | until=2026-01-04 23:59 | 不包含 1/5 | ❌ 缺 |
| REC-025 | count 和 until 同时存在 | 先到者终止 | ❌ 缺 |
| REC-026 | count=3，从第 3 次开始查 | 只剩 1 次 | ❌ 当前返回 3 次 |

### 4.3 RepeatFrom

| ID | 场景 | repeatFrom | 期望 | 现状 |
|---|---|---|---|---|
| REC-030 | due 1/1，1/5 完成，interval=3 | 0 | 1/4 | ❌ 失败（锚点 BUG-02/03） |
| REC-031 | due 1/1，1/5 完成，interval=3 | 1 | 1/8 | ❌ 失败（BUG-02） |
| REC-032 | due 1/1，1/5 完成，interval=3 | 2 | 1/7 | ❌ 语义含糊（仅 interval=1 通过） |
| REC-033 | due 1/10，1/8 提前完成 | 0 | 1/11 | ❌ 缺 |
| REC-034 | due 1/10，1/8 提前完成 | 1 | 1/9 | ❌ 缺 |
| REC-035 | due 1/10，1/8 提前完成 | 2 | 1/9 | ❌ 缺 |
| REC-036 | due 1/10，1/10 当天完成 | 0 | 1/11 | ❌ 缺 |
| REC-037 | due 1/10，1/10 当天完成 | 1 | 1/11 | ❌ 缺 |
| REC-038 | due 1/10，1/10 当天完成 | 2 | 1/11 | ❌ 缺 |

### 4.4 DST / 时区 / 全天

| ID | 场景 | 期望 | 现状 |
|---|---|---|---|
| REC-040 | 2026-03-08 02:30，America/Los_Angeles | 不崩溃；03:30 或下一有效时间 | ❌ 失败（BUG-04/05） |
| REC-041 | 2026-11-01 01:30，America/Los_Angeles | 第一次 01:30 | ❌ 失败（BUG-04/05） |
| REC-042 | 2026-03-08 全天 | 仍是 3/8 | ❌ 缺 |
| REC-043 | 2026-11-01 全天 | 仍是 11/1 | ❌ 缺 |
| REC-044 | 规则时区 America/New_York，当前 Asia/Shanghai | 按规则时区计算 | ❌ 缺 |
| REC-045 | 用户旅行跨时区 | 全天日历日不变；定时按规则时区 | ❌ 缺 |
| REC-046 | 闰年 2024-02-29 每年 | 仅闰年 | ✅ `testYearlyRuleSkipsNonLeapYears` |
| REC-047 | 2026-02-29（不存在） | 不生成 | ❌ 缺 |

### 4.5 完成与系列

| ID | 场景 | 期望 | 现状 |
|---|---|---|---|
| REC-050 | 完成每日重复任务 | 原任务 completed；新任务 due=明天 | ✅ 已修复 |
| REC-051 | 完成 count=3 的第 3 次 | 不再生成 | ✅ 已修复 |
| REC-052 | 完成 until 之前的最后一次 | 不再生成 | ✅ 已修复 |
| REC-053 | 完成重复任务后撤销 | 原任务未完成；新任务保留 | ✅ 已修复 |
| REC-054 | 删除重复实例 | 只删当前；未来虚拟实例仍生成 | ⬜ M1.2 |
| REC-055 | 完成虚拟 occurrence | 先 materialize 再完成 | ⬜ P1 |
| REC-056 | **复制子任务（M1.2 P0）** | 新任务子任务全部未完成、顺序一致 | ❌ 未实现 |
| REC-057 | 复制标签/项目/优先级 | 一致 | ✅ 已修复 |
| REC-058 | 系列结束 | `endedAt` 设置 | ⬜ P1 |
| REC-059 | **`seriesID` / `occurrenceIndex`（M1.2 P0）** | 新实例共享 `seriesID`，`occurrenceIndex + 1` | ❌ 未实现 |
| REC-060 | 迁移：旧库无 `seriesID` 字段 | 启动后自动补齐，数据不丢 | ❌ 未实现 |
| REC-061 | `count` 从系列锚点起算 | 第 N 次完成后不再生成 | ✅ 已修复 |

### 4.6 性能与健壮性

| ID | 场景 | 期望 | 现状 |
|---|---|---|---|
| REC-060 | 1000 次 occurrence | < 50ms | ❌ 缺 |
| REC-061 | interval=365 | 不崩溃 | ❌ 缺 |
| REC-062 | count=Int.max | 不崩溃；受 limit 限制 | ❌ 缺 |
| REC-063 | until 早于 anchor | 空 | ❌ 缺 |
| REC-064 | 非法 weekday（0/8） | 忽略或拒绝 | ❌ 缺 |
| REC-065 | 空 rule | 空 | ✅ `isEffective` |

---

## 5. Coding → Testing 验收门禁

### 5.1 PR 进入测试的前置条件（Definition of Ready for Test）

Coding 必须在 PR 中提供：

- [ ] PR 标题符合 Conventional Commits：`feat:` / `fix:` / `test:` / `docs:`。
- [ ] 描述包含：做了什么、为什么、影响范围、回滚方式。
- [ ] 关联故事 ID（P0-xx）或 Issue。
- [ ] 自测清单：本地 `make build`、`make test` 全绿。
- [ ] 新增/修改的测试已提交；P0 故事有对应测试。
- [ ] 截图或录屏（UI 变更必须）。
- [ ] Accessibility identifiers 已加（UI 变更必须）。
- [ ] 数据库 schema 变更已说明迁移方案。
- [ ] 没有把调试代码、`print`、`TODO`、`fatalError` 留在 P0 路径。
- [ ] 标签 `needs-testing`，PR 状态为 Ready for review（不是 Draft）。
- [ ] PR 改动行数建议 < 400；超出需说明拆分计划。

**不满足任一条**：Testing 不接单，退回 Coding，标签 `needs-work`。

### 5.2 Testing 执行清单

Testing 必须独立完成：

**构建与环境**

- [ ] clean checkout 到新目录（不是 Coding 的工作区）。
- [ ] `make generate`。
- [ ] `make build`。
- [ ] `make test`。
- [ ] UI 测试：`xcodebuild test -scheme Veyra -destination 'platform=macOS' -only-testing:VeyraUITests`。

**功能验收**

- [ ] 逐条对照 PRD 的 AC，记录 Pass/Fail。
- [ ] 每个 P0 故事至少走一遍主路径。
- [ ] 至少一个异常路径（空输入、重复、删除、取消）。
- [ ] 检查 UI 文案、空状态、错误提示。
- [ ] 检查深色模式。
- [ ] 检查键盘操作。

**数据与迁移**

- [ ] 创建→编辑→完成→删除全链路。
- [ ] 强制退出 3 次（PR 级别）；发布级 20 次。
- [ ] JSON 导出→导入 round-trip。
- [ ] 迁移 fixture（若 PR 涉及 schema）。

**性能**

- [ ] 10k 任务冷启动。
- [ ] 筛选/排序。
- [ ] 与基线对比；回归 > 20% 标记。

**隐私与 clean-room**

- [ ] `grep` 商标/字符串。
- [ ] `grep` 网络框架。
- [ ] 资源文件检查。
- [ ] 依赖许可证。

**可访问性**

- [ ] Accessibility Inspector 检查关键控件。
- [ ] VoiceOver 走一遍创建任务。
- [ ] 全键盘走一遍完成/删除。

### 5.3 判定（Verdict）

| 判定 | 条件 | 后续 |
|---|---|---|
| **PASS** | 所有 P0 AC 通过；无 P0/P1 缺陷；build/test 全绿；性能达标；clean-room 通过 | PM 复核 → merge |
| **PASS WITH NOTES** | P0 全过；只有 P2/P3 问题；不影响数据/主流程 | merge；开 follow-up issue；不阻塞 |
| **REJECT** | 任一 P0 AC 失败；崩溃/数据丢失；build/test 红；缺测试；copied assets；无 identifiers；性能回归 > 20% | 退回 Coding；标签 `rejected` |

**Testing 不能做的**：

- 不能修改产品代码。
- 不能“帮 Coding 修一下再测”。
- 不能跳过失败的 AC。
- 不能用 Coding 的测试输出代替自己跑。
- 不能因为“赶进度”降低 P0 标准。

### 5.4 验收报告模板

```markdown
# Test Report — <PR #> — <branch>

- 日期：2026-11-28
- Tester：Testing
- Commit：<sha>
- 环境：macOS 15.x, Xcode 26.x
- 关联故事：P0-03, P0-08

## 结论
PASS / PASS WITH NOTES / REJECT

## 构建与测试
- make build: PASS
- make test: PASS (xx tests)
- UI tests: PASS (xx tests)

## AC 逐条结果
| AC | 结果 | 证据 |
|---|---|---|
| P0-03.1 | PASS | 截图/日志 |
| P0-03.2 | FAIL | 见 DEF-001 |

## 缺陷
| ID | 严重级 | 描述 | 复现 |
|---|---|---|---|

## 性能
| 场景 | 结果 | 基线 | 判定 |
|---|---|---|---|

## Clean-room
- grep: PASS/FAIL
- 资产: PASS/FAIL
- 网络: PASS/FAIL

## 附件
- xcresult 路径
- 截图/录屏
```

报告写入 `docs/acceptance/YYYY-MM-DD-<branch>.md`。

### 5.5 拒绝与重测流程

```
Testing 判定 REJECT
  → 在 PR 评论中填写 REJECT 模板
  → 标签 rejected
  → Coding 在同一分支修复
  → Coding 推送并评论 FIX 模板 + 测试证据
  → 标签 retest
  → Testing 重新 checkout、重跑受影响 AC + 全量回归
  → PASS / 再次 REJECT
```

**规则**：

- 修复必须在同一分支、同一 PR；除非范围变更，否则不开新 PR。
- 每次重测都要跑全量 unit + 受影响 UI；不能只跑失败用例。
- 同一 PR 最多 3 次 REJECT；第 3 次后 PM 介入，决策：继续修、降级到 P1、或回滚。
- Testing 的 REJECT 评论必须包含：AC 编号、复现步骤、期望、实际、证据、严重级。
- Coding 的 FIX 评论必须包含：根因、改动、新增测试、`make test` 输出、请求重测范围。

### 5.6 SLA

| 环节 | 目标 |
|---|---|
| PR 打 `needs-testing` → Testing 开始 | < 1 小时（agent）/ 1 个工作日（人） |
| 首次判定 | < 4 小时 |
| REJECT → Coding 修复 | < 1 个工作日 |
| 修复 → 重测完成 | < 4 小时 |
| S0 缺陷 | 立即，阻塞一切 |
| S1 缺陷 | 1 个工作日内修复 |
| S2 缺陷 | 3 个工作日内 |
| S3 缺陷 | 下一迭代 |

---

## 6. Definition of Done

### 6.1 Coding 的 DoD（自检）

- [ ] 代码实现完整，没有半成品开关。
- [ ] 单元测试覆盖新逻辑；`make test` 全绿。
- [ ] `make build` 无错误；无新增 warning（尽量）。
- [ ] UI 变更有截图/录屏。
- [ ] Accessibility identifiers 已加。
- [ ] schema 变更有迁移说明。
- [ ] 没有调试代码、`print`、`TODO`、`fatalError`。
- [ ] PR 描述完整，关联故事 ID。
- [ ] 自测清单逐条勾选。

### 6.2 Testing 的 DoD（验收）

- [ ] 独立 build/test 通过。
- [ ] 所有 P0 AC 逐条通过。
- [ ] 无 P0/P1 缺陷。
- [ ] 性能达标。
- [ ] Clean-room 通过。
- [ ] 可访问性基础通过。
- [ ] 测试报告已写入 `docs/acceptance/`。
- [ ] PR 标签 `testing-passed`。

### 6.3 PM 的 DoD（合并/发布）

- [ ] 范围符合 PRD；没有未批准的 P0 变更。
- [ ] 文档（PRD/ARCHITECTURE/TESTING）已更新。
- [ ] 变更记录/ADR 已写。
- [ ] 发布门槛（签名、公证、License）满足。
- [ ] 测试报告已审阅。

### 6.4 “完成” vs “验收”

- **Coding 完成** ≠ **Testing 通过**。
- **Testing 通过** ≠ **PM 批准发布**。
- 只有 PM 签署后，里程碑才算完成。

---

## 7. 拒绝标准（硬性）

以下任一情况，Testing **必须 REJECT**：

1. `make build` 或 `make test` 失败。
2. 任一 P0 AC 失败。
3. 应用崩溃、数据丢失、数据库损坏。
4. PR 没有测试证据，或测试未覆盖 P0 故事。
5. 发现 copied TickTick 代码/资产/字符串/商标。
6. App target 出现网络请求或网络框架依赖。
7. UI 变更没有 accessibility identifiers。
8. schema 变更没有迁移方案/测试。
9. 性能回归 > 20%，且无合理解释。
10. 新代码包含 `fatalError`、强制解包、`try!` 在用户数据路径。
11. 调试代码、`print`、`TODO` 留在 P0 路径。
12. PR 改动 > 400 行且未说明拆分。
13. 测试是 flaky（连续 3 次失败 1 次）。
14. 破坏了已有测试且未修复。
15. 违反 clean-room 边界，且未按 PM 指示处理。
16. **中文界面出现英文 UI 字符串**，或英文界面出现中文字符串（用户内容除外）。
17. **文本截断/溢出导致信息丢失**（任一语言、任一窗口尺寸）。
18. **对比度不达标**（正文 < 4.5:1、UI 组件 < 3:1）。
19. **键盘陷阱**：`Esc` 无法退出、焦点丢失且无法 `Tab` 回到。
20. **代码中存在硬编码颜色 / 魔法数字**（`VeyraColor` 与 `VeyraMetrics` 之外）。
21. **空视图白屏**（无空状态）。
22. **深色模式不可读**（纯黑背景、纯白文字、语义色未用 dark 变体）。

**可以 PASS WITH NOTES 的情况**：

- P2/P3 视觉问题。
- 非关键文案。
- 不影响主流程的性能小波动（< 10%）。
- 已有 follow-up issue 的技术债。

---

## 8. 缺陷管理

### 8.1 严重级别

| 级别 | 定义 | 例子 | 处理 |
|---|---|---|---|
| S0 | 数据丢失、启动崩溃、安全/隐私 | 删除任务导致库损坏；启动即崩 | 立即阻塞 |
| S1 | P0 功能不可用，无 workaround | 无法创建任务；重复不推进 | 1 个工作日 |
| S2 | P0 有 workaround，或 P1 功能坏 | 某筛选组合不生效 | 3 个工作日 |
| S3 | 轻微功能/文案/视觉 | 标签拼写错误 | 下一迭代 |
| S4 | 纯外观/偏好 | 图标间距 | 排期 |

### 8.2 缺陷报告模板

```markdown
### DEF-<编号>: <标题>

- 严重级：S0/S1/S2/S3/S4
- 故事：P0-xx
- 环境：macOS 15.x, Veyra commit <sha>
- 复现率：3/3
- 前置条件：已有 3 条任务，1 条每日重复
- 步骤：
  1. ...
  2. ...
- 期望：...
- 实际：...
- 证据：截图/日志/xcresult
- 备注：是否与 clean-room 相关
```

### 8.3 修复验证

- 修复 PR 必须引用 DEF 编号。
- Testing 先复现原缺陷，再验证修复，再跑回归。
- 修复后原缺陷测试必须保留（防止回归）。

---

## 9. 测试数据与 Fixture

### 9.1 数据生成器

```swift
enum TaskFactory {
    static func make(count: Int, seed: UInt64 = 42) -> [TaskSnapshot] { ... }
}
```

- 覆盖：今天/明天/过期/无日期、4 种优先级、项目/标签、重复/非重复、已完成/未完成。
- 中文/英文/emoji 标题，测试搜索和排序。
- 固定 seed，保证可复现。

### 9.2 Fixture 文件

| 文件 | 用途 |
|---|---|
| `Fixtures/v1.store` | V1 数据库，迁移测试 |
| `Fixtures/export-v1.json` | 导入测试 |
| `Fixtures/corrupted.json` | 损坏导入 |
| `Fixtures/recurrence-cases.json` | 重复矩阵 |
| `Fixtures/10k-tasks.json` | 性能基准 |

> Fixture 中不包含真实用户数据；使用合成数据。

### 9.3 测试辅助

```swift
struct TestClock {
    static func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 9, _ min: Int = 0,
                     timeZone: TimeZone = TimeZone(identifier: "America/Los_Angeles")!) -> Date { ... }
}

extension AppModel {
    static func makeInMemory() -> AppModel { AppModel(inMemory: true) }
}
```

---

## 10. CI 与自动化

### 10.1 GitHub Actions（已添加 `.github/workflows/ci.yml`，建议补 UI/coverage）

```yaml
name: CI
on:
  pull_request:
  push:
    branches: [main]
jobs:
  test:
    runs-on: macos-latest
    steps:
      - uses: actions/checkout@v4
      - name: Select Xcode
        run: sudo xcode-select -s /Applications/Xcode_26.app
      - name: Generate
        run: make generate
      - name: Build
        run: make build
      - name: Test
        run: |
          xcodebuild test \
            -project Veyra.xcodeproj \
            -scheme Veyra \
            -destination 'platform=macOS' \
            -resultBundlePath TestResults.xcresult \
            -enableCodeCoverage YES
      - uses: actions/upload-artifact@v4
        if: always()
        with:
          name: xcresult
          path: TestResults.xcresult
```

### 10.2 分支保护（建议）

- `main`：要求 PR、要求 CI 通过、要求 1 个 approval（PM/Testing）、禁止 force push。
- `feature/*`：允许 Coding 直接 push。
- `release/*`：要求 PM 批准。

### 10.3 夜间任务

- 全量回归 + 性能基准 + 迁移测试。
- 结果发到 GitHub Issue/PR comment。
- 失败不阻塞合并，但会开 issue。

---

## 11. 发布测试计划

### 11.1 M1 Release Candidate 清单

**功能**

- [ ] 所有 P0 故事通过。
- [ ] 重复矩阵 REC-001…REC-065 全绿。
- [ ] 导入导出 round-trip。
- [ ] 通知在签名构建上送达。

**数据**

- [ ] 强制退出 20 次，零丢失。
- [ ] V1 → V2 迁移 fixture 通过。
- [ ] 删除项目/标签/任务不产生孤儿数据。
- [ ] 备份文件可读、可恢复。

**性能**

- [ ] 10k 任务冷启动 < 1.5s。
- [ ] 筛选+排序 < 200ms。
- [ ] 日历切换 < 100ms。
- [ ] 无内存泄漏（2 小时 dogfood）。

**隐私/clean-room**

- [ ] 无网络请求（抓包）。
- [ ] 无 TickTick 资产/字符串/商标。
- [ ] 依赖许可证齐全。
- [ ] License 明确。

**可访问性**

- [ ] 关键控件 label/identifier 100%。
- [ ] VoiceOver 完成一次任务流。
- [ ] 全键盘完成一次任务流。
- [ ] Reduce Motion / Reduce Transparency / Increase Contrast 下主流程可用。

**视觉与双语（M1.2 新增）**

- [ ] D-01 ~ D-38 全部通过（§3.10）。
- [ ] L-01 ~ L-28 全部通过（§3.11）。
- [ ] Light/Dark × en/zh-Hans × 1180×720 / 900×560 共 8 组截图基线一致。
- [ ] 9 个空状态全部实现且文案正确。
- [ ] 无硬编码 UI 字符串 / 颜色。
- [ ] 深色模式无纯黑背景、无纯白文字。

**发布**

- [ ] Developer ID 签名 + 公证（直接下载）。
- [ ] GitHub Release + 校验和。
- [ ] 版本号/构建号正确。
- [ ] 崩溃日志/反馈渠道。

### 11.2 Go / No-Go

| 条件 | Go | No-Go |
|---|---|---|
| P0 缺陷 | 0 | ≥1 |
| S0/S1 缺陷 | 0 | ≥1 |
| 数据丢失 | 0 | 任意 |
| 性能 | 达标 | 回归 >20% |
| Clean-room | 通过 | 任一失败 |
| 通知 | 通过 | 不稳定 |
| 可访问性 | 基础通过 | 关键控件不可用 |
| 文档 | 更新 | 缺失 |

---

## 12. 追踪矩阵（P0）

| 故事 | 主要测试 | 层 | 状态 |
|---|---|---|---|
| P0-01 快速捕获 | `TaskQuickAddUITests` | UI | 待写 |
| P0-02 详情编辑 | `TaskDetailUITests` | UI | 待写 |
| P0-03 完成与重复 | `RecurrenceTests` + `TaskLifecycleAcceptanceTests` | Domain/Persistence/UI | 部分（M1.1 已通过；M1.2 补子任务复制/`seriesID`） |
| P0-04 删除确认 | `TaskDeleteUITests` | UI | 待写 |
| P0-05 项目 | `ProjectTests` + `ProjectUITests` | Persistence/UI | 部分 |
| P0-06 标签 | `TagTests` + `TagUITests` | Persistence/UI | 部分 |
| P0-07 子任务 | `ChecklistTests` | Persistence | 部分 |
| P0-08 重复编辑 | `RecurrenceEditorUITests` | UI | 待写（领域测试已覆盖） |
| P0-09 智能列表 | `TaskFilterTests` + `SmartListUITests` | Domain/UI | 部分 |
| P0-10 搜索/排序 | `TaskFilterTests` + `TaskSortTests` + `SortAcceptanceTests` | Domain/UI | 部分（比较器已修复；缺排序 UI） |
| P0-11 月历 | `CalendarUITests` | UI | 待写 |
| P0-12 通知 | `NotificationSchedulerTests` | Integration | 待写 |
| P0-13 备份 | `BackupServiceTests` | Integration | 待写 |
| P0-14 键盘/可访问性 | `KeyboardUITests` + `AccessibilityAudit` | UI | 待写 |
| P0-15 持久化 | `MigrationTests` + `CrashRecoveryTests` | Integration | 待写（CRUD 已覆盖） |
| P0-16 clean-room | `CleanRoomAudit` | Audit | 待写 |
| **P0-17 视觉设计系统** | `VisualRegressionTests` + `AccessibilityAudit` | UI/Visual | **待写（M1.2）** |
| **P0-18 双语与本地化** | `LocalizationTests` + 参数化 UI 用例 | UI/Static | **待写（M1.2）** |

> “部分”表示已有相关测试但未覆盖全部 AC；M1 必须补齐。

---

## 13. 测试环境与工具

| 工具 | 用途 |
|---|---|
| Xcode 26 | build/test/coverage |
| XCUITest | UI 验收 |
| XCTest | 单元/集成/性能 |
| Instruments | Time Profiler/Allocations |
| Accessibility Inspector | 可访问性 |
| Little Snitch / `nettop` | 网络检查 |
| `grep` / `ripgrep` | 字符串/资产审计 |
| `xcresulttool` | 测试结果导出 |
| GitHub Actions | CI |

---

## 14. 测试禁忌

- 不要用 `sleep(5)` 等待 UI；用 `waitForExistence`。
- 不要依赖系统时区/语言；测试内固定。
- 不要在测试中访问真实用户数据库。
- 不要把 flaky 测试标记为通过。
- 不要为了通过测试而修改 AC。
- 不要让 Coding 自己批准自己的 PR。
- 不要在 UI 测试里依赖真实通知权限。
- 不要忽略 `make test` 的失败。
- 不要把 TickTick 的字符串/资产放进 fixture。

---

## 15. 验收签署

| 角色 | M1 测试签署 | 日期 |
|---|---|---|
| Testing |  |  |
| PM |  |  |
| Coding |  |  |

> 签署表示：Testing 已独立验证所有 P0 AC，且没有未关闭的 P0/P1 缺陷。
