# Sprint M1.6 — 导入导出与数据安全（Import / Export & Data Safety）

> 版本：**1.2**（M1.6-B 补充：分享 / 打印 / URL Scheme）
> 日期：2026-11-29
> 基线：`main` `da8ef57`（M1.5 全部 + M1.6-A/C 已合并，1129 tests / 0 failures）
> 角色：PM（产品规格）/ Coding（实现）/ Testing（验收）
> 唯一依据：本文件 + `docs/product/REQUIREMENTS_V1.md`（REQ-DAT-004、REQ-DAT-005、REQ-IMP-001）+ `docs/acceptance/UIUX_SIMILARITY_RUBRIC.md`
> **已合并 = M1.6-A**：DAT-16/17 单文件 JSON 备份/恢复 + IMP-01/02/03/04/10 四种导出。
> **进行中 = M1.6-B**：B1 CSV/iCal 导入；B2 IMP-11 分享 + IMP-05/06 打印 + URL Scheme。

---

## 0. 文档定位与术语

### 0.1 定位

- 本文件是 M1.6 的**唯一产品与功能依据**。Coding 不得自行增减范围；Testing 按本文件的 AC 编号逐条验收。
- 与 `REQUIREMENTS_V1.md` 冲突时，以本文件为准（本文件是 M1.6 的执行细则）；与 `UIUX_SIMILARITY_RUBRIC.md` 冲突时，以 Rubric 为准。
- **M1.6-A 已合并**；M1.6-B 拆为 **B1 导入** 与 **B2 分享/打印/URL**，分别按 §5.3 / §5.4 验收。
- 设置页其余分页、无障碍、引导、性能属于 M1.7，不在本冲刺范围。

### 0.2 术语中英对照

| 中文 | English | 说明 |
|---|---|---|
| 备份 | Backup | 全量数据的可恢复副本（单文件 JSON） |
| 恢复 | Restore | 从备份写回数据 |
| 导出 | Export | 面向外部工具的可读格式 |
| 导入 | Import | 从外部文件写入 Veyra（M1.6-B） |
| 替换 | Replace | 用备份覆盖当前库 |
| 合并 | Merge | 按 ID 与 `modifiedAt` 合并 |
| 跳过重复 | Skip duplicates | 只写入当前不存在的 ID |
| 冲突策略 | Conflict strategy | 替换 / 合并 / 跳过重复 |
| Dry-run | Dry-run | 只预览计数与冲突影响，不写库 |
| 快照 | Snapshot | 恢复前的自动备份 JSON |
| 校验和 | Checksum | SHA-256 |
| 规范化 JSON | Canonical JSON | 键排序、无空白、UTF-8 的稳定序列化 |
| 清单 | List / Project | `ProjectItem` |
| 分组 | Section | `SectionItem`（列表分组 = 看板列） |
| 标签 | Tag | `TagItem` / `TaskTag` |
| 重复规则 | Recurrence rule | `RecurrenceRule` ↔ iCal `RRULE` |
| 全天 | All-day | `isAllDay`，日期无时间 |
| 时区 | Time zone | IANA TZID，如 `Asia/Shanghai` |

### 0.3 关键技术决策（已拍板）

| 决策 | 结论 | 理由 |
|---|---|---|
| 备份容器 | **单文件 `.veyra` JSON** | 不使用 ZIP + manifest + attachments 目录；Sandbox 下二进制打包与启动期换 store 风险高；TickTick 备份也只导出任务数据，不含附件二进制 |
| 完整性 | `dataSHA256` = 对 `data` 规范化 JSON 的 SHA-256 | 单文件可自校验；不依赖外部 manifest |
| 恢复方式 | **就地事务**（先快照，再单个写事务） | 不需要重启；失败可回滚 |
| 附件 | **只备份元数据**（路径/文件名/大小/MIME） | 不打包二进制；V1.1 再评估附件归档 |
| 分期 | M1.6-A（已合并）备份/恢复 + 导出；M1.6-B（进行中）B1 导入 / B2 分享+打印+URL | 降低单轮风险，先保证数据可逆 |

---

## 1. 背景、目标与退出标准

### 1.1 背景

Veyra 是本地优先（local-first）应用：没有账号、没有云同步，全部数据只存在用户的 Mac 上。因此：

- 用户换机、重装系统、误删、想迁移到其他工具时，**必须能带得走、带得回**。
- 一次恢复失败不能把当前库弄坏；备份文件必须可校验、可回滚。
- TickTick 的对应能力分散在 Web「备份与导入」、Mac「关联与导入」和任务 `…` →「导出」。Veyra 不做云端，只做**本地等价能力**，并补齐 TickTick 没有的导出预览与 Finder 定位。

### 1.2 目标

1. **一键备份**：全部数据 + 附件**元数据**导出为单个 `.veyra` JSON 文件，带 `dataSHA256`、版本号、计数。
2. **一键恢复**：dry-run 预览 + 替换 / 合并 / 跳过重复；恢复前自动快照；就地事务；失败回滚；**无需重启**。
3. **四种导出**：CSV、iCal、Markdown、TXT；导出前预览前 20 行；导出后可在 Finder 中显示。
4. **导入（M1.6-B1）**：CSV（字段映射、冲突策略、错误行报告）与 iCal（VEVENT + RRULE 基础支持）。
5. **分享（M1.6-B2）**：任务分享为文本 / 1080×1350 图片卡片；系统分享面板；可选本地链接。
6. **打印（M1.6-B2）**：当前清单/过滤器/搜索结果打印；仅标题 / 标题+内容；页眉页脚页码；10k 分页。
7. **URL Scheme（M1.6-B2）**：`veyra://add` 创建任务；`veyra://task/<uuid>` 打开任务；与「复制链接」闭环。
8. **全流程双语、深色、无障碍、可测试**。

### 1.3 成功指标（可量化）

| 指标 | 目标 | 测量方式 |
|---|---:|---|
| 备份/恢复计数一致率 | **100%** | 任务/清单/标签/子任务/笔记/模板/附件元数据逐项对比 |
| 附件元数据完整率 | **100%** | 恢复后逐个 `AttachmentItem` 字段对比 |
| 损坏备份拒绝率 | **100%** | 篡改 `data` / `dataSHA256` 后必须拒绝 |
| 恢复失败数据丢失 | **0** | 注入失败后当前库计数不变 |
| 10k 任务备份 | **≤5s** | `xcodebuild` 性能测试 |
| 10k 任务恢复 | **≤10s** | 同上 |
| 10k 任务导出（CSV/MD/TXT） | **≤3s** | 同上 |
| 10k 任务打印分页（不含系统渲染） | **≤10s** | `TaskPrintPaginator` 基准 |
| 分享文本/图片生成成功率 | **100%** | 文本快照 + 1080×1350 PNG 渲染 |
| 打印分页不跨行/不跨块 | **100%** | 逐页检查 |
| URL Scheme 合法/非法处理正确率 | **100%** | 有效创建/打开；非法拒绝且无半条数据 |
| 新增 AC 通过率 | **100%** | Testing 验收清单 |
| 全量测试 | **1129 + 新增，0 failures** | `xcodebuild test` |
| M1.6-B1：CSV/iCal 往返字段保真 | **≥95%** | 标题/日期/清单/标签/优先级/完成态逐字段对比 |
| M1.6-B1：不支持 RRULE 降级提示 | **100%** | 每个 `BYSETPOS`/`BYWEEKNO` 等用例都有 warning |

### 1.4 非目标与后续范围（M1.6-A 不做）

> 下表是 M1.6-A 的边界：标注 **M1.6-B1/B2** 的在当前 M1.6-B 交付；标注 **后续** 的另排冲刺；标注 **不做/已废弃** 的不在 V1.0 范围。

| 编号 | 能力 | 处理 | 理由 |
|---|---|---|---|
| IMP-05 | 打印任务列表 | **M1.6-B2** | 与数据安全无关；B2 与分享/URL 一起交付 |
| IMP-06 | 打印选项（仅标题 / 标题+内容） | **M1.6-B2** | 同上 |
| IMP-07 | 导入节日 | **不做，后续** | P2；需要节日数据源与农历算法 |
| IMP-08 | 导出习惯数据 | **不做，后续** | P2；习惯模块的导出格式未定 |
| IMP-11 | 分享任务为文本/图片 | **M1.6-B2** | 系统分享面板，与打印/URL 一起交付 |
| IMP-12 | 从其他应用导入（Things/Todoist 等） | **不做，后续** | P1；每个来源的格式不同，单独冲刺 |
| IMP-13 | 导入 Apple Reminders | **不做，后续** | P2；需要 EventKit 权限与映射 |
| — | **附件二进制备份/打包** | **不做，V1.1** | 单文件 JSON 只含附件元数据；附件二进制不进备份 |
| — | **ZIP + manifest + attachments 目录容器** | **已废弃** | Sandbox 下打包/换 store 风险高；见 §0.3 |
| — | 云同步 / 账号 | **不做** | Veyra 的产品原则：本地优先 |
| — | 静态加密（at-rest encryption） | **不做** | 后续安全增强；M1.6 先保证可逆与可回滚 |
| — | 自动定时备份 | **不做** | P2；M1.6 只做手动备份 |
| — | Markdown/TXT **导入** | **不做** | 本轮只导出；MD/TXT 导入放 P2 |
| — | CSV/iCal 导出笔记/习惯/专注/倒数日/模板 | **不做** | 这四种格式只导出**任务**；其他实体只在 JSON 备份里 |
| — | 附件二进制写入 CSV/iCal/MD/TXT | **不做** | 附件只以元数据进 JSON 备份 |

---

## 2. 范围总览与交付分期

### 2.1 Workstream 与估算

| Workstream | 内容 | 覆盖项 | 交付 | 预估 |
|---|---|---|---|---:|
| **A — JSON 备份/恢复** | 单文件 `.veyra` JSON、`dataSHA256`、dry-run、快照、三种冲突策略、就地事务/回滚 | DAT-16、DAT-17、REQ-DAT-004 | M1.6-A（已合并） | 5 人日 |
| **B — 导出** | CSV / iCal / Markdown / TXT、格式选择、前 20 行预览、Finder | IMP-01/02/03/04/10、REQ-DAT-005（导出） | M1.6-A（已合并） | 6 人日 |
| **C — 导入** | CSV 字段映射/冲突/错误行；iCal VEVENT/RRULE | REQ-DAT-005（导入） | **M1.6-B1** | 6 人日 |
| **D — 分享 / 打印 / URL** | 分享文本+图片；列表打印（仅标题/标题+内容）；`veyra://add`、`veyra://task/<uuid>` | IMP-05/06/11、URL Scheme | **M1.6-B2** | 4 人日 |
| **E — 设置/双语/无障碍/性能** | 设置→数据、导入向导、分享/打印 sheet、双语、VoiceOver、性能基准 | 横切 | A 3 / B1 0.5 / B2 0.5 | 4 人日 |
| **F — QA/修复** | 验收、回归、缺陷修复 | 全部 | A 3 / B1 0.5 / B2 0.5 | 4 人日 |

**合计**：29 人日；M1.6-A **17 人日**（已合并），M1.6-B1 **7 人日**，M1.6-B2 **5 人日**。

### 2.2 交付分期

#### M1.6-A（已合并）

- **DAT-16/17 单文件 JSON 备份/恢复**：`dataSHA256`、dry-run、快照、替换/合并/跳过重复、就地事务/回滚、无需重启。
- **IMP-01/02/03/04/10 四种导出**：Markdown / CSV / iCal / TXT、格式选择、范围、选项、前 20 行预览、Finder。
- **状态**：已合并到 `main`；AC-BK/AC-EX 作为回归基线。

#### M1.6-B1（进行中）— CSV / iCal 导入

**范围**

- **REQ-DAT-005 CSV/iCal 导入**：字段映射、冲突策略、错误行报告、导入前快照。
- 入口：设置 → 数据 →「导入 CSV…」/「导入 iCal…」。
- 复用 M1.6-A 的快照/回滚与实体编解码。

**退出标准（M1.6-B1）**

- [ ] AC-IM-01…14、AC-UI-07 的 P0/P1 通过；AC-PERF-04…05（P2）有记录。
- [ ] CSV/iCal 往返字段保真 ≥95%；不支持 RRULE 100% 降级 + warning。
- [ ] 导入前快照 + 失败回滚；无半条数据。
- [ ] 全量 `1129 + 新增`，0 failures。

#### M1.6-B2（进行中，可与 B1 并行）— 分享 / 打印 / URL Scheme

**范围**

- **IMP-11 分享任务**：文本 / 图片（1080×1350 PNG）、分享 sheet、`NSSharingServicePicker`。
- **IMP-05/06 打印任务列表**：仅标题 / 标题+内容、当前清单/过滤器/搜索、页眉页脚页码、10k 分页。
- **URL Scheme**：`veyra://add` 创建任务；`veyra://task/<uuid>` 打开任务；`CFBundleURLTypes` 注册；与「复制链接」闭环。

**退出标准（M1.6-B2）**

- [ ] AC-SH-01…10、AC-PR-01…10、AC-URL-01…10、AC-UI-08 的 P0/P1 通过；AC-PERF-06（P2）有记录。
- [ ] 分享文本/图片生成成功率 100%；打印分页不跨行/不跨块 100%；URL 合法/非法处理 100%。
- [ ] 全量测试 0 failures。

**M1.6-B 总退出**

- [ ] B1 + B2 全部 P0/P1 AC 通过。
- [ ] 全量 `1129 + 新增`，0 failures。
- [ ] 与 TickTick 任务详情 `…` 菜单对比：分享/打印入口顺序一致；相似度 ≥80%。

### 2.3 依赖与顺序

1. **A 已合并**：JSON 实体序列化是导出/导入的基础（字段命名、日期格式、枚举值复用）。
2. **B1 与 B2 可并行**：B1 复用 A 的编解码与快照；B2 复用 M1.6-C 的任务详情菜单与 `veyra://task/<uuid>` 链接格式。
3. **B2 内部顺序**：URL Scheme handler 先落地（复制链接消费端）→ 分享 → 列表打印。
4. **D 贯穿**：每个 Workstream 自带双语与无障碍，不留到最后。
5. **E/F 在 Coding 提交 PR 后开始**；Testing 独立于 Coding。

---

## 3. ImportExport 13 项当前状态表

> 依据 `docs/product/GAP_ANALYSIS_FULL.md` §ImportExport（13 项，全部 Missing）。本表是 M1.6 的范围裁决，Testing 以本表为准。

| 编号 | 能力 | 交付 | 优先级 | 理由 / 备注 |
|---|---|---|---|---|
| IMP-01 | 导出 Markdown | **M1.6-A** | P1 | 任务按清单/分组导出，保留标签/日期/完成态 |
| IMP-02 | 导出纯文本 / CSV | **M1.6-A** | P1 | 本轮同时做 TXT 与 CSV；CSV 是交换主格式 |
| IMP-03 | 导出格式选择 | **M1.6-A** | P1 | 导出 sheet 的格式选择器（CSV/iCal/Markdown/TXT） |
| IMP-04 | 导出预览 | **M1.6-A** | P1 | 前 20 行预览，格式相关渲染 |
| IMP-05 | 打印任务列表 | **M1.6-B2** | P2 | 与分享/URL 一起交付 |
| IMP-06 | 打印选项 | **M1.6-B2** | P2 | 同上 |
| IMP-07 | 导入节日 | 后续 | P2 | 需要节日数据源；单独冲刺 |
| IMP-08 | 导出习惯数据 | 后续 | P2 | 习惯导出格式未定 |
| IMP-09 | 导出次数限制 | **不做** | — | Veyra 本地应用，无次数限制，不复刻 |
| IMP-10 | 在 Finder 中查看 | **M1.6-A** | P1 | 导出/备份成功后的动作 |
| IMP-11 | 分享任务为文本/图片 | **M1.6-B2** | P1 | 系统分享面板，与打印/URL 一起交付 |
| IMP-12 | 从其他应用导入 | 后续 | P1 | 每个来源格式不同，单独冲刺 |
| IMP-13 | 导入 Apple Reminders | 后续 | P2 | 需要 EventKit 权限 |
| **DAT-16** | 数据备份 | **M1.6-A** | P1 | 单文件 JSON；含附件元数据 |
| **DAT-17** | 从备份恢复 | **M1.6-A** | P1 | 替换/合并/跳过重复；快照 + 回滚；无需重启 |

**汇总**：M1.6-A 做 **7 项**（IMP-01/02/03/04/10 + DAT-16/17，已合并）；M1.6-B1 做 **导入**（REQ-DAT-005，不占 IMP 编号）；M1.6-B2 做 **3 项**（IMP-05/06/11）+ **URL Scheme 增补**；后续 **5 项**（IMP-07/08/12/13 + 不适用的 IMP-09）。

---

## 4. 功能规格

### 4.1 DAT-16 / DAT-17 / REQ-DAT-004 — 单文件 JSON 备份与恢复

**逐条索引**

| 编号 | 能力 | 规格位置 |
|---|---|---|
| DAT-16 | 数据备份 | §4.1.2（备份流程）、§4.1.3（JSON 契约）、§4.1.5（UI） |
| DAT-17 | 从备份恢复 | §4.1.2（恢复流程）、§4.1.4（冲突策略）、§4.1.5（UI） |
| REQ-DAT-004 | JSON 备份与恢复（总） | §4.1 全节 + §5.1 AC |

#### 4.1.1 用户故事

- 作为用户，我要**一键把全部数据（含附件元数据）备份成一个文件**，这样换机/重装/误删时能完整找回。
- 作为用户，我要在恢复前**dry-run 看到将导入的任务/清单/附件数量与冲突影响**，并选择替换/合并/跳过重复，这样不会意外覆盖当前数据。
- 作为用户，我要在恢复失败时**自动回到恢复前的状态**，这样一次失败不会造成二次损失。
- 作为用户，我要**恢复后立即继续使用，不需要重启**，这样不会打断工作。
- 作为用户，我要能**校验备份文件是否完整**，这样我不会拿到一个损坏的备份却以为安全。

#### 4.1.2 行为规格

> 以下为默认行为；Q4–Q8 的最终决议可能调整范围（如是否包含设置/垃圾桶），但不改变单文件 JSON 契约。

**备份（DAT-16）**

1. 入口：设置 → 数据 →「立即备份…」；菜单 `Veyra` →「备份…」（⌘⇧B）。
2. 点击后弹出 `NSSavePanel`，默认文件名 `Veyra-Backup-YYYY-MM-DD-HHmm.veyra`，默认目录 `~/Documents/Veyra Backups/`（不存在则创建）。
3. 备份过程显示进度（序列化/写入两个阶段），可取消；取消时删除半成品。
4. 完成后显示摘要：任务数、清单数、标签数、笔记数、模板数、**附件元数据条数**、耗时、文件路径；提供「在 Finder 中显示」。
5. 备份是**全量**：包含所有实体（含垃圾桶中的软删除记录），包含附件**元数据**；**不包含附件二进制**；不包含应用偏好设置（见 §9 Q4）。
6. 序列化 `data` → 计算 `dataSHA256` → 组装顶层对象 → 写入临时文件 → `fsync` → 原子移动到目标路径；目标已存在时询问「替换」。
7. 附件元数据缺失（行存在但文件被删）不影响备份：元数据仍然完整；恢复后该附件显示「文件缺失」警告。

**恢复（DAT-17）**

1. 入口：设置 → 数据 →「从备份恢复…」；菜单 `Veyra` →「从备份恢复…」。
2. `NSOpenPanel` 选择 `.veyra`（单文件 JSON）；同时接受 `.json`（内容必须含 `format: "veyra.backup"`）。
3. 校验：顶层 `format`、`formatVersion`、`schemaVersion`、`counts` 与 `data` 一致性、`dataSHA256`。
4. **Dry-run**：显示实体计数、附件元数据数、创建时间、来源 App 版本；按当前库计算冲突影响：
   - 将插入 N 条、将更新 N 条、将跳过 N 条、将删除 N 条（替换策略）。
   - 附件元数据将新增/更新/跳过 N 条。
   - **Dry-run 不写库**。
5. 选择策略（替换 / 合并 / 跳过重复）。
6. 确认后：
   - 先把当前库导出为 pre-restore 快照 JSON：`<Application Support>/Veyra/Backups/pre-restore-<timestamp>.veyra`（沙盒容器内）；
   - 在**单个写事务**中按策略替换/合并（批量 insert/delete + 一次 save）；
   - 校验计数与引用完整性；
   - 成功 → 立即生效，**不需要重启**；
   - 失败 → 回滚事务；若 save 已部分落地，则从快照恢复；提示「恢复失败，已回滚」。
7. 恢复完成后显示摘要（恢复的任务/清单/附件元数据数、跳过/合并数、警告）。
8. 若用户取消，不产生任何写入。

#### 4.1.3 单文件 JSON 契约（必须逐字实现）

**顶层结构**

```json
{
  "format": "veyra.backup",
  "formatVersion": 1,
  "schemaVersion": 3,
  "appVersion": "0.1.0",
  "createdAt": "2026-11-29T12:00:00+08:00",
  "counts": {
    "tasks": 123,
    "projects": 12,
    "tags": 8,
    "taskTags": 40,
    "checklistItems": 45,
    "projectGroups": 3,
    "sections": 9,
    "filters": 2,
    "repeatExceptions": 4,
    "notes": 6,
    "templates": 3,
    "attachments": 10,
    "habits": 2,
    "habitCheckins": 30,
    "focusSessions": 12,
    "countdowns": 1,
    "stickies": 0,
    "matrixProfiles": 1,
    "matrixQuadrants": 4,
    "activityItems": 0
  },
  "data": {
    "tasks": [ { "id": "…", "title": "…", "…": "…" } ],
    "projects": [ … ],
    "tags": [ … ],
    "taskTags": [ … ],
    "checklistItems": [ … ],
    "projectGroups": [ … ],
    "sections": [ … ],
    "filters": [ … ],
    "repeatExceptions": [ … ],
    "notes": [ … ],
    "templates": [ … ],
    "attachments": [ … ],
    "habits": [ … ],
    "habitCheckins": [ … ],
    "focusSessions": [ … ],
    "countdowns": [ … ],
    "stickies": [ … ],
    "matrixProfiles": [ … ],
    "matrixQuadrants": [ … ],
    "activityItems": [ … ]
  },
  "dataSHA256": "…"
}
```

**字段规则**

| 规则 | 说明 |
|---|---|
| 顶层 | 固定 8 个字段：`format`、`formatVersion`、`schemaVersion`、`appVersion`、`createdAt`、`counts`、`data`、`dataSHA256` |
| 字段名 | 与 Swift 属性名一致，`camelCase` |
| UUID | 字符串，保留原值；**不重新生成** |
| 日期 | ISO 8601 带时区偏移，如 `2026-11-29T10:00:00+08:00`；全天任务用 `2026-11-29` |
| 枚举 | `rawValue` 字符串（如 `TaskKind.text` → `"text"`） |
| JSON 子对象 | `recurrence`、`filterRule` 以对象输出，**不 base64** |
| 软删除 | 输出 `deletedAt`；恢复时按 tombstone 处理 |
| 附件 | 只输出元数据（`id`、`taskID`、`filename`、`localPath`、`fileSize`、`fileType`、`mimeType`、`createdAt`、`modifiedAt`、`deletedAt`）；**不包含二进制** |
| 未知字段 | 读取时忽略；写入时不产生 |
| 键顺序 | 写入时对 `data` 做**规范化 JSON**（见下），保证同一数据 SHA-256 稳定 |

**规范化 JSON 与 `dataSHA256`**

- `dataSHA256` = SHA-256(**规范化后的 `data` 对象的 UTF-8 字节**)，小写十六进制。
- 规范化规则：
  1. 对象键按 Unicode 码点字典序排序；
  2. 无多余空白（compact，不使用 `.prettyPrinted`）；
  3. 数字：整数按整数输出；本契约无浮点字段；
  4. 字符串：UTF-8；控制字符按 JSON 转义；`/` 是否转义由 `BackupCanonicalJSON` 统一决定，写入/读取必须一致；
  5. 数组保持原顺序；
  6. 使用同一份 `BackupCanonicalJSON` 工具在写入与读取两侧计算（禁止一侧用 `JSONEncoder`、另一侧用 `JSONSerialization`）。
- 推荐：`JSONSerialization.data(withJSONObject: data, options: [.sortedKeys])`；若 Foundation 版本行为不一致，以工具函数的单元测试快照为准。
- `counts` 必须与 `data` 实际数量逐项一致；不一致视为损坏，拒绝恢复。

**实体清单（20 个，全部必须出现在 `data`）**

| 实体 | 关键引用 | 说明 |
|---|---|---|
| `tasks` | `projectID`、`sectionID`、`parentID`、`seriesID` | 任务 |
| `projects` | `groupID` | 清单 |
| `tags` | — | 标签定义 |
| `taskTags` | `taskID`、`tagName` | 任务↔标签 join |
| `checklistItems` | `taskID` | 子任务 |
| `projectGroups` | — | 文件夹 |
| `sections` | `projectID` | 列表分组 = 看板列 |
| `filters` | — | 智能清单规则 |
| `repeatExceptions` | `taskID`/`seriesID` | 重复例外 |
| `notes` | `projectID` | 笔记 |
| `templates` | `projectID` | 模板 |
| `attachments` | `taskID` | **仅元数据**（含 `mimeType`） |
| `habits` | — | 习惯 |
| `habitCheckins` | `habitID` | 打卡 |
| `focusSessions` | `taskID` | 专注记录 |
| `countdowns` | — | 倒数日 |
| `stickies` | — | 便签 |
| `matrixProfiles` | — | 四象限视图 |
| `matrixQuadrants` | `profileID`、`taskID` | 四象限映射 |
| `activityItems` | `taskID` | 活动记录 |

**ID 稳定性**

- 备份/恢复**永远保留 UUID**；不重新生成、不压缩、不合并 ID。
- 引用完整性：恢复时校验所有 `projectID`/`sectionID`/`taskID`/`habitID`/`profileID` 都能在备份内找到；找不到的引用视为 warning，保留实体但把引用置空（任务落到收件箱）。
- 重复 ID（同一实体出现两次）：视为损坏，拒绝恢复。

**版本兼容**

| 情况 | 处理 |
|---|---|
| `formatVersion` = 1 | 接受 |
| `formatVersion` > 1 | 拒绝：「备份来自更新版本的 Veyra，请先升级应用」 |
| `schemaVersion` = 3 | 接受 |
| `schemaVersion` < 3 | 尝试现有迁移；无法迁移则拒绝（当前实现仅保证 v3） |
| `schemaVersion` > 3 | 拒绝：「备份来自更新版本，当前版本无法读取」 |
| 未知实体类型 | 拒绝（不允许静默丢弃） |
| 未知字段 | 忽略（向前兼容） |

#### 4.1.4 恢复冲突策略（三选一）

| 策略 | 行为 | 适用场景 | 数据风险 |
|---|---|---|---|
| **替换 Replace** | 当前库完全被备份覆盖；备份中没有的实体被删除 | 换机/重装/回滚到某一天 | 高；必须二次确认 + 自动快照 |
| **合并 Merge** | 按 ID 合并：不存在→插入；存在→`modifiedAt` 新者胜；子任务按 ID 并集；tombstone 按 `modifiedAt` 胜 | 两台设备各自录入后合并 | 中；可能产生重复标题 |
| **跳过重复 Skip duplicates** | 只插入当前不存在的 ID；已存在的实体完全不动 | 把旧备份补进当前库 | 低；最保守 |

**合并细则**

- 比较 `modifiedAt`；时间相等时**保留当前库**（避免无意义的抖动）。
- 任务：字段整体取新者；`checklistItems` 按 ID 并集，双方都有的行取 `modifiedAt` 新者。
- **附件（仅元数据）**：按 `modifiedAt` 新者胜；但 `localPath` 始终保留当前值（二进制不在备份里）；若当前无此附件，则使用备份的 `localPath`，文件缺失时显示警告。**不复制/覆盖文件。**
- 软删除：`deletedAt` 非空视为 tombstone；新 tombstone 胜过旧 live，反之亦然。
- 项目/标签/分组：同上；名称冲突不自动改名，保留各自的 ID。

**替换安全**

- 替换前强制快照（即使用户已确认）。
- 替换在单个写事务中完成；任何一步失败 → 回滚事务；若 save 已部分落地 → 从快照恢复。
- 替换后校验计数；不一致 → 从快照恢复并提示。
- **替换只替换数据库行，不删除/覆盖磁盘上的附件文件**；孤儿文件由现有 `purgeOrphanedAttachments` 处理；恢复后缺失的附件显示警告。

**快照保留**

- 目录：`<Application Support>/Veyra/Backups/`（沙盒容器内）。
- 文件名：`pre-restore-<yyyyMMdd-HHmmss>.veyra`。
- 保留最近 **3** 份或 **30 天**（先到者为准）；每次恢复前清理过期快照。

#### 4.1.5 UI 规格（对照 TickTick）

| 面 | TickTick | Veyra | 要求 |
|---|---|---|---|
| 入口 | Web：头像 → 设置 → 账号 → 备份与导入；Mac：设置 → 关联与导入 | 设置 → 数据；菜单 `Veyra` → 备份/恢复 | 本地等价；不做云端入口 |
| 备份 | 生成备份 → 下载 | 「立即备份…」→ `NSSavePanel` → 进度 → 摘要 | 进度可取消；摘要含计数 |
| 恢复 | 导入备份 → 选择合并/覆盖 | 「从备份恢复…」→ 校验 → **dry-run 预览** → 策略 → 确认 → **立即生效** | 无需重启；快照 + 回滚 |
| 视觉 | 设置分组卡片 | 沿用 `VeyraTheme` 卡片、12pt 圆角、13pt 正文 | 与现有设置页一致 |

**设置 → 数据 布局**

- 窗口 640×480；左侧分页「数据」；右侧三张卡片：
  1. **备份**：说明「备份包含全部任务、清单、笔记、模板与附件元数据」；按钮「立即备份…」；上次备份时间/路径（若有）。
  2. **恢复**：按钮「从备份恢复…」；说明「恢复前会自动创建当前数据的快照」。
  3. **导出 / 导入**：按钮「导出任务…」「导入 CSV…」「导入 iCal…」（导入在 M1.6-B1 启用；B1 未合并时可显示为禁用）。
- 底部：存储位置 `<Application Support>/Veyra/` + 「在 Finder 中显示」。

**备份 sheet**（520×360）

- 标题「备份 Veyra 数据」。
- 计数摘要（任务/清单/笔记/模板/附件元数据）。
- 目标路径（只读）+「更改…」。
- 按钮：取消 / 备份…（primary）。

**恢复 sheet**（620×460）

- Step 1 文件：拖放或选择 `.veyra`；显示文件名/大小/创建时间。
- Step 2 **Dry-run**：计数表 + 附件元数据数 + 冲突影响（插入/更新/跳过/删除）+ 来源版本。
- Step 3 策略：三个 radio（替换/合并/跳过重复）+ 风险说明；替换需勾选「我了解当前数据将被覆盖」。
- 按钮：取消 / 恢复…（primary）；完成后「完成」（**不需要重启**）。

#### 4.1.6 边界与错误态

| 场景 | 行为 |
|---|---|
| 备份目标不可写 | 提示「无法写入所选位置」，保留文件选择器 |
| 磁盘空间不足 | 提前检查可用空间（数据大小 × 1.2）；提示「需要 X MB，可用 Y MB」 |
| 备份过程中取消 | 删除半成品；不留下损坏文件 |
| 文件不是 `.veyra`/`.json` | 拒绝：「请选择 Veyra 备份文件（.veyra）」 |
| 顶层 `format` 不是 `veyra.backup` | 拒绝：「不是 Veyra 备份文件」 |
| `counts` 与 `data` 不一致 | 拒绝：「备份计数不一致，文件可能已损坏」 |
| `dataSHA256` 缺失/不匹配 | 拒绝：「备份校验失败，文件可能已损坏」 |
| `schemaVersion` 过新 | 拒绝并提示升级应用 |
| 快照写入失败 | **阻止恢复**；提示「无法创建恢复前快照」 |
| 事务失败 | 回滚；若部分落地则从快照恢复；提示「恢复失败，已回滚」 |
| 恢复后计数不一致 | 从快照恢复；提示「恢复校验失败，已回滚」 |
| 当前库为空 | 允许替换；dry-run 显示 0 → N |
| 备份包含未知实体 | 拒绝；不允许静默丢弃 |
| 附件文件缺失（仅元数据） | 不阻止备份/恢复；恢复后该附件显示「文件缺失」警告 |
| 替换后附件文件成为孤儿 | 不自动删除；由 `purgeOrphanedAttachments` 按既有策略清理 |

#### 4.1.7 双语文案要点

| key | en | zh-Hans |
|---|---|---|
| `data.title` | Data | 数据 |
| `data.backup.title` | Backup | 备份 |
| `data.backup.now` | Back Up Now… | 立即备份… |
| `data.backup.subtitle` | Back up all tasks, lists, notes, templates and attachment metadata. | 备份全部任务、清单、笔记、模板与附件元数据。 |
| `data.backup.last` | Last backup: %@ | 上次备份：%@ |
| `data.backup.progress` | Backing up… | 正在备份… |
| `data.backup.success` | Backup complete | 备份完成 |
| `data.restore.title` | Restore from Backup | 从备份恢复 |
| `data.restore.subtitle` | Restore tasks, lists, notes, templates and attachment metadata from a backup. | 从备份恢复任务、清单、笔记、模板与附件元数据。 |
| `data.restore.dryRun` | Dry-run preview | 预览（不写入） |
| `data.restore.preview` | Backup contains | 备份包含 |
| `data.restore.impact.insert` | %d will be added | 将新增 %d 条 |
| `data.restore.impact.update` | %d will be updated | 将更新 %d 条 |
| `data.restore.impact.skip` | %d will be skipped | 将跳过 %d 条 |
| `data.restore.impact.delete` | %d will be deleted | 将删除 %d 条 |
| `data.restore.strategy.replace` | Replace | 替换 |
| `data.restore.strategy.merge` | Merge | 合并 |
| `data.restore.strategy.skip` | Skip Duplicates | 跳过重复 |
| `data.restore.strategy.replace.warning` | Replace deletes everything not in the backup. A snapshot is created first. | 替换会删除备份中没有的数据。恢复前会自动创建快照。 |
| `data.restore.success` | Restore complete | 恢复完成 |
| `data.restore.rolledBack` | Restore failed. Your data was rolled back. | 恢复失败，数据已回滚。 |
| `data.restore.noRestart` | Your data is ready. No restart is needed. | 数据已恢复，无需重启。 |
| `data.export.title` | Export Tasks | 导出任务 |
| `data.import.title` | Import | 导入 |

#### 4.1.8 测试点

- 单元：实体编码/解码往返；日期/枚举/JSON 子对象；**规范化 JSON 与 dataSHA256**；版本拒绝；ID 保留；引用完整性；counts 一致性。
- 集成：备份 → 修改 → 恢复（替换/合并/跳过）→ 计数/关系/附件元数据一致；损坏 `data`/`dataSHA256`；counts 不一致；快照/回滚；**就地事务无需重启**。
- UI：设置入口、保存面板、进度取消、摘要、dry-run 预览、冲突影响、错误弹窗。
- 本地化：全部 key en/zh；日期格式；复数（1 条 / N 条）。
- 性能：10k 任务备份/恢复。

---

### 4.2 IMP-01 / IMP-02 / IMP-03 / IMP-04 / IMP-10 — 导出（M1.6-A）

**逐条索引**

| 编号 | 能力 | 规格位置 |
|---|---|---|
| IMP-01 | 导出 Markdown | §4.2.5 格式契约 + §4.2.11 测试点 |
| IMP-02 | 导出纯文本 / CSV | §4.2.3 CSV + §4.2.6 TXT |
| IMP-03 | 导出格式选择 | §4.2.2 范围/格式 + §4.2.7 预览 UI |
| IMP-04 | 导出预览 | §4.2.7 预览 UI + §5.2 AC-EX-12 |
| IMP-10 | 在 Finder 中查看 | §4.2.8 |
| REQ-DAT-005 | CSV/iCal/Markdown/TXT 导入导出（总） | §4.2 导出 + §4.3 导入（M1.6-B1）+ §5.2/§5.3 AC |

#### 4.2.1 用户故事

- 作为用户，我要把任务**导出成 CSV**，这样能在 Numbers/Excel 里做透视或迁移到其他工具。
- 作为用户，我要把任务**导出成 iCal**，这样能在系统日历里查看时间安排。
- 作为用户，我要把任务**导出成 Markdown**，这样能放进 Obsidian/Notion/仓库里长期保存。
- 作为用户，我要把任务**导出成 TXT**，这样能快速粘贴到任何地方。
- 作为用户，我要在导出前**预览前 20 行**，这样能确认范围和格式。
- 作为用户，我要在导出后**直接在 Finder 中看到文件**，这样不用翻目录。

#### 4.2.2 导出范围与格式选择

**范围（Scope）**

| 选项 | 含义 |
|---|---|
| 全部任务 | 所有清单的所有任务（含收件箱） |
| 当前清单 | 当前选中的清单；若选中文件夹，导出文件夹内全部清单 |
| 当前过滤器 | 当前选中的智能清单/过滤器；导出其匹配结果 |
| 当前任务 | 任务详情 `…` →「导出…」；只导出该任务（含子任务） |

**格式（Format）**

| 格式 | 扩展名 | 内容 | 附件 |
|---|---|---|---|
| CSV | `.csv` | 表格，RFC 4180 | 否 |
| iCal | `.ics` | VCALENDAR / VEVENT | 否 |
| Markdown | `.md` | 按清单/分组的标题与任务列表 | 否 |
| TXT | `.txt` | 纯文本缩进列表 | 否 |

**选项**

- 包含已完成（默认关；iCal 中已完成任务输出 `STATUS:COMPLETED`）。
- 包含已放弃（默认关；iCal 中输出 `STATUS:CANCELLED`）。
- 包含备注（默认开；CSV 的 `notes` 列、iCal 的 `DESCRIPTION`、MD/TXT 的缩进段落）。
- 包含子任务（默认开；CSV 写入 `checklist` 列，MD/TXT 嵌套列表）。
- 包含无日期任务（默认开）。
- 文件名：`Veyra-Export-YYYY-MM-DD.<ext>`；同一秒多次导出加 `-2`、`-3`。

**排除**

- 垃圾桶中的任务（`deletedAt != nil`）**永不导出**。
- Won't Do 任务默认不导出；可在选项中开启「包含已放弃」；iCal 输出 `STATUS:CANCELLED`。
- 笔记/模板/习惯/专注/倒数日/便签**不导出**（只在 JSON 备份里）。

#### 4.2.3 CSV 格式契约

**编码与分隔**

- UTF-8 **with BOM**（Excel 兼容）；导入时自动识别 BOM。
- 分隔符 `,`；字段含逗号/引号/换行时用 `"…"` 包裹，内部 `"` 转义为 `""`（RFC 4180）。
- 行尾 LF；可选 CRLF（导出固定 LF）。
- 表头固定为第一行，列顺序固定。

**列定义（顺序固定）**

| # | 列名 | 类型 | 说明 |
|---:|---|---|---|
| 1 | `id` | UUID | 便于往返/合并；导入时可空 |
| 2 | `title` | string | 必填 |
| 3 | `notes` | string | 可含换行 |
| 4 | `status` | enum | `normal` / `completed` / `wont_do` / `trashed` |
| 5 | `priority` | int | 0 无 / 1 低 / 2 中 / 3 高 |
| 6 | `due_date` | ISO 8601 | `2026-11-29T10:00:00+08:00`；全天 `2026-11-29` |
| 7 | `start_date` | ISO 8601 | 同上；可空 |
| 8 | `all_day` | bool | `true` / `false` |
| 9 | `project` | string | 清单名称；空 = 收件箱 |
| 10 | `section` | string | 分组名称；空 = 未分组 |
| 11 | `tags` | string | 分号分隔，如 `work;urgent` |
| 12 | `checklist` | string | 分号分隔，项前缀 `[ ]`/`[x]`，如 `[ ] 收集数据;[x] 发送` |
| 13 | `recurrence` | string | RRULE 字符串，如 `FREQ=WEEKLY;BYDAY=MO,WE;INTERVAL=1`；空 = 不重复 |
| 14 | `completed_at` | ISO 8601 | 完成时间；可空 |
| 15 | `created_at` | ISO 8601 | 创建时间 |
| 16 | `modified_at` | ISO 8601 | 修改时间 |

**导出规则**

- 按清单 → 分组 → 当前排序输出；每个清单前不加空行（CSV 是纯表格）。
- 空值输出空字符串；不省略列。
- 文本中的前导/尾随空格保留；不自动 trim 用户内容。
- 附件不输出。

#### 4.2.4 iCal 格式契约

**文件结构**

```
BEGIN:VCALENDAR
VERSION:2.0
PRODID:-//Veyra//Veyra 1.0//EN
CALSCALE:GREGORIAN
METHOD:PUBLISH
BEGIN:VEVENT
UID:<taskUUID>@veyra.local
DTSTAMP:20261129T120000Z
DTSTART;TZID=Asia/Shanghai:20261129T100000
DTEND;TZID=Asia/Shanghai:20261129T103000
SUMMARY:整理季度 OKR
DESCRIPTION:对齐团队目标，拆到可执行的里程碑。
STATUS:NEEDS-ACTION
PRIORITY:1
CATEGORIES:work,OKR
RRULE:FREQ=WEEKLY;BYDAY=MO,WE;INTERVAL=1
EXDATE;TZID=Asia/Shanghai:20261202T100000
BEGIN:VALARM
ACTION:DISPLAY
DESCRIPTION:整理季度 OKR
TRIGGER:-PT15M
END:VALARM
END:VEVENT
END:VCALENDAR
```

**字段映射**

| Veyra | iCal | 规则 |
|---|---|---|
| `id` | `UID` | `<uuid>@veyra.local` |
| `title` | `SUMMARY` | 转义 `,` `;` `\` `\n` |
| `notes` | `DESCRIPTION` | 同上 |
| `createdAt` | `DTSTAMP` | UTC |
| `dueDate` | `DTSTART` | 有 `startDate` 时 `DTSTART=startDate`、`DTEND=dueDate`；否则 `DTSTART=dueDate`，省略 `DTEND` |
| `isAllDay` | `DTSTART;VALUE=DATE` | 日期格式 `YYYYMMDD`；`DTEND` 为次日 |
| `priority` 0/1/2/3 | `PRIORITY` | 0→省略；1→9；2→5；3→1 |
| `status` normal | `STATUS:NEEDS-ACTION` | — |
| `status` completed | `STATUS:COMPLETED` | `COMPLETED:20261128T120000Z` |
| `status` wontDo | `STATUS:CANCELLED` | — |
| `tags` | `CATEGORIES` | 逗号分隔 |
| `recurrenceRule` | `RRULE` | 见下表 |
| `repeatExceptions` | `EXDATE` | 每个例外一行 |
| `reminderOffsets` | `VALARM` | 每个偏移一个 `VALARM`，`TRIGGER:-PT<n>M` |

**RRULE 映射**

| RecurrenceRule | RRULE |
|---|---|
| daily, interval n | `FREQ=DAILY;INTERVAL=n` |
| weekly, interval n, weekdays MO/WE | `FREQ=WEEKLY;INTERVAL=n;BYDAY=MO,WE` |
| monthly, interval n, monthDay 15 | `FREQ=MONTHLY;INTERVAL=n;BYMONTHDAY=15` |
| monthly, interval n, 第 2 个周二 | `FREQ=MONTHLY;INTERVAL=n;BYDAY=2TU` |
| yearly, interval n, 11/29 | `FREQ=YEARLY;INTERVAL=n;BYMONTH=11;BYMONTHDAY=29` |
| count n | 追加 `;COUNT=n` |
| until date | 追加 `;UNTIL=20261231T000000Z` |
| repeatFrom = completionDate | **不可表达** | 按 originalDate 导出，并在导出摘要中 warning |

**规则**

- 行折叠：每行 ≤75 octet，CRLF 续行以空格开头。
- 文本转义：`\` → `\\`，`;` → `\;`，`,` → `\,`，换行 → `\n`。
- 时区：优先用系统 TZID；无 TZID 时用本地时区；UTC 用 `Z`。
- 已完成/已放弃任务默认不导出；选项开启后输出对应 `STATUS`。
- 垃圾桶任务永不导出。

#### 4.2.5 Markdown 格式契约

```markdown
# 工作

## 待办

- [ ] [高] 整理季度 OKR · 📅 2026-11-29 10:00 · #工作 #OKR
  对齐团队目标，拆到可执行的里程碑。
  - [ ] 收集上季度数据
  - [ ] 和团队过一遍优先级

## 进行中

- [ ] [中] 评审设计稿 · 📅 2026-11-30 14:00 · #设计

## 已完成

- [x] 发布 1.4 版本 · ✅ 2026-11-28 · #发布
```

**规则**

- 一级标题 `# 清单名`；二级标题 `## 分组名`；未分组用 `## 未分组`；已完成任务放在 `## 已完成`。
- 任务行：`- [ ]` / `- [x]`；优先级前缀 `[高]`/`[中]`/`[低]`（无优先级省略）。
- 日期：`📅 YYYY-MM-DD HH:mm`（全天省略时间）；完成：`✅ YYYY-MM-DD`。
- 标签：行尾 `#tag`，空格分隔；标签中的空格替换为 `-`。
- 备注：任务行下一行缩进 2 空格；多行每行都缩进。
- 子任务：缩进 2 空格的 `- [ ]`。
- 空清单/空分组：保留标题，下面写 `_（空）_`。
- 文件末尾不加多余空行；UTF-8，LF。

#### 4.2.6 TXT 格式契约

```
工作
  待办
    [ ] [高] 整理季度 OKR | 2026-11-29 10:00 | #工作 #OKR
        对齐团队目标，拆到可执行的里程碑。
        [ ] 收集上季度数据
    [ ] [中] 评审设计稿 | 2026-11-30 14:00 | #设计
  进行中
    ...
个人
  未分组
    [ ] 买牛奶 | 2026-11-29 18:00 | #生活
```

**规则**

- 清单顶格；分组缩进 2 空格；任务缩进 4 空格；子任务缩进 8 空格。
- 完成任务 `[x]`；日期 `YYYY-MM-DD HH:mm`；标签 `#tag`。
- 备注缩进 8 空格。
- 清单之间空一行；UTF-8，LF。

#### 4.2.7 导出预览 UI

- Sheet 760×540。
- 左栏 260pt：范围（全部/当前清单/当前过滤器/当前任务）、格式（CSV/iCal/Markdown/TXT）、选项（包含已完成/已放弃/备注/子任务/无日期）、文件名。
- 右栏：预览，前 20 行；格式相关：
  - CSV：表格（列头 + 行）。
  - iCal：等宽 VEVENT 文本。
  - Markdown/TXT：等宽文本。
- 底部：取消 / 导出…（primary）。
- 导出中：进度条 + 取消；完成后 sheet 变为成功态：「已导出到 …」「在 Finder 中显示」「完成」。
- 预览为空：显示「当前范围没有可导出的任务」。

#### 4.2.8 在 Finder 中显示（IMP-10）

- 导出/备份成功后，`NSWorkspace.shared.activateFileViewerSelecting([url])`。
- 菜单 `Veyra` →「在 Finder 中显示最近导出」；最近路径存 `UserDefaults`（`data.lastExportURL`）。
- 文件已被删除：提示「文件已不存在」，按钮禁用。

#### 4.2.9 边界与错误态

| 场景 | 行为 |
|---|---|
| 范围为空 | 预览显示空态；导出按钮禁用 |
| 目标不可写 | 提示；保留 sheet |
| 文件已存在 | 询问替换 / 重命名 |
| 导出中取消 | 删除半成品；不留下损坏文件 |
| iCal 遇到不支持的 RRULE | 降级为单次 VEVENT；摘要 warning「N 条重复规则已降级」 |
| CSV 字段含非法 UTF-8 | 替换为 `�` 并 warning |
| 大文件（>100MB） | 显示进度；允许取消 |
| 磁盘空间不足 | 预检并提示 |

#### 4.2.10 双语文案要点

| key | en | zh-Hans |
|---|---|---|
| `export.title` | Export Tasks | 导出任务 |
| `export.scope` | Scope | 范围 |
| `export.scope.all` | All Tasks | 全部任务 |
| `export.scope.list` | Current List | 当前清单 |
| `export.scope.filter` | Current Filter | 当前过滤器 |
| `export.scope.task` | Current Task | 当前任务 |
| `export.format` | Format | 格式 |
| `export.format.csv` | CSV | CSV |
| `export.format.ical` | iCal | iCal |
| `export.format.markdown` | Markdown | Markdown |
| `export.format.txt` | Plain Text | 纯文本 |
| `export.includeCompleted` | Include completed | 包含已完成 |
| `export.includeWontDo` | Include won't do | 包含已放弃 |
| `export.includeNotes` | Include notes | 包含备注 |
| `export.includeChecklist` | Include subtasks | 包含子任务 |
| `export.includeNoDate` | Include tasks without a date | 包含无日期任务 |
| `export.preview` | Preview (first 20 rows) | 预览（前 20 行） |
| `export.save` | Export… | 导出… |
| `export.success` | Exported to %@ | 已导出到 %@ |
| `export.showInFinder` | Show in Finder | 在 Finder 中显示 |
| `export.empty` | No tasks to export in this scope. | 当前范围没有可导出的任务。 |
| `export.warning.downgraded` | %d recurrence rules were exported as single events. | %d 条重复规则已降级为单次事件。 |

#### 4.2.11 测试点

- 单元：CSV 转义/引号/BOM/日期；iCal 折叠/转义/RRULE/EXDATE/VALARM；Markdown/TXT 渲染。
- 集成：四种格式导出 → 用 Numbers/Calendar/TextEdit/Markdown 编辑器打开；往返字段对比。
- UI：范围切换、格式切换、选项、预览、取消、Finder。
- 本地化：全部 key；日期格式；复数。
- 性能：10k 任务导出。

---

### 4.3 REQ-DAT-005 — 导入（CSV / iCal）

> **⚠️ 交付分期：M1.6-B1（进行中）**
> 本节全部内容与 `AC-IM-*` **不在 M1.6-A 验收范围**。M1.6-A 只验收备份/恢复 + 导出。
> 保留本节是为了让 B1 直接开工，不需要重新写规格。

#### 4.3.1 用户故事

- 作为用户，我要把 Excel/Numbers 导出的 CSV **映射字段后导入**，这样能从其他工具迁移。
- 作为用户，我要在导入前**预览前 20 行**，这样能发现日期/清单/标签映射错误。
- 作为用户，我要选择**跳过/覆盖/新建**的冲突策略，这样不会产生重复任务。
- 作为用户，我要在导入失败时**看到具体行号和原因**，这样能修正文件后重试。
- 作为用户，我要导入 iCal 日历文件，这样能把会议/日程变成任务。

#### 4.3.2 CSV 导入流程

1. 入口：设置 → 数据 →「导入 CSV…」。
2. 选择文件；检测编码（BOM/UTF-8/GB18030）与分隔符（`,`/`;`/Tab）。
3. 解析表头；自动映射（大小写不敏感、支持中英文别名）：
   - 标题：`title`/`标题`/`subject`/`task`
   - 备注：`notes`/`备注`/`description`
   - 截止：`due_date`/`due`/`截止日期`/`date`
   - 开始：`start_date`/`start`/`开始日期`
   - 优先级：`priority`/`优先级`
   - 清单：`project`/`清单`/`list`
   - 分组：`section`/`分组`
   - 标签：`tags`/`标签`
   - 状态：`status`/`状态`
   - 完成：`completed_at`/`完成时间`
   - 重复：`recurrence`/`重复`/`rrule`
4. 必填：`title`；缺失则阻止进入下一步。
5. 预览：前 20 行 + 解析后的日期/优先级/清单；错误行标红并显示行号。
6. 冲突策略：
   - **跳过重复**：按 `(title, dueDate, project)` 自然键；已存在则跳过。
   - **覆盖**：同键存在则更新现有任务。
   - **新建**：总是创建新任务（可能重复）。
   - 若 CSV 含 `id` 列：优先按 ID 判断；ID 存在则按策略处理。
7. 确认 → 导入 → 报告（成功 N、跳过 N、错误 N、警告 N）。
8. 导入前自动创建快照（复用 M1.6-A 的 `Backups/` 机制），失败可回滚。

#### 4.3.3 iCal 导入流程

1. 入口：设置 → 数据 →「导入 iCal…」。
2. 选择 `.ics`；解析 `VCALENDAR` → `VEVENT`。
3. 映射：
   - `SUMMARY` → title（必填；缺失则用「无标题」并 warning）
   - `DTSTART`/`DTEND`/`DUE` → `startDate`/`dueDate`；`VALUE=DATE` → 全天
   - `DESCRIPTION` → notes
   - `STATUS` → normal/completed/wontDo
   - `PRIORITY` → 1/2/3（9→1，5→2，1→3）
   - `CATEGORIES` → tags
   - `RRULE` → `RecurrenceRule`（支持子集；不支持则降级为单次 + warning）
   - `EXDATE` → `RepeatException`
   - `VALARM` → `reminderOffsets`
4. 预览：事件数、可解析数、降级数、错误数。
5. 冲突策略：按 `UID`（若存在）或 `(SUMMARY, DTSTART)` 自然键；跳过/覆盖/新建。
6. 确认 → 导入 → 报告。

#### 4.3.4 冲突策略（导入）

| 策略 | CSV | iCal |
|---|---|---|
| 跳过重复 | 自然键已存在 → 跳过 | UID/自然键已存在 → 跳过 |
| 覆盖 | 更新现有任务的字段 | 同上 |
| 新建 | 总是创建 | 总是创建 |

- 默认：**跳过重复**（最安全）。
- 覆盖前显示将更新的条数；需二次确认。

#### 4.3.5 错误报告

- 每个错误：`行号 / 列 / 原因 / 原始值`。
- 最多显示 50 条；「导出错误报告…」保存为 `.csv`。
- 默认**原子导入**：任一必填错误 → 全部不导入；用户可勾选「跳过错误行并继续」。
- 日期解析失败：该行标红；不静默改成今天。
- 未知清单：自动创建（名称去重，加 ` (2)`）。
- 未知标签：自动创建。
- 循环引用（parentID 指向自身/后代）：拒绝该行并报告。

#### 4.3.6 UI 规格

**导入 sheet**（760×560，三步）

- Step 1 文件：拖放区 +「选择文件…」；显示文件名/大小/编码/分隔符（CSV）。
- Step 2 映射（CSV）：左列 CSV 表头，右列 Veyra 字段下拉；必填项标红；预览表前 20 行。
- Step 2 预览（iCal）：事件数/降级数/错误数；事件列表。
- Step 3 确认：冲突策略 radio；「跳过错误行」checkbox；导入按钮。
- 进度：进度条 + 已处理行数；可取消（已写入的行回滚）。
- 完成：报告（成功/跳过/错误/警告）+「导出错误报告…」+「完成」。

#### 4.3.7 边界与错误态

| 场景 | 行为 |
|---|---|
| 编码无法识别 | 提示「无法识别文件编码，请另存为 UTF-8」 |
| 分隔符无法识别 | 让用户手选 `,`/`;`/Tab |
| 表头缺失 | 阻止进入映射；提示第一行必须是表头 |
| 必填列缺失 | 阻止下一步；标红 |
| 日期格式歧义（MM/dd vs dd/MM） | 预览显示解析结果；提供「月/日」「日/月」切换 |
| 时区缺失 | 用本地时区；warning |
| RRULE 不支持 | 降级单次；warning |
| 循环引用 | 拒绝该行；报告 |
| 文件过大 | 进度 + 可取消；>100MB 提示 |
| 导入中断 | 回滚已写入行；保留快照 |

#### 4.3.8 双语文案要点

| key | en | zh-Hans |
|---|---|---|
| `import.csv.title` | Import CSV | 导入 CSV |
| `import.ical.title` | Import iCal | 导入 iCal |
| `import.step.file` | Choose File | 选择文件 |
| `import.step.mapping` | Map Fields | 映射字段 |
| `import.step.confirm` | Confirm | 确认 |
| `import.required` | Required | 必填 |
| `import.conflict.skip` | Skip duplicates | 跳过重复 |
| `import.conflict.overwrite` | Overwrite existing | 覆盖现有 |
| `import.conflict.create` | Always create new | 总是新建 |
| `import.skipErrors` | Skip invalid rows and continue | 跳过错误行并继续 |
| `import.report.success` | Imported %d | 已导入 %d 条 |
| `import.report.skipped` | Skipped %d | 跳过 %d 条 |
| `import.report.errors` | Errors %d | 错误 %d 条 |
| `import.report.warnings` | Warnings %d | 警告 %d 条 |
| `import.report.export` | Export Error Report… | 导出错误报告… |
| `import.error.encoding` | Unable to detect the file encoding. Save it as UTF-8 and try again. | 无法识别文件编码，请另存为 UTF-8 后重试。 |
| `import.error.row` | Row %d: %@ | 第 %d 行：%@ |
| `import.error.circular` | Row %d: a task cannot be its own subtask. | 第 %d 行：任务不能是自己的子任务。 |

#### 4.3.9 测试点

- 单元：编码检测、分隔符、表头别名、日期解析、自然键、冲突策略、循环引用。
- 集成：CSV → 导入 → 计数/字段；iCal → 导入 → VEVENT/RRULE；错误报告；回滚。
- UI：三步向导、映射、预览、进度、报告。
- 本地化：全部 key；复数；日期格式。
- 性能：10k 行 CSV。

### 4.3A 分享任务（IMP-11，M1.6-B2）

#### 4.3A.1 用户故事

- 作为用户，我要把一条任务**分享为文本**，这样能快速发给同事、粘进聊天或笔记。
- 作为用户，我要把一条任务**分享为图片卡片**，这样能发朋友圈/群聊/白板，不用截图。
- 作为用户，我要在**任务详情 `…` 和列表右键菜单**都能找到分享，这样不用切换入口。
- 作为用户，我要在分享前**选择文本/图片、是否包含本地链接**，这样不会泄露不必要的信息。
- 作为用户，我要在**深色模式**下也得到可读的图片卡片，这样不会出现白底刺眼。

#### 4.3A.2 行为规格

**入口**

| 入口 | 行为 |
|---|---|
| 任务详情 `…` →「分享…」 | 打开分享 sheet；默认「文本」 |
| 任务行右键 →「分享…」 | 同上；对当前行任务 |
| 列表多选 → 批量条「分享…」 | **P2，本轮不做**；本轮只做单任务 |

**分享 sheet**

1. 标题「分享任务」。
2. 分段控件：`文本` / `图片`。
3. 预览区：
   - 文本：普通文本预览（等宽可选），最多 12 行，可滚动。
   - 图片：卡片缩略图（按 1080×1350 等比缩小）。
4. 选项（仅文本）：`包含本地链接`（`veyra://task/<uuid>`，默认关）。
5. 按钮：取消 / 分享…（primary）。
6. 点击「分享…」→ `NSSharingServicePicker`，锚定到按钮；系统分享面板接管。
7. 分享完成或取消 → 关闭 sheet；清理临时图片文件。

**文本格式（固定）**

```text
整理季度 OKR

清单: 工作
截止: 2026年11月29日 10:00
优先级: 高
标签: #工作 #OKR

对齐团队目标，拆到可执行的里程碑。

子任务
- [ ] 收集上季度数据
- [ ] 和团队过一遍优先级
```

- 字段顺序：标题 → 空行 → 清单/截止/优先级/标签 → 空行 → 备注 → 空行 → 子任务。
- 空字段省略整行；不输出「无」。
- 日期按当前语言 `Date.FormatStyle`；全天省略时间。
- 标签以 `#` 开头，空格分隔。
- 子任务 `- [ ]` / `- [x]`，按 `sortOrder`。
- 末尾不加多余空行。
- 「包含本地链接」开启时，在末尾追加空行 + `veyra://task/<uuid>`。
- 文本编码 UTF-8；换行 LF。

**图片卡片（固定）**

| 项 | 规格 |
|---|---|
| 逻辑尺寸 | **540×675 pt**（4:5） |
| 输出像素 | **1080×1350 px**（@2x）；可选 @3x 1620×2025 |
| 格式 | PNG，sRGB，透明圆角外区域 |
| 圆角 | 24pt；内边距 48pt |
| 背景 | 浅色 `#F7F7FA` / 深色 `#1C1C1E`；跟随当前外观 |
| 强调色 | `VeyraTheme.accent`（浅 `#5B5BD6` / 深 `#8B8BF0`） |
| 顶部 | 左：Veyra 标识 + 清单名（13pt，secondary）；右：日期（11pt，tertiary） |
| 标题 | 40pt semibold，最多 2 行，超出 `…` |
| 元数据 | 截止 / 优先级 / 标签 chip（最多 3 个标签，超出 `+N`） |
| 备注 | 20pt，最多 6 行，超出 `…` |
| 子任务 | 最多 6 条，checkbox + 标题；超出显示「还有 N 项」 |
| 底部 | 左：`Veyra`；右：`本地数据`（10pt，tertiary） |
| 分隔 | 标题下 1pt 分隔线（`Color.primary.opacity(0.08)`） |

- 图片不包含：附件缩略图、用户头像、本地路径、UUID。
- 深色模式必须单独渲染验证；不允许浅色卡片直接反色。
- 渲染使用 `ImageRenderer`；在后台生成，主线程只更新预览。

**分享面板来源**

- `NSSharingServicePicker(items: [item], ...)`，`item` 为：
  - 文本：`String`。
  - 图片：临时 PNG 的 `URL`（文件名 `Veyra-Task-<shortTitle>.png`）。
- 图片临时文件写入 `NSTemporaryDirectory()/Veyra-Share/<uuid>.png`；sheet 关闭后删除。
- 分享面板标题：「分享任务」；不额外添加自定义服务。

**菜单项位置与禁用态**

- 任务详情 `…`：放在「复制链接」之后、「管理模板…」之前。
- 列表行右键：放在「复制任务」之后、「置顶」之前。
- 图标：`square.and.arrow.up`。
- 禁用：未选中任务、任务在垃圾桶、任务未落库（`modelContext == nil`）。
- 键盘：`⌘⇧S` 打开分享 sheet（不占用系统「保存」）。

#### 4.3A.3 UI 规格

| 面 | 规格 |
|---|---|
| Sheet 尺寸 | 480×360 |
| 分段控件 | `文本` / `图片`，宽 200pt |
| 预览区 | 文本：等宽 12pt，最多 12 行；图片：缩略图最大 240×300pt |
| 选项 | `包含本地链接` checkbox（仅文本启用） |
| 按钮 | 取消（普通）/ 分享…（primary） |
| 深色模式 | 跟随系统；预览区与图片卡片分别验证 |
| 无障碍 | 分段控件/checkbox/按钮均有 label；预览区 `accessibilityLabel` 概述内容 |

#### 4.3A.4 边界与错误态

| 场景 | 行为 |
|---|---|
| 任务无备注/无标签/无截止 | 对应行省略；文本仍可分享 |
| 标题超长 | 文本保留全文；图片 2 行截断 + `…` |
| 备注超长 | 文本保留全文；图片 6 行截断 + `…` |
| 子任务 >6 | 文本全部输出；图片前 6 条 + 「还有 N 项」 |
| 标签 >3 | 文本全部输出；图片前 3 个 + `+N` |
| 任务在垃圾桶 | 菜单项禁用 |
| 任务在分享过程中被删除 | sheet 关闭；提示「任务已不存在」 |
| 图片渲染失败 | 提示「无法生成图片」；保留文本分享 |
| 分享面板取消 | 不报错；清理临时文件 |
| 临时目录不可写 | 提示「无法创建分享图片」；保留文本分享 |
| 深色模式 | 图片卡片使用深色背景；对比度 ≥4.5:1 |
| 中文/emoji/长英文单词 | 正常换行；不截断 emoji；不产生横向滚动 |

#### 4.3A.5 双语文案 key 表

| key | en | zh-Hans |
|---|---|---|
| `share.task` | Share Task | 分享任务 |
| `share.text` | Text | 文本 |
| `share.image` | Image | 图片 |
| `share.includeLink` | Include local link | 包含本地链接 |
| `share.preview` | Preview | 预览 |
| `share.action` | Share… | 分享… |
| `share.image.error` | Unable to generate the image. | 无法生成图片。 |
| `share.temp.error` | Unable to create a temporary image file. | 无法创建临时图片文件。 |
| `share.taskMissing` | This task no longer exists. | 任务已不存在。 |
| `share.moreChecklist` | %d more | 还有 %d 项 |
| `share.moreTags` | +%d | +%d |
| `share.footer.local` | Local data | 本地数据 |

#### 4.3A.6 测试点

- 单元：文本格式快照（中/英、空字段、全天/时间、标签、子任务）；图片卡片尺寸/像素/深色；长标题/备注/标签/子任务截断；临时文件清理。
- 集成：详情菜单/右键菜单入口；分享 sheet 文本/图片切换；`NSSharingServicePicker` items 正确；任务删除后禁用。
- UI：sheet 尺寸、分段、预览、checkbox、深色、VoiceOver。
- 本地化：全部 key；日期/复数。

#### 4.3A.7 AC 编号

| AC | 陈述 | 层级 | 优先级 |
|---|---|---|---|
| AC-SH-01 | 任务详情 `…` 与列表右键均有「分享…」，位置/图标/禁用态正确 | UI | P0 |
| AC-SH-02 | 分享 sheet 可切换文本/图片；预览正确 | UI | P0 |
| AC-SH-03 | 文本格式与 §4.3A.2 一致；空字段省略；日期/标签/子任务正确 | U | P0 |
| AC-SH-04 | 「包含本地链接」开启时追加 `veyra://task/<uuid>`；关闭时不追加 | U | P1 |
| AC-SH-05 | 图片输出 1080×1350 PNG；内容/字号/内边距/圆角符合规格 | U | P0 |
| AC-SH-06 | 图片深色模式可读；浅色/深色分别有快照 | U | P1 |
| AC-SH-07 | 长标题/备注/标签/子任务按规格截断；不溢出 | U | P1 |
| AC-SH-08 | 分享面板 items 正确（文本 String / 图片 URL）；取消无报错 | I | P0 |
| AC-SH-09 | 临时图片在 sheet 关闭后删除；渲染失败可回退文本 | I | P1 |
| AC-SH-10 | 全部 key en/zh；VoiceOver label 完整 | L | P1 |

---

### 4.3B 打印任务列表（IMP-05/06，M1.6-B2）

> M1.6-C 已落地**单任务打印**（`TaskPrintDocument` + `TaskPrintPaginator`）。本节是**列表打印**的产品化规格；单任务打印保留，列表打印按本节补齐。

#### 4.3B.1 用户故事

- 作为用户，我要**打印当前清单/过滤器**，这样能贴在墙上或放进纸质笔记本。
- 作为用户，我要选择**仅标题**（紧凑清单）或**标题+内容**（详细版），这样按需要控制纸张。
- 作为用户，我要选择**是否包含已完成**，这样不会把历史任务混进来。
- 作为用户，我要**页眉显示清单名、页脚显示页码**，这样装订后不乱。
- 作为用户，我要**10k 任务也能打印**，不会卡死或丢页。

#### 4.3B.2 入口与模式

> 以下为默认行为；Q11（是否默认包含已完成）待 PM 确认，若改默认值需同步 §4.3B.4 与 AC-PR-05。

**入口**

| 入口 | 行为 |
|---|---|
| `文件 → 打印…`（⌘P） | 列表聚焦时打印当前清单/过滤器；详情聚焦时打印当前任务 |
| 列表工具栏 `…` →「打印…」 | 打印当前范围 |
| 任务详情 `…` →「打印…」 | 打印当前任务（M1.6-C 行为） |

**模式**

| 模式 | 内容 | 适用 |
|---|---|---|
| 仅标题 | checkbox + 标题（最多 2 行）+ 截止 + 优先级 | 紧凑清单、墙面贴纸 |
| 标题+内容 | 标题 + 元数据 + 备注（最多 8 行）+ 子任务（最多 10 条） | 详细版、会议材料 |

**范围**

- 当前清单 / 当前过滤器 / 当前搜索结果。
- 若从任务详情进入：只打印该任务。
- 「包含已完成」默认关；开启后按当前排序插入。
- 「包含子任务」仅标题+内容模式可用；默认开。
- 垃圾桶任务永不打印。

#### 4.3B.3 页面规则

| 项 | 规格 |
|---|---|
| 纸张 | A4（默认）/ Letter；可在打印面板修改 |
| 方向 | 纵向（默认）/ 横向 |
| 页边距 | 20mm（默认）；打印面板可改 |
| 页眉 | 左：清单名/过滤器名；右：`Veyra`；9pt secondary；下方 0.5pt 分隔线 |
| 页脚 | 左：打印日期；中：`第 X 页 / 共 Y 页`；右：`本地数据`；9pt secondary |
| 分页 | 行不可跨页；标题+内容块不可跨页；块高于一页时按段落拆分并在续页重复标题 |
| 页码 | 从 1 开始；与 `NSPrintOperation.currentPage` 一致 |
| 空范围 | 打印按钮禁用；提示「当前范围没有可打印的任务」 |
| 10k 任务 | 先估算页数；>200 页时二次确认；后台渲染 + 进度 + 可取消 |
| 预览 | `NSPrintPanel` 自带预览；不额外做自定义预览 |

#### 4.3B.4 UI 规格

**打印选项 sheet**（480×360）

- 标题「打印任务」。
- 范围（只读）：当前清单/过滤器/搜索结果。
- 模式：radio `仅标题` / `标题+内容`。
- 选项：`包含已完成`、`包含子任务`（仅内容模式）。
- 纸张：`A4` / `Letter`；方向：`纵向` / `横向`。
- 按钮：取消 / 继续…（primary）→ `NSPrintPanel`。
- 10k/超大范围：显示「将打印约 N 页」+ 二次确认。

#### 4.3B.5 边界与错误态

| 场景 | 行为 |
|---|---|
| 空列表 | 禁用打印；提示 |
| 标题超长 | 最多 2 行，超出 `…`；不撑破行高 |
| 备注超长 | 最多 8 行，超出 `…` |
| 子任务 >10 | 前 10 条 + 「还有 N 项」 |
| 无打印机 | `NSPrintPanel` 显示系统错误；不崩溃 |
| 用户取消打印 | 不生成 PDF/不修改数据 |
| 10k 任务 | 后台分页；进度；>200 页二次确认 |
| 深色模式 | 打印始终使用浅色纸张配色；不受深色影响 |
| 分页边界 | 行/块不跨页；续页重复标题；页码连续 |

#### 4.3B.6 双语文案 key 表

| key | en | zh-Hans |
|---|---|---|
| `print.title` | Print Tasks | 打印任务 |
| `print.mode` | Mode | 模式 |
| `print.mode.titleOnly` | Title only | 仅标题 |
| `print.mode.titleAndContent` | Title & content | 标题+内容 |
| `print.includeCompleted` | Include completed | 包含已完成 |
| `print.includeChecklist` | Include subtasks | 包含子任务 |
| `print.paper` | Paper | 纸张 |
| `print.orientation` | Orientation | 方向 |
| `print.portrait` | Portrait | 纵向 |
| `print.landscape` | Landscape | 横向 |
| `print.continue` | Continue… | 继续… |
| `print.empty` | No tasks to print in this scope. | 当前范围没有可打印的任务。 |
| `print.pageEstimate` | About %d pages | 约 %d 页 |
| `print.tooMany` | This will print about %d pages. Continue? | 将打印约 %d 页，是否继续？ |
| `print.header.local` | Local data | 本地数据 |
| `print.page` | Page %d of %d | 第 %d 页 / 共 %d 页 |

#### 4.3B.7 测试点

- 单元：仅标题/内容文本快照；分页不跨行/不跨块；页眉页脚；页码；10k 分页。
- 集成：当前清单/过滤器/搜索结果；包含已完成；包含子任务；空范围；取消。
- UI：打印选项 sheet；NSPrintPanel；10k 确认；深色无关。
- 本地化：全部 key；日期/页码复数。

#### 4.3B.8 AC 编号

| AC | 陈述 | 层级 | 优先级 |
|---|---|---|---|
| AC-PR-01 | `文件 → 打印…` / 工具栏 / 详情三个入口可用 | UI | P0 |
| AC-PR-02 | 仅标题模式输出 checkbox + 标题 + 截止 + 优先级 | U | P0 |
| AC-PR-03 | 标题+内容模式输出元数据 + 备注 + 子任务 | U | P0 |
| AC-PR-04 | 范围（清单/过滤器/搜索/当前任务）正确 | I | P0 |
| AC-PR-05 | 「包含已完成」「包含子任务」开关生效 | I | P1 |
| AC-PR-06 | 页眉（清单名/Veyra）、页脚（日期/页码/本地数据）正确 | U | P0 |
| AC-PR-07 | 分页不跨行/不跨块；续页重复标题；页码连续 | U | P0 |
| AC-PR-08 | 空范围禁用；10k 任务后台渲染 + >200 页确认 | I | P1 |
| AC-PR-09 | 打印取消/无打印机不崩溃、不修改数据 | I | P1 |
| AC-PR-10 | 全部 key en/zh；VoiceOver label 完整 | L | P1 |

---

### 4.3C URL Scheme（M1.6-B2）

#### 4.3C.1 用户故事

- 作为用户，我要从浏览器/终端/Shortcuts 用 `veyra://add?...` **创建任务**，这样不用切到 App 手动输入。
- 作为用户，我要用 `veyra://task/<uuid>` **打开指定任务**，这样能把链接放在笔记/邮件里。
- 作为用户，我要「复制链接」得到的 URL **在 App 未启动时也能打开**，这样冷启动不丢。
- 作为用户，我要非法链接**给出明确错误**，而不是崩溃或创建半条数据。

#### 4.3C.2 URL 契约

> 以下为默认行为；Q12（`project` 不存在时的去向）与 Q13（重复参数策略）待 PM 确认，若改默认值需同步 §4.3C.3 与对应 AC。

**创建任务**

```
veyra://add?title=<title>&notes=<notes>&due=<ISO8601>&priority=<0-3>&project=<name>&tags=<a,b>&allDay=<true|false>
```

| 参数 | 必填 | 类型/上限 | 规则 |
|---|---|---|---|
| `title` | **是** | string，≤500 字符 | trim 后非空；去除控制字符 |
| `notes` | 否 | string，≤4,000 字符 | 保留换行；与 8KB URL 上限匹配 |
| `due` | 否 | ISO 8601 | `2026-11-29T10:00:00+08:00` 或 `2026-11-29`；非法 → 拒绝 |
| `allDay` | 否 | `true`/`false` | 默认由 `due` 推断（date-only → true） |
| `priority` | 否 | `0`/`1`/`2`/`3` 或 `none`/`low`/`medium`/`high` | 默认 0 |
| `project` | 否 | string，≤200 字符 | 清单名，大小写不敏感匹配；找不到 → 收件箱 + warning |
| `tags` | 否 | 逗号分隔，≤10 个 | 去重；缺失标签自动创建 |

**打开任务**

```
veyra://task/<uuid>
```

- `uuid` 必须是合法 UUID；非法 → 拒绝。
- 找到任务 → 前置窗口、选中任务、打开详情。
- 找不到 → 提示「任务不存在」，不改变当前选择。

**编码规则**

- UTF-8 百分号编码；空格用 `%20`（`+` 视为字面加号）。
- 非法 `%` 序列、超长 URL（>8KB）、重复参数 → 拒绝。
- 参数名大小写敏感（统一小写）；值按原样保留。
- 中文/emoji 正常解码；NUL/控制字符拒绝。

#### 4.3C.3 错误处理

| 场景 | 行为 |
|---|---|
| 缺少 `title` | 提示「缺少任务标题」；不创建 |
| `title` 为空/全空白 | 同上 |
| `due` 无法解析 | 提示「日期格式无法识别」；不创建 |
| `priority` 越界 | 提示「优先级无效」；不创建 |
| `project` 不存在 | 落收件箱；提示「清单不存在，已放入收件箱」 |
| `tags` 含非法字符 | 创建合法部分；非法项忽略 + warning |
| UUID 非法/任务不存在 | 提示「任务不存在」；不改变选择 |
| 未知 host/path | 提示「无法识别的 Veyra 链接」 |
| App 未启动 | 启动后执行；store 未就绪时排队，就绪后执行 |
| 重复触发 | 每次创建新任务；不幂等（与 TickTick 行为一致） |
| 冷启动崩溃 | 不创建半条数据；启动后可重试 |

#### 4.3C.4 与「复制链接」的关系

- 任务详情 `…` →「复制链接」写入 `veyra://task/<uuid>`（M1.6-C 已实现）。
- URL Scheme handler 是这条链接的**消费端**：
  - App 运行中：立即前置窗口、选中任务、打开详情。
  - App 未运行：启动 → 等待 store/容器就绪 → 选中任务 → 打开详情。
- 复制链接对未落库任务返回 `nil`，菜单项禁用（M1.6-C 行为）。

#### 4.3C.5 注册方式

- `Info.plist` / XcodeGen `project.yml`：

```xml
<key>CFBundleURLTypes</key>
<array>
  <dict>
    <key>CFBundleURLName</key>
    <string>com.veyra.app</string>
    <key>CFBundleURLSchemes</key>
    <array>
      <string>veyra</string>
    </array>
    <key>CFBundleTypeRole</key>
    <string>Viewer</string>
  </dict>
</array>
```

- XcodeGen：`targets.Veyra.info.properties.CFBundleURLTypes`（或 `INFOPLIST_KEY_...` 生成后校验）。
- 处理：`VeyraApp` / `ContentView` 使用 `.onOpenURL`；解析后交给 `AppModel.handleIncomingURL(_:)`。
- 冷启动：`.onOpenURL` 在 scene ready 后回调；若 store 未就绪，放入 `pendingIncomingURL`，在 `onAppear`/`task` 中消费。
- 只注册 `veyra`，不注册 `http/https`；不打开任意外部 URL。

#### 4.3C.6 安全与隐私

- 只接受 `veyra://add` 与 `veyra://task/<uuid>`；其他 path 一律拒绝。
- 不执行 shell、不读文件路径、不发起网络请求。
- 日志只记录 scheme/host/参数名，不记录 `title/notes` 正文。
- URL 长度上限 8KB；参数数量上限 20。
- 创建任务仍走正常校验/撤销栈；失败不产生半条数据。

#### 4.3C.7 测试点

- 单元：URL 解析（中文/emoji/空格/`+`/非法 `%`/重复参数/超长）；参数校验；错误分类。
- 集成：`veyra://add` 创建任务（各字段）；`veyra://task/<uuid>` 打开任务；冷启动；任务不存在；复制链接往返。
- UI：错误弹窗；前置窗口；选中任务；详情打开。
- 注册：`CFBundleURLTypes` 存在；`veyra` scheme 可被系统识别。

#### 4.3C.8 AC 编号

| AC | 陈述 | 层级 | 优先级 |
|---|---|---|---|
| AC-URL-01 | `veyra://add` 创建任务；title 必填；notes/due/priority/project/tags/allDay 正确映射 | I | P0 |
| AC-URL-02 | 百分号编码/中文/emoji/空格/`+` 解码正确；非法 `%` 拒绝 | U | P0 |
| AC-URL-03 | 重复参数/超长 URL/超多参数拒绝；不创建半条数据 | U | P1 |
| AC-URL-04 | `veyra://task/<uuid>` 打开任务；App 运行中前置窗口/选中/详情 | I | P0 |
| AC-URL-05 | 冷启动 URL 在 store 就绪后执行；不丢失 | I | P0 |
| AC-URL-06 | 任务不存在/UUID 非法/未知 path 提示明确；不崩溃 | I | P0 |
| AC-URL-07 | `project` 不存在落收件箱 + warning；`tags` 缺失自动创建 | I | P1 |
| AC-URL-08 | `CFBundleURLTypes` 注册 `veyra`；系统可识别 | I | P0 |
| AC-URL-09 | 日志不含 title/notes；不发起网络请求；不执行任意 URL | U | P1 |
| AC-URL-10 | 全部错误文案 en/zh；VoiceOver 可读 | L | P1 |

---

### 4.4 设置 → 数据（UI 汇总）

| 区块 | 控件 | 交付 | 说明 |
|---|---|---|---|
| 备份 | 「立即备份…」 | M1.6-A | 打开 `NSSavePanel` |
| 恢复 | 「从备份恢复…」 | M1.6-A | 打开 `NSOpenPanel` |
| 导出 | 「导出任务…」 | M1.6-A | 打开导出 sheet |
| 导入 | 「导入 CSV…」「导入 iCal…」 | M1.6-B1 | B1 未合并时可显示为禁用 |
| 存储 | 路径 + 「在 Finder 中显示」 | M1.6-A | 只读 |
| 说明 | 「数据只保存在这台 Mac 上。备份包含附件元数据。」 | M1.6-A | 静态文案 |

**对照 TickTick**：TickTick 的「关联与导入」包含备份、导入、从其他应用导入、日历订阅；任务详情 `…` 有「导出」。Veyra 保留本地备份/导出/导入，不做云端与第三方来源；任务详情 `…` 增加「导出…」（范围=当前任务），与 TickTick 的入口一致。视觉上沿用现有设置卡片，不新增导航层级。

---

### 4.5 数据安全原则（横切）

| 原则 | 要求 |
|---|---|
| 本地优先 | 备份/导出/导入全流程**不联网**；无遥测、无分析、无云上传 |
| 文件权限 | 备份文件 `0600`（仅当前用户可读写）；导出文件 `0644`（用户可见）；容器内附件 `0600` |
| 快照保留 | 恢复前快照保存在 `<Application Support>/Veyra/Backups/`；保留最近 **3** 份或 **30 天**（先到者为准） |
| 原子写 | 备份/导出先写临时文件 → `fsync` → 原子移动；绝不留下半成品 |
| 校验 | 单文件 `dataSHA256`（对 `data` 规范化 JSON）；恢复前校验；`counts` 必须一致 |
| 回滚 | 替换/覆盖前必须有快照；任何失败不得改变当前库；就地事务失败回滚 |
| 附件边界 | 备份只含附件元数据，**不含二进制**；恢复不复制/覆盖文件；缺失文件显示警告 |
| 错误报告 | 默认只含行号/列/原因/原始值；不包含其他任务内容；用户主动导出才写文件 |
| 敏感路径 | 错误弹窗可显示用户选择的路径（本地应用，非敏感外发）；日志不打印任务正文 |
| 权限最小化 | 只申请 `user-selected.read-write`（备份/导出）与 `user-selected.read-only`（导入）；不申请全盘访问 |

---

## 5. 验收清单（AC 编号，Testing 直接引用）

> 优先级：P0 = 阻塞合并；P1 = 本轮必须通过；P2 = 可带已知问题合并但需记录。
> 测试层级：U = 单元，I = 集成，UI = 界面，L = 本地化，P = 性能。
> **M1.6-A（已合并）回归基线：§5.1、§5.2、§5.5；M1.6-B1：§5.3；M1.6-B2：§5.4。**

### 5.1 M1.6-A 备份 / 恢复（已合并，回归基线）

| AC | 陈述 | 层级 | 优先级 |
|---|---|---|---|
| AC-BK-01 | 备份生成单个 `.veyra` JSON，顶层含 `format`/`formatVersion`/`schemaVersion`/`appVersion`/`createdAt`/`counts`/`data`/`dataSHA256` | I | P0 |
| AC-BK-02 | `counts` 与 `data` 实际数量逐项一致；不一致拒绝 | I | P0 |
| AC-BK-03 | `dataSHA256` = 对 `data` 规范化 JSON 的 SHA-256；篡改后恢复被拒绝 | I | P0 |
| AC-BK-04 | 备份包含 20 个实体类型，ID 与源库完全一致 | I | P0 |
| AC-BK-05 | 日期为 ISO 8601；全天任务为 `YYYY-MM-DD`；枚举为 rawValue | U | P0 |
| AC-BK-06 | 附件只含元数据（id/taskID/filename/localPath/fileSize/fileType/mimeType/createdAt/modifiedAt/deletedAt）；**不含二进制** | I | P0 |
| AC-BK-07 | Dry-run 显示计数 + 冲突影响（插入/更新/跳过/删除），**不写库** | I | P0 |
| AC-BK-08 | 备份过程中取消 → 无半成品文件 | UI | P1 |
| AC-BK-09 | 恢复（替换）后计数与备份一致；附件元数据保留；**无需重启** | I | P0 |
| AC-BK-10 | 恢复（合并）按 `modifiedAt` 新者胜；子任务并集；tombstone 正确 | I | P0 |
| AC-BK-11 | 恢复（跳过重复）不修改任何现有实体 | I | P0 |
| AC-BK-12 | 恢复前自动创建 pre-restore 快照；事务失败后当前库计数不变 | I | P0 |
| AC-BK-13 | `formatVersion`/`schemaVersion` 过新 → 拒绝；过旧 → 迁移或拒绝，均有明确文案 | I | P0 |
| AC-BK-14 | 恢复后立即生效；UI 无「重启」步骤 | UI | P0 |
| AC-BK-15 | 备份/恢复全流程 en/zh 无泄漏；日期格式随语言 | L | P1 |
| AC-BK-16 | 附件元数据恢复后字段完整；文件缺失时显示警告；不复制/覆盖文件 | I | P1 |
| AC-BK-17 | 快照保留最近 3 份或 30 天；过期自动清理 | I | P2 |

### 5.2 M1.6-A 导出（已合并，回归基线）

| AC | 陈述 | 层级 | 优先级 |
|---|---|---|---|
| AC-EX-01 | CSV 含 16 列，顺序固定；UTF-8 BOM；RFC 4180 转义 | U | P0 |
| AC-EX-02 | CSV 在 Numbers/Excel 打开无乱码；逗号/引号/换行字段正确 | I | P0 |
| AC-EX-03 | iCal 在 Calendar.app 导入无错误；VEVENT 字段完整 | I | P0 |
| AC-EX-04 | iCal RRULE 覆盖 daily/weekly/monthly(monthDay)/monthly(weekday)/yearly/count/until | U | P0 |
| AC-EX-05 | iCal 全天任务用 `VALUE=DATE`；`DTEND` 为次日 | U | P0 |
| AC-EX-06 | iCal 已完成/已放弃输出 `STATUS:COMPLETED`/`CANCELLED` | U | P1 |
| AC-EX-07 | iCal 不支持的 RRULE 降级为单次 + warning | U | P1 |
| AC-EX-08 | Markdown 按清单/分组输出；`- [ ]`/`- [x]`、日期、标签、备注、子任务正确 | U | P0 |
| AC-EX-09 | TXT 缩进/完成态/日期/标签正确 | U | P1 |
| AC-EX-10 | 导出范围（全部/当前清单/当前过滤器/当前任务）结果正确 | I | P0 |
| AC-EX-11 | 「包含已完成/已放弃/备注/子任务/无日期」选项生效 | I | P1 |
| AC-EX-12 | 预览显示前 20 行；格式相关渲染；空范围禁用导出 | UI | P0 |
| AC-EX-13 | 导出成功后「在 Finder 中显示」可用；文件被删后提示 | UI | P1 |
| AC-EX-14 | 垃圾桶任务永不导出 | I | P0 |
| AC-EX-15 | 导出 en/zh 无泄漏；日期格式随语言 | L | P1 |

### 5.3 M1.6-B1 导入（进行中）

| AC | 陈述 | 层级 | 优先级 |
|---|---|---|---|
| AC-IM-01 | CSV 编码检测（BOM/UTF-8/GB18030）正确 | U | P0 |
| AC-IM-02 | CSV 分隔符检测（`,`/`;`/Tab）正确 | U | P1 |
| AC-IM-03 | 表头别名映射（中英文）正确；必填 title 缺失阻止 | U | P0 |
| AC-IM-04 | 日期解析支持 ISO 8601 与常见格式；歧义格式可切换 | U | P1 |
| AC-IM-05 | 冲突策略（跳过/覆盖/新建）行为正确 | I | P0 |
| AC-IM-06 | 错误报告含行号/列/原因/原始值；可导出 | I | P0 |
| AC-IM-07 | 原子导入：任一必填错误 → 不写入；勾选跳过后仅导入有效行 | I | P0 |
| AC-IM-08 | 导入前自动快照；失败回滚 | I | P0 |
| AC-IM-09 | iCal 解析 VEVENT（SUMMARY/DTSTART/DTEND/DESCRIPTION/STATUS/PRIORITY/CATEGORIES）正确 | U | P0 |
| AC-IM-10 | iCal RRULE 支持子集；不支持时降级 + warning | U | P0 |
| AC-IM-11 | iCal 全天/时区/EXDATE/VALARM 映射正确 | U | P1 |
| AC-IM-12 | 循环 parentID 被拒绝并报告 | U | P1 |
| AC-IM-13 | 导入向导三步可完成；进度可取消；报告正确 | UI | P1 |
| AC-IM-14 | 导入 en/zh 无泄漏；复数/日期格式正确 | L | P1 |

**B1 UI / 性能**

| AC | 陈述 | 层级 | 优先级 |
|---|---|---|---|
| AC-UI-07 | 导入向导三步可完成；映射/预览/报告正确 | UI | P1 |
| AC-PERF-04 | 10k 行 CSV 导入 ≤10s | P | P2 |
| AC-PERF-05 | 10k 行 iCal 导入 ≤10s | P | P2 |

### 5.4 M1.6-B2 分享 / 打印 / URL Scheme（进行中）

**分享（IMP-11）**

| AC | 陈述 | 层级 | 优先级 |
|---|---|---|---|
| AC-SH-01 | 任务详情 `…` 与列表右键均有「分享…」，位置/图标/禁用态正确 | UI | P0 |
| AC-SH-02 | 分享 sheet 可切换文本/图片；预览正确 | UI | P0 |
| AC-SH-03 | 文本格式与 §4.3A.2 一致；空字段省略；日期/标签/子任务正确 | U | P0 |
| AC-SH-04 | 「包含本地链接」开启时追加 `veyra://task/<uuid>`；关闭时不追加 | U | P1 |
| AC-SH-05 | 图片输出 1080×1350 PNG；内容/字号/内边距/圆角符合规格 | U | P0 |
| AC-SH-06 | 图片深色模式可读；浅色/深色分别有快照 | U | P1 |
| AC-SH-07 | 长标题/备注/标签/子任务按规格截断；不溢出 | U | P1 |
| AC-SH-08 | 分享面板 items 正确（文本 String / 图片 URL）；取消无报错 | I | P0 |
| AC-SH-09 | 临时图片在 sheet 关闭后删除；渲染失败可回退文本 | I | P1 |
| AC-SH-10 | 全部 key en/zh；VoiceOver label 完整 | L | P1 |

**打印（IMP-05/06）**

| AC | 陈述 | 层级 | 优先级 |
|---|---|---|---|
| AC-PR-01 | `文件 → 打印…` / 工具栏 / 详情三个入口可用 | UI | P0 |
| AC-PR-02 | 仅标题模式输出 checkbox + 标题 + 截止 + 优先级 | U | P0 |
| AC-PR-03 | 标题+内容模式输出元数据 + 备注 + 子任务 | U | P0 |
| AC-PR-04 | 范围（清单/过滤器/搜索/当前任务）正确 | I | P0 |
| AC-PR-05 | 「包含已完成」「包含子任务」开关生效 | I | P1 |
| AC-PR-06 | 页眉（清单名/Veyra）、页脚（日期/页码/本地数据）正确 | U | P0 |
| AC-PR-07 | 分页不跨行/不跨块；续页重复标题；页码连续 | U | P0 |
| AC-PR-08 | 空范围禁用；10k 任务后台渲染 + >200 页确认 | I | P1 |
| AC-PR-09 | 打印取消/无打印机不崩溃、不修改数据 | I | P1 |
| AC-PR-10 | 全部 key en/zh；VoiceOver label 完整 | L | P1 |

**URL Scheme**

| AC | 陈述 | 层级 | 优先级 |
|---|---|---|---|
| AC-URL-01 | `veyra://add` 创建任务；title 必填；notes/due/priority/project/tags/allDay 正确映射 | I | P0 |
| AC-URL-02 | 百分号编码/中文/emoji/空格/`+` 解码正确；非法 `%` 拒绝 | U | P0 |
| AC-URL-03 | 重复参数/超长 URL/超多参数拒绝；不创建半条数据 | U | P1 |
| AC-URL-04 | `veyra://task/<uuid>` 打开任务；App 运行中前置窗口/选中/详情 | I | P0 |
| AC-URL-05 | 冷启动 URL 在 store 就绪后执行；不丢失 | I | P0 |
| AC-URL-06 | 任务不存在/UUID 非法/未知 path 提示明确；不崩溃 | I | P0 |
| AC-URL-07 | `project` 不存在落收件箱 + warning；`tags` 缺失自动创建 | I | P1 |
| AC-URL-08 | `CFBundleURLTypes` 注册 `veyra`；系统可识别 | I | P0 |
| AC-URL-09 | 日志不含 title/notes；不发起网络请求；不执行任意 URL | U | P1 |
| AC-URL-10 | 全部错误文案 en/zh；VoiceOver 可读 | L | P1 |

**B2 UI / 性能**

| AC | 陈述 | 层级 | 优先级 |
|---|---|---|---|
| AC-UI-08 | 分享 sheet / 打印选项 sheet 可用；深色/VoiceOver 通过 | UI | P1 |
| AC-PERF-06 | 10k 任务打印分页 ≤10s（不含系统渲染） | P | P2 |

### 5.5 M1.6-A UI / 无障碍 / 性能（回归基线）

| AC | 陈述 | 层级 | 优先级 |
|---|---|---|---|
| AC-UI-01 | 设置 → 数据 分页可打开；备份/恢复/导出卡片布局正确 | UI | P0 |
| AC-UI-02 | 备份/恢复/导出 sheet 尺寸与现有设计系统一致 | UI | P1 |
| AC-UI-03 | 深色模式下对比度可读；无白底残留 | UI | P1 |
| AC-UI-04 | 所有新按钮有 accessibility label；键盘可完成全流程 | UI | P1 |
| AC-UI-05 | 进度/错误/完成有 VoiceOver 通知 | UI | P2 |
| AC-UI-06 | 与 TickTick「关联与导入」对比：入口、备份、恢复、导出路径一致；相似度 ≥80% | UI | P1 |
| AC-PERF-01 | 10k 任务备份（不含附件二进制）≤5s | P | P1 |
| AC-PERF-02 | 10k 任务恢复 ≤10s | P | P1 |
| AC-PERF-03 | 10k 任务导出 CSV/MD/TXT ≤3s | P | P1 |

---

## 6. 测试计划

### 6.1 M1.6-A 单元测试（`VeyraTests/M16Data/`）

- JSON 编解码：每个实体往返；日期/枚举/JSON 子对象；ID 保留；未知字段忽略。
- **规范化 JSON / `dataSHA256`**：键排序、无空白、UTF-8；篡改检测。
- `counts` 一致性：每类实体计数。
- 版本：`formatVersion`/`schemaVersion` 组合；拒绝路径。
- 冲突：替换/合并/跳过；`modifiedAt` 相等；tombstone；子任务并集；附件元数据。
- Dry-run：不写库；冲突影响计数正确。
- 快照/回滚：快照写入、事务失败、部分落地回滚。
- CSV：BOM、引号、换行、分号、日期、16 列顺序。
- iCal：折叠、转义、RRULE、EXDATE、VALARM、全天、时区。
- Markdown/TXT：标题层级、完成态、标签、备注、子任务。

### 6.2 M1.6-A 集成测试（`VeyraTests/Acceptance/M16/`）

- 备份 → 修改 → 恢复（三种策略）→ 计数/关系/附件元数据。
- 损坏 `data` / `dataSHA256` / `counts` → 拒绝；当前库不变。
- 快照失败 → 阻止恢复；事务失败 → 回滚。
- 四种导出 → 文件内容快照 + 外部应用打开（手工）。
- 就地恢复无需重启；重启后数据仍在。

### 6.3 M1.6-A UI / 本地化 / 无障碍

- 设置 → 数据；备份/恢复/导出 sheet；dry-run 预览；Finder；进度；错误。
- en/zh 全 key；日期格式；复数；无截断。
- VoiceOver：按钮标签、进度通知、错误提示。

### 6.4 M1.6-A 性能

- 10k 任务夹具；`measure` 备份/恢复/导出。
- 基准记录到 `docs/acceptance/README.md`。

### 6.5 M1.6-B1 测试（导入）

- 单元：编码检测、分隔符、表头别名、日期解析、自然键、冲突策略、循环引用；iCal VEVENT/RRULE/EXDATE/VALARM。
- 集成：CSV → 导入 → 计数/字段；iCal → 导入 → 计数/字段；错误报告；快照/回滚。
- UI：三步向导、映射、预览、进度、报告。
- 本地化：全部 key；复数；日期格式。
- 性能：10k 行 CSV/iCal 导入。

### 6.6 M1.6-B2 测试（分享 / 打印 / URL）

- **分享**：文本格式快照（中/英、空字段、全天/时间、标签、子任务）；图片 1080×1350 PNG 像素/尺寸/深色；长内容截断；临时文件清理；`NSSharingServicePicker` items。
- **打印**：仅标题/标题+内容快照；分页不跨行/不跨块；页眉页脚页码；10k 分页；空范围；取消/无打印机。
- **URL**：`veyra://add` 各字段；`veyra://task/<uuid>`；冷启动；非法 URL；重复参数；超长；`CFBundleURLTypes` 注册。
- **UI/本地化/无障碍**：分享 sheet、打印选项 sheet、错误弹窗；en/zh；VoiceOver。

---

## 7. 里程碑与估算

### M1.6-A（已合并）

| 里程碑 | 内容 | 预估 | 退出标准 |
|---|---|---:|---|
| M1.6.1 | 单文件 JSON 备份/恢复 + dry-run + 快照 + 三种策略 + 就地事务 | 5 人日 | AC-BK-01…17 |
| M1.6.2 | CSV/iCal/Markdown/TXT 导出 + 预览 + Finder | 6 人日 | AC-EX-01…15 |
| M1.6.3 | 设置→数据/双语/无障碍/性能 | 3 人日 | AC-UI-01…06、AC-PERF-01…03 |
| M1.6.4 | QA/修复/验收 | 3 人日 | 全量 1129，0 failures |

**M1.6-A 合计 17 人日**（已完成）。

### M1.6-B1（进行中）— 导入

| 里程碑 | 内容 | 预估 | 退出标准 |
|---|---|---:|---|
| M1.6.5 | CSV 导入 + 编码/分隔符/映射/冲突/错误报告 | 3 人日 | AC-IM-01…08 |
| M1.6.6 | iCal 导入 + VEVENT/RRULE/EXDATE/VALARM | 3 人日 | AC-IM-09…12 |
| M1.6.7 | 导入 UI + 快照/回滚 + QA | 1 人日 | AC-IM-13…14、AC-UI-07、AC-PERF-04…05 |

**M1.6-B1 合计 7 人日**。

### M1.6-B2（进行中，可与 B1 并行）— 分享 / 打印 / URL

| 里程碑 | 内容 | 预估 | 退出标准 |
|---|---|---:|---|
| M1.6.8 | URL Scheme handler + `CFBundleURLTypes` + 冷启动 | 1 人日 | AC-URL-01…10 |
| M1.6.9 | 分享文本/图片 + sheet + 临时文件 | 1.5 人日 | AC-SH-01…10 |
| M1.6.10 | 列表打印 + 分页 + 页眉页脚 + 10k | 1.5 人日 | AC-PR-01…10 |
| M1.6.11 | QA/修复/验收 | 1 人日 | AC-UI-08、AC-PERF-06；全量 0 failures |

**M1.6-B2 合计 5 人日**。

**M1.6-B 合计 12 人日**；B1/B2 并行约 1.5–2 周；单人约 2.5–3 周。

---

## 8. 风险与缓解

| 风险 | 影响 | 概率 | 缓解 |
|---|---|---|---|
| 就地事务失败/部分落地 | 高 | 中 | 强制快照 + 单个写事务 + 计数校验 + 从快照回滚 |
| `dataSHA256` 规范化不一致 | 中 | 中 | 写入/读取共用同一 `BackupCanonicalJSON`；单元测试快照 |
| `counts` 与 `data` 不一致 | 中 | 低 | 写入时自动计算；导入时逐项校验；不一致拒绝 |
| 附件元数据引用的文件缺失 | 低 | 中 | 只备份元数据；恢复后显示「文件缺失」警告；不阻止恢复 |
| 替换后附件文件成为孤儿 | 低 | 中 | 不自动删除；由 `purgeOrphanedAttachments` 清理；文档说明 |
| CSV 编码/日期歧义（B1） | 中 | 高 | BOM/GB18030 检测；预览；歧义切换；错误行报告 |
| iCal RRULE 保真度不足（B1） | 中 | 高 | 明确支持子集；不支持必降级 + warning；往返测试 |
| 分享图片渲染失败/临时文件泄漏（B2） | 中 | 中 | 后台渲染；失败回退文本；sheet 关闭清理临时目录 |
| 打印分页跨行/丢页（B2） | 高 | 中 | TextKit 分页；行/块原子；页码与 `currentPage` 对齐；10k 基准 |
| URL Scheme 非法输入/半条数据（B2） | 高 | 中 | 严格解析；参数校验；store 就绪后执行；失败不创建任务 |
| 大文件卡 UI | 中 | 中 | 后台队列 + 进度 + 取消；流式读写 |
| 双语文案量大 | 低 | 中 | 先定 key 表；Catalog 100%；Testing 按矩阵验收 |
| 性能回归 | 中 | 中 | 基准夹具；每个里程碑跑性能 |

---

## 9. 开放问题（PM 决策）

| # | 问题 | 结论 | 状态 |
|---|---|---|---|
| Q1 | 备份文件扩展名用 `.veyra` 还是 `.zip`？ | **`.veyra`**（单文件 JSON），导入同时接受 `.json` | ✅ 已拍板 |
| Q2 | 恢复必须重启，还是允许就地事务？ | **就地事务 + 快照**；不需要重启 | ✅ 已拍板 |
| Q3 | CSV 导出是否带 BOM？ | **带 BOM**（Excel 兼容）；导入自动剥离 | ✅ 已拍板 |
| Q4 | JSON 备份是否包含应用设置？ | **不包含**（设置不是数据）；后续可加「导出设置」 | 待确认 |
| Q5 | JSON 备份是否包含垃圾桶？ | **包含**（全量）；恢复预览显示垃圾桶计数 | 待确认 |
| Q6 | Markdown 导出是否包含笔记？ | **不包含**；笔记只在 JSON 备份；笔记 Markdown 导出 P2 | 待确认 |
| Q7 | 是否需要自动备份？ | **M1.6 不做**；P2 评估「每日/每周自动备份」 | 待确认 |
| Q8 | 是否需要静态加密？ | **M1.6 不做**；后续安全增强（本地账户 + FileVault 已覆盖多数场景） | 待确认 |
| Q9 | 附件二进制是否进备份？ | **不进**；V1.0 只备份元数据；V1.1 评估附件归档 | ✅ 已拍板 |
| Q10 | 分享图片尺寸/品牌露出？ | **1080×1350（4:5）**；顶部 Veyra 标识 + 底部「本地数据」；不加用户头像 | ✅ 已拍板 |
| Q11 | 打印默认是否包含已完成？ | **默认关**；「包含已完成」为显式选项 | 待确认 |
| Q12 | `veyra://add` 的 `project` 不存在时创建还是落收件箱？ | **落收件箱 + warning**；不自动创建清单 | 待确认 |
| Q13 | URL 重复参数如何处理？ | **拒绝**（400），避免歧义 | 待确认 |

---

## 10. Definition of Done

### 10.1 M1.6-A（已合并，回归基线）

- [x] AC-BK-01…17、AC-EX-01…15、AC-UI-01…06、AC-PERF-01…03 通过。
- [x] 全量测试 1129，0 failures。
- [x] 备份/恢复往返计数 100%；损坏文件 100% 拒绝；失败 0 数据丢失；**无需重启**。
- [x] 四种导出在 Numbers/Calendar/TextEdit/Markdown 编辑器中打开正常。
- [x] 设置 → 数据 双语 100%；深色模式；VoiceOver 标签完整。
- [x] 性能基准达标并记录在 `docs/acceptance/README.md`。
- [x] UI/UX 对比 TickTick「关联与导入」相似度 ≥80%，无 Blocker/Major。

### 10.2 M1.6-B1（导入）

- [ ] AC-IM-01…14、AC-UI-07 的 P0/P1 通过；AC-PERF-04…05（P2）有记录。
- [ ] CSV/iCal 往返字段保真 ≥95%；不支持 RRULE 100% 降级 + warning。
- [ ] 导入前快照 + 失败回滚；无半条数据。
- [ ] 导入向导三步可用；进度/取消/报告正确；en/zh 无泄漏。
- [ ] 全量 `1129 + 新增`，0 failures。

### 10.3 M1.6-B2（分享 / 打印 / URL）

- [ ] AC-SH-01…10、AC-PR-01…10、AC-URL-01…10、AC-UI-08 的 P0/P1 通过；AC-PERF-06（P2）有记录。
- [ ] 分享文本/图片生成成功率 100%；图片 1080×1350 PNG；深色可读；临时文件清理。
- [ ] 打印分页不跨行/不跨块 100%；页眉/页脚/页码正确；10k 任务可完成。
- [ ] URL Scheme 合法/非法处理 100%；冷启动不丢；`CFBundleURLTypes` 注册。
- [ ] 与 TickTick 任务详情 `…` 菜单对比：分享/打印入口顺序一致；相似度 ≥80%。
- [ ] 全量 `1129 + 新增`，0 failures。

### 10.4 文档

- [ ] `docs/acceptance/README.md` 更新 B1/B2 结果。
- [ ] `docs/acceptance/README.md` 更新分享/打印对比。
- [ ] `docs/product/NEXT_STEPS.md` 更新为 M1.6-B 进行中 / 完成后进入 M1.7。

---

## 11. 附录：导出/导入快速对照表

| 能力 | 入口 | 格式 | 冲突 | 附件 | 重启 | 交付 |
|---|---|---|---|---|---|---|
| 备份 | 设置→数据 / ⌘⇧B | `.veyra`（单文件 JSON） | — | 仅元数据 | — | M1.6-A |
| 恢复 | 设置→数据 | `.veyra`/`.json` | 替换/合并/跳过 | 仅元数据 | **不需要** | M1.6-A |
| 导出 CSV | 设置→数据 / 导出 sheet / 任务 `…` | `.csv` | — | 不含 | — | M1.6-A |
| 导出 iCal | 导出 sheet | `.ics` | — | 不含 | — | M1.6-A |
| 导出 Markdown | 导出 sheet | `.md` | — | 不含 | — | M1.6-A |
| 导出 TXT | 导出 sheet | `.txt` | — | 不含 | — | M1.6-A |
| 导入 CSV | 设置→数据 | `.csv` | 跳过/覆盖/新建 | 不含 | — | M1.6-B1 |
| 导入 iCal | 设置→数据 | `.ics` | 跳过/覆盖/新建 | 不含 | — | M1.6-B1 |
| 分享任务 | 任务 `…` / 行右键 | 文本 / 1080×1350 PNG | — | 不含 | — | M1.6-B2 |
| 打印列表 | 文件→打印 / 工具栏 / 详情 `…` | PDF / 纸张 | — | 不含 | — | M1.6-B2 |
| URL 创建 | `veyra://add` | 任务 | — | 不含 | — | M1.6-B2 |
| URL 打开 | `veyra://task/<uuid>` | 任务 | — | 不含 | — | M1.6-B2 |
