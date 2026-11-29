# Veyra × TickTick 功能差距分析（V1.0）

| 项目 | 内容 |
|---|---|
| 文档版本 | 2.0 |
| 日期 | 2026-11-28 |
| Owner | PM |
| 对照对象 | TickTick / 滴答清单 macOS 8.2.50（build 926） |
| 样本 | **640 项 = 596 静态 + 44 公开源补充**（`ticktick_static_features.csv` + `MISSING_FEATURES.csv`，TT-342 与 TT-296 重复只计一次） |
| 当前基线 | Veyra M1.2（107 tests passing，截至 2026-11-28；早期验收轮次为 79，见 `TEST_REPORT.md`） |
| 结论 | **640 项中 88 项已具备（54 Done + 34 Partial），472 项缺失，80 项明确 Cut。V1.0 目标 = 本地优先范围内 P0+P1 全部闭环（377 项）。** |

> 阅读顺序：§2 结论 → §3 仪表盘 → §4 Top 20 → §5 P0 全量清单（98 项）→ §6 V1.0 范围建议；逐条执行看 `GAP_ANALYSIS_FULL.md`（640 行）。

---

## 1. 方法与判定规则

### 1.1 数据源

- 静态事实源：`docs/research/ticktick_static_features.csv`（596 行，29 个域）。
- 公开源补充：`docs/research/MISSING_FEATURES.csv`（45 行 / 44 个唯一功能）；来源映射见 `docs/research/ticktick_feature_union.csv`（351 条公开功能）。
- 交叉参考：`TICKTICK_STATIC_INVENTORY.md`、`TICKTICK_SCREEN_INVENTORY.md`、`TICKTICK_AUTOMATION.md`、`TICKTICK_PUBLIC_FEATURES.md`、`TICKTICK_UI_AUDIT.md`、`TICKTICK_UX_FLOWS.md`、`TICKTICK_DATA_MODEL.md`、`VEYRA_FEATURE_INVENTORY.md`。
- Veyra 代码只读核对：`Veyra/Models`、`Veyra/Domain`、`Veyra/Persistence`、`Veyra/Views`、`Veyra/Services`。

### 1.2 并集口径

| 来源 | 数量 | 说明 |
|---|---:|---|
| 静态清单 | 596 | 来自安装包静态分析，ID 不重排、不改号 |
| 公开源补充 | 44 | 351 条公开功能中，静态清单未收录的唯一功能 |
| **合计** | **640** | V1.0 功能对齐的完整分母 |

公开源补充的 44 项分布在 17 个域；其中 **P0 4 项 / P1 24 项 / P2 16 项**。静态清单原有 94 P0 / 255 P1 / 167 P2 / 80 Cut，合并后为 **98 P0 / 279 P1 / 183 P2 / 80 Cut**。

### 1.3 状态定义

| 状态 | 判定标准 |
|---|---|
| ✅ Done | 用户可完成该行为，且有测试或可复现的 UI 路径 |
| 🟡 Partial | 有部分能力，但缺关键子能力、缺 UI 入口、或语义不完整 |
| ❌ Missing | 无对应实现 |
| ✂️ Cut | V1.0 明确不做：账号、云同步、协作、AI、支付、第三方云日历 |

### 1.4 优先级定义

| 优先级 | 定义 | 判定问题 |
|---|---|---|
| **P0** | 不做就无法替代日常使用 | “用户明天能不能只靠 Veyra 过一整天？” |
| **P1** | 显著提升效率/体验，是 TickTick 的核心差异 | “高级用户会不会因为缺它而回到 TickTick？” |
| **P2** | 高级/小众/装饰性 | “砍掉它，90% 用户会不会注意到？” |
| **Cut** | 云端/账号/AI/支付/协作 | “是否需要服务器或第二个人？” |

### 1.5 工作量口径

`S < 1 天 / M 1–3 天 / L 1–2 周 / XL > 2 周`，单人全职，含自测；不含设计评审与回归等待。

### 1.6 重要说明

- **✂️ Cut 不是 Missing。** 账号、同步、协作、AI、支付在 V1.0 是“故意不做”，不计入“应做未做”。
- **🟡 Partial 计入差距。** 只要用户无法完成端到端行为，就算未闭环。
- **公开源补充不是“新发明”。** 44 项都有公开文档或 UI 审计证据；低置信项在 `GAP_ANALYSIS_FULL.md` 标 ⚠️。

---

## 2. 结论摘要

1. **差距是数量级的。** 640 项中只有 88 项（13.8%）达到 Done/Partial；Veyra 目前是“任务 + 清单 + 月历 + 提醒”的可用 MVP，而 TickTick 是“任务 + 日历 + 笔记 + 习惯 + 专注 + 倒数日 + 四象限 + 便签 + 自动化”的套件。
2. **主链路已经打通。** 任务 CRUD、重复规则、完成推进、清单/标签、月历、本地提醒、双语、设计系统都在；V1.0 不是推倒重来，而是在现有骨架上补齐。
3. **最大的结构性缺口是数据模型，不是 UI。** 过滤器实体、分组/看板列、文件夹、重复实例/例外、软删除、任务状态（Won't Do）、多提醒、检查项日期——这 9 项决定了后面 60% 的功能能不能做。
4. **第二大缺口是日历。** 目前只有月视图；周/日/3日/议程/拖拽排期/当前时间线全缺，而“计划”是 TickTick 的高频场景。
5. **第三大缺口是组织与直接操作。** 文件夹、清单分组、看板、时间线、自定义过滤器、批量操作、多选、跨清单拖拽、悬停操作，决定了“任务多了以后还能不能用”。
6. **公开源补充暴露了 4 个 P0 漏项**：全局 Undo/Redo、跨清单/分组拖拽、日历加号、悬停操作。它们都在 `UX_FLOWS.md` 的散文里出现过，却没有 ID、没有 REQ、没有 AC——这是“文档假设存在、需求不存在”的典型漏项，已在本版补齐。
7. **自动化是性价比最高的一块。** AppIntents、URL Scheme、AppleScript、服务菜单、Widget 全部是本地能力，工作量远低于其感知价值。
8. **明确 Cut 的 80 项集中在 Account（20）、Collab（15）、AI（15）、第三方日历（14）等。** 这些不进入 V1.0 验收。

---

## 3. 总览仪表盘

### 3.1 按状态

| 状态 | 数量 | 占比 | 说明 |
|---|---:|---:|---|
| ✅ Done | 54 | 8.4% | 已可日常使用 |
| 🟡 Partial | 34 | 5.3% | 有骨架，缺闭环 |
| ❌ Missing | 472 | 73.8% | 需从零实现 |
| ✂️ Cut | 80 | 12.5% | V1.0 明确不做 |
| **合计** | **640** | **100%** | 596 静态 + 44 公开源 |

### 3.2 按优先级

| 优先级 | 数量 | 占比 | V1.0 要求 |
|---|---:|---:|---|
| P0 | 98 | 15.3% | 全部闭环 |
| P1 | 279 | 43.6% | 全部闭环（V1.0 范围） |
| P2 | 183 | 28.6% | V1.0 后，按容量前移 |
| Cut | 80 | 12.5% | 不做 |
| **合计** | **640** | **100%** | **V1.0 = P0 + P1 = 377 项** |

### 3.3 按工作量

| 工作量 | 数量 | 说明 |
|---|---:|---|
| S | 262 | 大多是 UI 开关、字段、设置项 |
| M | 222 | 单个视图 / 单个能力 |
| L | 64 | 跨模块能力（日历、过滤器、习惯、撤销栈） |
| XL | 7 | 看板、时间线、习惯、专注、倒数日、笔记、重复实例 |
| — | 85 | Cut 项与“原版限制”类条目（无需实现） |
| **合计** | **640** | |

### 3.4 按域

| 域 | 总数 | ✅ | 🟡 | ❌ | ✂️ | P0 | P1 | P2 | 公开源 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Shell · 应用外壳与导航 | 22 | 2 | 5 | 15 | 0 | 2 | 13 | 7 | 0 |
| Task · 任务 | 57 | 12 | 11 | 32 | 2 | 22 | 24 | 9 | 7 |
| Subtask · 子任务 | 15 | 5 | 1 | 9 | 0 | 4 | 8 | 3 | 0 |
| Recurrence · 重复 | 30 | 10 | 1 | 19 | 0 | 11 | 9 | 10 | 2 |
| Reminder · 提醒 | 25 | 2 | 3 | 19 | 1 | 5 | 11 | 8 | 3 |
| List · 清单 | 38 | 6 | 2 | 24 | 6 | 10 | 19 | 3 | 3 |
| Tag · 标签 | 12 | 5 | 0 | 7 | 0 | 5 | 4 | 3 | 0 |
| Filter · 过滤器 | 20 | 0 | 1 | 19 | 0 | 6 | 12 | 2 | 2 |
| Search · 搜索 | 8 | 0 | 3 | 4 | 1 | 3 | 3 | 1 | 1 |
| View · 视图 | 37 | 4 | 1 | 32 | 0 | 6 | 18 | 13 | 2 |
| Calendar · 日历 | 40 | 1 | 1 | 38 | 0 | 7 | 18 | 15 | 5 |
| Note · 笔记 | 12 | 0 | 0 | 12 | 0 | 0 | 7 | 5 | 1 |
| Habit · 习惯 | 36 | 0 | 0 | 36 | 0 | 0 | 23 | 13 | 5 |
| Focus · 专注 | 33 | 0 | 0 | 32 | 1 | 0 | 24 | 8 | 1 |
| Countdown · 倒数日 | 23 | 0 | 0 | 23 | 0 | 0 | 1 | 22 | 3 |
| Attachment · 附件 | 12 | 0 | 0 | 11 | 1 | 0 | 6 | 5 | 0 |
| Template · 模板 | 12 | 0 | 0 | 12 | 0 | 0 | 11 | 1 | 1 |
| Matrix · 四象限 | 13 | 0 | 0 | 13 | 0 | 0 | 1 | 12 | 1 |
| Sticky · 桌面便签 | 12 | 0 | 0 | 12 | 0 | 0 | 1 | 11 | 1 |
| Summary · 摘要与回顾 | 9 | 0 | 0 | 9 | 0 | 0 | 7 | 2 | 1 |
| ImportExport · 导入导出 | 13 | 0 | 0 | 13 | 0 | 0 | 7 | 6 | 3 |
| Onboarding · 引导 | 10 | 0 | 1 | 9 | 0 | 1 | 5 | 4 | 0 |
| Automation · 自动化 | 23 | 0 | 0 | 23 | 0 | 0 | 14 | 9 | 0 |
| Integration · 集成 | 18 | 0 | 0 | 4 | 14 | 0 | 4 | 0 | 0 |
| Data · 数据模型 | 17 | 3 | 2 | 11 | 1 | 10 | 6 | 0 | 2 |
| Settings · 设置 | 43 | 4 | 2 | 34 | 3 | 6 | 23 | 11 | 0 |
| Account · 账号 | 20 | 0 | 0 | 0 | 20 | 0 | 0 | 0 | 0 |
| Collab · 协作 | 15 | 0 | 0 | 0 | 15 | 0 | 0 | 0 | 0 |
| AI · AI | 15 | 0 | 0 | 0 | 15 | 0 | 0 | 0 | 0 |
| **合计** | **640** | **54** | **34** | **472** | **80** | **98** | **279** | **183** | **44** |

---

## 4. Top 20 P0 差距（按“解锁能力 × 用户痛感”排序）

| # | ID | 差距 | 为什么重要 | 依赖 | 工作量 |
|---:|---|---|---|---|---|
| 1 | FLT-02/03/04 | 自定义过滤器 + 条件构建器 + 全维度条件 | “任务一多就只能靠滚动”，是 TickTick 的核心组织能力 | DAT-06 | L |
| 2 | CAL-04/05 | 周视图 / 日视图 | “计划今天/本周”没有时间轴就无法替代 TickTick | UI | L |
| 3 | ORG-17 + DAT-07 | 清单分组 / 看板列实体 | 看板、分组视图、拖拽跨列都依赖它 | 数据模型 | L |
| 4 | ORG-20 + DAT-04 | 文件夹（ProjectGroup） | 清单超过 10 个后必须有层级 | 数据模型 | L |
| 5 | DAT-11 | 重复实例物化 | “只改这一次 / 显示未来周期 / 跳过”都依赖它 | 数据模型 | XL |
| 6 | DAT-15 + ORG-33 | 软删除 + 垃圾桶 | 误删任务是本地应用最致命的数据事故 | 数据模型 | M |
| 7 | TSK-50 | 自然语言日期识别 | 快速捕获的核心体验：“明天下午3点”直接成任务 | NLP | L |
| 8 | TSK-43 + ORG-35 | Won't Do 终态 + 视图 | 区分“做完”和“决定不做”，是 GTD 的基本语义 | 数据模型 | S |
| 9 | TSK-21 | 移动任务到其他清单 | 多清单用户的高频操作，目前只能改 projectID | UI | S |
| 10 | TSK-22 + VIEW-35 | 多选 + 批量编辑 | 批量整理是“任务多了以后”的刚需 | UI | L |
| 11 | TSK-17/18 | 删除进垃圾桶 / 永久删除 / 清空 | 数据安全底线 | 数据模型 | M |
| 12 | REM-10 | 通知贪睡 | 提醒响了不能“稍后提醒”，等于打断 | 系统权限 | M |
| 13 | SHE-12 | 侧边栏过滤器区 + 分组折叠 | 信息架构的入口，缺它过滤器无处安放 | UI | M |
| 14 | SET-20 / CAL-27 | 每周起始日 | 周视图/月视图/过滤器的全局锚点 | 设置 | S |
| 15 | VIEW-14 | 分组方式（清单/日期/优先级/标签） | 长列表可读性的第一杠杆 | UI | L |
| 16 | SUB-13 | 多级子任务（上限 5 级） | 项目分解的深度需求 | 数据模型 | M |
| 17 | REC-14 | 删除重复任务：本次/未来/全部 | 重复任务的 destructive 语义必须可选 | 重复实例 | M |
| 18 | TSK-49 | #标签 @清单 ^日期 !优先级 | 键盘流用户的核心语法 | 解析器 | M |
| 19 | DAT-06 | 过滤器实体（条件树 JSON） | 所有过滤器功能的地基 | 数据模型 | L |
| 20 | CAL-11 | 拖拽任务到日历排期 | “计划”从表单变成直接操作 | UI | L |

### 4.1 公开源新增的 4 个 P0（本版补齐）

| # | ID | 功能 | 为什么是 P0 | 依赖 | 工作量 |
|---:|---|---|---|---|---|
| 21 | TSK-52 | 全局 Undo / Redo | 本地应用的“安全网”；`UX_FLOWS.md` 已写 `⌘Z`，但没有需求与 AC | 数据模型/服务层 | L |
| 22 | TSK-53 | 跨清单/跨分组拖拽 | 多清单用户的高频直接操作；现有只有清单内排序与移动弹窗 | UI/数据模型 | M |
| 23 | CAL-40 | 日历加号新建任务 | “当前日期 + 新建”是日历的高频入口 | UI | S |
| 24 | VIEW-37 | 任务行悬停操作 | 列表效率的核心；现有散文提到但没有 ID/AC | UI | M |

> 这 24 项（Top 20 + 4 个新增 P0）是 V1.0 的“骨架工程”；建议在 M1.3 一次性打掉数据模型类（#3/4/5/6/8/19 + TSK-52），否则后续每个视图都会返工。

---

## 5. P0 全量清单（98 项）

按域分组，保留原 ID。状态为 PM 判定；`Gap` 列即开发任务的一句话描述；完整 640 项见 `GAP_ANALYSIS_FULL.md`。

### Shell · 应用外壳与导航（2 项）

| ID | 功能（EN） | 中文 | 状态 | Gap | 依赖 | 工作量 |
|---|---|---|---|---|---|---|
| SHE-01 | Main window with three-pane layout (sidebar / list / detail) | 主窗口三栏布局（侧边栏/列表/详情） | ✅ Done | 已实现：侧边栏 / 列表 / 详情三栏布局。 | — | S |
| SHE-12 | Sidebar with smart lists, lists, tags, filters | 侧边栏（智能清单/清单/标签/过滤器） | 🟡 Partial | 部分实现：侧边栏已有智能清单 / 清单 / 标签；缺过滤器区与分组折叠。 | UI | M |

### Task · 任务（22 项）

| ID | 功能（EN） | 中文 | 状态 | Gap | 依赖 | 工作量 |
|---|---|---|---|---|---|---|
| TSK-01 | Create task with title | 新建任务（标题） | ✅ Done | 已实现：Quick Add 与详情面板创建任务。 | — | S |
| TSK-02 | Inline add-task bar at bottom/top of list | 列表内快速添加条 | 🟡 Partial | 部分实现：有添加入口；缺列表内常驻快速添加条（顶部/底部）。 | UI | M |
| TSK-04 | Edit task title inline | 行内编辑标题 | ✅ Done | 已实现：详情面板内联编辑标题。 | — | S |
| TSK-05 | Task description / note body | 任务描述 | ✅ Done | 已实现：多行任务描述。 | — | S |
| TSK-06 | Task detail panel with sections (title, description, subtasks, tags, attachments, activity) | 任务详情面板（分区） | 🟡 Partial | 部分实现：详情已分区；缺附件区、动态区与底部操作栏。 | UI | M |
| TSK-07 | Set due date | 设置截止日期 | ✅ Done | 已实现：日期选择器 + 全天切换。 | — | S |
| TSK-09 | All-day task | 全天任务 | ✅ Done | 已实现：全天任务。 | — | S |
| TSK-10 | Set time | 设置时间 | ✅ Done | 已实现：时间选择。 | — | S |
| TSK-11 | Task priority (none/low/medium/high) | 任务优先级（无/低/中/高） | ✅ Done | 已实现：无 / 低 / 中 / 高四档优先级。 | — | S |
| TSK-13 | Task status (normal / completed / won't do / abandoned) | 任务状态（正常/已完成/已放弃/已取消） | 🟡 Partial | 部分实现：仅正常 / 完成；缺 Won't Do 终态。 | 数据模型 | M |
| TSK-14 | Complete task | 标记为已完成 | ✅ Done | 已实现：完成任务（含子任务联动）。 | — | S |
| TSK-15 | Reopen completed task | 重新开始（取消完成） | ✅ Done | 已实现：重新打开已完成任务。 | — | S |
| TSK-17 | Delete task (move to Trash) | 删除任务（移入垃圾桶） | 🟡 Partial | 部分实现：删除有二次确认，但为物理删除；缺垃圾桶软删除。 | 数据模型 | M |
| TSK-18 | Delete forever | 永久删除 | ❌ Missing | 缺失：永久删除 / 清空垃圾桶。 | 数据模型 | S |
| TSK-21 | Move task to another list | 移动任务到其他清单 | ❌ Missing | 缺失：移动任务到其他清单（保留 / 清除日期选项）。 | UI | S |
| TSK-29 | Pin task | 置顶任务 | ✅ Done | 已实现：置顶任务。 | — | S |
| TSK-42 | Task notes (quick memo) field | 任务备注 | ✅ Done | 已实现：任务备注。 | — | S |
| TSK-43 | Mark task as Won't Do | 标记为已放弃 | ❌ Missing | 缺失：标记 Won't Do。 | 数据模型 | S |
| TSK-45 | Task checkbox in list and calendar | 列表/日历中的完成框 | ✅ Done | 已实现：列表中的完成框。 | — | S |
| TSK-50 | Natural-language date/time parsing on input | 自然语言日期识别 | ❌ Missing | 缺失：自然语言日期识别（今天 / 明天 / 下周三 / 3 天后）。 | NLP 解析器 | L |
| TSK-52 | 全局撤销/重做 | 全局撤销/重做 | ❌ Missing | 公开源补充：全局撤销/重做（任务编辑、完成/重开、删除/恢复、移动、批量编辑、拖拽）。 | 数据模型/服务层 | L |
| TSK-53 | 跨清单/分组拖拽 | 跨清单/分组拖拽 | ❌ Missing | 公开源补充：拖拽任务到其他清单或分组（跨容器拖拽，区别于清单内排序）。 | UI/数据模型 | M |

### Subtask · 子任务（4 项）

| ID | 功能（EN） | 中文 | 状态 | Gap | 依赖 | 工作量 |
|---|---|---|---|---|---|---|
| SUB-01 | Add subtask | 添加子任务 | ✅ Done | 已实现：添加子任务。 | — | S |
| SUB-02 | Checklist item (lightweight subtask) | 检查事项（轻量子任务） | ✅ Done | 已实现：ChecklistItem 独立实体。 | — | S |
| SUB-03 | Complete checklist item | 完成检查事项 | ✅ Done | 已实现：完成 / 取消完成检查项。 | — | S |
| SUB-10 | Delete checklist item(s) | 删除检查事项 | ✅ Done | 已实现：删除检查项。 | — | S |

### Recurrence · 重复（11 项）

| ID | 功能（EN） | 中文 | 状态 | Gap | 依赖 | 工作量 |
|---|---|---|---|---|---|---|
| REC-01 | Repeat: none | 不重复 | ✅ Done | 已实现：不重复。 | — | S |
| REC-02 | Repeat: daily / weekly / monthly / yearly | 按天/周/月/年重复 | ✅ Done | 已实现：日 / 周 / 月 / 年。 | — | S |
| REC-03 | Repeat every N days/weeks/months/years | 每 N 天/周/月/年重复 | ✅ Done | 已实现：每 N 天 / 周 / 月 / 年。 | — | S |
| REC-04 | Weekly repeat on selected weekdays | 按周几重复 | ✅ Done | 已实现：按周几重复。 | — | S |
| REC-05 | Monthly repeat by day-of-month or weekday-of-month | 按月日或第几个周几重复 | ✅ Done | 已实现：按月日或第几个周几重复。 | — | S |
| REC-06 | Yearly repeat | 按年重复 | ✅ Done | 已实现：按年重复。 | — | S |
| REC-07 | Custom repeat (advanced editor) | 自定义重复 | ✅ Done | 已实现：自定义重复编辑器。 | — | S |
| REC-08 | Repeat end: never / by count / by date | 重复结束方式：永不/按次数/按日期 | ✅ Done | 已实现：永不 / 按次数 / 按日期结束。 | — | S |
| REC-09 | Repeat-from anchor (due date / completion date / calendar default) | 重复锚点（按 due date/按完成日/日历默认） | ✅ Done | 已实现：按 due date / 完成日 / 日历默认锚点。 | — | S |
| REC-14 | Delete recurring task: this / future / all | 删除重复任务（本次/未来/全部） | ❌ Missing | 缺失：删除重复任务时选择本次 / 未来 / 全部。 | 重复实例模型 | M |
| REC-16 | Completion creates next occurrence automatically | 完成后自动生成下一次 | ✅ Done | 已实现：完成后自动生成下一次。 | — | S |

### Reminder · 提醒（5 项）

| ID | 功能（EN） | 中文 | 状态 | Gap | 依赖 | 工作量 |
|---|---|---|---|---|---|---|
| REM-01 | Set reminder on task | 任务提醒 | ✅ Done | 已实现：任务提醒。 | — | S |
| REM-02 | No reminder | 无提醒 | ✅ Done | 已实现：无提醒。 | — | S |
| REM-04 | Custom reminder time | 自定义提醒时间 | 🟡 Partial | 部分实现：支持预设偏移；缺任意自定义时刻提醒。 | UI | S |
| REM-10 | Snooze reminder | 稍后提醒 | ❌ Missing | 缺失：通知贪睡（稍后提醒）。 | 系统权限 | M |
| REM-20 | Notification permission troubleshooting | 通知权限引导 | 🟡 Partial | 部分实现：设置里有权限按钮；缺授权失败引导与诊断步骤。 | 系统权限 | S |

### List · 清单（10 项）

| ID | 功能（EN） | 中文 | 状态 | Gap | 依赖 | 工作量 |
|---|---|---|---|---|---|---|
| ORG-01 | Create list | 新建清单 | ✅ Done | 已实现：新建清单。 | — | S |
| ORG-02 | Rename list | 重命名清单 | ✅ Done | 已实现：重命名清单。 | — | S |
| ORG-03 | Delete list | 删除清单 | ✅ Done | 已实现：删除清单（任务保留并移出）。 | — | S |
| ORG-04 | List color | 清单颜色 | ✅ Done | 已实现：清单颜色。 | — | S |
| ORG-09 | Default list | 默认清单 | ❌ Missing | 缺失：默认清单设置（新建任务默认落入）。 | 设置 | S |
| ORG-17 | List sections (groups) | 清单分组 | ❌ Missing | 缺失：清单分组 / 看板列（Section / Column）。 | 数据模型 | L |
| ORG-20 | Folder: create / rename / ungroup | 文件夹：新建/重命名/解散 | ❌ Missing | 缺失：文件夹新建 / 重命名 / 解散。 | 数据模型 | L |
| ORG-24 | Inbox (default capture list) | 收集箱 | ✅ Done | 已实现：收集箱。 | — | S |
| ORG-33 | Trash view with restore and permanent delete | 垃圾桶视图（恢复/永久删除） | ❌ Missing | 缺失：垃圾桶视图（恢复 / 永久删除）。 | 数据模型 | M |
| ORG-34 | Completed view and show-completed filter | 已完成视图 | ✅ Done | 已实现：已完成视图 + Show Completed 开关。 | — | S |

### Tag · 标签（5 项）

| ID | 功能（EN） | 中文 | 状态 | Gap | 依赖 | 工作量 |
|---|---|---|---|---|---|---|
| TAG-01 | Create tag | 新建标签 | ✅ Done | 已实现：新建标签。 | — | S |
| TAG-02 | Tag a task | 给任务打标签 | ✅ Done | 已实现：给任务打标签。 | — | S |
| TAG-03 | Tag color | 标签颜色 | ✅ Done | 已实现：标签颜色。 | — | S |
| TAG-05 | Delete tag | 删除标签 | ✅ Done | 已实现：删除标签并从任务剥离。 | — | S |
| TAG-12 | Tag as list (click to filter) | 按标签筛选 | ✅ Done | 已实现：按标签筛选。 | — | S |

### Filter · 过滤器（6 项）

| ID | 功能（EN） | 中文 | 状态 | Gap | 依赖 | 工作量 |
|---|---|---|---|---|---|---|
| FLT-01 | Built-in smart lists: Today, Next 7 Days, All, Assigned to Me, Completed, Trash, Summary | 内置智能清单：今天/最近7天/所有/指派给我/已完成/垃圾桶/摘要 | 🟡 Partial | 部分实现：已有 Today / Next 7 Days / All / Completed；缺 Assigned、Trash、Summary。 | UI | M |
| FLT-02 | Custom filter (smart list) | 自定义过滤器（智能清单） | ❌ Missing | 缺失：自定义过滤器（智能清单）。 | 数据模型 | L |
| FLT-03 | Filter condition builder | 过滤条件构建器 | ❌ Missing | 缺失：过滤条件构建器 UI。 | UI | L |
| FLT-04 | Filter conditions: list, tag, date, priority, status, keyword, assignee | 过滤维度：清单/标签/日期/优先级/状态/关键词/指派人 | ❌ Missing | 缺失：清单 / 标签 / 日期 / 优先级 / 状态 / 关键词维度。 | 数据模型 | L |
| FLT-05 | Date filter: exact / range / next N days / previous N days / overdue | 日期过滤：精确/区间/未来N天/过去N天/已过期 | ❌ Missing | 缺失：日期过滤（精确 / 区间 / 未来 N 天 / 过去 N 天 / 已过期）。 | 数据模型 | M |
| FLT-10 | Show filter in sidebar | 在侧边栏显示过滤器 | ❌ Missing | 缺失：在侧边栏显示过滤器。 | UI | M |

### Search · 搜索（3 项）

| ID | 功能（EN） | 中文 | 状态 | Gap | 依赖 | 工作量 |
|---|---|---|---|---|---|---|
| SRCH-01 | Global search (tasks, tags, lists, filters) | 全局搜索 | 🟡 Partial | 部分实现：仅搜索任务标题 / 备注 / 标签；缺清单、过滤器等全局对象搜索。 | UI | M |
| SRCH-02 | Search within current list | 当前清单内搜索 | 🟡 Partial | 部分实现：当前列表即时过滤；缺独立搜索框语义与清除按钮。 | UI | S |
| SRCH-06 | Search empty state | 搜索空状态 | 🟡 Partial | 部分实现：有搜索空状态；缺引导文案与“新建任务”快捷入口。 | UI | S |

### View · 视图（6 项）

| ID | 功能（EN） | 中文 | 状态 | Gap | 依赖 | 工作量 |
|---|---|---|---|---|---|---|
| VIEW-01 | List view (standard) | 列表视图 | ✅ Done | 已实现：标准列表视图。 | — | S |
| VIEW-14 | Group by (list/date/priority/tag/assignee...) | 分组方式 | ❌ Missing | 缺失：分组方式（清单 / 日期 / 优先级 / 标签）。 | UI | L |
| VIEW-15 | Sort by (custom order/due date/priority/title/created/modified...) | 排序方式 | ✅ Done | 已实现：排序方式（截止 / 优先级 / 标题 / 创建 / 修改 / 手动）。 | — | S |
| VIEW-16 | Sort direction ascending/descending | 升序/降序 | ✅ Done | 已实现：升序 / 降序。 | — | S |
| VIEW-19 | Show completed / hide completed | 显示/隐藏已完成 | ✅ Done | 已实现：显示 / 隐藏已完成。 | — | S |
| VIEW-37 | 悬停操作 | 悬停操作 | ❌ Missing | 公开源补充：任务行悬停操作（完成/日期/优先级/移动/删除等快捷动作）。 | UI | M |

### Calendar · 日历（7 项）

| ID | 功能（EN） | 中文 | 状态 | Gap | 依赖 | 工作量 |
|---|---|---|---|---|---|---|
| CAL-03 | Month view | 月视图 | ✅ Done | 已实现：月视图（6 行网格、今天高亮、任务色条）。 | — | S |
| CAL-04 | Week view | 周视图 | ❌ Missing | 缺失：周视图。 | UI | L |
| CAL-05 | Day view | 日视图 | ❌ Missing | 缺失：日视图。 | UI | L |
| CAL-09 | Calendar view switcher | 日历视图切换 | ❌ Missing | 缺失：日历视图切换器。 | UI | S |
| CAL-11 | Drag tasks onto calendar to schedule | 拖拽任务到日历排期 | ❌ Missing | 缺失：拖拽任务到日历排期。 | UI | L |
| CAL-27 | Start week on (weekday) | 每周开始于 | ❌ Missing | 缺失：每周起始日设置。 | 设置 | S |
| CAL-40 | 日历加号新建 | 日历加号新建 | ❌ Missing | 公开源补充：日历“+”按钮，在当前日期/时段快速新建任务。 | UI | S |

### Onboarding · 引导（1 项）

| ID | 功能（EN） | 中文 | 状态 | Gap | 依赖 | 工作量 |
|---|---|---|---|---|---|---|
| ONB-09 | Empty-state guidance | 空状态引导 | 🟡 Partial | 部分实现：列表有空状态；缺首次使用引导与示例数据。 | 引导模块 | M |

### Data · 数据模型（10 项）

| ID | 功能（EN） | 中文 | 状态 | Gap | 依赖 | 工作量 |
|---|---|---|---|---|---|---|
| DAT-01 | Task record fields (51 columns) | 任务表字段（51 列） | 🟡 Partial | 部分实现：TaskItem 约 20 字段；缺状态 / 进度 / 颜色 / 时长等字段。 | 数据模型 | L |
| DAT-02 | Checklist item entity | 检查事项实体 | ✅ Done | 已实现：ChecklistItem 独立实体。 | — | S |
| DAT-03 | Project (list) entity | 清单实体 | ✅ Done | 已实现：ProjectItem。 | — | S |
| DAT-04 | Project group (folder) entity | 文件夹实体 | ❌ Missing | 缺失：文件夹实体（ProjectGroup）。 | 数据模型 | L |
| DAT-05 | Tag entity | 标签实体 | ✅ Done | 已实现：TagItem。 | — | S |
| DAT-06 | Filter (smart list) entity | 过滤器实体 | ❌ Missing | 缺失：过滤器（智能清单）实体。 | 数据模型 | L |
| DAT-07 | Column/section entity | 分组/看板列实体 | ❌ Missing | 缺失：分组 / 看板列实体。 | 数据模型 | L |
| DAT-13 | User settings entity | 用户设置实体 | ❌ Missing | 缺失：用户设置实体（部分设置目前散落在 UserDefaults）。 | 数据模型 | M |
| DAT-14 | SQLite/GRDB storage | GRDB 本地数据库 | 🟡 Partial | 部分实现：SwiftData 本地存储；缺显式 schema 迁移与 GRDB 备选路径。 | 数据模型 | L |
| DAT-15 | Soft delete / trash model | 软删除/垃圾桶模型 | ❌ Missing | 缺失：软删除 / 垃圾桶模型。 | 数据模型 | M |

### Settings · 设置（6 项）

| ID | 功能（EN） | 中文 | 状态 | Gap | 依赖 | 工作量 |
|---|---|---|---|---|---|---|
| SET-01 | Settings window with tabs | 设置窗口（分页） | 🟡 Partial | 部分实现：设置窗口为单页；缺分页标签（外观 / 通知 / 快捷键 / 数据 / 关于）。 | UI | M |
| SET-03 | Appearance tab (theme) | 外观设置 | ✅ Done | 已实现：外观（系统 / 浅色 / 深色）。 | — | S |
| SET-05 | Notifications tab | 通知设置 | 🟡 Partial | 部分实现：只有通知权限按钮；缺提醒样式 / 声音 / 默认提醒设置。 | UI | M |
| SET-12 | Auto dark mode | 自动夜间模式 | ✅ Done | 已实现：自动深色模式（跟随系统）。 | — | S |
| SET-17 | Language | 语言 | ✅ Done | 已实现：语言（系统 / 英文 / 简体中文）。 | — | S |
| SET-20 | Start week on | 每周开始于 | ❌ Missing | 缺失：每周起始日。 | UI | S |

---

## 6. V1.0 范围建议

### 6.1 必须进入 V1.0（P0 + P1，共 377 项）

**判据**：本地优先、单机单用户、不需要服务器即可完整闭环。

> **默认口径**：V1.0 包含全部 P0 + P1。只有在团队产能不足时，才按 `V1_ROADMAP.md` §6.3 的降级规则把部分 P1 移到 V1.1；降级必须由 PM 书面批准并更新本表。P2 的 183 项默认进入 V1.1/V1.2。

| 域 | 进入 V1.0 的内容 | 关键理由 |
|---|---|---|
| Task | 全部 P0/P1：创建、编辑、完成、Won't Do、垃圾桶、复制/合并/移动/批量、拖拽排序、跨清单拖拽、层级、深链、活动记录、快速语法、NLP 日期、Undo/Redo、悬停操作、拖到智能清单/标签 | 任务是产品主体 |
| Subtask | 子任务 CRUD、检查项日期/提醒、层级、转换、合并 | 项目分解 |
| Recurrence | 基础 + 高级规则、指定日期、结束条件、锚点、完成推进、单次/未来/全部、跳过、预览、时区 | 可靠重复是 TickTick 的护城河 |
| Reminder | 单/多提醒、预设、贪睡、持续提醒、通知操作、权限引导、通知中心、默认提醒 | 本地提醒是“可靠”的底线 |
| List | 清单 CRUD、颜色、emoji、类型、视图模式、排序、显示设置、默认清单、隐藏、归档、复制、分组、文件夹、拖拽建文件夹、总览、置顶、垃圾桶、Won't Do | 组织能力 |
| Tag | 创建/重命名/删除/合并/层级/管理/排序/解析 | 轻量分类 |
| Filter | 内置 + 自定义过滤器、条件构建器、全维度、逻辑组合、预览、智能分组、侧边栏、持久化、失效处理 | 核心组织能力 |
| Search | 全局搜索、分组结果、拼音、最近搜索、结果二次过滤 | 找得到才敢多记 |
| View | 列表/看板/时间线、分组、排序、显示设置、多选、多视图配置、悬停操作、看板分组颜色 | 不同场景不同视图 |
| Calendar | 年/月/周/日/3日/多周/议程、拖拽排期、全天、显示选项、导航、加号新建、当前时间线、Option 拖拽、Shift 横向滚动 | 计划场景 |
| Note | 笔记 CRUD、Markdown、代码块、沉浸写作、模板、深链、可折叠标题 | TickTick 的第二内容类型 |
| Habit | 习惯 CRUD、打卡、跳过、日志、频率、目标、提醒、统计、视图、图库、自动打卡、全部完成、热力图、排序 | 习惯是独立高频场景 |
| Focus | 番茄/正计时/倒计时、休息、关联任务、记录、统计、目标、菜单栏、从提醒开始 | 专注是独立高频场景 |
| Attachment | 附件、图片/文件/音频/链接、预览、删除 | 任务上下文 |
| Template | 保存/添加/管理/预览/唯一性、模板图库 | 重复录入 |
| Summary | 摘要、Plan My Day、每周回顾、反思、摘要过滤 | 回顾闭环 |
| ImportExport | Markdown/CSV/JSON/iCal 导入导出、预览、Finder、分享任务、从其他应用导入、Apple Reminders | 数据可逆 |
| Onboarding | 欢迎、轮播、引导、指南、空状态 | 首次体验 |
| Automation | AppIntents、URL Scheme、AppleScript、服务菜单、Widget、Spotlight | 本地自动化 |
| Integration | 本地日历只读显示（INT-01）、服务菜单、AppleScript、Spotlight | 仅本地 |
| Data | 统一模型、过滤器/分组/文件夹/习惯/专注/倒数日/模板/重复实例/例外/便签/四象限实体、设置、软删除、迁移、备份/恢复 ID | 地基 |
| Settings | 分页设置、外观、通知、快捷键、默认值、重置、关于、模块开关 | 可配置 |
| Shell | 三栏、侧边栏 IA、Mini 窗口、全局快捷键、菜单栏、Dock、标签栏、分屏、命令面板、独立窗口 | 外壳体验 |

### 6.2 明确 Cut（80 项，不进入 V1.0 验收）

| 域 | 数量 | 代表 ID | 原因 |
|---|---:|---|---|
| Account 账号 | 20 | ACC-01…ACC-20 | 需要服务器、身份系统与支付 |
| Collab 协作 | 15 | CLB-01…CLB-15 | 需要多用户与实时同步 |
| AI | 15 | AI-01…AI-15 | 需要模型服务与云端 |
| Integration 集成 | 14 | INT-02…INT-15 | 需要账号授权与网络 |
| List 清单 | 6 | ORG-15, ORG-27…ORG-31 | 共享/权限属协作 |
| Settings 设置 | 3 | SET-02, SET-08, SET-31 | 账号/会员/协作通知 |
| Task 任务 | 2 | TSK-38, TSK-39 | 评论与 @ 提及属协作 |
| Reminder 提醒 | 1 | REM-13 | 邮件提醒属云端 |
| Focus 专注 | 1 | FOC-28 | 跨设备同步属云端 |
| Data 数据 | 1 | DAT-10 | 日历订阅属云端 |
| Attachment 附件 | 1 | ATT-11 | 上传进度属云端 |
| Search 搜索 | 1 | SRCH-05 | 云端搜索回退 |
| **合计** | **80** | | |

> **规则**：任何 Cut 项如果未来要做，必须单独立项、单独设计本地替代方案，不能在 V1.0 里“顺手加回来”。

### 6.3 V1.0 之后（P2，183 项）

- 四象限（MTX-01…13）、桌面便签（STK-01…12）、倒数日（CNT-01…23）三个独立模块。
- 年视图/热力图、多周视图、多时区、农历/伊斯兰历/希伯来历/波斯历/印度历、节假日。
- 看板尺寸/时间线缩放/界面风格/自定义主题/应用图标/看板分组颜色。
- 打印、习惯/倒数日小组件、Handoff、Safari 扩展、日历批量操作。
- 公开源补充的 P2：清单背景、艾宾浩斯重复、每日摘要、优先级铃声、自动打卡、全部完成、习惯热力图、习惯排序、农历倒数日、倒数日分组、可折叠标题、可自定义详情菜单、私密备注、导入 Apple Reminders。
- 各类“上限/限制”类条目（Veyra 无订阅分层，天然不需要）。

**例外**：如果 M1.7 提前完成，按“倒数日 → 四象限 → 便签”的顺序前移，因为它们是独立模块、回归风险低。

### 6.4 ⚠️ 需要确认 / 已解决

| ID | 问题 | 处理 |
|---|---|---|
| FLT-12 | “提前 N 天显示”语义 | **已解决**：`advanceDays` = 从到期日前 N 天起出现在智能清单；N=0 表示仅到期日当天 |
| FLT-13 | “当天显示”语义 | **已解决**：`showOnDay` = 仅在到期日当天出现，覆盖 `advanceDays` |
| VIEW-13 | 多视图配置每清单还是全局 | **已解决**：每清单独立 + 全局默认；`应用到所有清单` 可批量覆盖 |
| SET-10 | 哪些模块可禁用 | **已解决**：习惯/专注/倒数日/四象限/便签可禁用；任务/日历/笔记/搜索不可禁用；禁用隐藏入口、停提醒、保留数据 |
| TPL-09 | 模板是否含子任务/附件 | **已解决**：含子任务 + 提醒，不含附件 |
| ATT-04/05 | 附件大小/数量限制 | **已解决**：本地存储不设人为限制，仅提示磁盘空间 |
| REC-19/20 | 工作日重复是否跳法定节假日 | 降级 P2：V1.0 先做周一至周五，节假日作为数据包 |
| REC-21…25 | 农历/伊斯兰历等是否进 V1.0 | 降级 P2：先做副日历显示 |
| TSK-27 | 任务转日历事件是否写回系统日历 | 建议 P2：V1.0 只读展示系统日历 |
| HAB-31 | 是否复刻桌面端编辑限制 | 不复刻：Veyra 允许完整编辑（超越点） |
| ORG-38 | 清单背景 | 公开源标注 macOS 不支持；P2 观察，不阻塞 |
| CAL-36 | 日历批量操作 | 公开源标注 Mac 限制；P2 观察，不阻塞 |
| TSK-56 | 私密备注与任务备注边界 | **P2 延期**：按建议作为任务备注的“私密”标记，不引入评论实体 |
| SHE-14 / TSK-40 / CNT-18 | 低置信 | M1.3 前做 30 分钟 UI 走查 |

### 6.5 公开源 P0 降级理由（28 个条目 / 29 个 ID）

公开源给出 75 个 P0，映射后 48 个落在 GAP 的 P0；其余按 28 个条目计（29 个 ID，其中 TT-040/041 为合并写法）降级。理由如下（不是判错，是口径差异）：

| 理由 | 公开 P0 ID | 说明 |
|---|---|---|
| 已补为 P0/P1 新 ID | TT-061 → TSK-52；TT-128 → TSK-53；TT-193 → CAL-40；TT-345 → VIEW-37 | 本版已补齐，不再降级 |
| macOS 无对应形态 | TT-087 锁屏通知；TT-107 清单背景；TT-190 全天泳道；TT-325 日期时间设置；TT-343 菜单栏快捷键 | 平台差异，降为 P1/P2 |
| 已被更高优先级功能覆盖 | TT-001 全局快速添加；TT-004 chips；TT-006 智能识别开关；TT-022 复制任务；TT-034 展开/折叠子任务；TT-040/041 时长/多日；TT-058 笔记指示；TT-076 重复预览；TT-099 通知深链；TT-108 清单排序；TT-147 手动排序；TT-154 看板加任务；TT-192 今天/前后；TT-197 搜索范围；TT-206 自定义排序；TT-344 右键菜单 | 功能已存在，只是交互细节归入 P1/P2 |
| 公开源 P0 偏营销口径 | TT-082 多提醒；TT-085 提醒弹窗操作；TT-086 系统通知 | 实际是 P1 增强，不是“不做就不能用” |


### 6.6 三个 P1 决策定稿

#### FLT-12 / FLT-13：提前 N 天与当天显示

**规则**：

- `advanceDays`（FLT-12）：任务从“到期日 - N 天”的 00:00 起，出现在该智能清单中；N=0 表示只在到期日当天出现。
- `showOnDay`（FLT-13）：为 `true` 时，只在到期日当天出现，覆盖 `advanceDays`。
- 已过期任务永远出现（除非过滤器显式排除）。
- 全天任务按本地日历日计算；有时间任务也按本地日历日计算，不按 24 小时滚动。
- “最近 N 天”类过滤器的窗口为 `[today, today+N-1]`，含今天。

**例子**（今天 = 2026-11-28）：

| 任务到期 | advanceDays | showOnDay | 出现日期 |
|---|---:|---|---|
| 2026-11-30 | 3 | false | 11-27、11-28、11-29、11-30 |
| 2026-11-30 | 0 | false | 11-30 |
| 2026-11-30 | 3 | true | 11-30 |
| 2026-11-25（已过期） | 0 | false | 11-28（今天，过期仍显示） |
| 2026-12-05 | 7 | false | 11-28…12-05 |

#### VIEW-13：多视图配置

**规则**：**每清单独立 + 全局默认**。

- 每个清单拥有自己的视图配置列表（列表/看板/时间线、分组、排序、显示选项）。
- 全局默认用于“新建清单”与“没有配置的清单”。
- `应用到所有清单` 可把当前配置批量覆盖到全部清单（需确认）。
- 删除某清单的最后一个视图 → 回退全局默认，不允许清单无视图。
- 视图配置随清单导出/导入。

#### SET-10：可禁用模块

**可禁用**：习惯、专注、倒数日、四象限、桌面便签。

**不可禁用**：任务、日历、笔记、搜索、设置、数据。

**禁用行为**：

1. 从底部模块标签、侧边栏、命令面板隐藏入口。
2. 停止该模块的提醒/通知（习惯提醒、专注计时）。
3. 保留全部数据；重新启用后恢复。
4. 设置页显示“已禁用”，提供 `启用` 按钮。
5. 禁用不影响其他模块的引用（如任务关联的专注记录仍保留）。

---

## 7. 风险与依赖

| 风险 | 影响 | 缓解 |
|---|---|---|
| 数据模型反复迁移 | 每个视图返工 | M1.3 先冻结 schema v2，写迁移测试 |
| 重复实例/例外语义复杂 | 重复任务错乱 | 先写 golden tests 再实现；`RepeatException` 语义见 `REQUIREMENTS_V1.md` §3.9 |
| 日历性能（10k 任务） | 周视图卡顿 | 按月预取 + 虚拟化 + 只渲染可视区 |
| 过滤器条件树过深 | 编译/求值错误 | 条件树 AST + 单元测试 + 失效降级 |
| 撤销栈跨模块 | 撤销破坏数据 | 命令模式 + 每个命令可逆 + 事务 |
| 本地通知不可靠（重启/时区） | 漏提醒 | 启动时重算全部 pending + 提供“立即提醒”自检 |
| 中英双语文案膨胀 | 截断/漏翻 | String Catalog 强制 + 截断测试 + 伪本地化 |
| Clean-room 边界 | 法律风险 | 只保留行为规格，删除一切原文/资产引用 |

---

## 8. 验收口径

1. **覆盖率**：`GAP_ANALYSIS_FULL.md` 中 P0/P1 行 100% 有实现 PR 与测试记录。
2. **闭环率**：P0/P1 中 `❌ Missing` 归零；`🟡 Partial` 归零（要么 Done，要么降级为 P2 并记录理由）。
3. **回归**：每次 milestone 结束跑全量测试 + 双语截图回归 + 深色模式回归。
4. **Clean-room**：随机抽查 20 个实现，确认无 TickTick 字符串/资产/类名。
5. **发布门槛**：见 `docs/product/REQUIREMENTS_V1.md` §7 Definition of Done。
