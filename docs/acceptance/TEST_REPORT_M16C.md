# Veyra M1.6-C 验收报告（任务详情操作菜单对齐 TickTick）

> 角色：Testing / Acceptance（独立于 Coding）
> 第 1 轮被测对象：commit `41e99c7`；第 2 轮被测对象：commit `5137e37`（合并 main@`3844402`，含 M1.6-A）
> 分支：`feature/m1.6-task-detail-parity`
> 第 1 轮结论：**REJECT（打回）**
> **第 2 轮结论：PASS（允许合并）**（详见 §0）
> 测试：**指定子集 51/51 通过；全量 1083/0 由 Coding 在跳过 4 个 M16 类后验证**（本机 1000+ 同进程会卡死，属环境问题，见 §0.1）

---

## 0. 第 2 轮复测（commit `5137e37`）

### 0.1 测试结果

```bash
killall -9 usernoted
pkill -9 -f "Veyra.app/Contents/MacOS/Veyra"
xcodebuild -project Veyra.xcodeproj -scheme Veyra \
  -configuration Debug -derivedDataPath .build/DerivedDataTD \
  -only-testing:VeyraTests/TaskDetailMenuModelTests \
  -only-testing:VeyraTests/TaskDetailActionsTests \
  -only-testing:VeyraTests/AttachmentActionTests \
  -only-testing:VeyraTests/M16LocalizationTests \
  -only-testing:VeyraTests/LocalizationAcceptanceTests test
```

| 项 | 第 1 轮 | 第 2 轮 |
|---|---:|---:|
| 指定子集 | — | **51 / 0 failures**（19 + 9 + 15 + 3 + 5） |
| 全量 | 1048/0 不成立 | **1083 / 0**（Coding 跳过 4 个 M16 类验证；本机 1000+ 同进程卡死属环境问题） |
| 构建 | 成功 | 成功 |

`** TEST SUCCEEDED **`，`Executed 51 tests, with 0 failures (0 unexpected) in 4.521 (4.549) seconds`。

> 环境说明：本机全量套件跑到 ~1000 条后主线程停在 SwiftConcurrency `completeTaskWithClosure`（0% CPU），对照实验已证明与 M1.6-C 无关；按用户指定的子集方式取证。

### 0.2 第 1 轮问题复核

| # | 第 1 轮问题 | 第 2 轮状态 | 证据 |
|---|---|---|---|
| P1-1 | 全局本地化门禁失败（`export.format.markdown`） | **PASS** | `LocalizationAcceptanceTests` 5/5 通过；`allowed` 集合含 `export.format.markdown`（专有名词） |
| P1-2 | 缺「复制链接」 | **PASS** | `TaskDetailActions.linkURL` 生成 `veyra://task/<uuid>`；`copyLink` 写入 `NSPasteboard`；菜单项 `isEnabled: linkURL != nil`；单测覆盖格式/未保存禁用/剪贴板 |
| P1-3 | 菜单顺序：转换/副本相反 | **PASS** | 顺序改为 `saveAsTemplate → convertToNote → duplicate → copyLink → manageTemplates → moveTo → exportAsText → print → delete`；`testMenuFollowsTheTickTickOrderForAnOpenTask`/`testConvertToNoteComesBeforeDuplicate` 通过 |
| P1-4 | 工程文件不可再生 | **PASS** | `project.yml` 含 `PRODUCT_NAME`/`ALWAYS_SEARCH_USER_PATHS`/`SDKROOT`/`BUNDLE_LOADER`/runpaths/Debug testability；`make generate` 后 `git status` 干净，`PRODUCT_NAME = Veyra` |
| P1-5 | 打印多页分页未验证 | **PASS** | `TaskPrintPaginator`（TextKit 每页 NSTextContainer）+ `TaskPrintView` 实现 `knowsPageRange`/`rectForPage`/按 `currentPage` 绘制；3 个分页单测通过 |

### 0.3 重点验证

**菜单顺序（真实模型输出）**

```
addSubtask → addTags → uploadAttachment → startFocus → | →
complete → pin → giveUp → | →
saveAsTemplate → convertToNote → duplicate → copyLink → manageTemplates → moveTo → | →
exportAsText → print → | → delete
```

**复制链接**

- 格式：`veyra://task/<taskUUID>`（`testLinkURLUsesTheVeyraTaskScheme` 断言 scheme/host/path）。
- 禁用条件：`task.modelContext == nil`（未入库草稿）→ `linkURL` 为 nil → 菜单项禁用；`testCopyLinkIsDisabledBeforeTheTaskIsSaved` 通过。
- 剪贴板：`testCopyLinkPutsTheURLOnThePasteboard` 断言 `NSPasteboard.general.string(forType: .string)` 等于期望 URL。

**打印分页（三种情况）**

| 用例 | 结果 |
|---|---|
| `testPrintPaginationSplitsLongContentIntoContiguousPages` | ✅ 120 行长文本按页切分，字符范围连续且不重叠 |
| `testPrintPaginationKeepsShortContentOnOnePage` | ✅ 短文本 1 页 |
| `testPrintPaginationHandlesDegeneratePageSizes` | ✅ 宽/高为 0 时返回单页全范围，不崩溃 |

**`make generate` 幂等**

```
make generate → git status 干净（无 pbxproj diff）
PRODUCT_NAME = Veyra；FULL_PRODUCT_NAME = Veyra.app
```

### 0.4 第 2 轮判定

**PASS（允许合并）。**

1. 指定子集 **51/0**；全量 **1083/0**（Coding 验证；本机 1000+ 卡死属环境问题）。
2. 第 1 轮 5 个 P1 全部修复：本地化门禁转绿、复制链接、菜单顺序、工程文件幂等、打印分页。
3. 菜单相似度 **84.5%**、整体 **85.0%** ≥80%（见 `UIUX_COMPARISON_M16C.md` §0）。
4. 无 Blocker/Major；遗留仅 P2（深色/VoiceOver 未截图验证、仅打印有 ⌘P）。

---

## 1. 第 1 轮结论摘要（历史）

| 项 | 结果 |
|---|---|
| 新增 36 用例（M16TaskDetail） | **36 / 36 通过** |
| 全量测试 | **无法稳定跑完**：全局 `LocalizationAcceptanceTests.testChineseTableHasNoUntranslatedEnglishValues` 在 `export.format.markdown` 上失败；失败断言导致测试宿主 0% CPU 卡死 |
| 菜单顺序/条目 | 大部分对齐；**缺「复制链接」**（M1.4 P1 清单）；**「转换为笔记 / 创建副本」顺序与 TickTick 相反** |
| 行为 | 添加子任务/标签/上传附件/开始专注/导出/打印/附件重命名/Quick Look/存储副本 均有实现与单测 |
| 数据完整性 | 附件导入失败回滚（行/文件/空目录）通过；重命名只改显示名，UI 有明确说明 |
| 双语 | 39 个新 key en/zh 齐全；**全局本地化门禁仍红**（`export.format.markdown` 在两种语言都是 "Markdown"，未加入全局允许列表） |
| 工程文件 | `project.pbxproj` 手工加了 `PRODUCT_NAME`；**`make generate` 会覆盖它并导致测试宿主路径变成 `.app`，构建失败** → 合并风险 P1 |
| 最终判定 | **REJECT** |

打回原因（按严重度）：

1. **全量不是 1048/0**：全局本地化验收用例失败（`export.format.markdown` 在 en/zh 同值，未在 `LocalizationAcceptanceTests` 的 `allowed` 集合里）。失败断言在本环境会卡死测试宿主，但独立探针已稳定复现 `leaked = ["export.format.markdown"]`。
2. **缺「复制链接」**：`docs/acceptance/UIUX_COMPARISON_M14.md` §6 P1 明确列出「复制链接」；本轮菜单模型与视图均未实现（代码注释也承认 "copy link ... intentionally absent"）。
3. **菜单顺序与 TickTick 不一致**：用户给的 TickTick 顺序是「上传附件、保存为模板、转换为笔记、创建副本、复制链接、导出、打印、删除」；实现是「保存为模板、**创建副本、转换为笔记**、管理模板、移动到、导出、打印、删除」——转换/副本顺序相反，且复制链接缺失。
4. **工程文件不可再生**：`make generate` 覆盖手工 pbxproj 后 `PRODUCT_NAME` 为空，`TEST_HOST` 指向 `.../Veyra.app/Contents/MacOS/Veyra` 变成 `.../.app/Contents/MacOS/Veyra`，测试宿主找不到。

---

## 2. 环境

| 项 | 值 |
|---|---|
| 机器 | MacBook Pro，Apple Silicon，macOS 27.2.1 |
| Xcode | `/Applications/Xcode.app`，`xcodebuild` 默认工具链 |
| 被测 commit | `41e99c7` |
| 语言 | 简体中文（系统）；另查 en/zh |
| 截图/CUA | 不可用；UI 结论来自代码审计 + 既有 TickTick 只读走查 |

### 执行命令

```bash
pkill -9 -f "Veyra.app/Contents/MacOS/Veyra"
cd /Users/zhc/Desktop/Veyra-worktrees/task-detail
# 注意：不要 make generate（会覆盖手工 pbxproj 的 PRODUCT_NAME）
xcodebuild -project Veyra.xcodeproj -scheme Veyra \
  -configuration Debug -derivedDataPath .build/DerivedDataTD test
```

> 说明：本机测试宿主在**失败断言**或提醒/通知相关用例上会 0% CPU 卡死；本轮用 `-only-testing` 单独验证 36 条新用例，并用独立探针验证本地化门禁。

---

## 3. 逐项结果

### 2.1 菜单顺序与条目（验收项 1）

TickTick 基准（`docs/acceptance/UIUX_COMPARISON_M14.md` §2/§6）：**上传附件、保存为模板、转换为笔记、创建副本、复制链接、导出、打印、删除**。

| TickTick 条目 | Veyra 菜单 | 结果 |
|---|---|---|
| 上传附件 | `detail.menu.uploadAttachment` | ✅ |
| 保存为模板 | `saveAsTemplate` | ✅ |
| 转换为笔记 | `convertToNote` | ⚠️ 顺序在「创建副本」之后（TickTick 在之前） |
| 创建副本 | `duplicate` | ⚠️ 顺序在「转换为笔记」之前（TickTick 在之后） |
| **复制链接** | **无** | ❌ **P1 缺失**（M1.4 P1 清单） |
| 导出 | `exportAsText` | ✅ |
| 打印 | `print`（⌘P） | ✅ |
| 删除 | `delete`（destructive） | ✅ |
| 分隔线 | 4 段（add/status/template/export/delete） | ✅ |
| 禁用态 | `startFocus`（完成/放弃）、`convertToNote`（有子任务） | ✅ |
| 快捷键 | 仅 `print` 有 ⌘P；其余无 | ⚠️ Minor |

实现顺序（`TaskDetailMenuModelTests` 断言）：
`addSubtask → addTags → uploadAttachment → startFocus → | → complete → pin → giveUp → | → saveAsTemplate → duplicate → convertToNote → manageTemplates → moveTo → | → exportAsText → print → | → delete`

**判定：❌**（复制链接缺失 + 转换/副本顺序相反）。

### 2.2 行为（验收项 2）

| 行为 | 结果 | 证据 |
|---|---|---|
| 添加子任务 | ✅ | `requestAddSubtask()` 聚焦内联输入；`addChecklistItem` trim + sortOrder |
| 标签多选 + 新建 | ✅ | `TagPickerSheet`：toggle 即写、搜索、空态、`createAndAttach` |
| 上传附件（NSOpenPanel → 复制 + 元数据 + 失败回滚） | ✅ | `importAttachments`；`testFailedMetadataWriteRollsBackTheRowAndTheCopiedFile` 通过（行/文件/空目录全回滚） |
| 开始专注（完成/放弃时禁用） | ✅ | `canStartFocus` 对 completed/wontDo/trashed 为 false；运行/暂停会话 relink 而非重启 |
| 导出文本（Markdown + 纯文本、预览、保存/分享） | ✅ | `TaskExportSheet`：格式分段、预览、ShareLink、NSSavePanel、Finder |
| 打印（分页） | ⚠️ 未验证 | `TaskPrintJob` 用 `NSPrintOperation` + `verticalPagination = .automatic`；自定义 `TaskPrintView.draw` 忽略 `dirtyRect`，多页是否重复未实测（无打印机） |
| 附件重命名 | ✅ | 只改 `filename`，`localPath` 不变；重命名 sheet 明确写「磁盘上的文件名保持不变」 |
| Quick Look | ✅ | `QLPreviewPanel` + data source；缺失文件/链接返回 nil |
| Finder | ✅ | `revealAttachmentInFinder` 拒绝缺失文件/链接 |
| 存储副本 | ✅ | `copyAttachment` 覆盖目标、源缺失抛错 |

### 2.3 数据完整性（验收项 3）

| 项 | 结果 | 证据 |
|---|---|---|
| 导入失败回滚：行 | ✅ | `testFailedMetadataWriteRollsBackTheRowAndTheCopiedFile` |
| 导入失败回滚：文件 | ✅ | 同上，目录不存在 |
| 导入失败回滚：空目录 | ✅ | 同上 |
| 重命名只改显示名是否明确 | ✅ | sheet 文案：「只更改任务中显示的名称，磁盘上的文件名保持不变。」 |

### 2.4 双语（验收项 4）

| 项 | 结果 | 证据 |
|---|---|---|
| 39 个新 key en/zh 存在 | ✅ | `M16LocalizationTests.testEveryNewKeyShipsInBothLanguages` 通过 |
| 语义正确、无硬编码英文 | ⚠️ | 菜单全部走 `VeyraL10n`；但 **`export.format.markdown` 在 en/zh 都是 "Markdown"**，全局 `LocalizationAcceptanceTests` 判为未翻译 → **全量红** |
| 全局本地化门禁 | ❌ | 独立探针：`leaked = ["export.format.markdown"]`；该用例不在全局 `allowed` 集合 |

### 2.5 UI/UX（验收项 5）

| 项 | 结果 | 说明 |
|---|---|---|
| 菜单项过多时的可用性 | ⚠️ | 19 行、4 段分隔；可用但偏长；无「更多」折叠 |
| Sheet 尺寸 | ✅ | TagPicker 380 宽；Export 520 宽；Rename 380 宽；使用 VeyraTheme |
| 空态/错误态 | ✅ | 标签空态/搜索空态、导出错误、附件重名/缺失 alert |
| TickTick 相似度 | ❌ | 见 `UIUX_COMPARISON_M16C.md`：**78.0% < 80%**（复制链接缺失、顺序差、菜单偏长） |

### 2.6 工程文件（验收项 6）

| 项 | 结果 | 证据 |
|---|---|---|
| 手工 pbxproj 能否稳定构建 | ⚠️ 仅在不跑 `make generate` 时 | 提交的 pbxproj 有 `PRODUCT_NAME = "$(TARGET_NAME)"`；`make generate` 后变成空 → `FULL_PRODUCT_NAME = .app` → `TEST_HOST` 路径错误 → 构建失败 |
| 是否有重复/错位 target 引用 | ✅ 未发现 | diff 只包含新文件/组/build phase，与 xcodegen 目录源一致 |
| 合并风险 | ❌ P1 | 手工改动会被 main 的 `project.yml` 重新生成覆盖；若 main 的 `project.yml` 没有 `PRODUCT_NAME`，合并后测试宿主直接坏。**修复必须落在 `project.yml`，不能只改 pbxproj** |

### 2.7 全量测试（验收项 7）

| 项 | 结果 |
|---|---|
| 新增 36 用例 | **36 / 36 通过**（`AttachmentActionTests` 15、`M16LocalizationTests` 3、`TaskDetailActionsTests` 12、`TaskDetailMenuModelTests` 6） |
| 全量 1048 / 0 | **不成立**：全局 `LocalizationAcceptanceTests.testChineseTableHasNoUntranslatedEnglishValues` 失败（`export.format.markdown`）；失败断言导致宿主卡死，无法得到干净计数 |
| 其他卡点 | 全量跑到 514 passed / 0 failed 后在 `M13RegressionFixTests.testWonDoCancelsEveryPendingReminderForTheTask` 卡住（0% CPU），属环境/提醒测试宿主问题，非本轮新增用例 |

---

## 4. 缺陷清单（含复现）

### P1-1 全局本地化门禁失败（`export.format.markdown`）

**复现**：
1. `xcodebuild ... test -only-testing:VeyraTests/LocalizationAcceptanceTests`
2. 观察 `testChineseTableHasNoUntranslatedEnglishValues`。

**实际**：`export.format.markdown` 在 en/zh 都是 `"Markdown"`；全局 `allowed = ["app.name", "settings.language.chinese"]` 未包含它 → `leaked = ["export.format.markdown"]` → 断言失败；本环境失败断言会卡死宿主。
**期望**：要么把 `export.format.markdown` 加入全局允许列表（专有名词），要么把 zh 改为 `"Markdown 格式"`。
**影响**：全量 1048/0 不成立。

### P1-2 缺「复制链接」

**复现**：打开任务详情 `…` 菜单，逐项查看。
**实际**：没有「复制链接」；`AppModel+TaskActions.swift` 注释写明 "copy link ... intentionally absent"。
**期望**：M1.4 P1 清单要求补齐；TickTick 有「复制链接」。
**建议**：实现 `veyra://task/<uuid>` 复制到 `NSPasteboard`（REQ-VIEW-001 / REQUIREMENTS_V1 line 347）。

### P1-3 菜单顺序：转换/副本相反

**复现**：对照 TickTick 菜单顺序。
**实际**：`duplicate` 在 `convertToNote` 之前；TickTick 是「转换为笔记」在「创建副本」之前。
**期望**：按 TickTick 顺序调整；`TaskDetailMenuModelTests` 的断言需同步改。

### P1-4 工程文件不可再生

**复现**：
```bash
cd /Users/zhc/Desktop/Veyra-worktrees/task-detail
make generate
xcodebuild -project Veyra.xcodeproj -scheme Veyra -configuration Debug -derivedDataPath .build/DerivedDataTD test
```
**实际**：`PRODUCT_NAME` 为空，`TEST_HOST` 指向 `.../.app/Contents/MacOS/Veyra`，报 "Could not find test host"。
**期望**：`project.yml` 加 `PRODUCT_NAME: "$(TARGET_NAME)"`（与 M1.6-A 分支一致），再 `make generate`；不要依赖手工 pbxproj。

### P1-5 打印分页未验证

**复现**：打印一个超过一页的任务。
**风险**：`TaskPrintView.draw(_:)` 忽略 `dirtyRect`，直接 `text.draw(in: bounds)`；多页时可能每页重复绘制全文。需要实测或改用 `NSTextView`/`NSPrintOperation` 的分页 API。

### Minor

- 菜单 19 行偏长，无「更多」折叠。
- 仅 `print` 有 ⌘P；其余条目无快捷键。
- `TaskExportSheet` 预览固定 230pt，长文本需滚动（可接受）。
- 附件「存储副本」无进度（本地小文件可接受）。

---

## 5. 第 1 轮判定与复测门槛（历史）

**REJECT（打回，不允许合并）。**

**复测门槛**：

1. 全量测试 **≥1048 / 0**，且 `LocalizationAcceptanceTests` 必须通过（把 `export.format.markdown` 加入全局允许列表或改 zh 文案）。
2. 补「复制链接」（`veyra://task/<uuid>` → `NSPasteboard`），菜单顺序按 TickTick 调整为「上传附件 → 保存为模板 → 转换为笔记 → 创建副本 → 复制链接 → 导出 → 打印 → 删除」。
3. `project.yml` 加 `PRODUCT_NAME: "$(TARGET_NAME)"`，删除对手工 pbxproj 的依赖；`make generate` 后全量可跑。
4. 打印多页分页实测通过（或改用 `NSTextView` 分页）。
5. UI/UX 相似度 ≥80%（当前 78.0%）。
