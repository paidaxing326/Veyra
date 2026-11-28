# Veyra M1.3-C 验收报告

> 角色：Testing / Acceptance（独立于 Coding）
> 被测对象：PR `2e73acd`（`feat: M1.3-C matrix, summary, habit, focus, countdown, filter/calendar polish`）
> 分支：`feature/m1.3-c-modules`
> 结论：**REJECT（打回，不允许合并）**

---

## 1. 环境

| 项 | 值 |
|---|---|
| 机器 | MacBook Pro，Apple Silicon，macOS 26.x |
| Xcode | `/Applications/Xcode.app`，`xcodebuild` 默认工具链 |
| 项目生成 | XcodeGen（`make generate` → `.tools/xcodegen/bin/xcodegen`） |
| 语言 | 简体中文（系统），Veyra 跟随系统语言 |
| 窗口 | TickTick 与 Veyra 均为 1200×780，同屏同语言 |
| TickTick | `/Applications/TickTick.app`，8.2.50，只读 |
| 数据 | Veyra 使用用户库的备份副本运行，验收后恢复原库 |

### 执行命令

```bash
cd /Users/zhc/Desktop/Veyra
make generate
xcodebuild -project Veyra.xcodeproj -scheme Veyra \
  -configuration Debug -derivedDataPath .build/DerivedData test
```

### 关于「PR 自称 602 tests / 0 failures」

独立复现结果为 **602 tests / 1 failure**，不是 0。失败用例：

```
VeyraTests/M13CMatrixSummary/MatrixAssignmentTests.swift:204
testSortingPutsOpenBeforeCompletedThenDueDate
XCTAssertEqual failed: ("["sooner", "finished"]") is not equal to ("["sooner", "later", "finished"])
```

**根因**：该用例用 `now.addingTimeInterval(3600)` 构造「今天晚些时候」的任务。在 **23:00 之后**运行时，这个时间已经跨到第二天，`inferredMatrixQuadrant` 判定为「不紧急」，任务落到 Q2 而不是 Q1。用例本身是时间依赖的，不是产品逻辑错误。

**复现**：在 23:00–23:59 之间跑 `xcodebuild test`，或在测试里把 `3600` 改成 `60` 即可通过。该用例属于 Coding 角色，Testing 未修改。

### 关于并发修改

验收过程中，工作区被另一个 Agent 并发修改了 `Veyra/Resources/Localizable.xcstrings`、`HabitView.swift`、`FocusView.swift`、`CountdownView.swift`（未提交）。为了确保结论针对 PR 本身，Testing 在 `2e73acd` 上另建了干净 worktree 并重跑：

```bash
git worktree add /tmp/veyra-pr-2e73acd 2e73acd
cp -R VeyraTests/Acceptance/M13C /tmp/veyra-pr-2e73acd/VeyraTests/Acceptance/
cd /tmp/veyra-pr-2e73acd && make generate && xcodebuild … test
```

两次结果一致：**734 tests / 212 failures**。下面的所有数字均来自干净 worktree。

---

## 2. 测试结果总览

| 指标 | 数值 |
|---|---:|
| 总用例 | **734** |
| 通过用例 | **722** |
| **失败用例** | **12** |
| 失败断言 | **212** |
| 构建 | 成功，无编译错误 |
| 基线（PR 自带 602） | 601 通过 / **1 失败** |
| 本轮新增验收用例 | **132** |
| 新增用例失败 | 11 个用例 / 211 个断言 |

### 按套件

| 套件 | 用例 | 失败用例 | 失败断言 |
|---|---:|---:|---:|
| `MatrixAssignmentTests`（Coding 所有） | 18 | 1 | 1 |
| `CountdownAcceptanceTests`（Testing 新增） | 11 | 1 | 1 |
| `FilterEditorAcceptanceTests`（Testing 新增） | 21 | 1 | 3 |
| `M13CLocalizationAcceptanceTests`（Testing 新增） | 9 | 9 | 207 |
| 其余套件 | 675 | 0 | 0 |
| **合计** | **734** | **12** | **212** |

---

## 3. P0 覆盖清单

| P0 项 | 验收方式 | 结果 |
|---|---|---|
| 四象限默认 profile / 四象限 / 阅读顺序 | `MatrixAcceptanceTests` | ✅ 通过 |
| 四象限自动归类（紧急/重要四象限） | `MatrixAcceptanceTests` | ✅ 通过 |
| 四象限显式放置 / 隐藏 / 恢复（拖拽逻辑） | `MatrixAcceptanceTests` | ✅ 通过 |
| 四象限计数 / 已完成计数 / profile CRUD | `MatrixAcceptanceTests` | ✅ 通过 |
| 摘要 今日/本周统计、完成率 | `SummaryAcceptanceTests` | ✅ 通过 |
| Plan My Day、最近完成、周回顾列表 | `SummaryAcceptanceTests` | ✅ 通过 |
| 反思持久化、保存为笔记 | `SummaryAcceptanceTests` | ✅ 通过 |
| 习惯 CRUD / 打卡 / 跳过 / 撤销 | `HabitAcceptanceTests` | ✅ 通过 |
| 习惯 streak / 目标 / 详情统计 / 频率 | `HabitAcceptanceTests` | ✅ 通过 |
| 专注 三种模式 / 会话历史 / 统计 / 关联任务 | `FocusAcceptanceTests` | ✅ 通过 |
| 倒数日 CRUD / 天数 / 每年重复 / 归档 | `CountdownAcceptanceTests` | ⚠️ 10/11（2/29 失败） |
| 过滤器 NOT / 嵌套 / 往返 / 校验 | `FilterEditorAcceptanceTests` | ⚠️ 20/21（根组 API 失败） |
| 日历右键菜单 全部动作 / 全部模式 | `CalendarContextAcceptanceTests` | ✅ 通过 |
| **双语：新增 key 进入 String Catalog（L-01，P0）** | `M13CLocalizationAcceptanceTests` | ❌ **9/9 失败，186 个 key 缺失** |

---

## 4. UI/UX 相似度（对照本机 TickTick）

完整逐面对比见 `docs/UIUX_COMPARISON_M13C.md`。

| 面 | 阈值 | 实测 | 结果 |
|---|---:|---:|---|
| 侧边栏 / 导航（核心） | ≥85% | 88.0% | ✅ |
| 任务列表（核心） | ≥85% | **83.5%** | ❌ |
| 任务详情（核心） | ≥85% | 86.5% | ✅ |
| 日历（核心） | ≥85% | 85.5% | ✅ |
| 四象限（次级） | ≥80% | 82.5% | ✅ |
| 摘要（次级，B 级） | ≥80% | 80.0% | ✅ |
| 习惯（次级，B 级） | ≥80% | **73.5%** | ❌ |
| 专注（次级） | ≥80% | **67.5%** | ❌ |
| 倒数日（次级，B 级） | ≥80% | 82.0% | ✅ |
| 过滤器（次级） | ≥80% | 86.0% | ✅ |

**硬门槛触发**：

- 核心面「任务列表」83.5% < 85%。
- 次级面「专注」67.5% < 80%。
- 单一维度「专注 / 布局与密度」= 2.5 / 5 = **50% < 60%**。
- Major ×5（见 §6）。

---

## 5. 失败用例与精确复现

### F-01（P0）本地化：186 个 key 未进入 String Catalog

- **用例**：`M13CLocalizationAcceptanceTests`（9 个用例全部失败，207 个断言）
- **复现**：

```bash
cd /Users/zhc/Desktop/Veyra
xcodebuild -project Veyra.xcodeproj -scheme Veyra -configuration Debug \
  -derivedDataPath .build/DerivedData test \
  -only-testing:VeyraTests/M13CLocalizationAcceptanceTests
```

- **期望**：`habit.* / focus.* / countdown.* / calendar.* / filter.* / task.moveTo` 在 `Localizable.xcstrings` 的 `en` 与 `zh-Hans` 均有非空值。
- **实际**：`Localizable.xcstrings` 共 417 个 key；本轮新增代码引用的 195 个 key 中 **186 个缺失**：

| 模块 | 缺失数 | 示例 |
|---|---:|---|
| habit | 80 | `habit.add`、`habit.checkIn`、`habit.stat.current`、`habit.heatmap.title` |
| focus | 47 | `focus.title`、`focus.start`、`focus.stat.today`、`focus.history.title` |
| countdown | 36 | `countdown.title`、`countdown.add`、`countdown.unit.days` |
| calendar | 13 | `calendar.mode.month/week/day/agenda/threeDay`、`calendar.allDay`、`calendar.task.openDetail`、`calendar.task.noTasks` |
| filter | 8 | `filter.not`、`filter.addGroup`、`filter.error.emptyGroup`、`filter.locked.tooDeep` |
| task | 1 | `task.moveTo` |
| action | 1 | `action.close` |

- **影响**：界面文字通过 `VeyraL10n.text(key, en:, zh:)` 内联兜底，当前看是中文；但违反 `docs/TESTING.md` L-01（P0）与 `docs/DESIGN.md` L1「所有用户可见字符串必须来自 String Catalog」，且无法导出/审校翻译。
- **修复**：把上述 key 写入 `Localizable.xcstrings` 的 `en` + `zh-Hans`，删除 `VeyraL10n` 兜底。

### F-02（P0）过滤器根级条件组的 NOT / AND-OR API 失效

- **用例**：`FilterEditorAcceptanceTests.testSetMatchAllAndNegatedWorkOnARootLevelGroup`（3 个断言）
- **复现**：

```swift
var state = FilterEditorState()
state.name = "F"
state.rows = [FilterConditionRow(condition: .init(field: .title, matcher: .contains("a")))]
state.addGroup()
let id = state.groups[0].id
state.setMatchAll(false, inGroup: id)
state.setNegated(true, inGroup: id)
// 期望 groups[0].matchAll == false && groups[0].negated == true
// 实际两者都没变
```

- **根因**：`FilterEditorGroup.setMatchAll(_:inGroup:)` 与 `setNegated(_:inGroup:)` 只在 `self.groups` 子树里找 `id`，**从不比较 `self.id`**，所以对根级 group 永远返回 `false`。
- **影响**：SwiftUI 用 `$group.negated` 直接绑定绕过了这个 API，所以界面暂时可用；但公开 API 是坏的，任何非 SwiftUI 调用方（快捷键、脚本、未来重构）都会静默失效。
- **修复**：在两个方法开头加 `if id == self.id { matchAll = newValue; return true }` / `if id == self.id { negated = newValue; return true }`。

### F-03（P2）2/29 每年重复不滚到下一个闰年

- **用例**：`CountdownAcceptanceTests.testFebruary29YearlyCountdownRollsToTheNextLeapYear`
- **复现**：

```swift
let item = CountdownItem(name: "Leap", targetDate: date(2024, 2, 29), repeatYearly: true)
item.effectiveTargetDate(from: date(2025, 3, 1))
// 期望 2028-02-29，实际 2024-02-29（过去日期）
```

- **根因**：`effectiveTargetDate` 的 `for _ in 0..<3` 只试 2025/2026/2027，到不了 2028。
- **修复**：循环上界改为 8 年，或直接找 `year...year+8` 中第一个 2/29。

### F-04（P1，Coding 所有）时间依赖的测试

- **用例**：`MatrixAssignmentTests.testSortingPutsOpenBeforeCompletedThenDueDate`
- **复现**：23:00 后运行全量测试。
- **期望**：`["sooner", "later", "finished"]`
- **实际**：`["sooner", "finished"]`
- **修复**：把 `now.addingTimeInterval(3600)` 改为 `now.addingTimeInterval(60)`，或用 `startOfDay` 构造。

---

## 6. UI/UX Major 问题

| # | 面 | 问题 | 证据 |
|---|---|---|---|
| M1 | 任务列表 | 缺少内联「添加任务」行；捕获路径从「点第一行直接打字」变成 ⌘N / 工具栏 + | `docs/uiux_m13c_shots/tt_main.png` vs `veyra_main.png` |
| M2 | 专注 | 布局与 TickTick 明显不同：TickTick 左计时 + 右概览/记录（常驻），Veyra 圆环左、控件右、统计与记录全部下移，首屏看不到记录 | `tt_focus.png` vs `veyra_focus.png` |
| M3 | 习惯 | 缺顶部周条（周日–周六 + 日期 + 今日高亮），网格变卡片 | `TICKTICK_UI_AUDIT.md` §9.1 vs `veyra_habit.png` |
| M4 | 全局 | P0 本地化（F-01） | 207 个断言 |
| M5 | 过滤器 | 根组 NOT/AND-OR API 失效（F-02） | 3 个断言 |

### Minor（P2）

1. 四象限用圆角卡片，TickTick 用无边界平铺；行右侧缺「清单名」。
2. 日历缺农历/节日副日期。
3. 2/29 每年重复（F-03）。
4. 过滤器 `.not(.condition)` 往返变成 `.not(.all([condition]))`（语义等价，结构不等，二次保存稳定）。
5. 习惯空状态用图标 + 按钮，TickTick 用插画 + 两行文案。

---

## 7. 通过项（可作为回归基线）

- 四象限：默认 profile、四象限、阅读顺序、自动归类、显式放置、隐藏/恢复、计数、已完成计数、profile CRUD、排序、assignment store 往返（20/20）。
- 摘要：今日/本周统计、完成率、Plan My Day、最近完成、周回顾列表/建议、反思持久化、保存为笔记（17/17）。
- 习惯：CRUD、打卡/跳过/撤销、streak/best streak、目标、完成率、总量、周/月/每 N 天频率（22/22）。
- 专注：三种模式、会话记录、今日/本周/累计统计、七日图、关联任务、计时器 start/pause/resume/stop、放弃不记录（14/14）。
- 倒数日：CRUD、归档、置顶、天数、每年重复（10/11）。
- 过滤器：NOT 行/根 NOT、嵌套 2–3 层、4 层锁定、校验、空组、删除组、深度限制（20/21）。
- 日历右键：完成/重开、今天/明天、移动、删除确认、打开详情、7 种模式标题/图标（17/17）。
- 其余套件（含 M1.2 / M1.3 / M1.3-B 回归）全部通过。

---

## 8. 判定

# REJECT（打回，不允许合并）

理由：

1. **P0 本地化门禁失败**（L-01）：186 个 key 未进入 String Catalog，9/9 用例失败。
2. **P0 API 缺陷**：过滤器根级条件组的 NOT / AND-OR 设置静默失效。
3. **核心面相似度不达标**：任务列表 83.5% < 85%，且存在 Major M1。
4. **次级面相似度不达标**：专注 67.5% < 80%，且布局维度 50% < 60%。
5. **PR 自称 602/0 不可复现**：实际 602/1（时间依赖用例）。

---

## 9. 复测门槛

1. 补齐 186 个 String Catalog 键，`M13CLocalizationAcceptanceTests` 9/9 通过。
2. 修复 `FilterEditorGroup.setMatchAll/setNegated` 的 self 匹配。
3. 任务列表增加内联「添加任务」行。
4. 专注改为「左计时 + 右概览/记录」双栏，记录首屏可见。
5. 习惯增加顶部周条。
6. 四象限改为无边界平铺 + 行右侧清单名。
7. 修复 2/29 每年重复。
8. 修复 `MatrixAssignmentTests` 的时间依赖。
9. 全量目标：**734 tests, 0 failures**，且不得删改本轮 132 个验收用例。
