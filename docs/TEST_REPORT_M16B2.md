# Veyra M1.6-B2 验收报告（分享 / 打印 / URL Scheme）

> 角色：Testing / Acceptance（独立于 Coding）
> 第 3 轮被测对象：commit **`95de200`**（分支 `feature/m1.6-b-share-print`，已 merge main，含文档目录重构）
> 第 2 轮被测对象：commit `69fcb27`（历史，见 §0-H2）
> 第 1 轮被测对象：commit `3473e2b`（历史，见 §0-H）
> 验收依据：`docs/SPRINT_M16.md` §4.3A（分享 IMP-11）、§4.3B（打印 IMP-05/06）、§4.3C（URL Scheme）、`docs/REQUIREMENTS_V1.md`、`docs/UIUX_SIMILARITY_RUBRIC.md`
> 第 1 轮结论：**REJECT（打回）**
> 第 2 轮结论：**REJECT（打回）**
> **第 3 轮结论：PASS（允许合并）**（P1 已闭环；仅余 P2，详见 §0）
> 测试：指定 10 个类 **125 tests / 0 failures**；`LocalizationAcceptanceTests` 5/5
> 全量：按指示未跑（本机 1000+ 条会卡死；只跑指定类）

---

## 0. 第 3 轮复测（commit `95de200`）

### 0.1 测试结果

```bash
killall -9 usernoted 2>/dev/null || true
pkill -9 -f "Veyra.app/Contents/MacOS/Veyra"
cd /Users/zhc/Desktop/Veyra-worktrees/share-print
make generate
xcodebuild -project Veyra.xcodeproj -scheme Veyra \
  -configuration Debug -derivedDataPath .build/DerivedDataSP \
  -only-testing:VeyraTests/URLSchemeParsingTests \
  -only-testing:VeyraTests/URLSchemeRoutingTests \
  -only-testing:VeyraTests/ShareServiceTests \
  -only-testing:VeyraTests/TaskListPrintTests \
  -only-testing:VeyraTests/TaskListPrintLayoutTests \
  -only-testing:VeyraTests/PrintRoutingTests \
  -only-testing:VeyraTests/M16SharePrintLocalizationTests \
  -only-testing:VeyraTests/TaskDetailMenuModelTests \
  -only-testing:VeyraTests/LocalizationAcceptanceTests \
  -only-testing:VeyraTests/TaskDetailActionsTests test
```

| 类 | 用例数 | 失败 | 结果 |
|---|---:|---:|---|
| `URLSchemeParsingTests` | 27 | 0 | ✅ |
| `URLSchemeRoutingTests` | 10 | 0 | ✅ |
| `ShareServiceTests` | 23 | 0 | ✅ |
| `TaskListPrintTests` | 20 | 0 | ✅ |
| `TaskListPrintLayoutTests` | 5 | 0 | ✅ |
| `PrintRoutingTests` | 3 | 0 | ✅ |
| `M16SharePrintLocalizationTests` | 4 | 0 | ✅ |
| `TaskDetailMenuModelTests` | 9 | 0 | ✅ |
| `LocalizationAcceptanceTests` | 5 | 0 | ✅ |
| `TaskDetailActionsTests` | 19 | 0 | ✅ |
| **合计** | **125** | **0** | **TEST SUCCEEDED** |

`make generate`：退出码 0，`git status` 干净，幂等。10k 布局单测 `testTenThousandTasksLayOutOffTheMainActor` 实测 **0.879s**（Coding 声称 0.93s，吻合）。

### 0.2 N-01 打印路由：PASS

| 场景 | 结果 | 证据 |
|---|---|---|
| 点击行 / 列表获得焦点 → ⌘P 打印列表 | ✅ | `TaskListView.handleRowClick` 先设 `PrintRouting.shared.scope = .list`（`TaskListView.swift:346-348`）；`listFocused` 的 `onChange` 也在获得焦点时设回 `.list`（`TaskListView.swift:126-130`） |
| 点进详情标题 / 备注 / 子任务 → ⌘P 打印单任务 | ✅ | `TaskDetailView` 的 `titleFocused` / `notesFocused` / `subtaskFocused` 三个 `onChange` 在聚焦时调用 `claimPrintScope()`（`TaskDetailView.swift:59-67`）；`onAppear` 不再抢 scope |
| 任务被删除后回落列表 | ✅ | `PrintRouting.target` 用 `hasTask` 判断，任务不存在/已删除返回 `.list`（`TaskListPrintJob.swift:1137-1145`）；`printFromMenu` 的 `.task` 分支再 guard 一次，失败则 `showingListPrintOptions = true`（`VeyraApp.swift:49-57`）；`testTaskScopeFallsBackToTheListWhenTheTaskIsGone` 通过 |
| 菜单标题随上下文变化 | ✅（代码级） | `printTitle` 与 `printFromMenu` 共用 `printTarget`；`PrintRouting` 为 `@Observable` |

说明：本机 CUA / screencapture 仍不可用，无法做 AX/几何实机点击取证；以上为 SwiftUI `@FocusState`/行点击的代码级证据 + `PrintRoutingTests` 3/3。建议后续补一条 UI 测试（选中任务后点击列表背景，断言 `scope == .list`）。

### 0.3 N-02 10k 后台排版：PASS

| 项 | 结果 | 证据 |
|---|---|---|
| 后台排版，不碰 SwiftData | ✅ | `TaskListPrintJob.make` 在主线程把 `TaskItem` 复制成 `Sendable` 的 `TaskListPrintSource`（`TaskListPrintJob.swift:581-620`）；`TaskListPrintLayout.make` 只接收 `TaskListPrintSource`，在 `Task.detached` 中排版（`TaskListPrintJob.swift:551-575`） |
| 进度单调 | ✅ | `progress` 每块/每 50 个任务回调；`testProgressIsReportedWhileLayingOut` 断言 `pages` 不回退 |
| 可取消 | ✅ | `PrintLayoutModel.cancel()` 取消 `Task`；`job.layout` 用 `withTaskCancellationHandler` 转发到 detached；`TaskListPrintLayout.make` 每个任务前检查 `isCancelled`；`testCancelledLayoutProducesNothing` 通过 |
| 取消后不弹打印面板 | ✅ | `layout == nil` 时 `Continue…` 禁用；`printLayout()` 以 `guard let layout` 返回；`Cancel` 直接 dismiss |
| 10k 耗时 | ✅ | 单测 0.879s（<30s 断言；Coding 称 0.93s） |

**P2 测试缺口**：`TaskListPrintOptionSheet` 的 `job` 计算属性仍会在主线程调用 `TaskListPrintJob.make` 做 10k 快照；现有 10k 单测直接构造 `TaskListPrintSource`，没有覆盖「10k SwiftData → 快照 → sheet」的端到端耗时。建议补一条性能探针，但当前不构成功能阻塞。

### 0.4 N-05 URL：PASS

| 项 | 结果 | 证据 |
|---|---|---|
| `veyra://add/foo` 拒绝 | ✅ | `parse` 对 add host 校验 `path.isEmpty || path == "/"`，否则 `.unsupported`；`testAddRejectsUnknownPath` |
| `project` + `list` 按重复参数拒绝 | ✅ | `aliases` 把 `list` 归一为 `project`；`validatedQuery` 对 canonical 名查重；测试 `duplicateParameter("project")` |
| `title` + `name` 按重复参数拒绝 | ✅ | `aliases` 把 `name` 归一为 `title`；测试 `duplicateParameter("name")` |
| 单别名仍可用 | ✅ | `project` / `list` 单独出现均正常 |

### 0.5 N-06 标签 chip 自动换行：PASS（代码级）

- `TaskShareCard.meta` 从 `HStack` 改为 `FlowLayout(spacing: 6)`；每个 chip `.lineLimit(1)` + `.frame(maxWidth: 220)`。
- `FlowLayout` 按 `proposal.width`（卡片内 444pt）换行，5 个 chip（截止 + 优先级 + 3 标签 + `+N`）不会再横向溢出。
- **P2 测试缺口**：没有像素级「长标签不溢出」断言；现有 `testLongContentIsTruncatedNotGrown` 只断言卡片仍为 540×675，不能证明 chip 没被裁切。建议补一条 `ImageRenderer` 像素/布局测试。

### 0.6 N-03 / N-04 分享 sheet

| 项 | 结果 | 说明 |
|---|---|---|
| N-04「关闭后删除临时图片」文案 | **PASS** | 图片模式新增 `share.temp.note`：「关闭面板后会删除临时图片。」；`onDisappear` 调 `purgeTemporaryFiles()`；key en/zh 齐全 |
| N-03 分享 sheet 尺寸 | **未修复，P2** | 仍为 `frame(width: 480)`、无固定高度；图片模式 `675 × 0.44 = 297` 加 header/picker/note/actions 约 **482pt 高**，规格写 480×360。文本模式约 360pt。 |
| N-04 分享后自动关闭 | **未实现，P2** | `share()` 仍未调用 `dismiss()`；新增文案把「需要手动关闭」说清楚了，临时文件在关闭时清理。按 P2 记录 |

### 0.7 本地化门禁

`LocalizationAcceptanceTests` **5/5**；`M16SharePrintLocalizationTests` **4/4**。新增的 `share.temp.note`、`print.stop`、`print.layingOut.format` 均有 en/zh；但它们未加入 `M16SharePrintLocalizationTests.newKeys` 列表，属于测试覆盖缺口（P2），不是产品缺陷。

### 0.8 UI/UX 评分（第 3 轮）

| 面 | IA | 布局 | 流程 | 视觉 | 键盘 | 行为 | 双语 | 空态 | 加权 | 阈值 | 判定 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|
| 分享 sheet | 4.5 | 4.0 | 4.5 | 4.5 | 3.5 | 4.0 | 5.0 | 4.5 | **86.5%** | ≥80% | ✅ |
| 分享卡片 | 4.5 | 4.5 | 4.5 | 4.5 | 4.0 | 4.5 | 5.0 | 4.5 | **92.0%** | ≥80% | ✅ |
| 打印选项 sheet | 4.5 | 4.0 | 4.5 | 4.5 | 3.5 | 4.0 | 5.0 | 4.5 | **88.5%** | ≥80% | ✅ |
| 打印输出 | 4.5 | 4.5 | 4.5 | 4.5 | 4.0 | 3.5 | 5.0 | 4.5 | **88.0%** | ≥80% | ✅ |
| URL Scheme | 4.5 | 4.5 | 4.5 | 4.5 | 4.0 | 4.5 | 5.0 | 4.5 | **90.5%** | ≥80% | ✅ |
| 菜单集成 | 5.0 | 5.0 | 5.0 | 5.0 | 4.0 | 5.0 | 5.0 | 5.0 | **98.0%** | ≥80% | ✅ |
| **整体** | — | — | — | — | — | — | — | — | **90.6%** | ≥80% | ✅ |

无 <60% 维度；全部次级面 ≥80%。

### 0.9 第 3 轮结论

**PASS（允许合并）。**

- 指定 10 个类 **125 / 0**；全局本地化门禁 5/5。
- N-01 打印路由、N-02 10k 后台排版、N-05 URL 重复/路径、N-06 chip 换行均通过。
- N-03/N-04 仅余 P2：图片模式 sheet 约 482pt 高（规格 480×360）；分享后不自动关闭，但已用文案说明「关闭面板后删除临时图片」。
- UI/UX **90.6%**，全部次级面 ≥80%，无 <60% 维度。

**P2 backlog（不阻塞合并）**：

1. 图片模式分享 sheet 高度约 482 vs 规格 360；建议 PM 确认接受 480×480 或缩小缩略图。
2. 分享后 sheet 不自动关闭；建议用 `NSSharingServicePicker.delegate` 的 `didEnd` 关闭。
3. `TaskListPrintOptionSheet` 的 10k 快照端到端耗时未单独基准；补性能探针。
4. `FlowLayout` 长标签不溢出缺像素级断言；补 `ImageRenderer` 测试。
5. `M16SharePrintLocalizationTests.newKeys` 未加入 `share.temp.note` / `print.stop` / `print.layingOut.format`。
6. 打印路由缺真实 AX/几何点击测试；当前为代码级 + `PrintRoutingTests`。

---

## 0-H2. 第 2 轮复测（历史，commit `69fcb27`）


### 0.1 测试结果

```bash
killall -9 usernoted 2>/dev/null || true
pkill -9 -f "Veyra.app/Contents/MacOS/Veyra"
cd /Users/zhc/Desktop/Veyra-worktrees/share-print
make generate
xcodebuild -project Veyra.xcodeproj -scheme Veyra \
  -configuration Debug -derivedDataPath .build/DerivedDataSP \
  -only-testing:VeyraTests/URLSchemeParsingTests \
  -only-testing:VeyraTests/URLSchemeRoutingTests \
  -only-testing:VeyraTests/ShareServiceTests \
  -only-testing:VeyraTests/TaskListPrintTests \
  -only-testing:VeyraTests/M16SharePrintLocalizationTests \
  -only-testing:VeyraTests/TaskDetailMenuModelTests \
  -only-testing:VeyraTests/LocalizationAcceptanceTests \
  -only-testing:VeyraTests/TaskDetailActionsTests test
```

| 类 | 用例数 | 失败 | 结果 |
|---|---:|---:|---|
| `URLSchemeParsingTests` | 25 | 0 | ✅ |
| `URLSchemeRoutingTests` | 10 | 0 | ✅ |
| `ShareServiceTests` | 23 | 0 | ✅ |
| `TaskListPrintTests` | 20 | 0 | ✅ |
| `M16SharePrintLocalizationTests` | 4 | 0 | ✅ |
| `TaskDetailMenuModelTests` | 9 | 0 | ✅ |
| `LocalizationAcceptanceTests` | 5 | 0 | ✅ |
| `TaskDetailActionsTests` | 19 | 0 | ✅ |
| **合计** | **115** | **0** | **TEST SUCCEEDED** |

`make generate`：退出码 0；`Veyra/Info.plist` 已包含 `CFBundleTypeRole = Viewer`；构建产物 `plutil -p` 确认 `CFBundleURLTypes` 仍注册 `veyra`。

### 0.2 第 1 轮 12 项逐条复核

| # | 第 1 轮问题 | 第 2 轮结果 | 证据 |
|---|---|---|---|
| 1 | 分享文本缺「清单」行，顺序应为 清单→截止→优先级→标签 | **PASS** | `TaskTextExporter.metadata`（`AppModel+TaskActions.swift:286-322`）按 清单→截止→优先级→标签 输出；`testMarkdownListsListDuePriorityAndTagsInThatOrder`、`testPlainTextHasNoMarkdownSyntax` 通过 |
| 2 | 分享 sheet 预览始终是图片，无文本预览 | **PASS** | `TaskShareSheet` 用 `TaskShareKind` 分段（文本/图片）；文本模式 `textPreview` 为等宽 `ScrollView`，高 140、`textSelection(.enabled)`（`TaskShareView.swift:377-394`）；图片模式 `imagePreview` |
| 3 | 「包含本地链接」缺失 | **PASS** | `@State includeLink = false`；文本模式 checkbox；`TaskShareService.text(includeLink:)` 在末尾追加空行 + `veyra://task/<uuid>`；未落库任务禁用；`testLocalLinkIsAppendedOnlyWhenAsked`、`testLocalLinkIsSkippedForAnUnsavedTask` 通过 |
| 4 | 卡片 540×675 / 1080×1350@2x、40pt/2 行、20pt/6 行、6 子任务、3 标签+N、页脚、深色、超长截断 | **PASS** | `TaskShareMetrics` 540×675/24/48；`TaskShareCard` 标题 40pt/2 行、备注 20pt/6 行、子任务 `prefix(6)`、标签 `prefix(3)` + `+N`、页脚 `Veyra`/`本地数据`、`colorScheme` 深色、`lineLimit` + 固定 frame 截断；`testCardIsAlways540x675`、`testLongContentIsTruncatedNotGrown`、`testPNGIs1080x1350At2x`、`testDarkCardUsesTheDarkPalette`、`testCornersAreTransparent` 通过 |
| 5 | 临时文件 sheet 关闭即清理 | **PASS** | `TaskShareSheet.onDisappear` 调 `TaskShareService.purgeTemporaryFiles()`；`temporaryFile` 写入 `Veyra-Share/<uuid>/`；`testTemporaryFileLivesUnderVeyraShareAndCanBePurged`、`testTwoSharesOfTheSameTaskDoNotCollide` 通过 |
| 6 | 打印页脚 左日期 / 中页码 / 右「本地数据」 | **PASS** | `TaskListPrintView.drawFooter`（`TaskListPrintJob.swift:616-638`）左 `printDateText`、中 `pageNumberText`、右 `print.header.local`；`testFooterPrintsTheDateThePageNumberAndLocalData` 通过 |
| 7 | 打印选项：范围、包含已完成、包含子任务、纸张、方向、页数估算、>200 页二次确认 | **PASS（10k 后台渲染除外）** | `TaskListPrintOptionSheet`（`TaskListPrintJob.swift:678-855`）含范围、两个 checkbox、A4/Letter、纵向/横向、页数估算、>200 页 `confirmationDialog`；10k 后台渲染/进度/取消未实现，见 §0.4 |
| 8 | 打印块级分页 + 续页重复标题 | **PASS** | `TaskListPrintJob.paginate` 按 block 分页；块高于一页时按段落拆分并在续页重复标题（`TaskListPrintJob.swift:383-435`）；`testBlocksNeverStraddleAPage`、`testContinuationPageRepeatsTheTaskTitle`、`testPaginationCoversEveryParagraph` 通过 |
| 9 | `文件 → 打印…` 按上下文路由（详情 vs 列表） | **FAIL（P1）** | `PrintRouting.scope` 只在 `TaskListView.onAppear` 设 `.list`、`TaskDetailView.onAppear` 设 `.task`；选中任意行会让 detail 出现并把 scope 设为 `.task`，`TaskListView` 的 `listFocused` 没有 `onChange` 去改回 `.list`（`TaskListView.swift:126-129, 198-200`；`TaskDetailView.swift:48-56`）。结果是：只要选中了任务，即使焦点在列表，⌘P 仍打印该任务，而不是当前清单/过滤器 |
| 10 | URL：`project` 与 `list`、`allDay`、非法 due/priority/allDay 拒绝、重复参数拒绝、8KB/20 参数/NUL/长度上限、project 不存在落收件箱 + warning | **PASS** | `VeyraURLScheme`（`URLSchemeService.swift`）支持 `project`/`list` 双别名、`allDay`、`invalidDue`/`invalidAllDay`/`invalidPriority`、`duplicateParameter`、8KB/20 参数、NUL/C0、title/notes/list/tags 长度上限；`applyListResolution` 落收件箱并追加 warning；`testInvalidDueIsRejected`、`testInvalidPriorityIsRejected`、`testDuplicateParametersAreRejected`、`testOverlongURLIsRejected`、`testTooManyParametersAreRejected`、`testNULAndControlCharactersAreRejected`、`testUnknownProjectFallsBackToInboxWithAWarning` 通过 |
| 11 | `Info.plist` 的 `CFBundleTypeRole` 改为 `Viewer`，scheme 仍注册 | **PASS** | `project.yml:42`、`Veyra/Info.plist:24-25` 均为 `Viewer`；构建产物 `plutil -p` 确认 `CFBundleURLSchemes=[veyra]` |
| 12 | `LocalizationAcceptanceTests` 5/5 | **PASS** | 5/5 通过；`allowed` 已含 `share.menu.text.markdown` 及 M1.6-B1 的 4 个 key |

### 0.3 评分（第 2 轮）

权重：IA 15%、布局 15%、流程 20%、视觉 15%、键盘 10%、行为 10%、双语 10%、空态 5%。

| 面 | IA | 布局 | 流程 | 视觉 | 键盘 | 行为 | 双语 | 空态 | 加权 | 阈值 | 判定 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|
| 分享 sheet | 4.5 | 4.0 | 4.5 | 4.5 | 3.5 | 4.0 | 5.0 | 4.5 | **86.5%** | ≥80% | ✅ |
| 分享卡片 | 4.5 | 4.5 | 4.5 | 4.5 | 4.0 | 4.5 | 5.0 | 4.5 | **92.0%** | ≥80% | ✅ |
| 打印选项 sheet | 4.5 | 4.0 | 4.0 | 4.5 | 3.5 | 3.0 | 5.0 | 4.5 | **82.5%** | ≥80% | ✅ |
| 打印输出 | 4.5 | 4.5 | 4.5 | 4.5 | 4.0 | 3.5 | 5.0 | 4.5 | **88.0%** | ≥80% | ✅ |
| URL Scheme | 4.5 | 4.0 | 4.5 | 4.0 | 4.0 | 4.0 | 5.0 | 4.5 | **86.0%** | ≥80% | ✅ |
| 菜单集成 | 5.0 | 5.0 | 5.0 | 5.0 | 4.0 | 5.0 | 5.0 | 5.0 | **98.0%** | ≥80% | ✅ |
| **整体** | — | — | — | — | — | — | — | — | **89.0%** | ≥80% | ✅ |

UI/UX 相似度已达标；但功能 AC 仍有 P1 未闭环，因此整体仍为 REJECT。

### 0.4 三个遗留的判定

| 遗留 | 判定 | 说明 |
|---|---|---|
| `⌘⇧S` 打开分享与 `sidebar.toggleList` 冲突（未实现） | **可接受（P2，需 PM 决策）** | 规格写 `⌘⇧S`，但该快捷键已被「收起/展开清单侧栏」占用；两者不能并存。建议 PM 二选一：给分享换快捷键（如 `⌥⌘S`）或更新规格。当前分享仍可从详情菜单/工具栏/右键进入，不阻塞主流程 |
| 10k 后台渲染 + 进度 + 取消未实现 | **不可接受（P1，AC-PR-08）** | `TaskListPrintOptionSheet` 的 `job` 是计算属性，`pageCount()` 会同步执行 `TaskListPrintJob.make` + `pages()`；10k 任务时会在主线程做全部 TextKit 排版，且 sheet 的 scope/count/estimate/button 会多次触发。没有 `Task.detached`、`ProgressView`、取消按钮。规格明确要求「10k 任务后台渲染 + 进度 + 取消」，当前不满足 |
| 分享后 sheet 不自动关闭（临时文件时序） | **可接受（P2）** | 规格「分享完成或取消 → 关闭 sheet」未实现；但临时文件在 sheet 关闭时清理，且不丢数据。建议后续用 `NSSharingServicePicker.delegate` 的 `didEnd` 回调关闭 sheet；当前作为 P2 记录 |

### 0.5 新发现的剩余问题

| # | 问题 | 级别 | 证据 |
|---|---|---|---|
| N-01 | **`文件 → 打印…` 上下文路由未真正修复**：选中任务后 `PrintRouting.scope` 永远是 `.task`，列表焦点不会改回 `.list`；⌘P 打印单任务而非当前清单 | **P1** | `TaskListView.swift:126-129` 只有 `onAppear`；`TaskDetailView.swift:48-56` 每次 detail 出现设 `.task`；`TaskListView` 的 `listFocused` 没有 `onChange` |
| N-02 | 10k 后台渲染/进度/取消缺失（同遗留 #2） | **P1** | `TaskListPrintJob.swift:678-720`、`795-855`；无 `Task.detached`/`ProgressView`/cancel |
| N-03 | 分享 sheet 图片模式高度约 460，规格写 480×360；文本模式约 360 | P2 | `TaskShareView.swift:343` 宽 480；`imagePreview` 高 `675 × 0.44 = 297`，加 header/picker/actions 约 460 |
| N-04 | 分享 sheet 分享后不自动关闭（同遗留 #3） | P2 | `TaskShareSheet.share()` 未调用 `dismiss()` |
| N-05 | `veyra://add/foo?title=x` 未知 path 仍被接受；`project` 与 `list` 同时出现、`title` 与 `name` 同时出现时后者覆盖，不报重复 | P2 | `URLSchemeService.parseAdd` 不校验 path；别名共用 switch，最后一个生效 |
| N-06 | `TaskShareCard` 的标签 chip 是单行 `HStack`，长标签可能横向溢出（未实测） | P2 | `TaskShareView.swift:208-224`；无换行/截断容器 |

### 0.6 第 2 轮结论

**REJECT（打回）。**

- 115/0，12 项中 11 项通过；UI/UX 相似度 89.0%（全部次级面 ≥80%，无 <60% 维度）。
- 但 **AC-PR-04（上下文打印范围）仍未闭环**：选中任务后 ⌘P 永远打印单任务，列表焦点无法回到 `.list`；这是 P1，按「任一 Major → REJECT」必须打回。
- **AC-PR-08（10k 后台渲染 + 进度 + 取消）** 未实现，P1；如 PM 决定降级为 P2，需要在 sprint 文档中明确记录并签字。
- 三个遗留：`⌘⇧S` 冲突可接受（P2，PM 决策）；分享后不自动关闭可接受（P2）；10k 后台不可接受（P1）。

**第 3 轮准入条件**：

1. 修复 `PrintRouting`：在列表获得焦点/点击行时把 scope 设回 `.list`，detail 获得焦点时设 `.task`；补一个「选中任务后焦点在列表时 ⌘P 打印列表」的断言。
2. 10k 后台渲染 + 进度 + 取消，或由 PM 明确降级并记录。
3. 处理 N-03…N-06 或明确列入 P2 backlog。
4. 指定 8 个类 ≥115/0；全局本地化门禁 5/5。
5. UI/UX 次级面 ≥80%，任一维度 ≥60%。

---

## 0-H. 第 1 轮结论摘要（历史，commit `3473e2b`）

> 以下为第 1 轮历史记录，保留供追溯；第 2 轮结论以 §0 为准。


本轮**不能合并**。原因不是单一文案问题，而是被测实现与 B2 规格 `§4.3A/B/C` 存在成体系的缺口：

1. **全局本地化门禁红**：`LocalizationAcceptanceTests.testChineseTableHasNoUntranslatedEnglishValues` 失败，`share.menu.text.markdown` 未加入 `allowed`（专有名词，zh/en 同为 “Markdown”）。这是 M1.6-B1 第 1 轮同款问题。
2. **分享文本格式缺「清单」行**：`TaskTextExporter.metadata` 只输出 截止 / 标签 / 优先级，没有 §4.3A.2 规定的 `清单: <项目名>`，AC-SH-03（P0）不成立。
3. **分享 sheet 预览始终是图片**：`TaskShareSheet.preview` 无论当前格式是 Markdown 还是纯文本，渲染的都是 `TaskShareCard`，没有文本预览，AC-SH-02（P0）不成立。
4. **「包含本地链接」完全缺失**：全仓无 `includeLink` / `本地链接` 实现，AC-SH-04（P1，用户本轮明确重点）不成立。
5. **打印页脚不完整**：只有居中页码，缺 §4.3B.3 规定的左「打印日期」、右「本地数据」，AC-PR-06（P0）不成立。
6. **打印选项缺一半**：只有「打印内容」分段，缺范围、包含已完成、包含子任务、纸张、方向、页数估算/10k 确认，AC-PR-04/05/08 不成立。
7. **URL 契约不完整**：`veyra://add` 只认 `list`，不认规格里的 `project`；不认 `allDay`；非法 `due` / `priority` 被静默忽略并仍创建任务，违反「非法 → 拒绝、不建半条数据」。
8. **流程问题（Major）**：本分支基线 `da8ef57` 早于 B2 规格 commit `35520cd`，分支内 `docs/SPRINT_M16.md` **没有** §4.3A/B/C；实现明显是按更早/更松的 brief 开发的。合并前必须先 rebase/merge main，把规格纳入分支，再逐 AC 补齐。

此外，分享卡片的深色模式、固定 540×675、标题/备注/标签/子任务截断、页脚「本地数据」、临时文件清理等也未达到 §4.3A 规格；打印的分页只做到「不跨行」，未做到「不跨块 / 续页重复标题」。

**复测门槛**：上述 Major 全部修复、全局本地化门禁转绿、指定子集 ≥69/0，并补齐针对缺失 AC 的断言后，再进入第 2 轮。

---

## 1. 环境与命令

| 项 | 值 |
|---|---|
| 工作目录 | `/Users/zhc/Desktop/Veyra-worktrees/share-print` |
| 分支 / commit | `feature/m1.6-b-share-print` / `3473e2b` |
| Xcode / macOS | 系统 Xcode，macOS 26.x（本机） |
| DerivedData | `.build/DerivedDataSP` |
| 构建配置 | Debug |
| TickTick | `/Applications/TickTick.app`（8.2.50），只读对比 |
| 截图 / CUA | 本机 `screencapture` 与 CUA 不可用（历史轮次已确认），本轮以代码审计 + 单测 + `plutil` 取证 |

构建与测试命令（一次只跑一个，先清理）：

```bash
killall -9 usernoted 2>/dev/null || true
pkill -9 -f "Veyra.app/Contents/MacOS/Veyra" 2>/dev/null || true

cd /Users/zhc/Desktop/Veyra-worktrees/share-print
make generate
xcodebuild -project Veyra.xcodeproj -scheme Veyra \
  -configuration Debug -derivedDataPath .build/DerivedDataSP \
  -only-testing:VeyraTests/URLSchemeParsingTests \
  -only-testing:VeyraTests/URLSchemeRoutingTests \
  -only-testing:VeyraTests/ShareServiceTests \
  -only-testing:VeyraTests/TaskListPrintTests \
  -only-testing:VeyraTests/M16SharePrintLocalizationTests \
  -only-testing:VeyraTests/TaskDetailMenuModelTests \
  -only-testing:VeyraTests/LocalizationAcceptanceTests test
```

`make generate` 结果：退出码 0，`Veyra/Info.plist` 的 MD5 前后一致（`de83593137977f0891ef5b24d7624e50`），`git status` 无新增变更，幂等。

---

## 2. 测试结果

### 2.1 汇总

| 类 | 用例数 | 失败 | 结果 |
|---|---:|---:|---|
| `URLSchemeParsingTests` | 14 | 0 | ✅ |
| `URLSchemeRoutingTests` | 6 | 0 | ✅ |
| `ShareServiceTests` | 17 | 0 | ✅ |
| `TaskListPrintTests` | 14 | 0 | ✅ |
| `M16SharePrintLocalizationTests` | 4 | 0 | ✅ |
| `TaskDetailMenuModelTests` | 9 | 0 | ✅ |
| `LocalizationAcceptanceTests` | 5 | **1** | ❌ |
| **合计** | **69** | **1** | **TEST FAILED** |

失败用例：

```
-[VeyraTests.LocalizationAcceptanceTests testChineseTableHasNoUntranslatedEnglishValues]
XCTAssertTrue failed - zh-Hans still shows English for: ["share.menu.text.markdown"]
```

### 2.2 判定

- `M16SharePrintLocalizationTests` 4/4 通过，只证明「已新增的 key」双语齐全；它**没有**覆盖规格要求但尚未实现的 key（如 `share.includeLink`、`print.includeCompleted`、`print.includeChecklist`、`print.paper`、`print.orientation` 等），因此不能用来证明 §4.3A/B 的文案完整性。
- `ShareServiceTests` 17/17 通过，但其中 `testImageGrowsInsteadOfClippingLongContent` 明确断言「长内容增高」，与 §4.3A「固定 540×675、超长截断」相反；测试通过恰恰说明实现与规格相反。
- `TaskListPrintTests` 14/14 通过，但只覆盖「行级分页不跨行」，没有覆盖「块级不跨页 / 续页重复标题」。
- `URLSchemeParsingTests` 14/14 通过，但没有覆盖 `project` / `allDay` / 非法 `due` / 非法 `priority` / 重复参数 / 超长 URL / NUL 控制字符。

---

## 3. 逐 AC 验收

### 3.1 §4.3A 分享任务（IMP-11）

| AC | 要求 | 判定 | 证据 / 缺口 |
|---|---|---|---|
| AC-SH-01 | 详情 `…` 与列表右键均有「分享…」，位置/图标/禁用态正确 | **部分通过** | 详情菜单顺序 `copyLink → share → manageTemplates` ✅；右键菜单有 `Share…` 子菜单（`square.and.arrow.up`）✅；但右键是子菜单而非打开分享 sheet（规格「同上」）；垃圾桶/未落库禁用 ✅ |
| AC-SH-02 | 分享 sheet 可切换文本/图片；预览正确 | **FAIL（P0）** | 实际是「格式」分段（Markdown/纯文本）+ 两个按钮「分享文本…」「分享图片…」；`preview` 始终渲染 `TaskShareCard`（`TaskShareView.swift:269-286`），选 Markdown 时仍显示图片预览；无文本预览；sheet 宽 540（规格 480×360） |
| AC-SH-03 | 文本格式与 §4.3A.2 一致；空字段省略；日期/标签/子任务正确 | **FAIL（P0）** | `TaskTextExporter.metadata`（`AppModel+TaskActions.swift:252-272`）只有 截止/标签/优先级，**没有 `清单:` 行**；其余（空字段省略、日期、`#标签`、`- [ ]`/`- [x]`、sortOrder）基本正确 |
| AC-SH-04 | 「包含本地链接」开启时追加 `veyra://task/<uuid>`；关闭时不追加 | **FAIL（P1）** | 全仓无 `includeLink` / `本地链接`；`TaskShareSheet` 无 checkbox；`TaskShareService.text` 无追加逻辑 |
| AC-SH-05 | 图片输出 1080×1350 PNG；内容/字号/内边距/圆角符合规格 | **FAIL（P0）** | 短任务 540×675pt / 1080×1350px ✅；但标题 28pt/4 行（规格 40pt/2 行）、备注 12.5pt/5 行（规格 20pt/6 行）、子任务 8 条（规格 6 条）、标签不截断（规格 3 + `+N`）、无页脚、无清单名、圆角 20pt/内边距 36pt（规格 24/48）；长内容增高而非截断（`TaskShareView.swift:50`，测试 `testImageGrowsInsteadOfClippingLongContent` 明确断言） |
| AC-SH-06 | 图片深色模式可读；浅色/深色分别有快照 | **FAIL（P1）** | `TaskShareCard` 使用固定浅色（`TaskShareView.swift:27-31`），注释明确「must look the same whether rendered from a dark or a light window」；无 `colorScheme`、无深色快照 |
| AC-SH-07 | 长标题/备注/标签/子任务按规格截断；不溢出 | **FAIL（P1）** | 标题 4 行、备注 5 行、子任务 8 条、标签全量；与规格 2/6/6/3 不符；长内容改为增高，不是截断 |
| AC-SH-08 | 分享面板 items 正确（文本 String / 图片 URL）；取消无报错 | **通过** | `TaskShareService.picker`：文本 `[String]`，图片临时 `URL` ✅；取消由系统面板处理，无崩溃 |
| AC-SH-09 | 临时图片在 sheet 关闭后删除；渲染失败可回退文本 | **FAIL（P1）** | `temporaryFile` 写入 `tmp/veyra-share/<title>.png`，**没有任何清理代码**；渲染失败会显示错误并保留文本按钮 ✅；临时目录不可写时错误文案是「当前无法使用分享」，不是规格的「无法创建临时图片文件」 |
| AC-SH-10 | 全部 key en/zh；VoiceOver label 完整 | **FAIL（P1）** | 已实现 key 双语齐全；`share.task` / `share.text` / `share.image` / `share.image.error` / `share.moreChecklist` 等以不同命名存在；**`share.includeLink`、`share.moreTags`、`share.footer.local`、`share.taskMissing`、`share.preview`（文本预览）无对应实现**；VoiceOver label 对已有控件基本完整 |

### 3.2 §4.3B 打印任务列表（IMP-05/06）

| AC | 要求 | 判定 | 证据 / 缺口 |
|---|---|---|---|
| AC-PR-01 | `文件 → 打印…` / 工具栏 / 详情三个入口可用 | **部分通过** | `CommandGroup(replacing: .printItem)` 单一命令 ✅；列表工具栏 `打印任务列表…` ✅；详情 `打印…` ✅；但 `文件 → 打印…` 按 `model.selectedTask` 决定打印任务还是列表（`VeyraApp.swift:48-54`），不是规格的「列表聚焦/详情聚焦」 |
| AC-PR-02 | 仅标题模式输出 checkbox + 标题 + 截止 + 优先级 | **通过** | `appendTask` 的 `titlesOnly` 分支输出 `☑/☐ + 标题`；`metaLine` 含截止/优先级 ✅ |
| AC-PR-03 | 标题+内容模式输出元数据 + 备注 + 子任务 | **部分通过** | 输出元数据/备注/子任务 ✅；但备注无 8 行截断、子任务无 10 条上限（`TaskListPrintJob.swift:105-135`） |
| AC-PR-04 | 范围（清单/过滤器/搜索/当前任务）正确 | **部分通过（P0 项未达）** | `TaskListPrintJob.make` 用 `filteredTasks`，范围基本正确 ✅；但打印选项 sheet **不显示范围**；`文件 → 打印…` 用选中任务而非焦点，列表聚焦时可能误打单任务 |
| AC-PR-05 | 「包含已完成」「包含子任务」开关生效 | **FAIL（P1）** | `TaskListPrintOptionSheet` 只有「打印内容」分段（`TaskListPrintJob.swift:442-511`），没有两个开关；包含已完成完全跟随当前 `showCompleted`，用户无法在打印时单独控制 |
| AC-PR-06 | 页眉（清单名/Veyra）、页脚（日期/页码/本地数据）正确 | **FAIL（P0）** | 页眉左清单名、右 `Veyra`、9pt、0.5pt 分隔线 ✅；页脚**只有居中页码**（`TaskListPrintJob.swift:390-400`），缺左「打印日期」、右「本地数据」 |
| AC-PR-07 | 分页不跨行/不跨块；续页重复标题；页码连续 | **FAIL（P0）** | `TaskPrintPaginator`（`AppModel+TaskActions.swift:405-444`）按 TextKit glyph range 分页，**只保证不跨行**；不保证任务块不跨页，也没有续页重复标题；页码连续 ✅ |
| AC-PR-08 | 空范围禁用；10k 任务后台渲染 + >200 页确认 | **FAIL（P1）** | `make` 返回 `nil` 时 `printList()` 静默返回；按钮无 disabled/提示；无页数估算、无 10k 后台渲染、无 >200 页二次确认 |
| AC-PR-09 | 打印取消/无打印机不崩溃、不修改数据 | **通过（未实测打印机）** | 只读 `NSPrintInfo`/`NSPrintPanel`，不写数据；取消由系统处理；无打印机场景未实测 |
| AC-PR-10 | 全部 key en/zh；VoiceOver label 完整 | **FAIL（P1）** | 已实现 key 双语齐全；`print.title` / `print.mode.titleOnly` / `print.mode.titleAndContent` / `print.continue` / `print.page` / `print.empty` 等以不同命名存在；**`print.includeCompleted`、`print.includeChecklist`、`print.paper`、`print.orientation`、`print.portrait`、`print.landscape`、`print.pageEstimate`、`print.tooMany`、`print.header.local` 无对应实现** |

### 3.3 §4.3C URL Scheme

| AC | 要求 | 判定 | 证据 / 缺口 |
|---|---|---|---|
| AC-URL-01 | `veyra://add` 创建任务；title 必填；notes/due/priority/project/tags/allDay 正确映射 | **FAIL（P0）** | `title` 必填 ✅；`notes/due/priority/tags/list` 映射 ✅；但只认 `list`，不认规格的 `project`（`REQUIREMENTS_V1.md` 写的是 `list`，两份文档冲突，建议双别名）；`allDay` 参数未实现；非法 `due`/`priority` 静默忽略并仍创建任务 |
| AC-URL-02 | 百分号编码/中文/emoji/空格/`+` 解码正确；非法 `%` 拒绝 | **通过** | `URLComponents` 解码；`testAddDecodesReservedAndNonLatinCharacters` 覆盖中文/emoji/空格/`+`；非法 `%` 由 `URLComponents` 失败转 `.unsupported` |
| AC-URL-03 | 重复参数/超长 URL/超多参数拒绝；不创建半条数据 | **FAIL（P1）** | 重复参数 **first wins**（`parseAdd` 循环 `where query[item.name] == nil`），规格要求拒绝；无 8KB 上限、无 20 参数上限、无 NUL/控制字符拒绝；非法 `due`/`priority` 仍创建任务（半条数据） |
| AC-URL-04 | `veyra://task/<uuid>` 打开任务；运行中前置窗口/选中/详情 | **部分通过** | `openTask` 选中任务、必要时切 `.all` 并打开 `showCompleted` ✅；但未显式前置窗口（`NSApp.activate`），依赖 SwiftUI |
| AC-URL-05 | 冷启动 URL 在 store 就绪后执行；不丢失 | **未验证（P1）** | `QuickAddPrefill` 是静态邮箱，`QuickAddView.onAppear` 消费，理论上可跨冷启动；但没有显式「store 未就绪排队」代码，也没有冷启动测试 |
| AC-URL-06 | 任务不存在/UUID 非法/未知 path 提示明确；不崩溃 | **通过** | `url.task.notFound`、`url.error.invalidTaskID`、`url.error.unsupported` 均有双语文案；`testMissingTaskShowsABilingualError` 等覆盖 |
| AC-URL-07 | `project` 不存在落收件箱 + warning；`tags` 缺失自动创建 | **FAIL（P1）** | 不存在时 `projectID = nil`（收件箱）✅；但**没有 warning**；tags 是字符串数组，保存即存在，基本满足「自动创建」 |
| AC-URL-08 | `CFBundleURLTypes` 注册 `veyra`；系统可识别 | **通过（Minor）** | `plutil -p` 构建产物确认 `CFBundleURLName=com.veyra.app`、`CFBundleURLSchemes=[veyra]` ✅；但 `CFBundleTypeRole` 是 `Editor`，规格写 `Viewer`（不影响注册） |
| AC-URL-09 | 日志不含 title/notes；不发起网络请求；不执行任意 URL | **通过（代码审计）** | 无网络调用、无 shell；无 title/notes 日志 |
| AC-URL-10 | 全部错误文案 en/zh；VoiceOver 可读 | **通过** | 5 个 `url.error.*` + `url.task.notFound` 双语齐全 |

### 3.4 工程与菜单

| 项 | 判定 | 证据 |
|---|---|---|
| `Info.plist` 由 xcodegen `info:` 生成 | ✅ | `project.yml:31-44`；`Veyra/Info.plist` 已跟踪；`make generate` 幂等 |
| `CFBundleURLTypes` 进入构建产物 | ✅ | `.build/DerivedDataSP/.../Veyra.app/Contents/Info.plist` 的 `plutil -p` 输出 |
| `文件 → 打印…` 单一命令 | ✅ | `CommandGroup(replacing: .printItem)`，未保留 stock item |
| `…` 菜单「分享…」在「复制链接」之后 | ✅ | `TaskDetailMenuModel` 顺序：`copyLink → share → manageTemplates → moveTo → exportAsText → print → delete` |
| `⌘⇧S` 打开分享 | ❌（Minor） | 未实现；且 `⌘⇧S` 已被「收起/展开清单侧栏」占用，规格本身冲突，需 PM 决定 |
| 列表右键「分享…」 | ⚠️（Minor） | 是 `Share…` 子菜单（Markdown/纯文本/图片），不是打开分享 sheet |

---

## 4. 缺陷清单（含复现）

### 4.1 Blocker

无（未发现数据损坏、崩溃、静默丢数据）。但以下 Major 足以打回。

### 4.2 Major

#### M-01 全局本地化门禁红（P1）

- **现象**：`LocalizationAcceptanceTests.testChineseTableHasNoUntranslatedEnglishValues` 失败：`zh-Hans still shows English for: ["share.menu.text.markdown"]`。
- **复现**：运行指定 7 个类；或直接跑 `LocalizationAcceptanceTests`。
- **原因**：`share.menu.text.markdown` 的 en/zh 都是 “Markdown”（专有名词），但 `VeyraTests/Acceptance/M12/LocalizationAcceptanceTests.swift` 的 `allowed` 只有 `app.name`、`settings.language.chinese`、`export.format.markdown`，没有这个 key。
- **修复**：把 `share.menu.text.markdown` 加入 `allowed`（与 M1.6-B1 的 4 个 key 同类处理），并加注释。
- **注意**：这只是门禁，不代表 §4.3A/B 的文案已完整；规格要求的多个 key 根本未实现。

#### M-02 分享文本缺「清单」行（P0，AC-SH-03）

- **现象**：`TaskShareService.text` / `TaskTextExporter.text` 输出只有 标题 → 截止 → 标签 → 优先级 → 备注 → 子任务，没有 `清单: <项目名>`。
- **复现**：对一个有项目、有截止、有标签、有子任务的任务点「分享… → 分享文本…」，查看文本；或直接断言 `TaskTextExporter.text(for:...)` 不含 `清单`。
- **代码**：`Veyra/Persistence/AppModel+TaskActions.swift:252-272` 的 `metadata(_:)` 只 append due/tags/priority。
- **修复**：在 `metadata` 中加入项目名（需要把 `AppModel`/项目名传入，或让 share sheet 预先解析 `task.projectID` → 项目名），并按规格顺序：标题 → 空行 → 清单/截止/优先级/标签 → 空行 → 备注 → 空行 → 子任务。

#### M-03 分享 sheet 预览始终是图片（P0，AC-SH-02）

- **现象**：`TaskShareSheet` 的 `preview` 永远渲染 `TaskShareCard`；把格式切到 Markdown/纯文本，预览仍是图片卡片，没有文本预览。
- **复现**：打开任务详情 `… → 分享…`，切换「格式」分段，观察预览。
- **代码**：`Veyra/Views/TaskShareView.swift:269-286`。
- **修复**：按规格做「文本/图片」分段；文本时显示等宽文本预览（最多 12 行、可滚动），图片时显示 240×300 缩略图；预览随选择变化。

#### M-04 「包含本地链接」缺失（P1，AC-SH-04；用户本轮明确重点）

- **现象**：分享 sheet 没有「包含本地链接」checkbox；文本分享永远不会追加 `veyra://task/<uuid>`。
- **复现**：打开分享 sheet，寻找 checkbox；或 grep `includeLink` / `本地链接`，无结果。
- **修复**：仅文本模式启用 checkbox，默认关；开启时在文本末尾追加空行 + `veyra://task/<uuid>`；关闭时不追加。

#### M-05 分享卡片固定浅色、无深色模式（P1，AC-SH-06）

- **现象**：`TaskShareCard` 用固定 `ink/muted/line/paper` 和浅色渐变，注释明确「must look the same whether rendered from a dark or a light window」；深色模式下仍是浅色卡片。
- **复现**：系统切深色，打开分享 sheet 或生成分享图。
- **代码**：`Veyra/Views/TaskShareView.swift:10-31`。
- **修复**：用 `@Environment(\.colorScheme)` 或显式 `appearance` 参数，分别渲染浅色 `#F7F7FA` / 深色 `#1C1C1E`；补浅/深两张快照测试。

#### M-06 分享卡片规格偏差（P0/P1，AC-SH-05/07）

| 项 | 规格 | 实际 | 严重度 |
|---|---|---|---|
| 逻辑尺寸 | 固定 540×675pt | 短内容 540×675；长内容 `minHeight` 增高（测试明确断言） | P1 |
| 标题 | 40pt semibold，最多 2 行，超出 `…` | 28pt bold，最多 4 行 | P1 |
| 备注 | 20pt，最多 6 行 | 12.5pt，最多 5 行 | P1 |
| 子任务 | 最多 6 条 + 「还有 N 项」 | 最多 8 条 + 「还有 N 项」 | P2 |
| 标签 | 最多 3 个 + `+N` | 全部标签，不截断 | P1 |
| 页脚 | 左 `Veyra`、右 `本地数据` | 无页脚 | P1 |
| 顶部 | 左 Veyra + 清单名；右 日期 | 只有 Veyra + 日期，无清单名 | P1 |
| 圆角/内边距 | 24pt / 48pt | 20pt / 36pt（外层渐变再 16pt） | P2 |
| 背景 | 浅 `#F7F7FA` / 深 `#1C1C1E` | 固定浅色渐变 + 白纸 | P1 |
| 透明圆角外区域 | 是 | 外层渐变填满，不透明 | P2 |
| 图片格式 | PNG，sRGB | PNG（`NSBitmapImageRep`，未显式设置色彩空间） | ⚠️ |

- **复现**：对长标题/长备注/多标签/多子任务任务生成分享图，对比 §4.3A.2 的表格。
- **修复**：按规格重做 `TaskShareCard` 的排版与截断；固定 540×675，超出用 `…`；补 2 行标题、6 行备注、6 条子任务、3 个标签的快照测试。

#### M-07 分享临时文件不清理（P1，AC-SH-09）

- **现象**：`TaskShareService.temporaryFile` 写入 `FileManager.default.temporaryDirectory/veyra-share/<title>.png`，全仓没有删除逻辑；sheet 关闭/分享取消后文件残留。
- **复现**：分享图片后检查 `$TMPDIR/veyra-share/`；多次分享同名任务会覆盖同名文件。
- **代码**：`Veyra/Services/ShareService.swift:153-168`。
- **修复**：按规格写到 `NSTemporaryDirectory()/Veyra-Share/<uuid>.png`；sheet 关闭/分享结束后删除；文件名用 `Veyra-Task-<shortTitle>.png` 或 UUID 避免冲突。

#### M-08 打印页脚不完整（P0，AC-PR-06）

- **现象**：`TaskListPrintView.drawFooter` 只画居中的 `第 X 页 / 共 Y 页`，没有左「打印日期」、右「本地数据」。
- **复现**：打印任意任务列表，查看页脚。
- **代码**：`Veyra/Views/TaskListPrintJob.swift:390-400`。
- **修复**：左 `date.formatted(...)`、中页码、右 `本地数据`；9pt secondary。

#### M-09 打印选项缺范围/开关/纸张/方向（P0/P1，AC-PR-04/05/08）

- **现象**：`TaskListPrintOptionSheet` 只有「打印内容」分段 + 取消/打印；没有范围只读显示、包含已完成、包含子任务、纸张 A4/Letter、方向纵向/横向、页数估算、10k 确认。
- **复现**：列表工具栏 `… → 打印任务列表…`，观察 sheet。
- **代码**：`Veyra/Views/TaskListPrintJob.swift:442-511`。
- **修复**：按 §4.3B.4 补齐；默认包含已完成关、包含子任务开（仅内容模式）；空范围禁用并提示；>200 页二次确认；10k 后台分页 + 进度 + 取消。

#### M-10 打印分页只做到行级（P0，AC-PR-07）

- **现象**：`TaskPrintPaginator` 用 TextKit 的 glyph range 分页，能保证不跨行，但不能保证「标题+内容块」不跨页，也没有续页重复标题。
- **复现**：构造一个任务块高度接近一页的内容，打印后检查第 2 页是否从块中间开始。
- **代码**：`Veyra/Persistence/AppModel+TaskActions.swift:405-444`。
- **修复**：按任务块计算分页；块高于一页时按段落拆分，并在续页重复任务标题；补「不跨块 / 续页标题」断言。

#### M-11 `文件 → 打印…` 按选中任务而非焦点（P1，AC-PR-01/04）

- **现象**：`printFromMenu()` 只要 `model.selectedTask != nil` 就打印单任务，即使用户焦点在列表上；规格要求「列表聚焦打印当前清单/过滤器，详情聚焦打印当前任务」。
- **复现**：选中一个任务，但焦点在列表，按 `⌘P`；实际打印单任务。
- **代码**：`Veyra/App/VeyraApp.swift:48-54`。
- **修复**：引入焦点/响应者判断，或让列表工具栏/详情菜单分别走各自入口；`⌘P` 默认按焦点路由。

#### M-12 URL 非法 `due`/`priority` 静默创建任务（P1，AC-URL-01/03）

- **现象**：`parseAdd` 对无法解析的 `due` 和非整数 `priority` 直接忽略，仍然返回 `.success(.add(draft))`，于是 `handle(url:)` 打开 Quick Add 并可保存一个「缺字段」的任务；违反「非法 → 拒绝、不建半条数据」。
- **复现**：`veyra://add?title=x&due=garbage` 或 `&priority=abc`；观察是否提示错误、是否仍打开预填。
- **代码**：`Veyra/Services/URLSchemeService.swift:99-115`。
- **修复**：`due` 解析失败 → `.failure(.invalidDue)`；`priority` 非法 → `.failure(.invalidPriority)`；新增双语错误文案；补单测。

#### M-13 URL 参数契约缺 `allDay` / `project` / 限制（P1，AC-URL-01/03）

- **现象**：只认 `list`，不认 `project`；不认 `allDay`；无 title ≤500、notes ≤4000、tags ≤10、URL ≤8KB、参数 ≤20、NUL/控制字符拒绝；重复参数 first-wins 而非拒绝。
- **复现**：`veyra://add?title=x&project=Work`（不会匹配项目）；`?title=x&allDay=true`（被忽略）；`?title=x&title=y`（取第一个，不报错）。
- **代码**：`Veyra/Services/URLSchemeService.swift:87-130`。
- **修复**：支持 `project` 与 `list` 双别名（两份文档冲突，建议都认）；支持 `allDay`；补长度/数量/重复/控制字符校验；补 `invalidDue`/`invalidPriority`/`tooLong`/`tooManyParameters` 等错误。

#### M-14 `project` 不存在无 warning（P1，AC-URL-07）

- **现象**：`QuickAddView.applyPendingPrefill` 找不到项目时 `projectID = nil`（收件箱），但没有提示「清单不存在，已放入收件箱」。
- **复现**：`veyra://add?title=x&list=NoSuchList`；观察预填与提示。
- **代码**：`Veyra/Views/QuickAddView.swift:152-156`。
- **修复**：解析阶段返回 `missingProject` warning；Quick Add 打开后显示非阻塞提示。

#### M-15 分支基线早于 B2 规格（流程 Major）

- **现象**：本分支 `git merge-base HEAD main` = `da8ef57`；B2 规格 commit `35520cd` 在 main 上，分支内 `docs/SPRINT_M16.md` 没有 §4.3A/B/C（`grep` 计数 0）。
- **影响**：实现按旧 brief 开发，导致 M-02…M-14 的成体系缺口；也意味着本轮无法在分支内对照规格逐条自检。
- **修复**：先 `git merge main`（或 rebase 到 `35520cd` 之后），把 §4.3A/B/C 纳入分支；再按本报告补齐。

### 4.3 Minor

| # | 问题 | 位置 | 建议 |
|---|---|---|---|
| m-01 | 分享 sheet 宽 540，规格 480×360；高度随内容约 420+ | `TaskShareView.swift:242` | 改为 480×360 固定；预览区按规格 240×300 |
| m-02 | 分享 sheet 用「格式」分段 + 两个分享按钮，规格是「文本/图片」分段 + 单个「分享…」 | `TaskShareView.swift:220-300` | 按规格重排；文本/图片切换后再分享 |
| m-03 | 文本末尾多一个 `\n`（规格「末尾不加多余空行」） | `TaskTextExporter` 返回 `joined + "\n"` | 去掉末尾换行，或只在需要时加 |
| m-04 | 图片临时文件名用标题，可能冲突 | `ShareService.swift:139-151` | 用 `Veyra-Task-<shortTitle>-<uuid>.png` |
| m-05 | 分享面板标题未设置「分享任务」 | `ShareService.swift:124-145` | 如系统 API 允许，设置 picker 标题 |
| m-06 | 任务在分享过程中被删除，sheet 不关闭/不提示「任务已不存在」 | `TaskShareSheet` | 监听 task 删除，关闭并提示 |
| m-07 | 列表右键「分享…」是子菜单，不打开分享 sheet | `TaskListView.swift:939-975` | 规格写「同上」；可保留子菜单作为快捷方式，但需 PM 确认 |
| m-08 | `⌘⇧S` 分享快捷键缺失，且与侧栏折叠冲突 | `VeyraApp.swift:147-156` | PM 决定：换快捷键或改规格 |
| m-09 | `CFBundleTypeRole` 是 `Editor`，规格写 `Viewer` | `project.yml:42` | 改为 `Viewer`（不影响注册） |
| m-10 | 冷启动 URL 无显式「store 未就绪排队」 | `VeyraApp.swift:91-93` | 加 `pendingIncomingURL` 队列 + 冷启动测试 |
| m-11 | `veyra://add/foo?title=x` 这类未知 path 未拒绝 | `URLSchemeService.parse` | 校验 path 为空 |

---

## 5. 回归与风险

| 项 | 结果 |
|---|---|
| `make generate` 幂等 | ✅ 退出码 0，`Info.plist` MD5 不变，`git status` 干净 |
| `Info.plist` 注册 | ✅ 构建产物 `plutil -p` 确认 `veyra` scheme |
| `文件 → 打印…` 单一命令 | ✅ `CommandGroup(replacing: .printItem)` |
| `…` 菜单顺序 | ✅ `copyLink → share → manageTemplates → moveTo → export → print → delete` |
| 全量测试 | 未跑（按指示只跑 7 个类；本机 1000+ 会卡死） |
| 数据损坏/崩溃 | 未发现 |
| 工程 target 引用 | `make generate` 幂等，未发现重复 target；`project.pbxproj` 由 xcodegen 产出 |

**合并风险**：

1. 分支未包含 B2 规格，直接合并会把「按旧 brief 实现」的分享/打印/URL 带进 main，后续返工成本更高。
2. `project.yml` 的 `info:` 生成 `Veyra/Info.plist`，与 main 的 `GENERATE_INFOPLIST_FILE` 路径不同；合并时需确认 main 侧没有另一份 `Info.plist` 或 `INFOPLIST_KEY_*` 冲突。
3. `ENABLE_HARDENED_RUNTIME: NO` 仅 Debug，Release 未显式设置；与 M1.6-A 的审查结论一致，本轮未新增放宽。

---

## 6. 结论

**REJECT（打回）。**

- 指定子集 **69 / 1 failure**；唯一失败是全局本地化门禁，但这只是最小问题。
- §4.3A 有 **AC-SH-02/03/04/05/06/07/09/10** 不通过；§4.3B 有 **AC-PR-04/05/06/07/08/10** 不通过；§4.3C 有 **AC-URL-01/03/05/07** 不通过。
- UI/UX 相似度：分享 sheet 67.0%、分享卡片 72.5%、打印选项 67.0%、打印输出 78.0%、URL 78.5%，均低于次级面 80% 阈值；打印选项行为 2.0/5（40%）等多个维度 <60%。
- 分支基线早于 B2 规格 commit `35520cd`，必须先同步规格再补齐。

**第 2 轮准入条件**：

1. 合并/rebase main，分支内包含 `docs/SPRINT_M16.md` §4.3A/B/C。
2. 修复 M-01…M-15，尤其是分享文本「清单」行、分享 sheet 文本预览、包含本地链接、打印页脚、打印选项、URL 非法输入拒绝。
3. 补齐针对缺失 AC 的单测（文本快照、sheet 预览、include link、打印页脚/分页/选项、URL 非法参数）。
4. 指定子集 ≥69/0；全局本地化门禁 5/5。
5. UI/UX 次级面 ≥80%，任一维度 ≥60%。

---

## 7. 附：关键证据位置

| 证据 | 位置 |
|---|---|
| 分享文本 metadata | `Veyra/Persistence/AppModel+TaskActions.swift:252-272` |
| 分享 sheet 预览 | `Veyra/Views/TaskShareView.swift:269-286` |
| 分享卡片规格 | `Veyra/Views/TaskShareView.swift:27-50, 110-165` |
| 临时文件 | `Veyra/Services/ShareService.swift:153-168` |
| 打印选项 | `Veyra/Views/TaskListPrintJob.swift:442-511` |
| 打印页脚 | `Veyra/Views/TaskListPrintJob.swift:390-400` |
| 分页 | `Veyra/Persistence/AppModel+TaskActions.swift:405-444` |
| `文件 → 打印…` 路由 | `Veyra/App/VeyraApp.swift:48-54` |
| URL 解析 | `Veyra/Services/URLSchemeService.swift:87-130` |
| `CFBundleURLTypes` | `project.yml:31-44`；`Veyra/Info.plist` |
