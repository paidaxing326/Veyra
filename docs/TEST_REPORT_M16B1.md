# Veyra M1.6-B1 验收报告（CSV / iCal 导入）

> 角色：Testing / Acceptance（独立于 Coding）
> 第 1 轮被测对象：commit `5b5d23f`；第 2 轮被测对象：commit `29cb9a1`（`feature/m1.6-b-import`，基于 main@`da8ef57`）
> 第 1 轮结论：**REJECT（打回）**
> **第 2 轮结论：PASS（允许合并）**（详见 §0）
> 测试：**指定子集 96 / 0 failures**（7 个 Import 类 + LocalizationAcceptanceTests）

---

## 0. 第 2 轮复测（commit `29cb9a1`）

### 0.1 测试结果

```bash
killall -9 usernoted 2>/dev/null || true
pkill -9 -f "Veyra.app/Contents/MacOS/Veyra"
cd /Users/zhc/Desktop/Veyra-worktrees/import-m16b
xcodebuild -project Veyra.xcodeproj -scheme Veyra \
  -configuration Debug -derivedDataPath .build/DerivedDataIMP \
  -only-testing:VeyraTests/ImportCSVTests \
  -only-testing:VeyraTests/ImportConflictTests \
  -only-testing:VeyraTests/ImportICalTests \
  -only-testing:VeyraTests/ImportRoundTripTests \
  -only-testing:VeyraTests/ImportReportTests \
  -only-testing:VeyraTests/ImportLocalizationTests \
  -only-testing:VeyraTests/ImportPerformanceTests \
  -only-testing:VeyraTests/LocalizationAcceptanceTests test
```

| 项 | 第 1 轮 | 第 2 轮 |
|---|---:|---:|
| 指定子集 | 95 / 1 failure | **96 / 0 failures** |
| 构建 | 成功 | 成功 |

`** TEST SUCCEEDED **`，`Executed 96 tests, with 0 failures (0 unexpected) in 12.388 (12.426) seconds`。

### 0.2 第 1 轮阻塞项复核

| # | 第 1 轮问题 | 第 2 轮状态 | 证据 |
|---|---|---|---|
| P1-1 | 全局 `LocalizationAcceptanceTests` 失败（4 个专有名词 key） | **PASS** | `allowed` 已加入 `import.encoding.utf8`、`import.encoding.utf16`、`import.encoding.gb18030`、`import.field.id`，并注释说明；5/5 通过 |

### 0.3 其余 AC 结论不变

CSV（编码/分隔符/别名/必填/预览/错误行/冲突/快照）、iCal（VEVENT/字段/RRULE 降级/EXDATE/VALARM/UID）、冲突策略、错误报告、UI 760×560 三步、往返 CSV 96/96 + iCal 88/88、性能 2.04s/0.14s 均保持通过。

### 0.4 第 2 轮判定

**PASS（允许合并）。**

1. 指定子集 **96 / 0**；全局本地化门禁 5/5 通过。
2. 第 1 轮唯一阻塞项已修复；其余 AC 无回归。
3. UI/UX 相似度 **85.0%** ≥80%（见 `UIUX_COMPARISON_M16B1.md` §0）。
4. 无 Blocker/Major；遗留仅 P2（键盘/VoiceOver 未实测）。

---

## 1. 第 1 轮结论摘要（历史）

| 项 | 结果 |
|---|---|
| 指定子集（7 个 Import 类 + LocalizationAcceptance） | **96 / 1 failure** |
| 构建 | 成功 |
| CSV 导入（§4.3.2） | ✅ 编码/分隔符/表头别名/必填/预览/错误行/冲突/快照 |
| iCal 导入（§4.3.3） | ✅ VEVENT/字段映射/RRULE 降级/EXDATE/VALARM/UID |
| 冲突策略（§4.3.4） | ✅ 跳过/覆盖/新建；ID 优先；文件内重复 |
| 错误报告（§4.3.5） | ✅ 行号/列/原因/原始值；50 条上限；导出；原子导入；循环引用 |
| UI（§4.3.6） | ✅ 760×560 三步；映射；预览标红；进度/取消；完成报告 |
| 双语（§4.3.8） | ❌ **全局本地化门禁红**：`import.encoding.gb18030`、`import.encoding.utf16`、`import.encoding.utf8`、`import.field.id` 在 en/zh 同值，未加入全局 `allowed` |
| 往返保真 | ✅ **CSV 96/96 = 100%**；**iCal 88/88 = 100%** |
| 性能 | ✅ 10k 导入 2.04s；10k 解析 0.14s |
| 最终判定 | **REJECT** |

打回原因只有一条，但它是用户明确要求的硬门槛：

> **全局 `LocalizationAcceptanceTests` 必须绿。**

实际该用例失败，`leaked = ["import.encoding.gb18030", "import.encoding.utf16", "import.encoding.utf8", "import.field.id"]`。这 4 个 key 是专有名词/技术缩写（GB18030、UTF-16、UTF-8、ID），`ImportLocalizationTests` 已把它们放进 `sharedSpellingKeys`，但全局门禁的 `allowed` 集合没有同步。修复只需把这 4 个 key 加入 `LocalizationAcceptanceTests` 的 `allowed`（或把 zh 文案改为「UTF-8 编码」等），但在修复前不能合并。

---

## 2. 环境

| 项 | 值 |
|---|---|
| 机器 | MacBook Pro，Apple Silicon，macOS 27.2.1 |
| Xcode | `/Applications/Xcode.app`，`xcodebuild` 默认工具链 |
| 被测 commit | `5b5d23f` |
| 语言 | 简体中文（系统）；另查 en/zh |
| 截图/CUA | 不可用；UI 结论来自代码审计 + 单测 |

### 执行命令

```bash
killall -9 usernoted 2>/dev/null || true
pkill -9 -f "Veyra.app/Contents/MacOS/Veyra"
cd /Users/zhc/Desktop/Veyra-worktrees/import-m16b
make generate
xcodebuild -project Veyra.xcodeproj -scheme Veyra \
  -configuration Debug -derivedDataPath .build/DerivedDataIMP \
  -only-testing:VeyraTests/ImportCSVTests \
  -only-testing:VeyraTests/ImportConflictTests \
  -only-testing:VeyraTests/ImportICalTests \
  -only-testing:VeyraTests/ImportRoundTripTests \
  -only-testing:VeyraTests/ImportReportTests \
  -only-testing:VeyraTests/ImportLocalizationTests \
  -only-testing:VeyraTests/ImportPerformanceTests \
  -only-testing:VeyraTests/LocalizationAcceptanceTests test
```

> 按用户要求不跑全量（本机 1000+ 条同进程会卡死）；全量由主控串行执行。

---

## 3. 逐 AC 结果

### 2.1 CSV 导入流程（§4.3.2）

| 要求 | 结果 | 证据 |
|---|---|---|
| 入口：设置 → 数据 →「导入 CSV…」 | ✅ | `SettingsView` `settings.data.importCSV` → `ImportSheet(mode: .csv)` |
| 编码检测 BOM/UTF-8/GB18030 | ✅ | `ImportCSVTests.testDetectsUTF8BOMAndStripsIt` / `testDetectsPlainUTF8` / `testDetectsGB18030`；另覆盖 UTF-16、不可解码 |
| 分隔符 `,`/`;`/Tab | ✅ | `testDetectsCommaSemicolonAndTab`、`testDetectsSemicolonAndTabDelimited`、`testDelimiterDetectionIgnoresQuotedSeparators` |
| 表头中英别名自动映射 | ✅ | `testAutoMapsEnglishAliases`、`testAutoMapsChineseAliases`、`testCanonicalHeaderWinsOverAlias`、`testNormalizeHeaderIsCaseAndSeparatorInsensitive` |
| 必填 title；缺失阻止 | ✅ | `testMissingTitleIsAnError`、`testUnmappedTitleColumnThrowsMissingTitleColumn` |
| 前 20 行预览；错误行标红 | ✅ | `ImportSheet.previewTable` 取 `plan.records.prefix(20)`；`previewRow` 对 `hasErrors` 全行红 + 错误文案 |
| 三种冲突策略 | ✅ | `ImportConflictTests`：skip 默认 / overwrite / createNew |
| 报告 成功/跳过/错误/警告 | ✅ | `ImportReportTests.testReportCountsCreatedUpdatedAndSkipped`、`testWarningsAreCountedSeparatelyFromErrors` |
| 导入前快照 | ✅ | `testImportCreatesAPreImportSnapshot`（`pre-restore-*.veyra`） |

### 2.2 iCal 导入流程（§4.3.3）

| 要求 | 结果 | 证据 |
|---|---|---|
| 入口「导入 iCal…」 | ✅ | `settings.data.importICal` → `ImportSheet(mode: .ical)` |
| VCALENDAR → VEVENT/VTODO | ✅ | `ImportICalTests.testParsesVEVENTProperties`、`testDueOnlyVTODOBecomesDueDate` |
| SUMMARY/DTSTART/DTEND/DUE/DESCRIPTION/STATUS/PRIORITY/CATEGORIES | ✅ | `testParsesVEVENTProperties`、`testStatusMapping`、`testPriorityMapping` |
| RRULE 支持子集；不支持降级 + warning | ✅ | `testRRuleSubsetIsMapped`、`testMonthlyNthWeekdayAndYearlyAreMapped`、`testUnsupportedRRuleDowngradesWithWarning`（BYSETPOS）、`testYearlyRuleOnAnotherDayDowngrades` |
| EXDATE / VALARM | ✅ | `testExdatesAndValarm`、`testPositiveTriggerMeansAfterTheStart`、`testExdatesArePersistedAsRepeatExceptions` |
| UID / 自然键冲突 | ✅ | `testUIDConflictIsDetected`、`testNaturalKeyConflictIsDetectedWithoutUID`、`testTwoEventsWithTheSameSummaryAndStartConflict` |

### 2.3 冲突策略（§4.3.4）

| 要求 | 结果 | 证据 |
|---|---|---|
| 默认跳过重复 | ✅ | `testSkipDuplicatesIsTheDefault` |
| 覆盖更新现有任务 | ✅ | `testOverwriteUpdatesExistingTask` |
| 新建总是插入 | ✅ | `testCreateNewAlwaysInserts` |
| ID 优先于自然键 | ✅ | `testConflictByIDColumnBeatsTheNaturalKey` |
| 文件内重复也算冲突 | ✅ | `testDuplicateRowsInsideOneFileAreReported` |
| 覆盖前二次确认 | ✅ | `ImportSheet.confirmPane`：overwrite + 橙色警告 + `overwriteAcknowledged` checkbox |

### 2.4 错误报告（§4.3.5）

| 要求 | 结果 | 证据 |
|---|---|---|
| 行号/列/原因/原始值 | ✅ | `testErrorReportHasRowColumnReasonAndRawValue` |
| 最多 50 条 | ✅ | `testDisplayIssuesAreCappedAtFifty` |
| 导出错误报告 | ✅ | `testErrorReportEscapesCommasAndQuotes`、`testErrorReportDataCarriesABOM`；`ImportSheet.exportErrorReport()` |
| 原子导入：任一必填错误 → 全部不导入 | ✅ | `testAtomicImportWritesNothingWhenErrorsPresent`（0 task / 0 project） |
| 勾选跳过错误行才继续 | ✅ | `testSkipInvalidRowsImportsOnlyValidRows`（2 imported / 1 error） |
| 日期失败不静默改成今天 | ✅ | `testInvalidDateIsAnErrorAndNeverFallsBackToToday` |
| 未知清单/标签自动创建 | ✅ | `testUnknownListAndTagsAreCreatedAndLinked`、`testUniqueNameAppendsCounter` |
| 循环引用拒绝 | ✅ | `testSelfParentIsRejected`、`testParentCycleIsRejected`、`testMissingParentIsRejected` |

### 2.5 UI（§4.3.6）

| 要求 | 结果 | 证据 |
|---|---|---|
| 760×560 三步向导 | ✅ | `ImportSheet` `.frame(width: 760, height: 560)`；Step file → second → confirm → done |
| Step 1 文件：拖放 + 选择 + 文件名/大小/编码/分隔符 | ✅ | `ImportSheet` file pane |
| Step 2 CSV 映射：左表头/右字段下拉/必填标红/前 20 行预览 | ✅ | `mappingPane`/`mappingRow`/`previewTable` |
| Step 2 iCal 预览：事件数/可解析/降级/错误 | ✅ | `previewPane` 四个 stat tile + 事件列表 |
| Step 3 冲突策略 + 跳过错误行 + 导入 | ✅ | `confirmPane` |
| 进度 + 已处理行数 + 可取消 | ✅ | `progressPane` + `importTask`/cancel |
| 完成报告 + 导出错误报告 | ✅ | `reportPane` + `exportErrorReport()` |

### 2.6 双语（§4.3.8）

| 要求 | 结果 | 证据 |
|---|---|---|
| 118 个新 key en/zh 齐全 | ⚠️ | `import.*` 114 个 key 全部有 en/zh；`ImportLocalizationTests` 5/5 通过 |
| 全局 `LocalizationAcceptanceTests` 必须绿 | ❌ | `testChineseTableHasNoUntranslatedEnglishValues` 失败：4 个 key 在 en/zh 同值，未加入全局 `allowed` |

### 2.7 往返保真（§4.3.9）

| 格式 | 结果 | 字段数 |
|---|---|---:|
| CSV | ✅ **96/96 = 100%** | 标题/备注/日期/开始/全天/优先级/状态/清单/分组/标签/重复/检查项 |
| iCal | ✅ **88/88 = 100%** | 标题/备注/日期/开始/全天/优先级/状态/标签/重复/提醒/EXDATE |

`testCSVRoundTripKeepsAtLeast95PercentOfFields`、`testICalRoundTripKeepsAtLeast95PercentOfFields` 通过，且实际 100%。

### 2.8 性能（§4.3.9）

| 项 | 结果 |
|---|---|
| 10k 行 CSV 导入 | ✅ **2.041s** |
| 10k 行解析 | ✅ **0.140s** |

---

## 4. 缺陷清单（含复现）

### P1-1 全局本地化门禁失败（阻塞）

**复现**：

```bash
xcodebuild ... -only-testing:VeyraTests/LocalizationAcceptanceTests test
```

**实际**：

```
XCTAssertTrue failed - zh-Hans still shows English for:
["import.encoding.gb18030", "import.encoding.utf16", "import.encoding.utf8", "import.field.id"]
```

**原因**：这 4 个 key 是专有名词/技术缩写，`ImportLocalizationTests` 已放入 `sharedSpellingKeys`，但全局 `LocalizationAcceptanceTests.allowed` 未同步。

**修复**：把 4 个 key 加入 `LocalizationAcceptanceTests` 的 `allowed`（与 `app.name`、`settings.language.chinese`、`export.format.markdown` 同列），或把 zh 文案改为「UTF-8 编码」「GB18030 编码」「UTF-16 编码」「任务 ID」。

**影响**：全量套件无法转绿；用户明确要求全局门禁必须绿。

### Minor

- `ImportSheet` 的 Step 2 预览表最多 20 行，但 `plan.records` 可能包含错误行；错误行全红 + 错误文案，符合要求。
- 日期格式歧义（MM/dd vs dd/MM）由 `dateOrderPicker` 切换，符合 §4.3.7。
- 时区缺失 warning：`testMissingTimezoneWarns` 通过。
- 文件过大 100MB：`ImportService.maxFileBytes`；`ImportError.tooLarge`。

---

## 5. 第 1 轮判定与复测门槛（历史）

**REJECT（打回，不允许合并）。**

**复测门槛**：

1. 全局 `LocalizationAcceptanceTests` 5/5 通过（把 4 个专有名词 key 加入 `allowed` 或改 zh 文案）。
2. 指定子集 96/96；全量由主控串行验证 ≥1083/0。
3. 其余 AC（CSV/iCal/冲突/错误报告/UI/往返/性能）保持通过。
4. UI/UX 相似度 ≥80%（当前 83.0%，见 `UIUX_COMPARISON_M16B1.md`）。
