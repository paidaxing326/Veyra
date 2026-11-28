# Veyra M1.6-A × TickTick UI/UX 对比（导入导出与备份）

> 验收依据：`docs/UIUX_SIMILARITY_RUBRIC.md`（强制）
> 对比对象：commit `40a16b0`（`feature/m1.6-import-export`）× 本机 `/Applications/TickTick.app`（8.2.50）
> 结论：**REJECT（打回，不允许合并）**。入口与 sheet 流程基本对齐，但导出范围/选项、进度/取消、Finder 删除提示、格式契约均与 TickTick/规格有实质差距。

---

## 1. 方法与证据等级

| 等级 | 含义 | 本次覆盖 |
|---|---|---|
| **A** | 两侧实机截图同尺寸同语言 | 无（本机 screencapture / CUA 不可用） |
| **B** | TickTick 侧沿用既有只读走查（`docs/research/TICKTICK_UI_AUDIT.md`、`TICKTICK_PUBLIC_FEATURES.md`），Veyra 侧为代码审计 + 真实运行探针 | 设置 → 数据、导出 sheet、备份/恢复 sheet、四种格式输出 |
| **C** | 两侧均无实机证据 | 深色模式、VoiceOver |

说明：

- TickTick 的导入/导出 UI 主要在 Web 端；Mac 设置「关联与导入」包含备份/导入。研究文档明确「导入/导出 UI 主要在 Web 端；Mac 设置点击不稳定」，因此 TickTick 侧证据为 B 级。
- Veyra 侧的格式输出来自真实运行 app 的 print-only 探针（`ExportContractAcceptanceTests`），不是推测。
- 未做逐像素截图；视觉评分以设计系统 token 与结构为准。

---

## 2. 入口与流程对比

| 面 | TickTick | Veyra（40a16b0） | 差异 | 严重度 |
|---|---|---|---|---|
| 入口 | 设置 →「关联与导入」：备份、导入、日历、Notion 等 | 设置 →「数据」：导出… / 备份… / 从备份恢复… | 入口位置与信息架构一致；Veyra 少「导入」（M1.6-B） | Minor |
| 备份 | Web 端备份为任务数据；Mac 端入口 | `BackupRestoreSheet(mode: .backup)`：记录数 + 选择位置 + 成功态 + Finder | 流程一致；**无进度/取消**（AC-BK-08 P1） | Major |
| 恢复 | Web 端备份导入 | `BackupRestoreSheet(mode: .restore)`：选择文件 → dry-run（总数/新增/跳过/冲突/逐实体）→ 策略 → 确认 → 成功态 + 快照文件名 | **流程优于 TickTick**（dry-run + 三策略 + 快照）；但 `.merge` 语义错误（AC-BK-10 P0） | Major |
| 导出 | 任务 `…` → 导出（Web）；Mac 入口不稳定 | `ExportSheet`：格式（MD/CSV/iCal/TXT）+ 范围（全部/清单）+ 20 行预览 + 保存 + Finder | **范围缺当前过滤器/当前任务**（AC-EX-10 P0）；**无选项**（AC-EX-11 P1） | Major |
| 格式契约 | CSV/iCal 交换格式（公开文档） | CSV 17 列/CRLF；iCal 缺 EXDATE/VALARM、DTEND +1h；MD/TXT 结构不符 | **与公开交换格式/规格不符** | Blocker |

---

## 3. Sheet 级对比

### 3.1 ExportSheet

| 项 | TickTick | Veyra | 判定 |
|---|---|---|---|
| 尺寸 | Web 弹窗/页面 | 700×620（sprint 760×540） | Minor |
| 格式选择 | CSV/iCal 等 | MD/CSV/iCal/TXT 分段控件 | ✅ |
| 范围 | 全部/清单/过滤器/任务 | 全部/清单 | ❌ 缺 2 种 |
| 选项 | 包含已完成/备注/子任务等 | 无 | ❌ |
| 预览 | 前 20 行 | 前 20 行，等宽文本 | ⚠️ CSV 不是表格 |
| 进度/取消 | 有 | 无 | ❌ |
| 成功态 | 文件位置 + Finder | 文件位置 + Finder | ✅ |
| 文件删除提示 | 有 | 无 | ❌ |

### 3.2 BackupRestoreSheet

| 项 | TickTick | Veyra | 判定 |
|---|---|---|---|
| 备份内容说明 | 任务数据 | 记录数 + 内容说明（含附件仅元数据） | ✅ |
| 保存 | Web 下载 | NSSavePanel + 成功态 + Finder | ✅ |
| 恢复 dry-run | 无（Web 直接导入） | 总数/新增/跳过/冲突/逐实体 | ✅ 优于 TickTick |
| 策略 | 覆盖/合并/跳过 | replaceAll/merge/skipDuplicates | ✅（但 merge 语义错） |
| 快照 | 无 | pre-restore 快照 + 文件名 | ✅ 优于 TickTick |
| 进度/取消 | 有 | 无 | ❌ |

---

## 4. 相似度评分

按 Rubric 权重：IA 15%、布局 15%、流程 20%、视觉 15%、键盘 10%、行为 10%、双语 10%、空态 5%。

| 面 | IA | 布局 | 流程 | 视觉 | 键盘 | 行为 | 双语 | 空态 | 加权 | 阈值 | 判定 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|
| 设置→数据入口 | 4.5 | 4.5 | 4.0 | 4.0 | 4.0 | 4.0 | 4.5 | 4.0 | **87.0%** | ≥80% | ✅ |
| 备份 sheet | 4.0 | 4.0 | 3.5 | 4.0 | 3.5 | 3.5 | 4.5 | 3.5 | **79.5%** | ≥80% | ❌ |
| 恢复 sheet | 4.5 | 4.0 | 4.0 | 4.0 | 3.5 | 3.0 | 4.5 | 3.5 | **80.0%** | ≥80% | ✅（边界） |
| 导出 sheet | 3.5 | 4.0 | 3.0 | 4.0 | 3.5 | 3.0 | 3.5 | 3.5 | **70.5%** | ≥80% | ❌ |
| **导出/备份整体** | 4.0 | 4.0 | 3.5 | 4.0 | 3.5 | 3.5 | 4.0 | 3.5 | **75.5%** | ≥80% | ❌ |

最低 3 个维度：导出流程 3.0、导出行为 3.0、恢复行为 3.0（merge 语义错误）、导出双语 3.5（priorityName 英文泄漏）。无 <60% 维度，但整体 75.5% < 80%。

---

## 5. Blocker / Major / Minor

### Blocker

1. **导出格式契约不符**：CSV 17 列/顺序/CRLF 与 §4.2.3 的 16 列完全不同；iCal 缺 EXDATE/VALARM、DTEND +1h；Markdown/TXT 结构不符。导出的文件无法按规格被外部应用正确消费。

### Major

1. 导出范围缺「当前过滤器/当前任务」（AC-EX-10 P0）。
2. 导出无「包含已完成/已放弃/备注/子任务/无日期」选项（AC-EX-11 P1）。
3. `.merge` 不按 `modifiedAt` 新者胜（AC-BK-10 P0）。
4. 备份/导出无进度/取消（AC-BK-08、AC-EX-12）。
5. Finder 文件删除提示缺失（AC-EX-13）。
6. iCal STATUS/TZID 偏差（CONFIRMED vs NEEDS-ACTION；UTC vs TZID）。

### Minor

1. ExportSheet 700×620 vs sprint 760×540；BackupRestoreSheet 640×560。
2. 预览对所有格式都用等宽文本，CSV 不是表格。
3. 全天日期写完整时间戳（AC-BK-05）。
4. 快照无 3 份/30 天清理（AC-BK-17 P2）。
5. 性能基准未验证（AC-PERF-01…03）。

---

## 6. 判定

**REJECT（打回，不允许合并）。**

依据：

1. 导出格式契约存在 **Blocker**（CSV/Markdown/iCal 均不符合规格），导出文件无法按契约被外部应用消费。
2. 导出 sheet 相似度 **70.5%**、整体 **75.5%**，低于 80% 次级面阈值。
3. 存在多项 Major：导出范围/选项、merge 语义、进度/取消、Finder 删除提示。
4. 全量测试 1054 / 0（1047 基线 + 7 探针），无回归；但测试通过不等于契约满足——现有 CSV/merge 测试断言的是错误行为。

**复测门槛**：P0/P1 全部修复；导出 sheet ≥80%、整体 ≥80%；格式契约按 `SPRINT_M16 §4.2.3/§4.2.4/§4.2.5/§4.2.6` 逐条通过；性能基准补齐并记录。
