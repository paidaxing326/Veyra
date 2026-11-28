# Veyra V1.0 功能对齐研究 — 完整性审计（COMPLETENESS_REVIEW）

| 项目 | 内容 |
|---|---|
| 审计日期 | 2026-11-28 |
| 审计角色 | Research QA / Completeness Auditor |
| 分支 | `research/v1-feature-parity` |
| 审计对象 | `docs/` 下 18 份文档/数据文件（含 2 份功能 CSV） |
| 对照基线 | TickTick macOS 8.2.50（build 926）；静态 596 项 + 公开 351 项 |
| 结论 | **NEEDS_REVISION**（静态台账本身合格；公开源并集发现 45 项未入册功能，且 P0 追踪矩阵有 7 项漏映射、19 个 ⚠️ 中 3 个 P1 未决） |

---

## 0. 一句话结论

**596 行静态清单的“账”是平的（596/596，无缺、无重、无改号），但它不是 TickTick 功能的全集。**
把 351 条公开源功能逐条映射回静态清单后，发现 **45 项公开功能在 596 行表里没有任何 ID**（其中 4 项是公开源 P0，包括全局撤销/重做、跨清单拖拽、日历加号、悬停操作）；同时 `REQUIREMENTS_V1.md` 的 P0 追踪矩阵漏掉 7 个 P0 ID，19 个 ⚠️ 里还有 3 个 P1 没有结论。**在补齐这 45 项与 7 个 P0 映射之前，V1.0 不能宣称“穷尽”。**

---

## 1. 审计范围与方法

### 1.1 读取的文档

| 类别 | 文件 |
|---|---|
| 原则 | `V1_PRINCIPLE.md` |
| 静态研究 | `TICKTICK_STATIC_INVENTORY.md`、`ticktick_static_features.csv`（596 行）、`TICKTICK_SCREEN_INVENTORY.md`（430 nib）、`TICKTICK_AUTOMATION.md` |
| 公开源研究 | `TICKTICK_PUBLIC_FEATURES.md`、`ticktick_public_features.csv`（351 行）、`TICKTICK_UI_AUDIT.md`、`TICKTICK_UX_FLOWS.md`、`TICKTICK_DATA_MODEL.md` |
| 现状 | `VEYRA_FEATURE_INVENTORY.md`、`Veyra/Models/*.swift` |
| PM 交付 | `GAP_ANALYSIS.md`、`GAP_ANALYSIS_FULL.md`、`REQUIREMENTS_V1.md`、`UX_FLOWS.md`、`V1_ROADMAP.md`、`PRD.md` |

### 1.2 判定规则

- **静态覆盖**：ID 集合完全相等、每个 ID 恰好一次、名称与 CSV 一致、域归属不变。
- **公开源并集**：每条 `TT-xxx` 必须给出 `mapped_static_id`；映射置信度分 `exact / high / medium / none`。
- **需求覆盖**：P0 必须在 §8.1 追踪矩阵中有明确归属；P1/P2 必须在 §4/§5 有条目或显式分组。
- **不臆造**：凡是没有静态行、没有字符串、没有 nib 证据的，只记录为“待验证”，不写成“已确认功能”。

---

## 2. 覆盖率总览

| 维度 | 结果 | 判定 |
|---|---|---|
| 静态清单行数 | 596 / 596 | ✅ |
| 静态 ID 缺失 / 重复 / 改号 | 0 / 0 / 0 | ✅ |
| 状态分布（GAP_FULL vs GAP 摘要） | 54 / 34 / 428 / 80，完全一致 | ✅ |
| 优先级分布 | 94 / 255 / 167 / 80，完全一致 | ✅ |
| 域分布（29 域，逐域核对） | 29/29 一致 | ✅ |
| 工作量分布 | S244 / M200 / L60 / XL7 / —85 | ✅ |
| 公开源 351 条映射率 | 351 / 351（100%） | ✅ |
| 公开源 → 静态“已覆盖” | 232（66.1%） | ✅ |
| 公开源 → 同 ID 不同范围 | 31（8.8%） | ⚠️ |
| 公开源 → 全新功能 | 45（12.8%，44 个唯一功能） | ❌ |
| 公开源 → 明确 Cut | 43（12.3%） | ✅ |
| P0 需求追踪 | 94 个 P0 中 87 个有矩阵归属，**7 个漏映射** | ❌ |
| P1 需求条目 | 255 / 255 在 §4 出现 | ✅（仅一行规格） |
| P2 需求条目 | 167 / 167 在 §5 出现 | ✅（仅一行规格） |
| P0 REQ 结构完整性 | 65 个 REQ 块，64 个含 AC/测试点/边界；`REQ-DAT-001` 无 UI 流程（数据需求，可接受） | ✅ |
| NFR | 15 条，覆盖性能/无障碍/双语/深色/数据安全/Clean-room | ✅ |
| 19 个 ⚠️ | 3 已解决、3 个 P1 未决、13 个降级/未验证 | ⚠️ |

---

## 3. 静态清单审计（PASS）

### 3.1 ID 集合

用脚本对 `GAP_ANALYSIS_FULL.md` 的 596 行与 `ticktick_static_features.csv` 做双向 diff：

- 缺失：**0**
- 多余：**0**
- 重复：**0**
- 英文名/中文名不一致：**0 / 0**
- 29 个域标题声明的 `总数/✅/🟡/❌/✂️` 与实际行数：**29/29 全部一致**
- `GAP_ANALYSIS.md` §3.4 的 29 行域表：**29/29 全部一致**

> 说明：GAP_FULL 的**域顺序**与 CSV 不同（例如 Search/View 互换、Data/Settings 后移），但 ID 本身未重排、未改号，属于按功能重组，不影响可追溯性。

### 3.2 结论

静态台账本身是合格的：596 项一行不落，状态/优先级/工作量/域分布全部自洽。**问题不在“账平不平”，而在“账是否记全”。**

---

## 4. 公开源并集（核心发现）

### 4.1 映射结果

| union_status | 数量 | 含义 |
|---|---:|---|
| `already-covered` | 232 | 静态清单有同范围条目 |
| `duplicate-with-different-scope` | 31 | 有映射，但范围/优先级/平台口径不同 |
| `new-feature` | **45** | 静态清单无任何 ID（44 个唯一功能，TT-342 是 TT-296 的重复条目） |
| `out-of-scope-cut` | 43 | 账号/协作/AI/云集成，V1.0 不做 |
| **合计** | **351** | |

映射置信度：`exact 228 / high 35 / medium 29 / low 4 / none 55`。

完整逐条映射见 **`docs/research/ticktick_feature_union.csv`**。

### 4.2 新增功能按域分布

| 域 | 新增数量 |
|---|---:|
| Organization | 9 |
| Habit | 5 |
| Calendar | 4 |
| Import, Export & Integrations | 4 |
| Task & Detail | 3 |
| Reminders & Notifications | 3 |
| Countdown | 3 |
| Notes, Summary & Templates | 3 |
| Recurrence | 2 |
| Collaboration | 2 |
| Settings & Appearance | 2 |
| Capture & Quick Add | 1 |
| Views | 1 |
| Search, Filter & Sort | 1 |
| Focus & Pomodoro | 1 |
| Eisenhower Matrix | 1 |
| **合计** | **45** |

优先级分布：**P0 4 / P1 25 / P2 16**。

### 4.3 最重要的 10 个漏项

| # | 功能 | 公开 ID | 建议 ID | 为什么必须补 |
|---:|---|---|---|---|
| 1 | **全局 Undo / Redo** | TT-061（P0） | `TSK-52` | app 内有 `"Undo"`/`"Redo"` 字符串与 Edit 菜单项；`UX_FLOWS.md` 已把 `⌘Z / ⇧⌘Z` 写进快捷键表，但 596 行表没有 ID，`REQUIREMENTS_V1.md` 没有任何 REQ，只有 PRD 里一句 P1-05。这是“文档假设存在、需求不存在”的典型漏项。 |
| 2 | **拖拽任务到其他清单/分组** | TT-128（P0） | `TSK-53` | 现有 `TSK-30` 只覆盖清单内排序，`TSK-21` 是移动弹窗；跨清单/跨分组拖拽是独立交互，研究文档 `TICKTICK_UX_FLOWS.md` §6.3 明确写了这条路径。 |
| 3 | **日历加号新建任务** | TT-193（P0） | `CAL-40` | 日历“当前日期 + 新建”是高频入口；`REQ-CAL-004` 只写了导航，没有新建入口。 |
| 4 | **悬停操作** | TT-345（P0） | `VIEW-37` | `REQ-TASK-003`/`REQ-VIEW-001` 的散文里提到 hover 工具条，但没有独立 ID、没有 AC、没有测试点。 |
| 5 | **拖到智能清单改日期 / 拖到标签打标签** | TT-129/130（P1） | `TSK-54/55` | 直接操作是 TickTick 的核心效率；两条都完全没有静态行。 |
| 6 | **数据备份 / 恢复** | TT-298/299（P1） | `DAT-16/17` | 静态表里只有 2FA 的 “Backup Code”，没有数据备份；`REQ-DAT-004` 有 JSON 备份需求，但追踪矩阵把它映射到 `SET-07`（设置页），说明功能本身没有 ID。 |
| 7 | **倒计时提醒** | TT-251（P1） | `CNT-22` | 倒数日模块 20 行里没有任何提醒行；这是独立模块的 P1 缺口。 |
| 8 | **筛选器预览** | TT-119（P1） | `FLT-19` | 保存前显示匹配数量，是过滤器可用性的关键反馈；`FLT-01…18` 没有。 |
| 9 | **智能分组（Smart groups）** | TT-122（P1） | `FLT-20` | 按条件动态分组，不是手工 Section；`VIEW-14` 只覆盖固定维度分组。 |
| 10 | **重复“指定日期”** | TT-070（P1） | `REC-29` | 现有 REC-01…28 全是 interval 规则，没有“按指定日期重复”。 |

### 4.4 优先级对齐问题（27 个公开源 P0 在 GAP 中不是 P0）

公开源给出 75 个 P0；映射后只有 48 个落在 GAP 的 P0。**27 个公开源 P0 被 GAP 降级**：

| 公开 P0 | GAP 优先级 | 公开 P0 | GAP 优先级 |
|---|---|---|---|
| TT-001 全局快速添加 | P1 | TT-082 多提醒 | P1 |
| TT-004 快速添加 chips | P1 | TT-085 提醒弹窗操作 | P1 |
| TT-006 智能识别开关 | P1 | TT-086 系统通知 | P1 |
| TT-022 复制任务 | P1 | TT-099 通知深链 | P1 |
| TT-034 展开/折叠子任务 | P1 | TT-108 清单排序 | P1 |
| TT-040/041 时长/多日 | P1 | TT-128 跨清单拖拽 | 无 |
| TT-058 笔记指示 | P1 | TT-147 手动排序 | P1 |
| TT-061 撤销/重做 | 无 | TT-154 看板加任务 | P1 |
| TT-076 重复预览 | P1 | TT-190 全天泳道 | P1 |
| TT-193 日历加号 | 无 | TT-192 今天/前后 | P1 |
| TT-197 搜索范围 | P1 | TT-206 自定义排序 | P1 |
| TT-325 日期时间设置 | P1 | TT-343 菜单栏快捷键 | P1 |
| TT-344 右键菜单 | P2 | TT-345 悬停操作 | 无 |

**这不一定是 PM 判错**（公开源的 P0 偏营销口径），但必须有一张“为什么降级”的书面理由表；现在没有。建议在 `GAP_ANALYSIS.md` 增加 §6.5「公开源 P0 降级理由」，逐条写明。

### 4.5 “同 ID 不同范围”的 31 项（摘要）

完整清单见 union CSV。典型情况：

- **平台口径不同**：TT-087 锁屏通知 → `REM-11`（macOS 只有通知中心）；TT-107 清单背景 → 无 Mac 支持。
- **粒度不同**：TT-003 Shift+Enter 加描述 → `TSK-05`（快捷键在静态 §6.1，但没有功能行）；TT-178 Option 显示复选框 → `CAL-19`（修饰键未规格化）。
- **模块降级**：TT-247…270 倒数日/四象限整块在 GAP 是 P2，公开源是 P1；TT-282…287 便签同理。
- **优先级冲突**：TT-338 Handoff 公开源 Cut、静态 `AUT-17` P2；需要 PM 拍板“做不做”。

### 4.6 免费/高级边界与地区差异

| 问题 | 是否已记录 | 位置 | 对 Veyra 范围的影响 |
|---|---|---|---|
| 免费/高级硬额度 | ✅ 已记录 | `TICKTICK_PUBLIC_FEATURES.md` §3（9 清单 / 99 任务 / 19 检查项 / 2 提醒 / 1 附件/天 / 5 习惯 / 5 倒数日；高级 299 / 999 / 199 / 5 / 199 / 299 / 299） | Veyra 不做订阅分层，**不应继承任何额度**；本地能力全部放开 |
| 高级版“本地可实现”能力 | ✅ 已记录 | 同 §3 结论 | 完整日历、时间线、无限清单、完整过滤、模板、统计都应进 V1.0；云能力 Cut |
| 中国区 vs 全球区差异 | ✅ 已记录 | `TICKTICK_PUBLIC_FEATURES.md` §2.2 | 核心任务模型一致；差异集中在微信/企业微信/钉钉/飞书、课表、成就、农历节假日；Veyra 以核心模型 + 本地日历 + 本地提醒为主，地区模块可选 |
| 农历/节假日 | 🟡 部分 | `REC-19…26`、`CAL-24` | 被降为 P2；`A9` 说“数据包可内置”，但没有明确 V1.0 是否内置 |

**结论**：免费/高级与地区差异在研究文档里是清楚的，也正确地没有变成 Veyra 的产品限制。**但 `REQUIREMENTS_V1.md` 没有一条“Veyra 不设额度/不分档”的显式假设**——建议新增 `A16`，否则 `ATT-04/05`、`HAB-26`、`CNT-15` 这类“上限”条目在验收时仍可能被误判为缺失。

### 4.7 研究文档自身暴露的额外缺口（不在 351 条公开源里）

静态清单的“周边章节”（设置、菜单、快捷键、空状态、错误、通知）里还有一批用户可见能力没有落成 596 行 ID。它们不进入本轮 351 条并集统计，但同样影响“穷尽”：

| 能力 | 证据 | 现状 | 建议 |
|---|---|---|---|
| **Tomorrow 智能清单** | `MainMenu.nib` List 菜单 `Open "Tomorrow"`；空状态 `No tasks tomorrow` | `FLT-01` 只列 Today/Next 7/All/Assigned/Completed/Trash/Summary，**没有 Tomorrow** | 新增 `FLT-21`，P1 |
| 任务默认值：Default Priority / Default Tag / Default Date / Default Date Mode | 静态 §4 “Task defaults” 散文 | 只有 `ORG-09`（默认清单）和 `REM-08/09`（默认提醒）有 ID | 新增 `SET-44`，P1 |
| 全局 Undo / Redo | Edit 菜单 + `"Undo"`/`"Redo"` 字符串 | 无 ID（与 TT-061 同一问题） | 新增 `TSK-52`，P0 |
| 快速日期命令：Set Today / Set Tomorrow / Set Next Week / Clear Date | Task 菜单 | `TSK-07` 只写“设置截止日期”，没有命令化 | 并入 `TSK-07` 或新增 `TSK-59`，P1 |
| 快捷键清单（约 40 个动作） | 静态 §6.2 + `TTShortcutsListModel` | 只有 `SET-29`“快捷键列表”一行，单个动作无 ID | 新增 `SET-45`，P1（或作为 `SET-29` 的子表） |
| 每个表面的空状态 | 静态 §7（19 个表面） | 只有 `ONB-09` 一行 | 在 `UX_FLOWS.md` 补“空状态矩阵”，不必逐条建 ID |
| 错误提示目录 | 静态 §8（验证/上限/附件/重复/层级/同步/数据库/权限/支付） | 无 ID | 在 `REQUIREMENTS_V1.md` 补“错误文案矩阵”，Cut 类（支付/同步）不做 |
| 通知模型（任务/贪睡/专注/习惯/系统） | 静态 §10 | `REM-*`/`FOC-*`/`HAB-*` 分散覆盖 | 在 `UX_FLOWS.md` §8 补“通知类型 × 动作”矩阵 |

> 这些是“研究文档已经看到、但没有编号”的内容。它们不影响 351 条公开源的映射率，但会影响 V1.0 的验收完整性；建议在补 45 项公开源功能时一并处理。

---

## 5. 必须补入 inventory / GAP 的 45 项（公开源并集）

> 完整机器可读表：**`docs/research/MISSING_FEATURES.csv`**。建议 ID 已避开现有编号；中文标签由 PM 补译。

| # | 建议 ID | 域 | 功能 | 优先级 | 来源 |
|---:|---|---|---|---|---|
| 1 | `TSK-58` | Task | Quick-add dropdown actions | P1 | TT-008 |
| 2 | `NOTE-12` | Note | Collapsible headings | P2 | TT-029 |
| 3 | `TSK-51` | Task | Customizable detail action menu | P2 | TT-055 |
| 4 | `TSK-52` | Task | Undo / redo | P0 | TT-061 |
| 5 | `REC-29` | Recurrence | Repeat by specific dates | P1 | TT-070 |
| 6 | `REC-30` | Recurrence | Ebbinghaus repeat | P2 | TT-079 |
| 7 | `REM-23` | Reminder | Daily reminder | P2 | TT-089 |
| 8 | `REM-24` | Reminder | Constant reminder | P1 | TT-090 |
| 9 | `REM-25` | Reminder | Priority-based ringtone | P2 | TT-094 |
| 10 | `ORG-36` | List | Create folder by dragging | P1 | TT-104 |
| 11 | `ORG-37` | List | List emoji icon | P1 | TT-106 |
| 12 | `ORG-38` | List | List background | P2 | TT-107 |
| 13 | `FLT-19` | Filter | Filter preview | P1 | TT-119 |
| 14 | `FLT-20` | Filter | Smart groups | P1 | TT-122 |
| 15 | `TSK-53` | Task | Drag tasks between lists/sections | P0 | TT-128 |
| 16 | `TSK-54` | Task | Drag onto smart list sets date | P1 | TT-129 |
| 17 | `TSK-55` | Task | Drag onto tag applies tag | P1 | TT-130 |
| 18 | `CAL-36` | Calendar | Calendar batch operations | P2 | TT-134 |
| 19 | `VIEW-36` | View | Kanban section colors | P2 | TT-152 |
| 20 | `CAL-37` | Calendar | Option-drag duplicate | P1 | TT-177 |
| 21 | `CAL-38` | Calendar | Shift-scroll horizontal | P1 | TT-180 |
| 22 | `CAL-39` | Calendar | Current-time indicator | P1 | TT-191 |
| 23 | `CAL-40` | Calendar | Calendar add button | P0 | TT-193 |
| 24 | `SRCH-08` | Search | Search result filters | P1 | TT-198 |
| 25 | `HAB-32` | Habit | Habit gallery | P1 | TT-212 |
| 26 | `HAB-33` | Habit | Automatic check-in | P2 | TT-218 |
| 27 | `HAB-34` | Habit | Complete all | P2 | TT-219 |
| 28 | `HAB-35` | Habit | Habit heatmap | P2 | TT-222 |
| 29 | `HAB-36` | Habit | Reorder habit | P2 | TT-226 |
| 30 | `FOC-33` | Focus | Start focus from reminder | P1 | TT-243 |
| 31 | `CNT-21` | Countdown | Lunar countdown date | P2 | TT-249 |
| 32 | `CNT-22` | Countdown | Countdown reminder | P1 | TT-251 |
| 33 | `CNT-23` | Countdown | Countdown groups | P2 | TT-260 |
| 34 | `MTX-13` | Matrix | Completed section in quadrant | P1 | TT-269 |
| 35 | `TPL-12` | Template | Template gallery | P1 | TT-276 |
| 36 | `SUM-09` | Summary | Summary filters | P1 | TT-278 |
| 37 | `STK-12` | Sticky | Sticky note hotkey | P1 | TT-287 |
| 38 | `TSK-56` | Task | Comment as private note | P2 | TT-295 |
| 39 | `IMP-11` | ImportExport | Share task as text/image | P1 | TT-296 |
| 40 | `DAT-16` | Data | Data backup | P1 | TT-298 |
| 41 | `DAT-17` | Data | Import backup | P1 | TT-299 |
| 42 | `IMP-12` | ImportExport | Import from other apps | P1 | TT-300 |
| 43 | `IMP-13` | ImportExport | Import Apple Reminders | P2 | TT-301 |
| 44 | `IMP-11` | ImportExport | Share task | P1 | TT-342 |
| 45 | `VIEW-37` | View | Hover actions | P0 | TT-345 |

**说明**

1. `TT-342` 与 `TT-296` 是同一功能（分享任务为文本/图片），只建一个 backlog 项。
2. `TT-298/299` 的备份/恢复在 `REQ-DAT-004` 已有需求，但 inventory/GAP 没有 ID；补 ID 后应把 `REQ-DAT-004` 的矩阵归属从 `SET-07` 改为 `DAT-16/17`。
3. `TT-222` 习惯热力在 `REQ §4.3` 已有“月历热力”描述；补 ID 后并入 `HAB-35`。
4. `TT-345` 悬停操作在 `REQ-TASK-003`/`REQ-VIEW-001` 散文里已出现；补 ID 后应补 AC 与测试点。
5. `TT-107` 清单背景是 mobile-only（公开源 `mac_support=No`），建议标 `P2 / 不做`，但要在台账里留痕。

---

## 6. 需求覆盖审计

### 6.1 P0 追踪矩阵：7 个 ID 漏映射

`REQUIREMENTS_V1.md` §8.1 用区间写法（如 `REC-01…REC-06`）。展开区间后，94 个 P0 中有 **7 个没有任何 REQ 归属**：

| ID | 功能 | 状态 | 实际情况 | 严重度 |
|---|---|---|---|---|
| `SHE-01` | 主窗口三栏布局 | ✅ Done | `REQ-UX-001` 只写菜单栏/Dock/命令面板，没写三栏布局 | 中（已实现，但无回归 AC） |
| `SHE-12` | 侧边栏（智能清单/清单/标签/过滤器） | 🟡 Partial P0 | 没有任何 REQ 定义侧边栏信息架构、分区、折叠、计数；只在 `FLT-10` 提到“过滤器显示在侧边栏” | **高** |
| `REC-07` | 自定义重复（高级编辑器） | ✅ Done | `REQ-REC-001` 只映射 `REC-01…06 + REC-28`，`REC-07` 不在区间内；代码已实现但无 AC | **高** |
| `ORG-33` | 垃圾桶视图（恢复/永久删除） | ❌ Missing P0 | `REQ-TASK-008` 有恢复/永久删除，`FLT-01` 有 Trash；功能有，追踪没有 | 低（补矩阵即可） |
| `ORG-34` | 已完成视图 | ✅ Done | `FLT-01` 覆盖 Completed；矩阵没写 | 低 |
| `CAL-09` | 日历视图切换器 | ❌ Missing P0 | `REQ-CAL-001` 覆盖 7 种视图，但切换器控件本身无 AC | 中 |
| `DAT-14` | SQLite/GRDB 存储 | 🟡 Partial P0 | 属实现选型，不是用户行为；建议在 NFR/架构决策里登记 | 低 |

**结论**：`§8.2` 声称“每个 P0 条目至少被 1 条 REQ 覆盖；无未映射功能”——**这句话目前不成立**。至少 `SHE-12`、`REC-07` 是实质性缺口。

### 6.2 P1 / P2

- 255 个 P1 全部在 §4.1 出现（0 缺失），但每项只有“一句话行为规格”，没有 AC、边界、测试点。
- 167 个 P2 全部在 §5 出现（0 缺失）。
- 这符合 `REQUIREMENTS_V1.md` §0 的约定（P1 允许实现时拆卡），但 **P1 的验收责任落到了 §4.2–§4.8 的模块规格**；其中 Habit/Focus/Note/Template/Summary 有模块规格，**Countdown/Matrix/Sticky 没有**（P2，可接受，但要在 roadmap 标注“无需求规格”）。

### 6.3 NFR 检查

| NFR | 覆盖 | 评价 |
|---|---|---|
| 性能 | NFR-001/002/003 | 有 10k 任务、60fps、冷启动指标；可测 |
| 内存/能耗 | NFR-004 | 有 |
| 可靠性 | NFR-005 | 有强制退出、事务、迁移回滚 |
| 数据安全 | NFR-006 | 有沙箱、备份 manifest、30 天垃圾桶 |
| 隐私 | NFR-007 | 零网络、无遥测 |
| 无障碍 | NFR-008 | 有 VoiceOver、对比度、减少动效 |
| 本地化 | NFR-009 | 有 100% 覆盖、FormatStyle、中文行高 |
| 键盘 | NFR-010 | 有全流程、Esc、冲突检测 |
| 深色模式 | NFR-011 | 有 |
| 兼容性 | NFR-012 | macOS 14+、Intel/Apple Silicon |
| 可维护性 | NFR-013 | 有分层、覆盖率 |
| Clean-room | NFR-014 | 有抽查 |
| 安装升级 | NFR-015 | 有签名/公证 |

**缺口**：没有“崩溃/数据损坏恢复演练”的具体步骤（NFR-005 只写结论）；没有“备份文件加密”要求（本地单机可接受，但应显式写“不加密”或“可选加密”）。

### 6.4 需求侧的“反向漏项”

- **撤销/重做**：`UX_FLOWS.md` §0.1 已把 `⌘Z / ⇧⌘Z` 列为全局快捷键，`§5.6` 要求“拖拽后 ⌘Z 撤销”，但 `REQUIREMENTS_V1.md` 没有命令栈/撤销范围的 REQ。**流程文档假设了一个不存在的需求。**
- **Shift+Enter 加描述**：静态 §6.1 确认 `⇧↩ Add description`，但 `UX_FLOWS.md` 的快捷键表和 `REQ-TASK-002/003` 都没有这条。
- **右键菜单**：`UX_FLOWS.md` 多处写“右键 → 完成/改期/删除”，但没有一个 REQ 定义右键菜单的对象、项、键盘替代。
- **加载态**：只有全局约定（>150ms 骨架屏），没有按模块的加载态清单。

---

## 7. UX / UI 覆盖审计

### 7.1 37 个顶层屏幕的流程覆盖

| 屏幕（研究清单） | UX_FLOWS 流程 | REQ 归属 | 判定 |
|---|---|---|---|
| 主窗口 | — | `REQ-UX-001`（部分） | ⚠️ 无三栏/侧边栏 IA 规格 |
| Sidebar | — | 无 | ❌ |
| 任务列表 | §2/§3/§4 | `REQ-VIEW-001/002` | ✅ |
| 任务详情 | §3 | `REQ-TASK-003` | ✅ |
| Quick Add | §2 | `REQ-TASK-001/011` | ✅ |
| Kanban | — | `REQ-VIEW-003` | ⚠️ 无流程 |
| Timeline | — | `REQ-VIEW-004` | ⚠️ 无流程 |
| 月/周/日/3日/多周/年/议程 | §5 | `REQ-CAL-001` | ✅ |
| Calendar sidebar | — | `CAL-15/16` | ⚠️ 无流程 |
| Habit / Habit detail | §6.1 仅 1 个触发点 | `REQ §4.3` | ⚠️ 无独立流程 |
| Focus / Immersive / Records | §6 仅 3 行 | `REQ §4.4` | ⚠️ 无独立流程 |
| Countdown | — | P2 | ❌ 无流程、无模块规格 |
| Matrix | — | P2 | ❌ 无流程、无模块规格 |
| Summary | §7 仅 4 步主路径 | `REQ §4.6` | ⚠️ 无独立流程 |
| Search | §7（部分） | `REQ-SRCH-001` | ⚠️ 无结果过滤流程 |
| Filter editor | §7 仅 3 步主路径 | `REQ-FLT-002` | ⚠️ 无独立流程 |
| Tag management | — | `REQ-ORG-004` | ❌ 无流程 |
| List editor | §4（部分） | `REQ-ORG-001` | ⚠️ |
| Templates | — | `REQ §4.5` | ❌ 无流程 |
| Settings | §9 | `REQ-SET-001…005` | ✅ |
| Sticky | — | P2 | ❌ 无流程 |
| Menu bar panel | — | `REQ-UX-001` | ❌ 无流程 |
| Command palette | — | `REQ-UX-001` | ❌ 无流程 |
| Notifications | §8 | `REQ-REM-004` | ✅ |
| Onboarding | §1 | `REQ-UX-005` | ✅ |
| Sign in / Paywall | — | Cut | ✅ 不做 |

**结论**：12 条流程覆盖了“任务主链”，但 **V1.0 范围内的 5 个 P1 模块（Habit、Focus、Note、Template、Summary）没有独立流程章节**（Focus 只有 §6 的 3 行、Habit 只有 §6.1 的 1 个触发点、Summary/Filter editor 只有 3–4 步主路径），缺少分支、边界、空/错、撤销、键盘路径与 AC；`Filter editor` 是 P0，也没有完整流程。这与 `V1_PRINCIPLE.md` §3.3“关键流程有端到端说明”直接冲突。

### 7.2 缺失的交互细节

| 缺口 | 证据 | 影响 |
|---|---|---|
| 跨清单/跨分组拖拽 | `TT-128`；研究 UX §6.3 | P0 功能无流程 |
| 拖到智能清单改日期 | `TT-129` | P1 功能无流程 |
| 拖到标签打标签 | `TT-130` | P1 功能无流程 |
| Option 拖拽复制 | `TT-177` | P1 功能无流程 |
| 日历当前时间红线 | `TT-191` | P1 视觉无规格 |
| 日历加号 | `TT-193` | P0 入口无规格 |
| Shift+Enter 加描述 | 静态 §6.1 | 快捷键表缺失 |
| 右键菜单完整清单 | `TT-344` | 只有散落提及 |
| 多选框选/键盘范围选择 | `VIEW-35` | 只写“多选”，无手势/键盘细节 |
| 拖拽插入指示器/落点 | 研究文档明确“未覆盖” | 视觉验收无依据 |
| 通知面板（应用内） | `REM-19` | 只有列表，无点击/清空/筛选流程 |
| 加载态按模块 | 全局约定 | 无清单 |

### 7.3 视觉系统

`DESIGN.md`（1512 行）已覆盖颜色/字体/间距/组件/深色/动效令牌，**视觉本身不是本轮缺口**。缺口在“流程与状态”，不在“长什么样”。

---

## 8. 数据模型覆盖审计

当前代码只有 4 个模型：`TaskItem`、`ProjectItem`、`TagItem`、`ChecklistItem`。

| 能力 | 研究文档 | REQ-DAT-001 | 当前代码 | 判定 |
|---|---|---|---|---|
| 文件夹 `ProjectGroup` | ✅ | ✅ | ❌ | P0 缺失 |
| 分组/看板列 `SectionItem` | ✅ | ✅ | ❌ | P0 缺失 |
| 过滤器 `FilterItem` + 条件树 | ✅ | ✅ | ❌ | P0 缺失 |
| 重复实例/例外 `RepeatSeries/RepeatException` | ✅ | ✅ | 🟡 只有 `seriesID/occurrenceIndex`，无 EXDATE | P0 部分 |
| 软删除 `deletedAt` | ✅ | ✅ | ❌（物理删除） | P0 缺失 |
| Won't Do 状态 | ✅ | ✅ `status` | ❌（只有 `completedAt`） | P0 缺失 |
| 多提醒 | ✅ | ✅ `reminderOffsets` | ❌（单值 `reminderMinutesBefore`） | P0 缺失 |
| 检查项日期/全天/提醒/完成时间 | ✅ | ✅ `REQ-SUB-002` | ❌（只有 title/isCompleted/sortOrder） | P0/P1 缺失 |
| 任务 `endDate/progress/color/kind/sectionID/timeZoneID` | ✅ | ✅ | ❌ | P0/P1 缺失 |
| 清单 `kind/folderID/viewMode/sortConfig/isHidden/showInSmartList/showInToday/isDefault/deletedAt` | ✅ | ✅ | ❌ | P0/P1 缺失 |
| 标签 `parentTagID/sortOrder/deletedAt` | ✅ | ✅ | ❌ | P1 缺失 |
| `TaskTag` join table | ✅ 建议 | 🟡 只写“UUID 关系” | ❌（`tags: [String]`） | 需明确 |
| `AttachmentItem` | ✅ | ✅ | ❌ | P1 缺失 |
| `TemplateItem` | ✅ | ✅ | ❌ | P1 缺失 |
| `HabitItem/HabitCheckIn` | ✅ | ✅ | ❌ | P1 缺失 |
| `FocusSession/FocusPreset` | ✅ | ✅ | ❌ | P1 缺失 |
| `CountdownItem` | ✅ | ✅ | ❌ | P2 缺失 |
| Note（`kind` 字段） | ✅ | ✅ | ❌ | P1 缺失 |
| `StickyItem` | ✅ | ❌ 未列 | ❌ | P2 缺失 |
| `MatrixProfile` | ✅ | ❌ 未列 | ❌ | P2 缺失 |
| `ActivityItem` | ✅ | ✅ | ❌ | P1 缺失 |
| `SettingItem` | ✅ | ✅ | ❌ | P0 缺失 |

**结论**：`REQ-DAT-001` 基本覆盖了 P0/P1 实体，但 **`StickyItem`、`MatrixProfile`、`TaskTag` join table 三项没有写进数据模型需求**；`RepeatException` 虽然列了，但没有定义“例外”与“实例”的关系（是 EXDATE 还是 override）。

---

## 9. 19 个 ⚠️ 的状态

| # | ID | 问题 | GAP 优先级 | 当前状态 | 判定 |
|---:|---|---|---|---|---|
| 1 | `SHE-14` | 文件夹可点击区域 | P2 | 只在 §5 一行，未验证 | 未验证（P2） |
| 2 | `TSK-27` | 任务转日历事件是否写回系统日历 | P2 | 未决 | 未决（P2） |
| 3 | `TSK-40` | 任务地点字段 | P2 | 低置信，未走查 | 未验证（P2） |
| 4 | `REC-19` | 工作日重复是否跳法定节假日 | P2 | A9 只说“数据包可内置” | 降级（P2） |
| 5 | `REC-20` | 每月最后一个工作日 | P2 | 未决 | 降级（P2） |
| 6 | `REC-21` | 农历重复 | P2 | 未决 | 降级（P2） |
| 7 | `REC-22` | 伊斯兰历重复 | P2 | 未决 | 降级（P2） |
| 8 | `REC-23` | 希伯来历重复 | P2 | 未决 | 降级（P2） |
| 9 | `REC-24` | 波斯历重复 | P2 | 未决 | 降级（P2） |
| 10 | `REC-25` | 印度历重复 | P2 | 未决 | 降级（P2） |
| 11 | `FLT-12` | “提前 N 天显示”语义 | **P1** | §4.1 只有一行，无 3 个例子 | **未决（P1）** |
| 12 | `FLT-13` | “当天显示”语义 | P2 | 未决 | 降级（P2） |
| 13 | `VIEW-13` | 多视图配置每清单还是全局 | **P1** | §4.1 只有一行 | **未决（P1）** |
| 14 | `HAB-31` | 是否复刻桌面端编辑限制 | P2 | 未决 | 未决（P2） |
| 15 | `CNT-18` | 四象限中的倒数日 | P2 | 低置信 | 未验证（P2） |
| 16 | `ATT-04` | 附件大小限制 | P2 | GAP §6.4 建议“不设人为限制” | 已解决（政策） |
| 17 | `ATT-05` | 附件数量限制 | P2 | 同上 | 已解决（政策） |
| 18 | `TPL-09` | 模板是否含子任务/附件 | **P1** | A15 明确“含子任务+提醒，不含附件” | **已解决** |
| 19 | `SET-10` | 哪些模块可禁用 | **P1** | §4.1 只有一行，无模块清单 | **未决（P1）** |

**统计**：已解决 3（`ATT-04/05`、`TPL-09`）；P1 未决 3（`FLT-12`、`VIEW-13`、`SET-10`）；P2 未验证/未决 5；按 P2 降级 8。

---

## 10. 跨文档一致性问题

| # | 问题 | 位置 | 影响 |
|---:|---|---|---|
| 1 | “每个 P0 至少被 1 条 REQ 覆盖；无未映射功能”与事实不符 | `REQUIREMENTS_V1.md` §8.2 | 7 个 P0 漏映射 |
| 2 | `REQ-UX-004` 映射为 `—`，违反“每个 REQ 至少映射 1 个 ID” | `REQUIREMENTS_V1.md` §8.1/§8.2 | 自检规则自相矛盾 |
| 3 | `UX_FLOWS.md` 使用 `⌘Z/⇧⌘Z`，但需求侧无撤销/重做 | `UX_FLOWS.md` §0.1/§5.6 | 流程依赖不存在的需求 |
| 4 | `REQ-DAT-004`（备份）映射到 `SET-07`（关联与导入设置页），功能无独立 ID | `REQUIREMENTS_V1.md` §8.1 | 备份功能在 inventory 缺失 |
| 5 | `GAP_ANALYSIS.md` 写“107 tests passing”，而本轮 Testing 基线报告为 79 | `GAP_ANALYSIS.md` 表头 / `TEST_REPORT.md` | 基线口径需统一 |
| 6 | 静态 §4 的 `Default Priority/Tag/Date` 只在散文里，没有 596 行 ID | `TICKTICK_STATIC_INVENTORY.md` §4 | 任务默认值需求无追踪 |
| 7 | 静态 §5 菜单里的 `Undo/Redo`、`Open Tomorrow/Assignee/Summary` 没有 ID | `TICKTICK_STATIC_INVENTORY.md` §5 | 同上 |

> 第 5 条需要 PM 确认：107 可能是后续补充测试后的数字，79 是 Testing 角色某轮验收的数字；文档应写“截至日期 + 命令”，避免两个基线并存。

---

## 11. 修复建议（按优先级）

### P0（阻塞 V1.0 宣称“穷尽”）

1. 把 `MISSING_FEATURES.csv` 的 44 个唯一功能补入 `ticktick_static_features.csv`（新增 44 行，总数 596 → 640），并在 `GAP_ANALYSIS_FULL.md` 逐条给状态/优先级/工作量。
2. 在 `REQUIREMENTS_V1.md` §8.1 补 7 个 P0 映射：`SHE-01`、`SHE-12`、`REC-07`、`ORG-33`、`ORG-34`、`CAL-09`、`DAT-14`；其中 `SHE-12`、`REC-07` 要补 AC。
3. 新增 `REQ-TASK-013 全局撤销/重做`（覆盖创建/编辑/完成/删除/拖拽），把 `UX_FLOWS.md` 的 `⌘Z` 落到需求。
4. 解决 3 个 P1 未决：`FLT-12` 用 3 个例子定稿、`VIEW-13` 定“每清单 + 全局默认”、`SET-10` 给出可禁用模块清单。
5. 修正 §8.2 的自检声明，或让它真正成立。

### P1（影响体验完整性）

6. 为 Habit / Focus / Note / Template / Summary / Filter editor 各补 1 条端到端流程（触发、主路径、分支、边界、空/错、撤销、键盘、AC）。
7. 补 `Shift+Enter`、跨清单拖拽、拖到智能清单/标签、日历加号、当前时间红线、Option 拖拽复制的交互规格。
8. 在 `REQ-DAT-001` 补 `StickyItem`、`MatrixProfile`、`TaskTag` join table、`RepeatException` 语义。
9. 给 `TT-001` 等 27 个“公开 P0 → GAP P1”写降级理由表。
10. 处理 §4.7 的研究侧缺口：`Tomorrow` 智能清单、任务默认值、快捷键清单、空状态/错误文案矩阵。

### P2（可在 M1.7 后）

11. 补 Countdown / Matrix / Sticky 的模块规格与流程。
12. 补通知面板、右键菜单完整清单、按模块加载态。
13. 统一测试基线数字。

---

## 12. 最终判定

**`NEEDS_REVISION`**

- 静态台账：**PASS**（596/596，无缺/重/改号）。
- 公开源并集：**FAIL**（45 项未入册，含 4 项公开 P0）。
- 需求追踪：**FAIL**（7 个 P0 漏映射，3 个 P1 ⚠️ 未决）。
- UX/UI：**PARTIAL**（主链完整，5 个 P1 模块无流程）。
- 数据模型：**PARTIAL**（REQ 覆盖大部分，代码仅 4 个模型，3 个实体未入需求）。

**在完成 §11 的 1–5 项之前，不建议进入 M1.3 开发；否则“穷尽 TickTick”这句话在文档上不成立。**
