# Veyra M1.4 验收报告

> 角色：Testing / Acceptance（独立于 Coding）
> 第 1 轮被测对象：PR `0f53cc5`（`feat: M1.4 notes, templates, attachments, folders and board columns`）
> 第 2 轮被测对象：commit `b360af0`（`fix: M1.4 notes/templates defects, task sections and navigation IA`）
> 分支：`feature/m1.4-content-organization`
> 第 1 轮结论：**REJECT（打回）**
> **第 2 轮结论：PASS（允许合并）**（详见 §0）

---

## 0. 第 2 轮复测（2026-11-29）

### 0.1 测试结果

```bash
cd /Users/zhc/Desktop/Veyra
make generate
xcodebuild -project Veyra.xcodeproj -scheme Veyra \
  -configuration Debug -derivedDataPath .build/DerivedData test
```

| 项 | 第 1 轮 | 第 2 轮 |
|---|---:|---:|
| 全量测试 | 973 | **1000** |
| 失败 | 3 | **0** |
| 构建 | 成功 | 成功 |
| 新增用例 | 81 | +27（Coding 补充列表分组/Markdown/模板撤销回归） |

`** TEST SUCCEEDED **`，`Executed 1000 tests, with 0 failures`。

### 0.2 第 1 轮失败项复测

| 用例 | 第 1 轮 | 第 2 轮 |
|---|---|---|
| `NotesAcceptanceTests.testAnUntouchedBlankDraftIsNotKeptAsAnEmptyNote` | ❌ 空笔记落库 | ✅ 通过（草稿不落库；UI 实测离开后列表计数不变） |
| `NotesAcceptanceTests.testMarkdownParserProducesHeadingsListsCodeQuotesAndRules` | ❌ 有序列表编号 3./4. | ✅ 通过（marker 变化断开；连续有序段从 1 编号） |
| `TemplatesAcceptanceTests.testUndoAfterApplyingATemplateRemovesTheTaskAndItsChecklist` | ❌ 检查项孤儿 | ✅ 通过（复合撤销一并移除/恢复） |

### 0.3 第 1 轮 Major 修复确认

| # | 问题 | 状态 | 证据 |
|---|---|---|---|
| 1 | 列表视图无 Section 分组 | ✅ | 列表显示 `待办 1 / 进行中 1 / 已完成 0`；可折叠、可拖拽；右键“移动到分组”含 未分组/待办/进行中/已完成 |
| 2 | 任务详情缺“保存为模板/转换为笔记” | ✅ | `…` 菜单显示“存为模板…/转为笔记/管理模板…”；“转为笔记”在有子任务时禁用 |
| 3 | 笔记是独立导轨模块 | ✅ | 笔记改为侧栏“智能清单”行；导轨不再有笔记 |
| 4 | 模板是独立导轨模块 | ✅ | 导轨不再有模板；从任务详情“存为模板…/管理模板…”进入 |
| 5 | 空笔记持久化 | ✅ | 点击“新建笔记”不输入直接离开，草稿消失，列表仍为 3 条 |
| 6 | Markdown 有序列表编号 | ✅ | 单测 + 验收用例通过 |
| 7 | 模板撤销孤儿检查项 | ✅ | 单测 + 验收用例通过 |

### 0.4 UI/UX 相似度（第 2 轮）

| 面 | 类别 | 阈值 | 第 1 轮 | 第 2 轮 | 判定 |
|---|---|---:|---:|---:|---|
| 侧边栏/导轨 | 核心 | ≥85% | 86.0% | 87.5% | ✅ |
| 任务列表 | 核心 | ≥85% | 81.5% | 88.5% | ✅ |
| 任务详情/附件 | 核心 | ≥85% | 83.0% | 85.0% | ✅ |
| 日历（沿用） | 核心 | ≥85% | 85.5% | 85.5% | ✅ |
| 看板列 | 核心 | ≥85% | 89.0% | 89.0% | ✅ |
| 笔记 | 次级 | ≥80% | 70.0% | 80.0% | ✅ |
| 模板 | 次级 | ≥80% | 72.5% | 80.0% | ✅ |
| 附件 | 次级 | ≥80% | 83.0% | 83.0% | ✅ |
| 文件夹/分组 | 次级 | ≥80% | 86.0% | 86.0% | ✅ |

最低 3 个维度：笔记布局 3.5、模板布局 3.5、笔记/模板键盘 3.5；无 <60% 维度。

### 0.5 剩余 P1/P2

**P1**

1. 笔记模板缺失（TPL-03）：模板仅支持任务。
2. 任务详情菜单仍缺 TickTick 的添加子任务/标签/上传附件/开始专注/任务动态/复制链接/打开便签/导出/打印（部分在正文有等效入口）。
3. 模板应用入口：需先打开“管理模板…”，TickTick 可在新建任务输入框直接选模板。

**P2**

- 笔记布局：列表+编辑器 vs TickTick 看板卡片+浮动编辑卡（REQ-NOTE-001 明确要求列表+编辑器，属产品决策）。
- 笔记行在“智能清单”分组且无计数；TickTick 在“清单”分组显示计数。
- 看板卡片缺备注预览/附件图标。
- 文件夹缺 `⌘点击` 总览、文件夹拖拽排序。
- 附件缺重命名/下载/Quick Look。
- 笔记/模板删除不入撤销栈；垃圾桶文案写“保留 30 天”但无自动清理实现。

### 0.6 第 2 轮判定

**PASS（允许合并）**

依据：

1. 1000 tests / 0 failures。
2. 第 1 轮 3 个失败用例全部转绿，7 项 Major 全部修复或有明确产品决策。
3. 所有核心面 ≥85%、所有次级面 ≥80%，无 Blocker/Major，无 <60% 维度。

---

## 1. 环境

| 项 | 值 |
|---|---|
| 机器 | MacBook Pro，Apple Silicon，macOS 27.2.1 |
| Xcode | `/Applications/Xcode.app`，`xcodebuild` 默认工具链 |
| 项目生成 | XcodeGen（`make generate` → `.tools/xcodegen/bin/xcodegen`） |
| 语言 | 简体中文（系统）；Veyra 另验证英文 + 深色 |
| 窗口 | TickTick 与 Veyra 均为 1200×780，同屏同语言 |
| TickTick | `/Applications/TickTick.app`，8.2.50，只读 |
| Veyra 预览 | 独立 bundle id `com.veyra.preview`，独立数据容器；**未触碰用户真实库 `com.veyra.app`** |
| 数据 | 预览数据为本次验收播种的示例数据；用户真实库未修改 |

### 执行命令

```bash
cd /Users/zhc/Desktop/Veyra
make generate
xcodebuild -project Veyra.xcodeproj -scheme Veyra \
  -configuration Debug -derivedDataPath .build/DerivedData test
```

---

## 2. 测试结果总览

| 项 | 数值 |
|---|---:|
| PR 自带基线（独立复现） | **892 tests, 0 failures** |
| 本轮新增验收用例 | **81**（6 个文件） |
| 全量测试 | **973 tests, 3 failures** |
| 失败用例 | **3**（均为本轮验收用例，非基线回归） |
| 失败断言 | **3** |
| 构建 | 成功，无编译错误 |

> 说明：`make generate` 会重写 `project.pbxproj` 以纳入新增测试文件；这是 XcodeGen 生成产物，未手工编辑。

### 新增用例分布

| 文件 | 用例数 | 结果 |
|---|---:|---|
| `NotesAcceptanceTests.swift` | 21 | 19 通过 / **2 失败** |
| `TemplatesAcceptanceTests.swift` | 17 | 16 通过 / **1 失败** |
| `AttachmentsAcceptanceTests.swift` | 14 | 14 通过 |
| `FoldersAndSectionsAcceptanceTests.swift` | 16 | 16 通过 |
| `NavigationAndCountsAcceptanceTests.swift` | 6 | 6 通过 |
| `M14LocalizationAcceptanceTests.swift` | 7 | 7 通过 |
| **合计** | **81** | **78 通过 / 3 失败** |

---

## 3. P0 覆盖清单

| 领域 | P0 要求 | 覆盖用例 | 结果 |
|---|---|---|---|
| 笔记 CRUD | 新建/编辑/置顶/标签/清单/软删/恢复/永久删除/清空垃圾桶 | 12 | 11 通过 / **1 失败（空草稿）** |
| Markdown | 编辑/预览往返不丢源码；标题/列表/代码/引用/分割线 | 6 | 5 通过 / **1 失败（有序列表编号）** |
| 任务↔笔记 | 有子任务不可转；转换保留标题/正文/标签/清单 | 2 | ✅ 通过 |
| 模板 CRUD | 新建/编辑/删除/恢复/永久删除/复制/名称唯一 | 9 | ✅ 通过 |
| 模板应用 | 标题/备注/检查项/标签/优先级/清单/到期偏移/项目覆盖/新 ID | 8 | 7 通过 / **1 失败（撤销孤儿）** |
| 保存为模板 | 全字段复制、排除项、空任务守卫 | 3 | ✅ 通过 |
| 附件 | 添加/复制进容器/相对路径/重名/软删/恢复/撤销/永久删除/缺失文件/链接/路径穿越/孤儿清理 | 14 | ✅ 通过 |
| 文件夹 | 创建/重命名/解散/移入移出/折叠持久化/归档保留归属/空名拒绝 | 8 | ✅ 通过 |
| 分组/看板列 | 创建/排序/重命名/删除/撤销/卡片移动/拖拽 payload/类型 | 8 | ✅ 通过 |
| 导航 | notes/templates 选择回退 `.all`、计数稳定、不泄漏到任务列表 | 6 | ✅ 通过 |
| 本地化 | 笔记/模板/附件/文件夹/看板/导轨/详情 100+ key，en + zh-Hans 齐全、非空、非 key 泄漏 | 7 | ✅ 通过 |

---

## 4. UI/UX 相似度（强制门禁）

完整逐面对比见 `docs/acceptance/UIUX_COMPARISON_M14.md`。

| 面 | 类别 | 阈值 | 实测 | 判定 |
|---|---|---:|---:|---|
| 侧边栏/导轨 | 核心 | ≥85% | 86.0% | ✅ |
| **任务列表** | 核心 | ≥85% | **81.5%** | ❌ |
| **任务详情/附件** | 核心 | ≥85% | **83.0%** | ❌ |
| 日历（M1.4 未改动，沿用 M1.3-C） | 核心 | ≥85% | 85.5% | ✅ |
| 看板列 | 核心 | ≥85% | 89.0% | ✅ |
| **笔记** | 次级 | ≥80% | **70.0%** | ❌ |
| **模板** | 次级 | ≥80% | **72.5%** | ❌ |
| 附件 | 次级 | ≥80% | 83.0% | ✅ |
| 文件夹/分组 | 次级 | ≥80% | 86.0% | ✅ |

**最低 3 个维度**：笔记 IA 2.5、笔记布局 3.0、模板 IA 2.5。

---

## 5. 失败用例与精确复现

### 5.1 阻塞级 — 空笔记被持久化（REQ-NOTE-001「空笔记不保存」）

**用例**：`NotesAcceptanceTests.testAnUntouchedBlankDraftIsNotKeptAsAnEmptyNote`

**复现**：

```swift
let draft = store.addBlankNote()
XCTAssertTrue(draft.title.isEmpty)
XCTAssertTrue(draft.body.isEmpty)
XCTAssertFalse(store.activeNotes.contains { $0.id == draft.id })
```

**实际**：`XCTAssertFalse failed - an untouched blank draft must not be persisted as an empty note`

**根因**：`ContentStore.addBlankNote()` 立即 `context.insert(note)` 并 `persist()`；`NoteDetailView.onDisappear` 只 `flushSave()`，不会删除空草稿。用户点“新建笔记”后不输入直接离开，空笔记永久留在列表。

**修复建议**：新建时只创建内存草稿；标题与正文都为空时在 `onDisappear` 删除，或首次输入后再 insert。

---

### 5.2 阻塞级 — Markdown 有序列表编号错误

**用例**：`NotesAcceptanceTests.testMarkdownParserProducesHeadingsListsCodeQuotesAndRules`

**复现**：解析以下 Markdown：

```markdown
- one
- two
1. first
2. second
```

**期望**：两个列表 block，有序列表从 `1.` 开始。

**实际**：一个 `list` block，包含 4 个 item（2 个无序 + 2 个有序）；`MarkdownBlockView` 用全局 `offset + 1` 渲染有序项，界面显示 `3. first` / `4. second`。

**根因**：`MarkdownParser.parse` 的列表收集循环只判断“下一行还是列表项”，没有在 `ordered` 变化时断开；`MarkdownBlockView` 用全局 offset 编号。

**修复建议**：收集循环在 `next.ordered != first.ordered` 时停止；渲染时按“连续有序段”重新从 1 编号。

---

### 5.3 阻塞级 — 应用模板后撤销留下孤儿检查项

**用例**：`TemplatesAcceptanceTests.testUndoAfterApplyingATemplateRemovesTheTaskAndItsChecklist`

**复现**：

```swift
let template = store.addTemplate(name: "T", taskTitle: "Task", checklist: ["One", "Two"])!
let task = model.applyTemplate(template)!
let ids = Set(model.checklistItems.filter { $0.taskID == task.id }.map(\.id))
model.undo()
XCTAssertNil(model.tasks.first { $0.id == task.id })
XCTAssertTrue(model.checklistItems.filter { ids.contains($0.id) }.isEmpty)
```

**实际**：任务被删除，但 2 条 `ChecklistItem` 仍留在 store。

**根因**：`applyTemplate` 依次调用 `addChecklistItem`，这些调用不注册撤销；`applySnapshots(nil)` 只删除 `TaskItem`，不级联删除 `ChecklistItem`（两者无 SwiftData relationship，仅靠 `taskID` 关联）。

**修复建议**：`applyTemplate` 注册一个复合撤销（任务快照 + 检查项快照）；或删除任务时级联删除其检查项。

---

## 6. UI/UX 缺陷（代码层）

### Major

1. **列表视图没有 Section 分组**：`TaskListView` 中没有任何 `SectionItem` 渲染；`TaskDetailView` 与右键菜单也没有“移动到分组”。TickTick 列表视图按 Column 分组、可折叠、可拖拽；Veyra 分组只能在看板使用。`SPRINT_M14.md` Workstream K 的 “List view: section headers if sections exist” 未完成。
2. **任务详情缺“保存为模板”“转换为笔记”入口**：`AppModel.saveAsTemplate(from:)`、`createNote(from:)` 已实现且单测通过，但 `TaskDetailView` 的 `…` 菜单没有这两项；TickTick 任务详情 `…` 菜单明确包含“保存为模板”“转换为笔记”。
3. **笔记信息架构与 TickTick 不一致**：TickTick 笔记是清单的一种类型（侧栏笔记图标 + 看板卡片 + 浮动编辑卡）；Veyra 是独立“笔记”导轨 + 三栏列表/编辑器。REQ-NOTE-001 写明 `TaskItem.kind = .note`、笔记按清单组织；当前是独立 `NoteItem`。
4. **模板信息架构与 TickTick 不一致**：本机未观察到 TickTick 模板库入口，模板是任务级“保存为模板/从模板添加”；Veyra 是独立“模板”导轨 + 模板库；且不支持笔记模板（TPL-03）。
5. **空笔记持久化**（见 §5.1）。
6. **Markdown 有序列表编号错误**（见 §5.2）。
7. **模板撤销孤儿检查项**（见 §5.3）。

### Minor

- 看板卡片缺备注预览与附件图标（TickTick 有）。
- 列表行高 51 vs 49pt；文件夹行高略高。
- 附件无重命名/下载/Quick Look（sprint 标注 optional）。
- 笔记/模板删除不入撤销栈。
- 笔记/模板垃圾桶文案写“保留 30 天”，但无自动清理实现。
- 文件夹缺 `⌘点击` 总览（REQ-ORG-002 AC-3）、文件夹拖拽排序。
- 模板卡片没有“任务模板/笔记模板”类型区分。

---

## 7. 通过项（可作回归基线）

- 笔记 CRUD、置顶排序、标签去重、清单归属、搜索（标题/正文/标签）、软删除/恢复/永久删除/清空垃圾桶、任务→笔记转换守卫与字段保留。
- Markdown 源码往返、标题/无序列表/代码块/引用/分割线/段落解析、行内加粗/斜体、摘要去标记与截断、`#hashtag` 不误判标题。
- 模板 CRUD、名称唯一（大小写不敏感）、空名/空标题守卫、检查项过滤、应用后字段/检查项/到期偏移/项目覆盖/新 ID、保存任务为模板的字段选择、空任务守卫、复制模板、垃圾桶恢复/永久删除/清空。
- 附件复制进容器、相对路径、重名拒绝/放行、软删除保留文件、恢复、撤销、永久删除释放文件、缺失文件不崩溃、链接附件、非法链接拒绝、路径穿越拒绝、UTI 分类、孤儿清理。
- 文件夹创建/重命名/解散/移入移出/折叠持久化/归档保留归属/空名拒绝；分组创建/排序/重命名/删除/撤销/卡片移动/拖拽 payload/类型。
- 导航 notes/templates 回退 `.all`、计数稳定、不泄漏到任务列表。
- 本地化 100+ key 全部 en + zh-Hans 齐全、非空、非 key 泄漏。

---

## 8. 判定

**REJECT（打回，不允许合并）**

依据：

1. 核心面「任务列表」81.5% < 85%、「任务详情/附件」83.0% < 85%。
2. 次级面「笔记」70.0% < 80%、「模板」72.5% < 80%。
3. 存在 7 项 Major：列表分组缺失、任务详情缺两个入口、笔记/模板 IA 不一致、空笔记持久化、Markdown 编号错误、模板撤销孤儿检查项。
4. 全量测试 973 / 3 failures，未达到 `0 failures`。

---

## 9. 复测门槛

1. 修复 §5 的 3 个代码缺陷，`973 tests, 0 failures`（不得删改本轮 81 个验收用例）。
2. 列表视图实现 Section 分组标题（可折叠），任务详情/右键提供“移动到分组”。
3. 任务详情 `…` 菜单补“保存为模板”“转换为笔记”。
4. PM 拍板笔记/模板的信息架构：
   - 若严格对齐 TickTick：笔记回归清单类型（侧栏笔记清单 + 看板卡片 + 浮动编辑卡），模板回归任务级入口（无独立模块）。
   - 若保留独立模块：需更新 REQ-NOTE-001 / REQ-TPL-001 与相似度验收口径，并接受 IA 差异。
5. 复测相似度：任务列表 ≥85%、任务详情 ≥85%、笔记 ≥80%、模板 ≥80%。
