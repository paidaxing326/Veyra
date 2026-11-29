# Veyra × TickTick 功能差距分析（全量 640 项）

> **用途**：这是 `GAP_ANALYSIS.md` 的完整附录，也是 V1.0 功能对齐的唯一逐条台账。**640 = 596 静态 + 44 公开源补充**；静态 ID 原样保留、不重排，公开源补充使用 `MISSING_FEATURES.csv` 建议的新 ID。
>
> **数据源**：`docs/research/ticktick_static_features.csv`（596 行）+ `docs/research/MISSING_FEATURES.csv`（45 行 / 44 个唯一功能；TT-342 与 TT-296 重复，只建一个 backlog 项）。功能名、UI/UX 提示、数据模型提示、置信度来自研究阶段；`Gap / 依赖 / 工作量 / 优先级` 是 PM 判定。
>
> **Clean-room**：本文件只记录行为与能力，不包含 TickTick 的代码、图标、文案或资产。实现必须自研（见 `docs/product/V1_PRINCIPLE.md`）。

## 图例

| 字段 | 取值 |
|---|---|
| 来源 | `静态` = 来自 596 行静态清单；`公开源` = 来自 351 条公开功能并集、静态清单未收录 |
| 状态 | ✅ Done 已实现；🟡 Partial 部分实现；❌ Missing 缺失；✂️ Cut V1.0 明确不做 |
| 优先级 | P0 不做就无法替代日常使用；P1 显著提升效率/体验；P2 高级/锦上添花；Cut 云端/账号/AI/支付/协作 |
| 依赖 | 数据模型 / UI / 系统权限 / 服务层 / 导入导出 / AppIntents / 模块名 / — |
| 工作量 | S < 1 天；M 1–3 天；L 1–2 周；XL > 2 周（单人全职口径，含测试） |
| 置信度 | 静态行：High/Medium/Low；公开源行：High (public-source) / Medium (public-source) / High (UI audit) / Medium (UI audit) |
| UI/UX 提示 | 研究阶段从 nib / 字符串 / 类名反推的交互线索，供 Design 参考，不是规格 |
| 数据模型提示 | 研究阶段从本地 schema / 类名反推的字段线索，仅供理解语义；实现时必须使用 Veyra 自己的命名与结构，不得照搬 |
| 备注 | ⚠️ 表示需要 PM/用户确认或低置信；其余为 — |


## Shell · 应用外壳与导航（22 项：✅2 / 🟡5 / ❌15 / ✂️0；公开源 0）

| ID | 功能（EN） | 中文 | 来源 | 状态 | 优先级 | Gap（缺什么 / 已有什么） | 依赖 | 工作量 | 置信度 | 备注 | UI/UX 提示（研究） | 数据模型提示（研究） |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| SHE-01 | Main window with three-pane layout (sidebar / list / detail) | 主窗口三栏布局（侧边栏/列表/详情） | 静态 | ✅ Done | P0 | 已实现：侧边栏 / 列表 / 详情三栏布局。 | — | S | High | — | Sidebar → list → detail; detail can be side-peek or popover; split view with Calendar supported. | NavigationState, WindowState |
| SHE-02 | Mini window (floating quick-capture window) | 辅助窗体（Mini 窗口） | 静态 | 🟡 Partial | P1 | 部分实现：已有 Quick Add 浮层；缺独立 Mini 窗口（常驻、可吸附、独立快捷键）。 | UI | M | High | — | Global hotkey opens a small always-available capture window; separate from main window. | — |
| SHE-03 | Show/Hide main window | 显示/隐藏主窗口 | 静态 | ❌ Missing | P1 | 缺失：全局快捷键显示/隐藏主窗口。 | 系统权限 | S | High | — | Global shortcut toggles main window visibility. | — |
| SHE-04 | Shortcut open/close window | 快捷开启/关闭弹窗 | 静态 | 🟡 Partial | P1 | 部分实现：⌘N 仅应用内生效；缺全局开/关快捷键。 | 系统权限 | S | High | — | Dedicated shortcut for the floating/quick window. | — |
| SHE-05 | Show app icon in Dock | 在Dock中显示应用图标 | 静态 | ❌ Missing | P2 | 缺失：Dock 图标显示开关。 | UI | S | High | — | App can run as menu-bar-only (no Dock icon). | — |
| SHE-06 | Launch at login | 开机时启动 | 静态 | ❌ Missing | P1 | 缺失：开机自启动（SMAppService）。 | 系统权限 | S | High | — | Standard login item toggle. | — |
| SHE-07 | Minimize app when auto launching | 自动启动时最小化应用 | 静态 | ❌ Missing | P2 | 缺失：自启动时最小化到菜单栏的选项。 | UI | S | Medium | — | Behavioral sub-option of launch-at-login. | — |
| SHE-08 | Choose window type when launching | 启动时打开的窗口类型 | 静态 | ❌ Missing | P2 | 缺失：启动时打开的窗口类型（主窗口/Mini 窗口/无）。 | UI | S | Medium | — | Lets user pick main window vs mini window at launch. | — |
| SHE-09 | Menu bar (status item) mode with task list, calendar and focus panels | 菜单栏模式：任务列表/日历/专注面板 | 静态 | ❌ Missing | P1 | 缺失：菜单栏常驻模式（任务列表 / 日历 / 专注面板）。 | UI/系统权限 | L | High | — | Status-item popover with three tabs; quick task add from menu bar. | — |
| SHE-10 | Dock tile badge / task count on Dock icon | Dock 图标任务数角标 | 静态 | ❌ Missing | P1 | 缺失：Dock 角标任务数及计数来源设置。 | 系统权限 | M | High | — | Badge counts a chosen smart list (e.g. Today). | — |
| SHE-11 | Tab bar with module tabs (Tasks / Calendar / Focus / Habit / Countdown / Matrix) | 底部模块标签栏（任务/日历/专注/习惯/倒数日/四象限） | 静态 | ❌ Missing | P1 | 缺失：底部模块标签栏（任务 / 日历 / 专注 / 习惯 / 倒数日 / 四象限）。 | UI | M | Medium | — | Modules can be enabled/disabled in settings; tab bar is the primary module switch. | — |
| SHE-12 | Sidebar with smart lists, lists, tags, filters | 侧边栏（智能清单/清单/标签/过滤器） | 静态 | 🟡 Partial | P0 | 部分实现：侧边栏已有智能清单 / 清单 / 标签；缺过滤器区与分组折叠。 | UI | M | High | — | Sectioned sidebar; sections can be shown/hidden; drag to reorder. | — |
| SHE-13 | Sidebar count badge | 侧边栏数量 | 静态 | ✅ Done | P1 | 已实现：侧边栏计数。 | — | S | Medium | — | Show/hide per-list task counts in sidebar. | — |
| SHE-14 | Clickable area of folders | 文件夹可点击区域 | 静态 | ❌ Missing | P2 | 缺失：文件夹可点击区域设置。 | UI | S | Low | ⚠️ 低置信：需 UI 走查 | Preference controlling whether clicking the folder row navigates or expands. | — |
| SHE-15 | Split view: task list + calendar side by side | 任务与日历并列显示（分屏） | 静态 | ❌ Missing | P1 | 缺失：任务列表与日历分屏并列显示。 | UI | L | High | — | Right-click Task tab → Show with Calendar; drag tasks onto calendar grid/timeline to schedule. | — |
| SHE-16 | Side-by-side list container (two lists at once) | 双列表并列容器 | 静态 | ❌ Missing | P2 | 缺失：双列表并列容器。 | UI | L | Medium | — | Two task lists visible simultaneously; position toggle. | — |
| SHE-17 | Task detail layout: side peek vs pop-up | 任务详情样式：侧边栏/弹窗 | 静态 | 🟡 Partial | P1 | 部分实现：详情固定为侧栏；缺 side-peek / 弹出窗口两种布局切换。 | UI | M | High | — | When window is too narrow, detail falls back to the chosen style. | — |
| SHE-18 | Command menu / command palette | 指令菜单（命令面板） | 静态 | ❌ Missing | P1 | 缺失：命令面板（搜索命令并执行）。 | UI | L | High | — | Keyboard-driven command palette for navigation and actions. | — |
| SHE-19 | Quick Access (global action menu) | 快速前往 | 静态 | ❌ Missing | P2 | 缺失：全局 Quick Access 动作菜单。 | UI | M | Medium | — | Jump to any smart list/module from a single menu. | — |
| SHE-20 | Full-screen mode | 全屏模式 | 静态 | 🟡 Partial | P1 | 部分实现：系统全屏可用；缺应用内全屏入口与状态记忆。 | UI | S | High | — | Standard macOS full-screen toggling. | — |
| SHE-21 | Pin app / keep window on top | 置顶应用 | 静态 | ❌ Missing | P2 | 缺失：窗口置顶（keep window on top）。 | UI | S | Low | — | Keeps the app window above others. | — |
| SHE-22 | Multiple windows / task detail in separate window | 任务详情独立窗口 | 静态 | ❌ Missing | P1 | 缺失：任务详情独立窗口。 | UI | M | High | — | Task and note detail can open in a separate window. | — |

## Task · 任务（57 项：✅12 / 🟡11 / ❌32 / ✂️2；公开源 7）

| ID | 功能（EN） | 中文 | 来源 | 状态 | 优先级 | Gap（缺什么 / 已有什么） | 依赖 | 工作量 | 置信度 | 备注 | UI/UX 提示（研究） | 数据模型提示（研究） |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TSK-01 | Create task with title | 新建任务（标题） | 静态 | ✅ Done | P0 | 已实现：Quick Add 与详情面板创建任务。 | — | S | High | — | Enter creates task inline; Cmd+Enter adds task and keeps focus. | ZTTTASK.ZTITLE |
| TSK-02 | Inline add-task bar at bottom/top of list | 列表内快速添加条 | 静态 | 🟡 Partial | P0 | 部分实现：有添加入口；缺列表内常驻快速添加条（顶部/底部）。 | UI | M | High | — | Persistent input row at list bottom; can be hidden. | — |
| TSK-03 | Add task below / above current task | 在上方/下方添加任务 | 静态 | ❌ Missing | P1 | 缺失：在当前任务上方 / 下方插入任务。 | UI | M | High | — | Contextual insert relative to selected row. | — |
| TSK-04 | Edit task title inline | 行内编辑标题 | 静态 | ✅ Done | P0 | 已实现：详情面板内联编辑标题。 | — | S | High | — | Double-click or Enter on selected row. | ZTTTASK.ZTITLE |
| TSK-05 | Task description / note body | 任务描述 | 静态 | ✅ Done | P0 | 已实现：多行任务描述。 | — | S | High | — | Multi-line rich text; supports Markdown rendering. | ZTTTASK.ZDEZCRIPTION |
| TSK-06 | Task detail panel with sections (title, description, subtasks, tags, attachments, activity) | 任务详情面板（分区） | 静态 | 🟡 Partial | P0 | 部分实现：详情已分区；缺附件区、动态区与底部操作栏。 | UI | M | High | — | Single scrollable detail with sticky header; bottom action bar. | — |
| TSK-07 | Set due date | 设置截止日期 | 静态 | ✅ Done | P0 | 已实现：日期选择器 + 全天切换。 | — | S | High | — | Date picker with natural-language input; all-day toggle. | ZTTTASK.ZSTARTDATE/ZENDDATE/ZALLDAY |
| TSK-08 | Set start date / end date (task duration) | 设置开始/结束时间（任务时间段） | 静态 | 🟡 Partial | P1 | 部分实现：已有 startDate；缺结束时间 / 时长字段与日历跨度显示。 | 数据模型 | M | High | — | Premium: tasks with both start and end time span a duration on calendar. | ZTTTASK.ZSTARTDATE,ZENDDATE |
| TSK-09 | All-day task | 全天任务 | 静态 | ✅ Done | P0 | 已实现：全天任务。 | — | S | High | — | No time component; reminder defaults differ. | ZTTTASK.ZALLDAY |
| TSK-10 | Set time | 设置时间 | 静态 | ✅ Done | P0 | 已实现：时间选择。 | — | S | High | — | Time picker + timezone selector when enabled. | — |
| TSK-11 | Task priority (none/low/medium/high) | 任务优先级（无/低/中/高） | 静态 | ✅ Done | P0 | 已实现：无 / 低 / 中 / 高四档优先级。 | — | S | High | — | Color-coded flags; menu shortcuts for each level. | ZTTTASK.ZPRIORITY |
| TSK-12 | Task progress percentage | 任务进度 | 静态 | 🟡 Partial | P1 | 部分实现：子任务进度条；缺手动进度百分比字段。 | 数据模型 | S | Medium | — | Shown for tasks with subtasks/checklist; derived or manual. | ZTTTASK.ZPROGRESS |
| TSK-13 | Task status (normal / completed / won't do / abandoned) | 任务状态（正常/已完成/已放弃/已取消） | 静态 | 🟡 Partial | P0 | 部分实现：仅正常 / 完成；缺 Won't Do 终态。 | 数据模型 | M | High | — | Won't Do is a distinct terminal state, excluded from normal lists but shown in Completed view. | ZTTTASK.ZSTATUS |
| TSK-14 | Complete task | 标记为已完成 | 静态 | ✅ Done | P0 | 已实现：完成任务（含子任务联动）。 | — | S | High | — | Checkbox toggle; Cmd+Enter on selected; completes all subtasks by default. | ZTTTASK.ZSTATUS,ZCOMPLETIONDATE |
| TSK-15 | Reopen completed task | 重新开始（取消完成） | 静态 | ✅ Done | P0 | 已实现：重新打开已完成任务。 | — | S | High | — | Clears completion date; for recurring tasks may regenerate instance. | ZTTTASK.ZSTATUS |
| TSK-16 | Edit completed date | 修改完成时间 | 静态 | ❌ Missing | P2 | 缺失：修改完成时间。 | UI | S | Medium | — | Manual override of completion timestamp. | ZTTTASK.ZCOMPLETIONDATE |
| TSK-17 | Delete task (move to Trash) | 删除任务（移入垃圾桶） | 静态 | 🟡 Partial | P0 | 部分实现：删除有二次确认，但为物理删除；缺垃圾桶软删除。 | 数据模型 | M | High | — | Soft delete; restorable from Trash. | ZTTTASK.ZDELETIONSTATUS |
| TSK-18 | Delete forever | 永久删除 | 静态 | ❌ Missing | P0 | 缺失：永久删除 / 清空垃圾桶。 | 数据模型 | S | High | — | Confirmation dialog; irreversible. | — |
| TSK-19 | Duplicate task | 复制任务 | 静态 | ❌ Missing | P1 | 缺失：复制任务（可选是否保留完成状态）。 | UI | S | High | — | Copies fields; optional include completed status of checklist/subtasks. | — |
| TSK-20 | Duplicate multiple tasks / merge into one | 多任务复制/合并为一个任务 | 静态 | ❌ Missing | P1 | 缺失：多任务合并为一个带子任务的任务。 | UI | M | High | — | Merge N tasks into one task with N subtasks; attachments/comments dropped. | — |
| TSK-21 | Move task to another list | 移动任务到其他清单 | 静态 | ❌ Missing | P0 | 缺失：移动任务到其他清单（保留 / 清除日期选项）。 | UI | S | High | — | Move dialog with list picker; keeps or resets dates per option. | ZTTTASK.ZPROJECTID |
| TSK-22 | Batch edit multiple tasks | 批量编辑多个任务 | 静态 | ❌ Missing | P1 | 缺失：多选后批量编辑清单 / 日期 / 优先级 / 标签。 | UI | L | High | — | Multi-select then change list/date/priority/tags at once. | — |
| TSK-23 | Batch add tasks from pasted text (one per line) | 批量添加任务（按行） | 静态 | ❌ Missing | P1 | 缺失：按行批量添加任务。 | UI | S | High | — | Paste multi-line text → one task per row. | — |
| TSK-24 | Batch add from clipboard: first row title, rest description | 从剪贴板添加（首行标题，其余描述） | 静态 | ❌ Missing | P2 | 缺失：从剪贴板添加（首行标题、其余描述）。 | UI | S | High | — | Alternative clipboard import mode. | — |
| TSK-25 | Convert task to note | 任务转换为笔记 | 静态 | ❌ Missing | P1 | 缺失：任务转换为笔记（依赖笔记模块）。 | 笔记模块 | M | High | — | Notes are a separate content type in the same list. | ZTTTASK.ZKIND |
| TSK-26 | Convert note to task | 笔记转换为任务 | 静态 | ❌ Missing | P1 | 缺失：笔记转换为任务。 | 笔记模块 | M | High | — | Guarded: tasks with subtasks cannot become notes. | ZTTTASK.ZKIND |
| TSK-27 | Convert task to calendar event | 任务转换为日程 | 静态 | ❌ Missing | P2 | 缺失：任务转换为日历事件。 | 系统权限 | M | Medium | ⚠️ P2 延期：V1.0 只读展示系统日历 | Creates event in a connected calendar. | — |
| TSK-28 | Task type (task vs note) attribute | 任务类型（任务/笔记） | 静态 | 🟡 Partial | P1 | 部分实现：仅任务类型；缺任务 / 笔记双类型字段。 | 数据模型 | M | High | — | List can be task-type or note-type; type change affects new items only. | ZTTTASK.ZKIND,ZTASKTYPE |
| TSK-29 | Pin task | 置顶任务 | 静态 | ✅ Done | P0 | 已实现：置顶任务。 | — | S | High | — | Pinned tasks sort above others; manual pin per list. | ZTTTASK.ZPINNEDDATE |
| TSK-30 | Task ordering / manual drag reorder | 手动拖拽排序 | 静态 | 🟡 Partial | P1 | 部分实现：已有 sortOrder 字段；缺拖拽排序 UI 与排序模式切换。 | UI | M | High | — | Manual order only when sort is manual; otherwise drag disabled. | ZTTTASK.ZSORTORDER |
| TSK-31 | Task indent / hierarchy display | 任务层级缩进显示 | 静态 | 🟡 Partial | P1 | 部分实现：已有 parentID；缺层级缩进显示与展开 / 折叠。 | UI | M | High | — | Hierarchy capped at 5 levels; deeper subtasks are clamped to level 5. | ZTTTASK.ZPARENTID,ZCHILDIDS |
| TSK-32 | Collapse/expand all subtasks | 展开/折叠全部子任务 | 静态 | ❌ Missing | P1 | 缺失：展开 / 折叠全部子任务。 | UI | S | High | — | Per-list and per-task collapse state. | ZTTTASK.ZCOLLAPSED |
| TSK-33 | Open task in separate window | 在独立窗口打开任务 | 静态 | ❌ Missing | P1 | 缺失：在独立窗口打开任务。 | UI | M | High | — | Double-click title opens detail window; supports multiple windows. | — |
| TSK-34 | Task link / deep link | 任务深链 | 静态 | ❌ Missing | P1 | 缺失：任务深链 veyra://task/<id>。 | URL Scheme | S | High | — | Copy internal link; opens task when pasted. | — |
| TSK-35 | Link task as subtask of another task (link parent) | 关联为主任务的子任务 | 静态 | ❌ Missing | P1 | 缺失：把任务关联为另一个任务的子任务。 | 数据模型 | M | High | — | Creates parent/child relation without moving content; warns at level cap. | ZTTTASK.ZPARENTID |
| TSK-36 | Associate/link related task or note | 关联任务/笔记 | 静态 | ❌ Missing | P2 | 缺失：关联任务 / 笔记。 | 数据模型 | M | Medium | — | Two-way related-content link list. | — |
| TSK-37 | Task activity / change history | 任务动态（修改历史） | 静态 | ❌ Missing | P1 | 缺失：任务修改历史（活动记录）。 | 数据模型 | L | High | — | Premium: per-task audit trail of field changes. | — |
| TSK-38 | Task comments | 任务评论 | 静态 | ✂️ Cut | Cut | 不做：任务评论属协作能力。 | — | - | High | — | Comment threads on tasks (also used in shared lists). | — |
| TSK-39 | Mention people in comment (@) | 评论中@提及 | 静态 | ✂️ Cut | Cut | 不做：评论 @ 提及属协作能力。 | — | - | Medium | — | Autocomplete recent collaborators. | — |
| TSK-40 | Task location field | 任务地点 | 静态 | ❌ Missing | P2 | 缺失：任务地点字段。 | 数据模型 | S | Low | ⚠️ 低置信：需 UI 走查 | Free-text address shown in detail. | — |
| TSK-41 | Task color / list color | 任务颜色（清单色） | 静态 | 🟡 Partial | P1 | 部分实现：清单颜色已有；缺任务自定义颜色。 | 数据模型 | S | High | — | Task blocks can be colored by list/tag/priority/custom. | — |
| TSK-42 | Task notes (quick memo) field | 任务备注 | 静态 | ✅ Done | P0 | 已实现：任务备注。 | — | S | High | — | Lightweight note attached to task (distinct from description in some surfaces). | — |
| TSK-43 | Mark task as Won't Do | 标记为已放弃 | 静态 | ❌ Missing | P0 | 缺失：标记 Won't Do。 | 数据模型 | S | High | — | Distinct from delete; kept in Completed & Won't Do section. | ZTTTASK.ZSTATUS |
| TSK-44 | Postpone task to today | 顺延至今天 | 静态 | ❌ Missing | P1 | 缺失：顺延至今天。 | UI | S | High | — | Bulk-reschedule overdue tasks to today. | — |
| TSK-45 | Task checkbox in list and calendar | 列表/日历中的完成框 | 静态 | ✅ Done | P0 | 已实现：列表中的完成框。 | — | S | High | — | Optional quick-complete checkbox on rows and calendar items. | — |
| TSK-46 | Show task time on row | 列表显示任务时间 | 静态 | 🟡 Partial | P1 | 部分实现：列表显示日期；缺“显示时间”开关与排版。 | UI | S | High | — | Toggle time text under title. | — |
| TSK-47 | Show task only (hide note bodies) | 仅显示任务 | 静态 | ❌ Missing | P2 | 缺失：仅显示任务（隐藏描述正文）。 | UI | S | Medium | — | List display option hiding note content. | — |
| TSK-48 | Task summary preview | 任务摘要预览 | 静态 | ❌ Missing | P2 | 缺失：任务摘要预览。 | UI | S | Medium | — | AI-generated summary block inserted into description. | — |
| TSK-49 | Quick-add syntax: #tag, @list, ^date, !priority | 快速添加语法：#标签、@清单、^日期、!优先级 | 静态 | ❌ Missing | P1 | 缺失：#标签 @清单 ^日期 !优先级 快速语法。 | 解析器 | M | High | — | Symbols typed in the title are parsed and stripped; parsed chips are shown inline and clickable to cancel. | ZTTTASK.ZSTRINGOFTAGS,ZREPEATRULE,ZPRIORITY |
| TSK-50 | Natural-language date/time parsing on input | 自然语言日期识别 | 静态 | ❌ Missing | P0 | 缺失：自然语言日期识别（今天 / 明天 / 下周三 / 3 天后）。 | NLP 解析器 | L | High | — | Recognises 'tomorrow', 'next friday', '9am' etc.; toggleable. | ZTTTASK.ZSTARTDATE |
| TSK-51 | User-configurable detail action menu. | 可自定义详情操作菜单 | 公开源 | ❌ Missing | P2 | 公开源补充：可自定义任务详情操作菜单（用户选择显示哪些动作）。 | UI | M | High (public-source) | — | User-configurable detail action menu. | — |
| TSK-52 | Global Undo/Redo across edits, complete/reopen, delete/restore, move, bulk edit, drag. | 全局撤销/重做 | 公开源 | ❌ Missing | P0 | 公开源补充：全局撤销/重做（任务编辑、完成/重开、删除/恢复、移动、批量编辑、拖拽）。 | 数据模型/服务层 | L | High (UI audit) | — | Global Undo/Redo across edits, complete/reopen, delete/restore, move, bulk edit, drag. | — |
| TSK-53 | Drag tasks between lists/sections; distinct from in-list reorder. | 跨清单/分组拖拽 | 公开源 | ❌ Missing | P0 | 公开源补充：拖拽任务到其他清单或分组（跨容器拖拽，区别于清单内排序）。 | UI/数据模型 | M | High (public-source) | — | Drag tasks between lists/sections; distinct from in-list reorder. | — |
| TSK-54 | Drop a task on a smart list to set the corresponding date. | 拖到智能清单设置日期 | 公开源 | ❌ Missing | P1 | 公开源补充：拖到智能清单上直接设置对应日期（如拖到“今天”设为今天）。 | UI | S | High (public-source) | — | Drop a task on a smart list to set the corresponding date. | — |
| TSK-55 | Drop a task on a tag to apply that tag. | 拖到标签打标签 | 公开源 | ❌ Missing | P1 | 公开源补充：拖到标签上直接给任务打该标签。 | UI | S | High (public-source) | — | Drop a task on a tag to apply that tag. | — |
| TSK-56 | Private comment-as-note surface (no collaboration). | 评论作为私密备注 | 公开源 | ❌ Missing | P2 | 公开源补充：把评论作为私密备注入口（非协作场景，本地单用户）。 | 数据模型 | M | High (public-source) | ⚠️ P2 延期：作为任务备注的私密标记，不引入评论实体 | Private comment-as-note surface (no collaboration). | — |
| TSK-58 | Quick-add row action dropdown: date/priority/list/reminder. | 快速添加下拉动作 | 公开源 | ❌ Missing | P1 | 公开源补充：快速添加行的下拉动作菜单（日期/优先级/清单/提醒）。 | UI | S | High (public-source) | — | Quick-add row action dropdown: date/priority/list/reminder. | — |

## Subtask · 子任务（15 项：✅5 / 🟡1 / ❌9 / ✂️0；公开源 0）

| ID | 功能（EN） | 中文 | 来源 | 状态 | 优先级 | Gap（缺什么 / 已有什么） | 依赖 | 工作量 | 置信度 | 备注 | UI/UX 提示（研究） | 数据模型提示（研究） |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| SUB-01 | Add subtask | 添加子任务 | 静态 | ✅ Done | P0 | 已实现：添加子任务。 | — | S | High | — | Nested under parent; max 5 levels. | ZTTCHECKLISTITEM / ZTTTASK.ZPARENTID |
| SUB-02 | Checklist item (lightweight subtask) | 检查事项（轻量子任务） | 静态 | ✅ Done | P0 | 已实现：ChecklistItem 独立实体。 | — | S | High | — | Checklist items are a separate entity with own reminder/date/status. | ZTTCHECKLISTITEM |
| SUB-03 | Complete checklist item | 完成检查事项 | 静态 | ✅ Done | P0 | 已实现：完成 / 取消完成检查项。 | — | S | High | — | Checkbox per item; parent progress derived. | ZTTCHECKLISTITEM.ZSTATUS |
| SUB-04 | Checklist item reminder | 检查事项提醒 | 静态 | ❌ Missing | P1 | 缺失：检查项提醒。 | 系统权限 | M | High | — | Premium: separate reminder per checklist item. | ZTTCHECKLISTITEM.ZSTARTDATE |
| SUB-05 | Checklist item due date/time | 检查事项日期时间 | 静态 | ❌ Missing | P1 | 缺失：检查项日期 / 时间 / 全天。 | 数据模型 | M | Medium | — | Items can carry their own date. | ZTTCHECKLISTITEM.ZSTARTDATE,ZALLDAY |
| SUB-06 | Convert task to checklist item | 任务转为检查事项 | 静态 | ❌ Missing | P1 | 缺失：任务转检查项（带守卫规则）。 | UI | M | High | — | Drag a task into another task's checklist; attachments/defaults cleared. | — |
| SUB-07 | Convert checklist item to task | 检查事项转为任务 | 静态 | ❌ Missing | P1 | 缺失：检查项转任务。 | UI | S | Medium | — | Promote item to standalone task. | — |
| SUB-08 | Reorder checklist items (drag) | 拖拽排序检查事项 | 静态 | ❌ Missing | P1 | 缺失：检查项拖拽排序。 | UI | M | High | — | Drag or keyboard reorder; batched change commits. | ZTTCHECKLISTITEM.ZSORTORDER |
| SUB-09 | Checklist progress bar | 检查事项进度条 | 静态 | ✅ Done | P1 | 已实现：检查项进度条。 | — | S | Medium | — | Derived from completed/total items. | — |
| SUB-10 | Delete checklist item(s) | 删除检查事项 | 静态 | ✅ Done | P0 | 已实现：删除检查项。 | — | S | High | — | Multi-select delete with pluralized toast. | — |
| SUB-11 | Checklist keyboard batch edit | 检查事项键盘批量编辑 | 静态 | ❌ Missing | P2 | 缺失：检查项键盘批量编辑。 | UI | M | Medium | — | Keyboard-driven bulk toggle/edit with undo guard. | — |
| SUB-12 | Checklist completion undo guard | 检查事项完成撤销保护 | 静态 | ❌ Missing | P2 | 缺失：检查项完成撤销保护快照。 | 数据模型 | S | Medium | — | Snapshot allows undo of accidental bulk completion. | — |
| SUB-13 | Nested subtask display | 多级子任务显示 | 静态 | 🟡 Partial | P1 | 部分实现：单级子任务；缺多级子任务显示（上限 5 级）。 | 数据模型 | M | High | — | Indentation + collapse chevrons. | — |
| SUB-14 | Load more subtasks | 加载更多子任务 | 静态 | ❌ Missing | P2 | 缺失：加载更多子任务。 | UI | S | Medium | — | Virtualized long checklist lists. | — |
| SUB-15 | Merge tasks into one task with subtasks | 合并为带子任务的任务 | 静态 | ❌ Missing | P1 | 缺失：合并任务为带子任务的任务。 | UI | M | High | — | Merge keeps titles as subtasks; drops attachments/comments. | — |

## Recurrence · 重复（30 项：✅10 / 🟡1 / ❌19 / ✂️0；公开源 2）

| ID | 功能（EN） | 中文 | 来源 | 状态 | 优先级 | Gap（缺什么 / 已有什么） | 依赖 | 工作量 | 置信度 | 备注 | UI/UX 提示（研究） | 数据模型提示（研究） |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| REC-01 | Repeat: none | 不重复 | 静态 | ✅ Done | P0 | 已实现：不重复。 | — | S | High | — | Default. | ZTTTASK.ZREPEATRULE |
| REC-02 | Repeat: daily / weekly / monthly / yearly | 按天/周/月/年重复 | 静态 | ✅ Done | P0 | 已实现：日 / 周 / 月 / 年。 | — | S | High | — | Four base frequencies. | ZTTTASK.ZREPEATRULE |
| REC-03 | Repeat every N days/weeks/months/years | 每 N 天/周/月/年重复 | 静态 | ✅ Done | P0 | 已实现：每 N 天 / 周 / 月 / 年。 | — | S | High | — | Interval field with pluralization. | ZTTTASK.ZREPEATRULE |
| REC-04 | Weekly repeat on selected weekdays | 按周几重复 | 静态 | ✅ Done | P0 | 已实现：按周几重复。 | — | S | High | — | Multi-select weekday chips; weekend/weekday presets. | ZTTTASK.ZREPEATRULE |
| REC-05 | Monthly repeat by day-of-month or weekday-of-month | 按月日或第几个周几重复 | 静态 | ✅ Done | P0 | 已实现：按月日或第几个周几重复。 | — | S | High | — | Two monthly modes; 'last day' supported. | ZTTTASK.ZREPEATRULE |
| REC-06 | Yearly repeat | 按年重复 | 静态 | ✅ Done | P0 | 已实现：按年重复。 | — | S | High | — | Same month/day each year. | ZTTTASK.ZREPEATRULE |
| REC-07 | Custom repeat (advanced editor) | 自定义重复 | 静态 | ✅ Done | P0 | 已实现：自定义重复编辑器。 | — | S | High | — | Full editor: frequency, interval, weekday set, month rule, end condition. | — |
| REC-08 | Repeat end: never / by count / by date | 重复结束方式：永不/按次数/按日期 | 静态 | ✅ Done | P0 | 已实现：永不 / 按次数 / 按日期结束。 | — | S | High | — | Count decrements per occurrence; date inclusive. | ZTTTASK.ZREPEATRULE |
| REC-09 | Repeat-from anchor (due date / completion date / calendar default) | 重复锚点（按 due date/按完成日/日历默认） | 静态 | ✅ Done | P0 | 已实现：按 due date / 完成日 / 日历默认锚点。 | — | S | High | — | Controls whether next occurrence is computed from original date or completion date. | ZTTTASK.ZREPEATFROM |
| REC-10 | Skip current occurrence | 跳过此周期 | 静态 | ❌ Missing | P1 | 缺失：跳过当前周期。 | 重复实例模型 | M | High | — | Advances to next without completing. | ZTTTASK.ZEXDATES |
| REC-11 | Skip all remaining occurrences | 跳过全部周期 | 静态 | ❌ Missing | P1 | 缺失：跳过全部剩余周期。 | 重复实例模型 | M | High | — | Terminates series. | — |
| REC-12 | Edit only this occurrence | 仅修改此周期 | 静态 | ❌ Missing | P1 | 缺失：仅修改此周期（单次例外）。 | 重复实例模型 | L | High | — | Detaches instance into its own task. | ZTTREPEATINSTANCE |
| REC-13 | Edit this and all future occurrences | 修改此周期及以后 | 静态 | ❌ Missing | P1 | 缺失：修改此周期及以后（拆分系列）。 | 重复实例模型 | L | High | — | Splits series at this occurrence. | — |
| REC-14 | Delete recurring task: this / future / all | 删除重复任务（本次/未来/全部） | 静态 | ❌ Missing | P0 | 缺失：删除重复任务时选择本次 / 未来 / 全部。 | 重复实例模型 | M | High | — | Three-way choice dialog. | — |
| REC-15 | Show future cycles in list | 显示未来重复周期 | 静态 | ❌ Missing | P1 | 缺失：列表中显示未来重复周期。 | 重复实例模型 | L | High | — | Expands upcoming instances inline. | ZTTREPEATINSTANCE |
| REC-16 | Completion creates next occurrence automatically | 完成后自动生成下一次 | 静态 | ✅ Done | P0 | 已实现：完成后自动生成下一次。 | — | S | High | — | On completion, a new open task is generated per rule. | ZTTREPEATINSTANCE |
| REC-17 | Handle previous incomplete cycles before this recurrence | 处理此前未完成的周期 | 静态 | ❌ Missing | P2 | 缺失：处理此前未完成的周期。 | 重复实例模型 | M | High | — | Prompts to complete/skip backlog when completing a later occurrence. | — |
| REC-18 | Repeat change dialog (apply scope) | 重复规则变更作用范围 | 静态 | ❌ Missing | P1 | 缺失：重复规则变更作用范围弹窗。 | 重复实例模型 | M | High | — | Changing rule asks scope: this only vs all future. | — |
| REC-19 | Workday repeat (Mon–Fri), skip official holidays | 工作日重复（跳过法定节假日） | 静态 | ❌ Missing | P2 | 缺失：工作日重复（跳过法定节假日）。 | 日历数据 | L | High | ⚠️ P2 降级：V1.0 先做周一至周五，节假日数据包后续 | Workday calendar aware; can skip official holidays. | — |
| REC-20 | Last-workday repeat | 每月最后一个工作日重复 | 静态 | ❌ Missing | P2 | 缺失：每月最后一个工作日重复。 | 日历数据 | M | Medium | ⚠️ P2 降级：最后一个工作日规则后续 | Month boundary workday rules. | — |
| REC-21 | Lunar repeat (Chinese / Vietnamese / Korean) | 农历重复 | 静态 | ❌ Missing | P2 | 缺失：农历重复。 | 日历数据 | L | High | ⚠️ P2 降级：V1.0 先做副日历显示 | Lunar month/year recurrence; limited to n years/months/weeks/days. | — |
| REC-22 | Hijri repeat (civil / Kuwaiti / Saudi) | 伊斯兰历重复 | 静态 | ❌ Missing | P2 | 缺失：伊斯兰历（Hijri）重复。 | 日历数据 | L | High | ⚠️ P2 降级：V1.0 先做副日历显示 | Three Hijri calendar variants. | — |
| REC-23 | Hebrew repeat | 希伯来历重复 | 静态 | ❌ Missing | P2 | 缺失：希伯来历重复。 | 日历数据 | L | Medium | ⚠️ P2 降级：V1.0 先做副日历显示 | Hebrew calendar recurrence. | — |
| REC-24 | Persian repeat | 波斯历重复 | 静态 | ❌ Missing | P2 | 缺失：波斯历重复。 | 日历数据 | L | Medium | ⚠️ P2 降级：V1.0 先做副日历显示 | Persian calendar recurrence. | — |
| REC-25 | Indian repeat | 印度历重复 | 静态 | ❌ Missing | P2 | 缺失：印度历重复。 | 日历数据 | L | Low | ⚠️ P2 降级：V1.0 先做副日历显示 | Indian calendar recurrence. | — |
| REC-26 | Additional calendar display (lunar/Hijri/etc.) | 副日历显示（农历等） | 静态 | ❌ Missing | P2 | 缺失：副日历显示（农历 / 伊斯兰历等）。 | 日历数据 | M | High | — | Shows secondary calendar date labels throughout UI. | — |
| REC-27 | Timezone-aware recurrence | 时区感知重复 | 静态 | ❌ Missing | P1 | 缺失：时区感知的重复计算。 | 数据模型 | L | Medium | — | Wall-clock preserved across timezone changes. | ZTTTASK.ZTIMEZONENAME |
| REC-28 | Repeat preview text (human-readable rule) | 重复规则可读文本 | 静态 | 🟡 Partial | P1 | 部分实现：编辑器有摘要文案；缺完整可读规则文本（如“每 2 周的周一、周三”）。 | UI | S | High | — | Rule summary sentence under picker. | — |
| REC-29 | Repeat on specific dates, not interval rules. | 按指定日期重复 | 公开源 | ❌ Missing | P1 | 公开源补充：按指定日期重复（如每年 3 月 5 日、9 月 10 日），不是间隔规则。 | 重复引擎 | M | High (public-source) | — | Repeat on specific dates, not interval rules. | — |
| REC-30 | Ebbinghaus-curve repeat (1/2/4/7/15 days). | 艾宾浩斯重复 | 公开源 | ❌ Missing | P2 | 公开源补充：艾宾浩斯遗忘曲线重复（1/2/4/7/15 天等）。 | 重复引擎 | L | Medium (public-source) | — | Ebbinghaus-curve repeat (1/2/4/7/15 days). | — |

## Reminder · 提醒（25 项：✅2 / 🟡3 / ❌19 / ✂️1；公开源 3）

| ID | 功能（EN） | 中文 | 来源 | 状态 | 优先级 | Gap（缺什么 / 已有什么） | 依赖 | 工作量 | 置信度 | 备注 | UI/UX 提示（研究） | 数据模型提示（研究） |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| REM-01 | Set reminder on task | 任务提醒 | 静态 | ✅ Done | P0 | 已实现：任务提醒。 | — | S | High | — | Absolute date+time reminder. | ZTTTASK.ZSTARTDATE |
| REM-02 | No reminder | 无提醒 | 静态 | ✅ Done | P0 | 已实现：无提醒。 | — | S | High | — | Default state. | — |
| REM-03 | Multiple reminders per task | 多提醒时间 | 静态 | ❌ Missing | P1 | 缺失：单个任务多个提醒时间。 | 数据模型 | M | High | — | Premium: up to N reminders per task. | ZTTTASK/ZTTPRESETPROJECT |
| REM-04 | Custom reminder time | 自定义提醒时间 | 静态 | 🟡 Partial | P0 | 部分实现：支持预设偏移；缺任意自定义时刻提醒。 | UI | S | High | — | Arbitrary datetime picker. | — |
| REM-05 | Reminder presets relative to due time | 相对截止时间的提醒预设 | 静态 | 🟡 Partial | P1 | 部分实现：0/10/60/1440 分钟；缺更多相对预设（提前 1 天 / 2 天 / 1 周）。 | UI | S | High | — | Offset presets in minutes/hours/days/weeks. | — |
| REM-06 | Reminder on end date (all-day) | 结束当天提醒 | 静态 | ❌ Missing | P1 | 缺失：按结束当天提醒。 | UI | S | Medium | — | All-day tasks may remind on the end date. | — |
| REM-07 | All-day reminder custom offsets (days/weeks/hour) | 全天任务自定义提前量 | 静态 | ❌ Missing | P2 | 缺失：全天任务按天 / 周 / 小时自定义提前量。 | UI | S | High | — | Custom offset builder for all-day tasks. | — |
| REM-08 | Default reminder for all-day tasks | 全天任务默认提醒 | 静态 | ❌ Missing | P1 | 缺失：全天任务默认提醒设置。 | 设置 | S | High | — | Global default applied at creation. | — |
| REM-09 | Default reminder for timed tasks | 有时间任务默认提醒 | 静态 | ❌ Missing | P1 | 缺失：有时间任务默认提醒设置。 | 设置 | S | High | — | e.g. 0/5/10/30 min before. | — |
| REM-10 | Snooze reminder | 稍后提醒 | 静态 | ❌ Missing | P0 | 缺失：通知贪睡（稍后提醒）。 | 系统权限 | M | High | — | Snooze presets plus custom until-time. | ZTTTASK.ZSNOOZEDREMINDDATE |
| REM-11 | Reminder notification style | 消息提示样式 | 静态 | ❌ Missing | P1 | 缺失：通知样式（横幅 / 提醒 / 无）。 | 系统权限 | M | Medium | — | Banner vs alert vs none. | — |
| REM-12 | Reminder ringtone | 提醒铃声 | 静态 | ❌ Missing | P2 | 缺失：提醒铃声选择。 | 系统权限 | S | Medium | — | Selectable sound. | — |
| REM-13 | Email notifications | 邮件提醒 | 静态 | ✂️ Cut | Cut | 不做：邮件提醒属云端服务。 | — | - | High | — | Premium: reminders by email, 50/day cap. | — |
| REM-14 | Don't Disturb for calendar events | 勿扰（日历事件） | 静态 | ❌ Missing | P2 | 缺失：日历事件勿扰。 | UI | S | Medium | — | Suppress subscribed-calendar reminders while on. | — |
| REM-15 | Close/dismiss reminder | 不再提醒 | 静态 | ❌ Missing | P1 | 缺失：关闭 / 不再提醒。 | 系统权限 | S | High | — | Close alert without completing. | — |
| REM-16 | Remind now | 立即提醒 | 静态 | ❌ Missing | P2 | 缺失：立即提醒（发送测试通知）。 | 系统权限 | S | Medium | — | Fire a test reminder immediately. | — |
| REM-17 | Remind me later | 稍后提醒 | 静态 | ❌ Missing | P1 | 缺失：稍后提醒入口。 | 系统权限 | S | Medium | — | Postpone prompt. | — |
| REM-18 | Duplicate reminder guard | 重复提醒校验 | 静态 | ❌ Missing | P2 | 缺失：重复提醒校验（避免重复调度）。 | 数据模型 | S | Medium | — | Prevents identical reminder times. | — |
| REM-19 | Notification center / in-app notification list | 应用内消息中心 | 静态 | ❌ Missing | P1 | 缺失：应用内通知中心列表。 | UI | M | High | — | Aggregates task updates, team events, shared-list activity. | — |
| REM-20 | Notification permission troubleshooting | 通知权限引导 | 静态 | 🟡 Partial | P0 | 部分实现：设置里有权限按钮；缺授权失败引导与诊断步骤。 | 系统权限 | S | High | — | Deep-links to System Settings. | — |
| REM-21 | Badge / dock count source | 角标计数来源 | 静态 | ❌ Missing | P1 | 缺失：角标计数来源设置。 | 系统权限 | S | Medium | — | Pick which smart list feeds the badge. | — |
| REM-22 | Time-sensitive notification entitlement | 时效性通知权限 | 静态 | ❌ Missing | P2 | 缺失：时效性通知权限申请。 | 系统权限 | S | High | — | Entitlement allows time-sensitive alerts. | — |
| REM-23 | Daily digest reminder. | 每日摘要提醒 | 公开源 | ❌ Missing | P2 | 公开源补充：每日摘要提醒（当天任务汇总）。 | 系统权限 | M | Medium (public-source) | — | Daily digest reminder. | — |
| REM-24 | Constant/repeating reminder until acted on. | 持续提醒 | 公开源 | ❌ Missing | P1 | 公开源补充：持续提醒（未处理前反复提醒，可配置间隔）。 | 系统权限 | M | High (public-source) | — | Constant/repeating reminder until acted on. | — |
| REM-25 | Ringtone varies by priority. | 按优先级铃声 | 公开源 | ❌ Missing | P2 | 公开源补充：按优先级使用不同提示音。 | 系统权限 | S | High (public-source) | — | Ringtone varies by priority. | — |

## List · 清单（38 项：✅6 / 🟡2 / ❌24 / ✂️6；公开源 3）

| ID | 功能（EN） | 中文 | 来源 | 状态 | 优先级 | Gap（缺什么 / 已有什么） | 依赖 | 工作量 | 置信度 | 备注 | UI/UX 提示（研究） | 数据模型提示（研究） |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| ORG-01 | Create list | 新建清单 | 静态 | ✅ Done | P0 | 已实现：新建清单。 | — | S | High | — | Name, color, type, folder. | ZTTPROJECT |
| ORG-02 | Rename list | 重命名清单 | 静态 | ✅ Done | P0 | 已实现：重命名清单。 | — | S | High | — | Inline rename in sidebar. | ZTTPROJECT.ZNAME |
| ORG-03 | Delete list | 删除清单 | 静态 | ✅ Done | P0 | 已实现：删除清单（任务保留并移出）。 | — | S | High | — | Soft delete to Trash; tasks removed. | ZTTPROJECT |
| ORG-04 | List color | 清单颜色 | 静态 | ✅ Done | P0 | 已实现：清单颜色。 | — | S | High | — | Color picker; drives task block color when colored by list. | ZTTPROJECT.ZCOLOR |
| ORG-05 | List type: task list vs note list | 清单类型（任务/笔记） | 静态 | ❌ Missing | P1 | 缺失：清单类型（任务清单 / 笔记清单）。 | 数据模型 | M | High | — | Changing type only affects newly created items. | ZTTPROJECT.ZKIND |
| ORG-06 | List view mode (list / kanban / timeline) | 清单视图模式 | 静态 | ❌ Missing | P1 | 缺失：清单视图模式（列表 / 看板 / 时间线）。 | UI | XL | High | — | Per-list view mode. | ZTTPROJECT.ZVIEWMODE |
| ORG-07 | List sort type & sort option | 清单排序方式与选项 | 静态 | 🟡 Partial | P1 | 部分实现：有排序字段；缺排序方式 UI 与按清单持久化。 | UI | M | High | — | Per-list saved sort/group settings. | ZTTPROJECT.ZSORTTYPE,ZSORTOPTION |
| ORG-08 | List display settings | 清单显示设置 | 静态 | ❌ Missing | P1 | 缺失：每清单独立的显示设置。 | UI | M | High | — | Per-list toggles: show notes, completed, hierarchy, checkbox, time, icons, overdue position. | — |
| ORG-09 | Default list | 默认清单 | 静态 | ❌ Missing | P0 | 缺失：默认清单设置（新建任务默认落入）。 | 设置 | S | High | — | Fallback list for new tasks; protected from deletion/hiding. | — |
| ORG-10 | Hide list from sidebar | 在侧边栏隐藏清单 | 静态 | ❌ Missing | P1 | 缺失：在侧边栏隐藏清单。 | 数据模型 | S | High | — | Hidden lists still exist; restorable in settings. | — |
| ORG-11 | Show in Smart List toggle | 在智能清单中显示 | 静态 | ❌ Missing | P1 | 缺失：在智能清单中显示的开关。 | 数据模型 | S | High | — | Per-list: include in All/Today/Next 7 Days. | ZTTPROJECT.ZSHOWSINSMARTLIST |
| ORG-12 | Show in Today/Next 7 Days toggle | 在今天/最近7天显示 | 静态 | ❌ Missing | P1 | 缺失：在今天 / 最近 7 天中显示的开关。 | 数据模型 | S | High | — | Narrower visibility control. | — |
| ORG-13 | Archive list | 归档清单 | 静态 | 🟡 Partial | P1 | 部分实现：有 isArchived 字段；缺归档 UI 与归档区。 | UI | M | High | — | Moved to Archived Lists folder; reminders suppressed. | ZTTPROJECT.ZCLOSED |
| ORG-14 | Unarchive list | 取消归档清单 | 静态 | ❌ Missing | P1 | 缺失：取消归档。 | UI | S | High | — | Restores to sidebar. | — |
| ORG-15 | Archive together with other members | 与成员一起归档 | 静态 | ✂️ Cut | Cut | 不做：与成员一起归档属协作能力。 | — | - | Medium | — | Shared-list option. | — |
| ORG-16 | Duplicate list (choose completed-status policy) | 复制清单（选择是否保留完成状态） | 静态 | ❌ Missing | P1 | 缺失：复制清单（可选是否保留完成状态）。 | UI | M | High | — | Three copy policies. | — |
| ORG-17 | List sections (groups) | 清单分组 | 静态 | ❌ Missing | P0 | 缺失：清单分组 / 看板列（Section / Column）。 | 数据模型 | L | High | — | Sections group tasks within a list; can be shown/hidden and reordered. | ZTTCOLUMN |
| ORG-18 | Section name rules & limits | 分组名称规则与上限 | 静态 | ❌ Missing | P1 | 缺失：分组名称规则与数量上限。 | 数据模型 | S | High | — | Forbidden chars, uniqueness, max count. | — |
| ORG-19 | Delete section (with/without tasks) | 删除分组（含/不含任务） | 静态 | ❌ Missing | P1 | 缺失：删除分组（含 / 不含任务）。 | UI | M | High | — | Three-way delete: delete all / move tasks / delete section only. | — |
| ORG-20 | Folder: create / rename / ungroup | 文件夹：新建/重命名/解散 | 静态 | ❌ Missing | P0 | 缺失：文件夹新建 / 重命名 / 解散。 | 数据模型 | L | High | — | Folders group lists; ungroup moves lists to sidebar root. | ZTTPROJECTGROUP |
| ORG-21 | Folder overview (show all tasks in folder) | 文件夹总览 | 静态 | ❌ Missing | P1 | 缺失：文件夹总览（聚合显示全部任务）。 | UI | M | High | — | Aggregate view of all lists in folder. | — |
| ORG-22 | Folder expand/collapse | 展开/折叠文件夹 | 静态 | ❌ Missing | P1 | 缺失：文件夹展开 / 折叠。 | UI | S | High | — | Chevron in sidebar. | ZTTPROJECTGROUP.ZEXPANDED |
| ORG-23 | Folder sort order | 文件夹排序 | 静态 | ❌ Missing | P2 | 缺失：文件夹排序。 | UI | S | Medium | — | Manual or default ordering. | ZTTPROJECTGROUP.ZSORTORDER |
| ORG-24 | Inbox (default capture list) | 收集箱 | 静态 | ✅ Done | P0 | 已实现：收集箱。 | — | S | High | — | Protected default list. | ZTTPROJECT.ZISINBOX |
| ORG-25 | All Lists aggregate view | 所有清单聚合视图 | 静态 | ❌ Missing | P1 | 缺失：所有清单聚合视图。 | UI | M | High | — | Virtual list containing all tasks. | — |
| ORG-26 | List activities / audit log | 清单动态 | 静态 | ❌ Missing | P1 | 缺失：清单动态 / 审计日志。 | 数据模型 | L | High | — | Premium: per-list change history. | — |
| ORG-27 | List URL / sharing link | 清单链接 | 静态 | ✂️ Cut | Cut | 不做：清单分享链接属协作能力。 | — | - | High | — | Public link join flow. | — |
| ORG-28 | List permission levels (owner/admin/editor/commenter) | 清单权限 | 静态 | ✂️ Cut | Cut | 不做：清单权限级别属协作能力。 | — | - | High | — | Roles per member. | ZTTPROJECT.ZPERMISSION |
| ORG-29 | Transfer list owner | 转移清单所有者 | 静态 | ✂️ Cut | Cut | 不做：转移清单所有者属协作能力。 | — | - | Medium | — | Only current owner can transfer. | ZTTPROJECT |
| ORG-30 | Exit shared list | 退出共享清单 | 静态 | ✂️ Cut | Cut | 不做：退出共享清单属协作能力。 | — | - | High | — | Removes membership, keeps local copy optionally. | — |
| ORG-31 | List mute / notification settings | 清单通知设置 | 静态 | ✂️ Cut | Cut | 不做：共享清单通知设置属协作能力。 | — | - | High | — | Per-list notification overrides. | ZTTPROJECT.ZMUTED,ZNOTIFYOPTIONS |
| ORG-32 | List pin to top | 清单置顶 | 静态 | ❌ Missing | P2 | 缺失：清单置顶。 | UI | S | Medium | — | Pins list to sidebar top. | ZTTPROJECTPINNEDSORTORDER |
| ORG-33 | Trash view with restore and permanent delete | 垃圾桶视图（恢复/永久删除） | 静态 | ❌ Missing | P0 | 缺失：垃圾桶视图（恢复 / 永久删除）。 | 数据模型 | M | High | — | Soft-deleted items retained; restore returns to original list. | ZTTTASK.ZDELETIONSTATUS |
| ORG-34 | Completed view and show-completed filter | 已完成视图 | 静态 | ✅ Done | P0 | 已实现：已完成视图 + Show Completed 开关。 | — | S | High | — | Terminal states grouped; distinct from normal lists. | ZTTTASK.ZSTATUS,ZCOMPLETIONDATE |
| ORG-35 | Won't Do view | 已放弃视图 | 静态 | ❌ Missing | P1 | 缺失：Won't Do 视图。 | 数据模型 | S | High | — | Separate terminal bucket for abandoned tasks. | ZTTTASK.ZSTATUS |
| ORG-36 | Create a folder by dropping one list onto another. | 拖拽创建文件夹 | 公开源 | ❌ Missing | P1 | 公开源补充：把一个清单拖到另一个清单上创建文件夹。 | UI/数据模型 | S | High (public-source) | — | Create a folder by dropping one list onto another. | — |
| ORG-37 | Emoji icon per list. | 清单 emoji 图标 | 公开源 | ❌ Missing | P1 | 公开源补充：清单 emoji 图标（独立于颜色）。 | 数据模型/UI | S | High (public-source) | — | Emoji icon per list. | — |
| ORG-38 | Per-list background; public mac_support=No. | 清单背景 | 公开源 | ❌ Missing | P2 | 公开源补充：清单背景图（公开源标注 macOS 不支持，保留观察）。 | UI | M | High (public-source) | ⚠️ 公开源标注 macOS 不支持，P2 观察 | Per-list background; public mac_support=No. | — |

## Tag · 标签（12 项：✅5 / 🟡0 / ❌7 / ✂️0；公开源 0）

| ID | 功能（EN） | 中文 | 来源 | 状态 | 优先级 | Gap（缺什么 / 已有什么） | 依赖 | 工作量 | 置信度 | 备注 | UI/UX 提示（研究） | 数据模型提示（研究） |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TAG-01 | Create tag | 新建标签 | 静态 | ✅ Done | P0 | 已实现：新建标签。 | — | S | High | — | Enter-to-create in tag field. | ZTTTAG |
| TAG-02 | Tag a task | 给任务打标签 | 静态 | ✅ Done | P0 | 已实现：给任务打标签。 | — | S | High | — | #tag syntax in title; tag picker in detail. | ZTTTASK.ZSTRINGOFTAGS |
| TAG-03 | Tag color | 标签颜色 | 静态 | ✅ Done | P0 | 已实现：标签颜色。 | — | S | High | — | Per-tag color. | ZTTTAG.ZCOLOR |
| TAG-04 | Rename tag | 重命名标签 | 静态 | ❌ Missing | P1 | 缺失：重命名标签（同步所有任务引用）。 | 数据模型 | S | High | — | Renames across all tasks. | ZTTTAG.ZNAME |
| TAG-05 | Delete tag | 删除标签 | 静态 | ✅ Done | P0 | 已实现：删除标签并从任务剥离。 | — | S | High | — | Removes tag from tasks, keeps tasks. | — |
| TAG-06 | Merge tags | 合并标签 | 静态 | ❌ Missing | P1 | 缺失：合并标签。 | UI | M | High | — | Merge source tag into target. | — |
| TAG-07 | Sub-tags / parent tag | 子标签/父标签 | 静态 | ❌ Missing | P2 | 缺失：子标签 / 父标签层级。 | 数据模型 | M | High | — | Tag hierarchy (one level). | ZTTTAG.ZPARENT |
| TAG-08 | Tag management screen | 标签管理 | 静态 | ❌ Missing | P1 | 缺失：标签管理界面。 | UI | M | High | — | List/create/reorder tags. | — |
| TAG-09 | Show all tags / omit empty tags | 显示全部/非空标签 | 静态 | ❌ Missing | P2 | 缺失：显示全部 / 仅非空标签。 | UI | S | High | — | Sidebar tag section filtering. | — |
| TAG-10 | Tag order | 标签排序 | 静态 | ❌ Missing | P2 | 缺失：标签排序。 | UI | S | Medium | — | Manual tag ordering. | ZTTTAG.ZSORTORDER |
| TAG-11 | Tag parsing from task title | 标题中识别标签 | 静态 | ❌ Missing | P1 | 缺失：从标题解析 #标签。 | 解析器 | S | High | — | Recognize #tag and optionally strip from title. | — |
| TAG-12 | Tag as list (click to filter) | 按标签筛选 | 静态 | ✅ Done | P0 | 已实现：按标签筛选。 | — | S | High | — | Tag behaves like a smart list. | — |

## Filter · 过滤器（20 项：✅0 / 🟡1 / ❌19 / ✂️0；公开源 2）

| ID | 功能（EN） | 中文 | 来源 | 状态 | 优先级 | Gap（缺什么 / 已有什么） | 依赖 | 工作量 | 置信度 | 备注 | UI/UX 提示（研究） | 数据模型提示（研究） |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| FLT-01 | Built-in smart lists: Today, Next 7 Days, All, Assigned to Me, Completed, Trash, Summary | 内置智能清单：今天/最近7天/所有/指派给我/已完成/垃圾桶/摘要 | 静态 | 🟡 Partial | P0 | 部分实现：已有 Today / Next 7 Days / All / Completed；缺 Assigned、Trash、Summary。 | UI | M | High | — | Fixed smart lists in sidebar. | ZTTFILTER |
| FLT-02 | Custom filter (smart list) | 自定义过滤器（智能清单） | 静态 | ❌ Missing | P0 | 缺失：自定义过滤器（智能清单）。 | 数据模型 | L | High | — | Rule-based saved query. | ZTTFILTER.ZRULE |
| FLT-03 | Filter condition builder | 过滤条件构建器 | 静态 | ❌ Missing | P0 | 缺失：过滤条件构建器 UI。 | UI | L | High | — | Condition rows + logic (AND/OR/NOT). | — |
| FLT-04 | Filter conditions: list, tag, date, priority, status, keyword, assignee | 过滤维度：清单/标签/日期/优先级/状态/关键词/指派人 | 静态 | ❌ Missing | P0 | 缺失：清单 / 标签 / 日期 / 优先级 / 状态 / 关键词维度。 | 数据模型 | L | High | — | Content types and operators. | — |
| FLT-05 | Date filter: exact / range / next N days / previous N days / overdue | 日期过滤：精确/区间/未来N天/过去N天/已过期 | 静态 | ❌ Missing | P0 | 缺失：日期过滤（精确 / 区间 / 未来 N 天 / 过去 N 天 / 已过期）。 | 数据模型 | M | High | — | Date operators and ranges. | — |
| FLT-06 | Keyword contains | 关键词包含 | 静态 | ❌ Missing | P1 | 缺失：关键词包含条件。 | 数据模型 | S | High | — | Title/note keyword matching. | — |
| FLT-07 | Logic AND / OR / NOT | 逻辑与/或/非 | 静态 | ❌ Missing | P1 | 缺失：AND / OR / NOT 逻辑组合。 | 数据模型 | L | High | — | Boolean combination; invalid combos rejected. | — |
| FLT-08 | Include/exclude mode | 包含/排除 | 静态 | ❌ Missing | P1 | 缺失：包含 / 排除模式。 | 数据模型 | M | High | — | Inclusion vs exclusion semantics. | — |
| FLT-09 | Filter name validation | 过滤器名称校验 | 静态 | ❌ Missing | P1 | 缺失：过滤器名称校验（非空 / 唯一）。 | UI | S | High | — | Unique, forbidden characters. | — |
| FLT-10 | Show filter in sidebar | 在侧边栏显示过滤器 | 静态 | ❌ Missing | P0 | 缺失：在侧边栏显示过滤器。 | UI | M | High | — | Toggle section visibility. | — |
| FLT-11 | Filter always show / show if not empty | 始终显示/非空时显示 | 静态 | ❌ Missing | P2 | 缺失：始终显示 / 非空时显示。 | 数据模型 | S | High | — | Visibility modes for smart lists. | — |
| FLT-12 | Show N days in advance | 提前 N 天显示 | 静态 | ❌ Missing | P1 | 缺失：提前 N 天显示。 | 数据模型 | S | High | ⚠️ 已解决：提前 N 天 = 从到期日前 N 天起出现在智能清单 | Smart list appears before due date. | — |
| FLT-13 | Show on the day | 当天显示 | 静态 | ❌ Missing | P2 | 缺失：当天显示选项。 | 数据模型 | S | Medium | ⚠️ 已解决：当天显示 = 仅到期日当天出现 | Alternative visibility mode. | — |
| FLT-14 | Filter error/expiry handling | 过滤器失效处理 | 静态 | ❌ Missing | P1 | 缺失：过滤器失效处理（引用的清单 / 标签被删）。 | 数据模型 | S | High | — | Explains broken references and version skew. | — |
| FLT-15 | Filter sort/view settings | 过滤器排序/视图设置 | 静态 | ❌ Missing | P1 | 缺失：过滤器独立排序 / 视图设置。 | 数据模型 | M | High | — | Each filter remembers sort and view. | — |
| FLT-16 | Save current view as filter | 保存为过滤器 | 静态 | ❌ Missing | P1 | 缺失：保存当前视图为过滤器。 | UI | M | High | — | Create filter from current list settings. | — |
| FLT-17 | Filter task types (task/note/all) | 过滤任务类型 | 静态 | ❌ Missing | P1 | 缺失：按任务 / 笔记类型过滤。 | 数据模型 | S | High | — | Type filter values. | — |
| FLT-18 | Advanced search | 高级搜索 | 静态 | ❌ Missing | P1 | 缺失：高级搜索。 | UI | M | High | — | Search-driven ad-hoc filtering. | — |
| FLT-19 | Preview matching task count before saving. | 过滤器预览 | 公开源 | ❌ Missing | P1 | 公开源补充：保存过滤器前预览匹配任务数量。 | UI | S | High (public-source) | — | Preview matching task count before saving. | — |
| FLT-20 | Dynamic smart groups without manual sections. | 智能分组 | 公开源 | ❌ Missing | P1 | 公开源补充：智能分组（按条件动态分组，不需要手工 Section）。 | 数据模型/UI | L | High (public-source) | — | Dynamic smart groups without manual sections. | — |

## Search · 搜索（8 项：✅0 / 🟡3 / ❌4 / ✂️1；公开源 1）

| ID | 功能（EN） | 中文 | 来源 | 状态 | 优先级 | Gap（缺什么 / 已有什么） | 依赖 | 工作量 | 置信度 | 备注 | UI/UX 提示（研究） | 数据模型提示（研究） |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| SRCH-01 | Global search (tasks, tags, lists, filters) | 全局搜索 | 静态 | 🟡 Partial | P0 | 部分实现：仅搜索任务标题 / 备注 / 标签；缺清单、过滤器等全局对象搜索。 | UI | M | High | — | Cmd+F focuses search; results grouped by entity type. | — |
| SRCH-02 | Search within current list | 当前清单内搜索 | 静态 | 🟡 Partial | P0 | 部分实现：当前列表即时过滤；缺独立搜索框语义与清除按钮。 | UI | S | High | — | Scope-limited search. | — |
| SRCH-03 | Search result grouping (task/tag/list/filter) | 搜索结果分组 | 静态 | ❌ Missing | P1 | 缺失：搜索结果分组（任务 / 标签 / 清单 / 过滤器）。 | UI | M | High | — | Sectioned result list with load-more. | — |
| SRCH-04 | Recent searches | 最近搜索 | 静态 | ❌ Missing | P2 | 缺失：最近搜索记录。 | 数据模型 | S | Medium | — | Recent query chips. | — |
| SRCH-05 | Cloud search fallback | 云端搜索 | 静态 | ✂️ Cut | Cut | 不做：云端搜索回退。 | — | - | Medium | — | Server-side search for old/other-device data. | — |
| SRCH-06 | Search empty state | 搜索空状态 | 静态 | 🟡 Partial | P0 | 部分实现：有搜索空状态；缺引导文案与“新建任务”快捷入口。 | UI | S | High | — | Friendly empty state with suggestions. | — |
| SRCH-07 | Pinyin / CJK search | 拼音/中文搜索 | 静态 | ❌ Missing | P1 | 缺失：拼音 / 中文搜索。 | 搜索索引 | L | High | — | Pinyin initial and full-pinyin matching. | — |
| SRCH-08 | Search result filters: list/tag/priority/date. | 搜索结果过滤 | 公开源 | ❌ Missing | P1 | 公开源补充：搜索结果二次过滤（按清单/标签/优先级/日期）。 | UI | M | High (public-source) | — | Search result filters: list/tag/priority/date. | — |

## View · 视图（37 项：✅4 / 🟡1 / ❌32 / ✂️0；公开源 2）

| ID | 功能（EN） | 中文 | 来源 | 状态 | 优先级 | Gap（缺什么 / 已有什么） | 依赖 | 工作量 | 置信度 | 备注 | UI/UX 提示（研究） | 数据模型提示（研究） |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| VIEW-01 | List view (standard) | 列表视图 | 静态 | ✅ Done | P0 | 已实现：标准列表视图。 | — | S | High | — | Rows with optional notes/time/checkbox. | ZTTPROJECT.ZVIEWMODE |
| VIEW-02 | Detailed list cell | 详细列表行 | 静态 | ❌ Missing | P1 | 缺失：详细列表行（多字段、多行）。 | UI | M | High | — | Two row styles: standard vs detailed. | — |
| VIEW-03 | Kanban view | 看板视图 | 静态 | ❌ Missing | P1 | 缺失：看板视图。 | UI | XL | High | — | Columns = sections; drag tasks between columns. | ZTTPROJECT.ZKANBANMODE |
| VIEW-04 | Kanban column (section) header & add task | 看板列（分组）头部与添加任务 | 静态 | ❌ Missing | P1 | 缺失：看板列头部与列内添加任务。 | UI | L | High | — | Column header with count and add button. | — |
| VIEW-05 | Kanban display settings (size, completed column) | 看板显示设置 | 静态 | ❌ Missing | P1 | 缺失：看板显示设置（卡片尺寸 / 已完成列）。 | UI | M | High | — | Compact/normal/large cards; completed & won't-do column. | — |
| VIEW-06 | Kanban size presets | 看板尺寸 | 静态 | ❌ Missing | P2 | 缺失：看板尺寸预设。 | UI | S | Medium | — | Card width/density presets. | — |
| VIEW-07 | Kanban column move/insert/delete | 看板列移动/插入/删除 | 静态 | ❌ Missing | P1 | 缺失：看板列移动 / 插入 / 删除。 | UI | M | High | — | Column CRUD with task migration choices. | ZTTCOLUMN |
| VIEW-08 | Kanban 'in progress' column hint | 进行中列提示 | 静态 | ❌ Missing | P2 | 缺失：进行中列提示。 | UI | S | Medium | — | Warns when moving multiple tasks to in-progress. | — |
| VIEW-09 | Timeline view | 时间线视图 | 静态 | ❌ Missing | P1 | 缺失：时间线视图。 | UI | XL | High | — | Multi-week horizontal timeline; drag to reschedule. | ZTTPROJECT.ZTIMELINE |
| VIEW-10 | Timeline zoom levels | 时间线缩放 | 静态 | ❌ Missing | P2 | 缺失：时间线缩放级别。 | UI | M | High | — | Zoom by day/week; horizontal scroll. | — |
| VIEW-11 | Timeline category settings | 时间线分类设置 | 静态 | ❌ Missing | P2 | 缺失：时间线分类设置。 | UI | M | Medium | — | Choose which lists/tags appear. | — |
| VIEW-12 | Timeline collapsed items | 时间线折叠项 | 静态 | ❌ Missing | P2 | 缺失：时间线折叠项。 | UI | S | Medium | — | Collapse overflow rows. | — |
| VIEW-13 | List view profiles (Add/Edit/Delete/Manage View) | 清单视图配置（多视图） | 静态 | ❌ Missing | P1 | 缺失：多视图配置（新增 / 编辑 / 删除 / 管理 View）。 | 数据模型 | L | High | ⚠️ 已解决：每清单独立 + 全局默认 | Saved per-list view configurations. | — |
| VIEW-14 | Group by (list/date/priority/tag/assignee...) | 分组方式 | 静态 | ❌ Missing | P0 | 缺失：分组方式（清单 / 日期 / 优先级 / 标签）。 | UI | L | High | — | Grouping headers collapsible. | — |
| VIEW-15 | Sort by (custom order/due date/priority/title/created/modified...) | 排序方式 | 静态 | ✅ Done | P0 | 已实现：排序方式（截止 / 优先级 / 标题 / 创建 / 修改 / 手动）。 | — | S | High | — | Sort field + direction. | ZTTPROJECT.ZSORTTYPE |
| VIEW-16 | Sort direction ascending/descending | 升序/降序 | 静态 | ✅ Done | P0 | 已实现：升序 / 降序。 | — | S | High | — | Per sort key. | — |
| VIEW-17 | Restore default date/priority/tag order | 恢复默认排序 | 静态 | ❌ Missing | P2 | 缺失：恢复默认排序。 | UI | S | Medium | — | Per-key reset to defaults. | — |
| VIEW-18 | Manual drag ordering (custom sort) | 手动排序 | 静态 | 🟡 Partial | P1 | 部分实现：有 sortOrder 字段；缺拖拽手动排序。 | UI | M | High | — | Only in custom/manual sort; otherwise drag disabled. | ZTTTASK.ZSORTORDER |
| VIEW-19 | Show completed / hide completed | 显示/隐藏已完成 | 静态 | ✅ Done | P0 | 已实现：显示 / 隐藏已完成。 | — | S | High | — | Global and per-view toggle. | — |
| VIEW-20 | Show notes / hide notes | 显示/隐藏笔记 | 静态 | ❌ Missing | P1 | 缺失：显示 / 隐藏笔记。 | UI | S | High | — | Note bodies in list. | — |
| VIEW-21 | Show checklist items inline | 显示检查事项 | 静态 | ❌ Missing | P1 | 缺失：行内显示检查项。 | UI | M | High | — | Nested items under task row. | — |
| VIEW-22 | Show task hierarchy | 显示任务层级 | 静态 | ❌ Missing | P1 | 缺失：显示任务层级。 | UI | M | High | — | Indentation and tree lines. | — |
| VIEW-23 | Show overview (folder aggregate) | 显示文件夹总览 | 静态 | ❌ Missing | P1 | 缺失：文件夹总览显示。 | UI | M | High | — | Folder-level aggregate row. | — |
| VIEW-24 | Overdue section position | 已过期分组位置 | 静态 | ❌ Missing | P1 | 缺失：已过期分组位置。 | UI | S | High | — | Choose top/bottom of list. | — |
| VIEW-25 | Show overdue | 显示已过期 | 静态 | ❌ Missing | P1 | 缺失：显示已过期。 | UI | S | High | — | Toggle overdue visibility. | — |
| VIEW-26 | Show date by (due date / start date / completion) | 日期显示方式 | 静态 | ❌ Missing | P2 | 缺失：日期显示方式（截止 / 开始 / 完成）。 | UI | S | Medium | — | Which date the row displays. | — |
| VIEW-27 | Show day of week | 显示星期 | 静态 | ❌ Missing | P2 | 缺失：显示星期。 | UI | S | Medium | — | Row date formatting option. | — |
| VIEW-28 | Show item icons (task/note/habit/focus/countdown/course) | 显示类型图标 | 静态 | ❌ Missing | P1 | 缺失：条目类型图标（任务 / 笔记 / 习惯 / 专注 / 倒数日）。 | UI | M | High | — | Icon per item type; task icon enables quick-complete. | — |
| VIEW-29 | Item style (classic / modern / detailed / simple) | 内容样式 | 静态 | ❌ Missing | P2 | 缺失：条目样式（经典 / 现代 / 详细 / 简洁）。 | UI | L | High | — | Calendar/list item density styles. | — |
| VIEW-30 | Show week numbers | 显示周数 | 静态 | ❌ Missing | P2 | 缺失：显示周数。 | UI | S | Medium | — | ISO week numbers in headers. | — |
| VIEW-31 | Show weekends | 显示周末 | 静态 | ❌ Missing | P2 | 缺失：显示周末。 | UI | S | High | — | Hide weekend columns. | — |
| VIEW-32 | Show age (birthdays/anniversaries) | 显示岁数 | 静态 | ❌ Missing | P2 | 缺失：显示年龄（生日 / 纪念日）。 | UI | S | Medium | — | Shows age on countdown items. | — |
| VIEW-33 | Toggle all groups | 展开/折叠所有分组 | 静态 | ❌ Missing | P1 | 缺失：展开 / 折叠所有分组。 | UI | S | Medium | — | Bulk collapse. | — |
| VIEW-34 | List display settings window | 列表显示设置窗口 | 静态 | ❌ Missing | P1 | 缺失：列表显示设置窗口。 | UI | M | High | — | Central place for list display toggles. | — |
| VIEW-35 | Multi-select and batch actions | 多选与批量操作 | 静态 | ❌ Missing | P1 | 缺失：多选与批量操作。 | UI | L | High | — | Cmd-click / shift-click multi-select. | — |
| VIEW-36 | Kanban section colors. | 看板分组颜色 | 公开源 | ❌ Missing | P2 | 公开源补充：看板分组颜色。 | UI | S | High (public-source) | — | Kanban section colors. | — |
| VIEW-37 | Row hover actions: complete/date/priority/move/delete. | 悬停操作 | 公开源 | ❌ Missing | P0 | 公开源补充：任务行悬停操作（完成/日期/优先级/移动/删除等快捷动作）。 | UI | M | High (UI audit) | — | Row hover actions: complete/date/priority/move/delete. | — |

## Calendar · 日历（40 项：✅1 / 🟡1 / ❌38 / ✂️0；公开源 5）

| ID | 功能（EN） | 中文 | 来源 | 状态 | 优先级 | Gap（缺什么 / 已有什么） | 依赖 | 工作量 | 置信度 | 备注 | UI/UX 提示（研究） | 数据模型提示（研究） |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| CAL-01 | Year view | 年视图 | 静态 | ❌ Missing | P2 | 缺失：年视图。 | UI | L | High | — | 12 mini months; heatmap per day. | — |
| CAL-02 | Year heatmap | 年视图热力图 | 静态 | ❌ Missing | P2 | 缺失：年视图热力图。 | UI | M | High | — | Color intensity by item count. | — |
| CAL-03 | Month view | 月视图 | 静态 | ✅ Done | P0 | 已实现：月视图（6 行网格、今天高亮、任务色条）。 | — | S | High | — | Grid with more-cell overflow. | — |
| CAL-04 | Week view | 周视图 | 静态 | ❌ Missing | P0 | 缺失：周视图。 | UI | L | High | — | 7 columns + all-day row + time grid. | — |
| CAL-05 | Day view | 日视图 | 静态 | ❌ Missing | P0 | 缺失：日视图。 | UI | L | High | — | Single-day timeline. | — |
| CAL-06 | 3-day view | 3日视图 | 静态 | ❌ Missing | P1 | 缺失：3 日视图。 | UI | L | High | — | Three-day timeline. | — |
| CAL-07 | Multi-week view | 多周视图 | 静态 | ❌ Missing | P2 | 缺失：多周视图。 | UI | L | Medium | — | 2–4 week grid. | — |
| CAL-08 | Agenda view | 日程视图 | 静态 | ❌ Missing | P1 | 缺失：议程视图。 | UI | M | High | — | Chronological list grouped by day. | — |
| CAL-09 | Calendar view switcher | 日历视图切换 | 静态 | ❌ Missing | P0 | 缺失：日历视图切换器。 | UI | S | High | — | Six view modes. | — |
| CAL-10 | Default calendar view | 默认日历视图 | 静态 | ❌ Missing | P1 | 缺失：默认日历视图设置。 | 设置 | S | High | — | Preference for initial view. | — |
| CAL-11 | Drag tasks onto calendar to schedule | 拖拽任务到日历排期 | 静态 | ❌ Missing | P0 | 缺失：拖拽任务到日历排期。 | UI | L | High | — | Undated tasks tray → drag to date/time. | — |
| CAL-12 | Drag to change duration | 拖拽调整时长 | 静态 | ❌ Missing | P1 | 缺失：拖拽调整时长。 | UI | M | Medium | — | Resize/drag changes start/end. | — |
| CAL-13 | All-day row | 全天区域 | 静态 | ❌ Missing | P1 | 缺失：全天区域。 | UI | M | High | — | All-day tasks render in top strip. | — |
| CAL-14 | Calendar zoom | 日历缩放 | 静态 | ❌ Missing | P2 | 缺失：日历缩放。 | UI | M | Medium | — | Zoom in/out changes visible range. | — |
| CAL-15 | Calendar sidebar (calendar list) | 日历侧边栏 | 静态 | ❌ Missing | P1 | 缺失：日历侧边栏（日历列表）。 | UI | M | High | — | Choose which lists/calendars show. | — |
| CAL-16 | Show/hide lists in calendar | 选择在日历中显示的清单 | 静态 | ❌ Missing | P1 | 缺失：选择在日历中显示的清单。 | UI | M | High | — | Per-list calendar visibility. | — |
| CAL-17 | Calendar item style (classic/modern/detailed) | 日历条目样式 | 静态 | ❌ Missing | P2 | 缺失：日历条目样式。 | UI | M | High | — | Affects density and quick-complete checkbox. | — |
| CAL-18 | Calendar color config | 日历颜色配置 | 静态 | ❌ Missing | P1 | 缺失：日历颜色配置。 | UI | S | High | — | Per-list color in calendar. | — |
| CAL-19 | Show task checkbox in calendar | 日历中显示完成框 | 静态 | ❌ Missing | P1 | 缺失：日历中显示完成框。 | UI | S | High | — | Quick-complete from calendar. | — |
| CAL-20 | Show focus records in calendar | 日历中显示专注记录 | 静态 | ❌ Missing | P2 | 缺失：日历中显示专注记录。 | UI | M | High | — | Focus time blocks shown as items. | — |
| CAL-21 | Show habits in calendar | 日历中显示习惯 | 静态 | ❌ Missing | P2 | 缺失：日历中显示习惯。 | UI | M | High | — | Habit check-in dots/items. | — |
| CAL-22 | Show countdowns in calendar | 日历中显示倒数日 | 静态 | ❌ Missing | P2 | 缺失：日历中显示倒数日。 | UI | M | High | — | Countdown items on date. | — |
| CAL-23 | Show holidays | 显示节假日 | 静态 | ❌ Missing | P2 | 缺失：显示节假日。 | 日历数据 | M | High | — | Official holiday labels/rows. | — |
| CAL-24 | Show lunar calendar | 显示农历 | 静态 | ❌ Missing | P2 | 缺失：显示农历。 | 日历数据 | M | High | — | Lunar date labels. | — |
| CAL-25 | Show week numbers | 显示周数 | 静态 | ❌ Missing | P2 | 缺失：显示周数。 | UI | S | Medium | — | ISO week column. | — |
| CAL-26 | Show weekends | 显示周末 | 静态 | ❌ Missing | P2 | 缺失：显示周末。 | UI | S | High | — | Toggle weekend columns. | — |
| CAL-27 | Start week on (weekday) | 每周开始于 | 静态 | ❌ Missing | P0 | 缺失：每周起始日设置。 | 设置 | S | High | — | Saturday/Sunday/Monday. | — |
| CAL-28 | Additional time zones | 多时区显示 | 静态 | ❌ Missing | P2 | 缺失：多时区显示。 | UI | M | High | — | Multi-timezone rows in calendar. | — |
| CAL-29 | Fixed time zone vs floating time | 固定时区/浮动时间 | 静态 | ❌ Missing | P2 | 缺失：固定时区 / 浮动时间。 | 数据模型 | M | High | — | Floating events shift with local TZ; fixed stay. | ZTTTASK.ZTIMEZONENAME |
| CAL-30 | Time format 12/24 hour | 12/24 小时制 | 静态 | ❌ Missing | P1 | 缺失：12 / 24 小时制。 | 设置 | S | High | — | Global time format. | — |
| CAL-31 | Calendar display options window | 日历显示选项 | 静态 | ❌ Missing | P1 | 缺失：日历显示选项窗口。 | UI | M | High | — | Central calendar preferences. | — |
| CAL-32 | Calendar item context actions (complete/edit/delete) | 日历条目右键操作 | 静态 | ❌ Missing | P1 | 缺失：日历条目右键操作（完成 / 编辑 / 删除）。 | UI | M | Medium | — | Right-click menu on calendar items. | — |
| CAL-33 | Month picker | 月份选择器 | 静态 | ❌ Missing | P1 | 缺失：月份选择器。 | UI | S | Medium | — | Jump to arbitrary month. | — |
| CAL-34 | Back to today | 回到今天 | 静态 | 🟡 Partial | P1 | 部分实现：月视图有今天高亮；缺“回到今天”按钮与切换动画。 | UI | S | High | — | Always-available jump. | — |
| CAL-35 | Calendar date range navigation | 日期范围导航 | 静态 | ❌ Missing | P1 | 缺失：日期范围导航（前后月 / 周 / 日）。 | UI | S | Medium | — | Prev/next period. | — |
| CAL-36 | Calendar batch operations; documented Mac limitation. | 日历批量操作 | 公开源 | ❌ Missing | P2 | 公开源补充：日历批量操作（多选后统一改期/删除）；公开源标注为 Mac 限制。 | UI | M | High (public-source) | ⚠️ 公开源标注 Mac 限制，P2 观察 | Calendar batch operations; documented Mac limitation. | — |
| CAL-37 | Option-drag to duplicate an event/task. | Option 拖拽复制 | 公开源 | ❌ Missing | P1 | 公开源补充：Option 拖拽复制事件/任务。 | UI | S | High (public-source) | — | Option-drag to duplicate an event/task. | — |
| CAL-38 | Shift + scroll for horizontal calendar navigation. | Shift 横向滚动 | 公开源 | ❌ Missing | P1 | 公开源补充：Shift + 滚轮横向滚动日历。 | UI | S | High (public-source) | — | Shift + scroll for horizontal calendar navigation. | — |
| CAL-39 | Current-time red line / now indicator. | 当前时间指示器 | 公开源 | ❌ Missing | P1 | 公开源补充：日历当前时间红线/现在指示器。 | UI | S | High (public-source) | — | Current-time red line / now indicator. | — |
| CAL-40 | Calendar + button: create a task at the current date/time. | 日历加号新建 | 公开源 | ❌ Missing | P0 | 公开源补充：日历“+”按钮，在当前日期/时段快速新建任务。 | UI | S | High (public-source) | — | Calendar + button: create a task at the current date/time. | — |

## Note · 笔记（12 项：✅0 / 🟡0 / ❌12 / ✂️0；公开源 1）

| ID | 功能（EN） | 中文 | 来源 | 状态 | 优先级 | Gap（缺什么 / 已有什么） | 依赖 | 工作量 | 置信度 | 备注 | UI/UX 提示（研究） | 数据模型提示（研究） |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| NOTE-01 | Create note | 新建笔记 | 静态 | ❌ Missing | P1 | 缺失：新建笔记。 | 笔记模块 | L | High | — | Notes live in note-type lists. | ZTTTASK.ZKIND |
| NOTE-02 | Note list view | 笔记列表 | 静态 | ❌ Missing | P1 | 缺失：笔记列表视图。 | 笔记模块 | M | High | — | Card/list of notes with preview. | — |
| NOTE-03 | Note detail | 笔记详情 | 静态 | ❌ Missing | P1 | 缺失：笔记详情。 | 笔记模块 | M | High | — | Rich text editor. | — |
| NOTE-04 | Markdown formatting | Markdown 格式 | 静态 | ❌ Missing | P1 | 缺失：Markdown 格式化（标题 / 列表 / 加粗 / 斜体 / 引用）。 | 笔记模块 | L | High | — | Rich Markdown editor with slash commands. | — |
| NOTE-05 | Markdown code block | 代码块 | 静态 | ❌ Missing | P1 | 缺失：Markdown 代码块。 | 笔记模块 | M | Medium | — | Language label + copy button. | — |
| NOTE-06 | Markdown link editing | 链接编辑 | 静态 | ❌ Missing | P2 | 缺失：Markdown 链接编辑。 | 笔记模块 | S | High | — | Insert/edit hyperlinks. | — |
| NOTE-07 | Immersive writing mode | 沉浸写作 | 静态 | ❌ Missing | P2 | 缺失：沉浸写作模式。 | 笔记模块 | M | High | — | Distraction-free full-screen editor. | — |
| NOTE-08 | Note activities | 笔记动态 | 静态 | ❌ Missing | P2 | 缺失：笔记动态。 | 笔记模块 | M | Medium | — | Change history for notes. | — |
| NOTE-09 | Note template | 笔记模板 | 静态 | ❌ Missing | P1 | 缺失：笔记模板。 | 笔记模块/模板 | M | High | — | Save note as template. | — |
| NOTE-10 | Copy note link | 复制笔记链接 | 静态 | ❌ Missing | P1 | 缺失：复制笔记链接（深链）。 | 笔记模块 | S | High | — | Deep link to note. | — |
| NOTE-11 | Task summary insertion | 插入任务摘要 | 静态 | ❌ Missing | P2 | 缺失：插入任务摘要。 | 笔记模块 | M | Medium | — | AI summary block into note/task. | — |
| NOTE-12 | Collapsible headings in long notes. | 可折叠标题 | 公开源 | ❌ Missing | P2 | 公开源补充：笔记可折叠标题（长文导航）。 | 笔记模块 | S | High (public-source) | — | Collapsible headings in long notes. | — |

## Habit · 习惯（36 项：✅0 / 🟡0 / ❌36 / ✂️0；公开源 5）

| ID | 功能（EN） | 中文 | 来源 | 状态 | 优先级 | Gap（缺什么 / 已有什么） | 依赖 | 工作量 | 置信度 | 备注 | UI/UX 提示（研究） | 数据模型提示（研究） |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| HAB-01 | Habit tracker module | 习惯打卡模块 | 静态 | ❌ Missing | P1 | 缺失：习惯打卡模块。 | 习惯模块 | XL | High | — | Separate module with list + week strip. | ZTTHABIT |
| HAB-02 | Create habit | 新建习惯 | 静态 | ❌ Missing | P1 | 缺失：新建习惯。 | 习惯模块 | M | High | — | Name, icon, frequency, goal, reminder. | ZTTHABIT |
| HAB-03 | Edit habit | 编辑习惯 | 静态 | ❌ Missing | P1 | 缺失：编辑习惯。 | 习惯模块 | M | High | — | Note: desktop build may restrict editing in some contexts. | — |
| HAB-04 | Archive / end habit | 归档/结束习惯 | 静态 | ❌ Missing | P1 | 缺失：归档 / 结束习惯。 | 习惯模块 | S | High | — | Archived habits restorable. | — |
| HAB-05 | Delete habit | 删除习惯 | 静态 | ❌ Missing | P1 | 缺失：删除习惯。 | 习惯模块 | S | High | — | Irreversible with all records. | — |
| HAB-06 | Reset habit | 重置习惯 | 静态 | ❌ Missing | P1 | 缺失：重置习惯（清空打卡记录）。 | 习惯模块 | S | High | — | Keeps today's log only. | — |
| HAB-07 | Check in / punch in | 打卡 | 静态 | ❌ Missing | P1 | 缺失：打卡。 | 习惯模块 | M | High | — | One-tap check-in; supports multiple check-ins per day. | ZTTHABITCHECKIN |
| HAB-08 | Skip habit | 跳过 | 静态 | ❌ Missing | P1 | 缺失：跳过某天。 | 习惯模块 | S | High | — | Skipped day does not break streak. | ZTTHABITSKIP |
| HAB-09 | Habit log (per-day notes) | 打卡日志 | 静态 | ❌ Missing | P1 | 缺失：打卡日志（每日备注）。 | 习惯模块 | S | High | — | Free-text reflection attached to a check-in. | ZTTHABITRECORD |
| HAB-10 | Habit frequency: daily / weekly / interval | 习惯频率：每天/每周/间隔 | 静态 | ❌ Missing | P1 | 缺失：习惯频率（每天 / 每周 / 间隔）。 | 习惯模块 | M | High | — | Frequency editor. | ZTTHABIT |
| HAB-11 | Goal days (cycle length) | 坚持天数（周期） | 静态 | ❌ Missing | P1 | 缺失：坚持天数（周期长度）。 | 习惯模块 | M | High | — | Cycle length in days; completion rate per cycle. | ZTTHABITCHECKCYCLE |
| HAB-12 | Daily goal amount | 每日目标量 | 静态 | ❌ Missing | P1 | 缺失：每日目标量。 | 习惯模块 | S | High | — | Numeric target per day (e.g. 3 times). | — |
| HAB-13 | Forever vs goal-days duration | 永不结束 vs 按周期 | 静态 | ❌ Missing | P1 | 缺失：永不结束 vs 按周期结束。 | 习惯模块 | S | High | — | Two duration modes. | — |
| HAB-14 | Habit reminder | 习惯提醒 | 静态 | ❌ Missing | P1 | 缺失：习惯提醒。 | 系统权限 | M | High | — | Per-habit reminder time(s). | ZTTHABITSETTINGS |
| HAB-15 | Habit icon / emoji | 习惯图标 | 静态 | ❌ Missing | P1 | 缺失：习惯图标 / emoji。 | 习惯模块 | S | High | — | Emoji/icon per habit. | — |
| HAB-16 | Habit sections (groups) | 习惯分组 | 静态 | ❌ Missing | P1 | 缺失：习惯分组。 | 习惯模块 | M | High | — | Habits grouped in sections. | — |
| HAB-17 | Today's habits view | 今日习惯 | 静态 | ❌ Missing | P1 | 缺失：今日习惯视图。 | 习惯模块 | M | High | — | Filtered list of habits due today. | — |
| HAB-18 | Habit week strip | 习惯周视图 | 静态 | ❌ Missing | P1 | 缺失：习惯周视图。 | 习惯模块 | M | High | — | 7-day check-in dots per habit row. | — |
| HAB-19 | Habit calendar view | 习惯日历视图 | 静态 | ❌ Missing | P1 | 缺失：习惯日历视图。 | 习惯模块 | M | High | — | Month grid of check-ins. | — |
| HAB-20 | Habit statistics (total/best/current streak, rates) | 习惯统计 | 静态 | ❌ Missing | P1 | 缺失：习惯统计（总次数 / 最佳连续 / 当前连续 / 完成率）。 | 习惯模块 | L | High | — | Charts and KPIs. | — |
| HAB-21 | Habit detail overview | 习惯详情总览 | 静态 | ❌ Missing | P1 | 缺失：习惯详情总览。 | 习惯模块 | M | High | — | Overview + records + calendar. | — |
| HAB-22 | Habit record detail | 打卡记录详情 | 静态 | ❌ Missing | P2 | 缺失：打卡记录详情。 | 习惯模块 | M | High | — | Per-record value and note. | — |
| HAB-23 | Habit check-in popup | 打卡弹窗 | 静态 | ❌ Missing | P1 | 缺失：打卡弹窗。 | 习惯模块 | M | High | — | Quick check-in popover with value/note. | — |
| HAB-24 | Habit cycles view | 习惯周期视图 | 静态 | ❌ Missing | P2 | 缺失：习惯周期视图。 | 习惯模块 | M | High | — | List of completed cycles. | ZTTHABITCHECKCYCLE |
| HAB-25 | Habit log export | 打卡日志导出 | 静态 | ❌ Missing | P2 | 缺失：打卡日志导出。 | 习惯模块 | S | High | — | Export habit data; 3/day limit. | — |
| HAB-26 | Habit limits (free vs premium) | 习惯数量上限 | 静态 | ❌ Missing | P2 | 缺失：习惯数量上限（免费版限制，Veyra 无需复刻）。 | — | - | High | — | Free tier cap; archive to add more. | — |
| HAB-27 | Do not show habit log | 不显示打卡日志 | 静态 | ❌ Missing | P2 | 缺失：不显示打卡日志选项。 | 习惯模块 | S | High | — | Per-habit toggle. | — |
| HAB-28 | Habit check-in record limit (90 days back) | 补打卡时间限制 | 静态 | ❌ Missing | P2 | 缺失：补打卡时间限制（90 天）。 | 习惯模块 | S | High | — | Backdating limited to 90 days. | — |
| HAB-29 | Habit record edit window (7 days) | 打卡记录可编辑窗口 | 静态 | ❌ Missing | P2 | 缺失：打卡记录可编辑窗口（7 天）。 | 习惯模块 | S | High | — | Records editable only 7 days back. | — |
| HAB-30 | Habit widget | 习惯小组件 | 静态 | ❌ Missing | P2 | 缺失：习惯小组件。 | WidgetKit | M | High | — | WidgetKit habit widget. | — |
| HAB-31 | Desktop gap: editing an existing habit is restricted | 桌面端限制：编辑习惯受限 | 静态 | ❌ Missing | P2 | 缺失：桌面端编辑习惯受限的补足（Veyra 应允许完整编辑）。 | 习惯模块 | M | High | ⚠️ 不复刻：Veyra 允许完整编辑习惯（超越点） | Known platform gap in this build; Veyra can exceed it. | — |
| HAB-32 | Habit gallery / preset templates. | 习惯图库 | 公开源 | ❌ Missing | P1 | 公开源补充：习惯图库/预设模板（喝水、锻炼、阅读等）。 | 习惯模块 | M | High (public-source) | — | Habit gallery / preset templates. | — |
| HAB-33 | Automatic check-in based on conditions. | 自动打卡 | 公开源 | ❌ Missing | P2 | 公开源补充：自动打卡（基于时间/位置等条件自动记录）。 | 习惯模块 | M | High (public-source) | — | Automatic check-in based on conditions. | — |
| HAB-34 | Complete all habits for a day. | 全部完成 | 公开源 | ❌ Missing | P2 | 公开源补充：一键完成当天全部习惯。 | 习惯模块 | S | High (public-source) | — | Complete all habits for a day. | — |
| HAB-35 | Year heatmap of check-ins. | 习惯热力图 | 公开源 | ❌ Missing | P2 | 公开源补充：习惯年度热力图。 | 习惯模块 | M | High (public-source) | — | Year heatmap of check-ins. | — |
| HAB-36 | Manual reorder of habits. | 习惯排序 | 公开源 | ❌ Missing | P2 | 公开源补充：手动拖拽排序习惯。 | 习惯模块 | S | High (public-source) | — | Manual reorder of habits. | — |

## Focus · 专注（33 项：✅0 / 🟡0 / ❌32 / ✂️1；公开源 1）

| ID | 功能（EN） | 中文 | 来源 | 状态 | 优先级 | Gap（缺什么 / 已有什么） | 依赖 | 工作量 | 置信度 | 备注 | UI/UX 提示（研究） | 数据模型提示（研究） |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| FOC-01 | Focus module | 专注模块 | 静态 | ❌ Missing | P1 | 缺失：专注模块。 | 专注模块 | XL | High | — | Separate module with list of focus types. | — |
| FOC-02 | Pomodoro timer | 番茄钟 | 静态 | ❌ Missing | P1 | 缺失：番茄钟。 | 专注模块 | M | High | — | 25/5 default cycle. | ZTTPOMOD |
| FOC-03 | Stopwatch | 正计时 | 静态 | ❌ Missing | P1 | 缺失：正计时（Stopwatch）。 | 专注模块 | M | High | — | Count-up timer. | — |
| FOC-04 | Countdown timer | 倒计时 | 静态 | ❌ Missing | P1 | 缺失：倒计时（Timer）。 | 专注模块 | M | High | — | Simple countdown independent of pomo. | — |
| FOC-05 | Custom focus duration | 自定义专注时长 | 静态 | ❌ Missing | P1 | 缺失：自定义专注时长。 | 专注模块 | S | High | — | 5–180 minutes. | — |
| FOC-06 | Pomo number per session | 每次番茄数 | 静态 | ❌ Missing | P1 | 缺失：每次番茄数。 | 专注模块 | S | High | — | Up to 10 pomos per session. | — |
| FOC-07 | Short break duration | 短休息时长 | 静态 | ❌ Missing | P1 | 缺失：短休息时长。 | 专注模块 | S | High | — | Configurable. | — |
| FOC-08 | Long break duration | 长休息时长 | 静态 | ❌ Missing | P1 | 缺失：长休息时长。 | 专注模块 | S | High | — | Long break every N pomos. | — |
| FOC-09 | Auto-pomo cycle | 自动番茄循环 | 静态 | ❌ Missing | P1 | 缺失：自动番茄循环。 | 专注模块 | M | High | — | Auto-start next pomo/break. | — |
| FOC-10 | Focus ringtone / pomo-ending sound | 专注结束提示音 | 静态 | ❌ Missing | P1 | 缺失：专注结束提示音。 | 专注模块 | S | High | — | Sound selection. | — |
| FOC-11 | White noise | 白噪音 | 静态 | ❌ Missing | P2 | 缺失：白噪音。 | 专注模块 | M | High | — | Background sound options (rain/cafe/etc.). | — |
| FOC-12 | Focus immersive mode | 沉浸专注模式 | 静态 | ❌ Missing | P2 | 缺失：沉浸专注模式。 | 专注模块 | M | High | — | Full-screen focus view. | — |
| FOC-13 | Focus window setting | 专注窗口设置 | 静态 | ❌ Missing | P2 | 缺失：专注窗口设置。 | 专注模块 | S | Medium | — | Floating vs full-screen behavior. | — |
| FOC-14 | Link task to focus | 关联任务专注 | 静态 | ❌ Missing | P1 | 缺失：关联任务专注。 | 专注模块 | M | High | — | Focus record references task. | ZTTTASKAIRECORD |
| FOC-15 | Estimated pomo / duration per task | 任务预计番茄/时长 | 静态 | ❌ Missing | P1 | 缺失：任务预计番茄 / 时长。 | 数据模型 | S | High | — | Task-level estimate used in focus. | ZTTTASK |
| FOC-16 | Start focus from task list/detail | 从任务列表/详情开始专注 | 静态 | ❌ Missing | P1 | 缺失：从任务列表 / 详情开始专注。 | 专注模块 | M | High | — | Enable Pomo Timer setting. | — |
| FOC-17 | Pause / resume focus | 暂停/继续专注 | 静态 | ❌ Missing | P1 | 缺失：暂停 / 继续专注。 | 专注模块 | S | High | — | Pause and resume. | — |
| FOC-18 | Abandon focus | 放弃专注 | 静态 | ❌ Missing | P1 | 缺失：放弃专注。 | 专注模块 | S | High | — | Confirmation; records <5 min not saved. | — |
| FOC-19 | Complete focus early | 提前结束专注 | 静态 | ❌ Missing | P1 | 缺失：提前结束专注。 | 专注模块 | S | High | — | If <5 min left, prompt. | — |
| FOC-20 | Focus note | 专注笔记 | 静态 | ❌ Missing | P2 | 缺失：专注笔记。 | 专注模块 | S | High | — | Note captured during focus. | — |
| FOC-21 | Focus records list | 专注记录列表 | 静态 | ❌ Missing | P1 | 缺失：专注记录列表。 | 专注模块 | M | High | — | Per-day record list. | — |
| FOC-22 | Focus record detail | 专注记录详情 | 静态 | ❌ Missing | P2 | 缺失：专注记录详情。 | 专注模块 | M | High | — | Start/end/duration/task/note. | — |
| FOC-23 | Add manual focus record | 手动添加专注记录 | 静态 | ❌ Missing | P1 | 缺失：手动添加专注记录。 | 专注模块 | S | High | — | Backfill a record. | — |
| FOC-24 | Edit focus duration | 修改专注时长 | 静态 | ❌ Missing | P2 | 缺失：修改专注时长。 | 专注模块 | S | High | — | Correct after-the-fact duration. | — |
| FOC-25 | Delete focus record(s) | 删除专注记录 | 静态 | ❌ Missing | P1 | 缺失：删除专注记录。 | 专注模块 | S | High | — | Bulk delete with confirmation. | — |
| FOC-26 | Focus statistics (today/week/total, pomos, days) | 专注统计 | 静态 | ❌ Missing | P1 | 缺失：专注统计（今日 / 本周 / 总计、番茄数、天数）。 | 专注模块 | L | High | — | Charts + KPIs. | — |
| FOC-27 | Focus goals | 专注目标 | 静态 | ❌ Missing | P1 | 缺失：专注目标。 | 专注模块 | M | High | — | Daily duration/pomo goals. | — |
| FOC-28 | Focus sync across devices | 专注状态跨设备同步 | 静态 | ✂️ Cut | Cut | 不做：专注状态跨设备同步属云端能力。 | — | - | High | — | Cut: cloud-dependent. | — |
| FOC-29 | End focus when switching apps | 切换应用时结束专注 | 静态 | ❌ Missing | P2 | 缺失：切换应用时结束专注。 | 专注模块 | S | High | — | Strict mode option. | — |
| FOC-30 | Focus in menu bar | 菜单栏专注 | 静态 | ❌ Missing | P1 | 缺失：菜单栏专注。 | 专注模块 | M | High | — | Timer in status item. | — |
| FOC-31 | Focus record archived timers | 常用专注归档 | 静态 | ❌ Missing | P2 | 缺失：常用专注归档。 | 专注模块 | S | High | — | Saved timer presets. | — |
| FOC-32 | Add/edit timer preset | 新建/编辑常用专注 | 静态 | ❌ Missing | P1 | 缺失：新建 / 编辑常用专注预设。 | 专注模块 | S | High | — | Reusable focus timers. | — |
| FOC-33 | Start a focus session from a reminder pop-up. | 从提醒开始专注 | 公开源 | ❌ Missing | P1 | 公开源补充：从提醒弹窗直接开始专注。 | 专注模块 | S | High (public-source) | — | Start a focus session from a reminder pop-up. | — |

## Countdown · 倒数日（23 项：✅0 / 🟡0 / ❌23 / ✂️0；公开源 3）

| ID | 功能（EN） | 中文 | 来源 | 状态 | 优先级 | Gap（缺什么 / 已有什么） | 依赖 | 工作量 | 置信度 | 备注 | UI/UX 提示（研究） | 数据模型提示（研究） |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| CNT-01 | Countdown module | 倒数日模块 | 静态 | ❌ Missing | P2 | 缺失：倒数日模块。 | 倒数日模块 | XL | High | — | Grid of countdown cards. | ZTT? (countdown table) |
| CNT-02 | Add countdown / anniversary / birthday | 新建倒数日/纪念日/生日 | 静态 | ❌ Missing | P2 | 缺失：新建倒数日 / 纪念日 / 生日。 | 倒数日模块 | M | High | — | Three content types. | — |
| CNT-03 | Edit countdown | 编辑倒数日 | 静态 | ❌ Missing | P2 | 缺失：编辑倒数日。 | 倒数日模块 | M | High | — | Date, repeat, icon, style, note. | — |
| CNT-04 | Delete countdown | 删除倒数日 | 静态 | ❌ Missing | P2 | 缺失：删除倒数日。 | 倒数日模块 | S | High | — | Confirmation. | — |
| CNT-05 | Archive countdown | 归档倒数日 | 静态 | ❌ Missing | P2 | 缺失：归档倒数日。 | 倒数日模块 | S | High | — | Archive/restore. | — |
| CNT-06 | Countdown repeat (yearly / custom) | 倒数日重复 | 静态 | ❌ Missing | P2 | 缺失：倒数日重复（每年 / 自定义）。 | 倒数日模块 | M | High | — | Yearly by default; custom rules premium. | — |
| CNT-07 | Countdown icon (emoji / icon / text) | 倒数日图标 | 静态 | ❌ Missing | P2 | 缺失：倒数日图标（emoji / 图标 / 文字）。 | 倒数日模块 | S | High | — | Three icon types. | — |
| CNT-08 | Countdown style / background image | 倒数日样式/背景 | 静态 | ❌ Missing | P2 | 缺失：倒数日样式 / 背景图。 | 倒数日模块 | M | High | — | Premium styles and image library. | — |
| CNT-09 | Countdown custom background edit | 自定义背景编辑 | 静态 | ❌ Missing | P2 | 缺失：自定义背景编辑。 | 倒数日模块 | M | Medium | — | Crop/adjust image. | — |
| CNT-10 | Countdown note | 倒数日备注 | 静态 | ❌ Missing | P2 | 缺失：倒数日备注。 | 倒数日模块 | S | High | — | Free-text note. | — |
| CNT-11 | Countdown mode (count up / count down) | 正数/倒数模式 | 静态 | ❌ Missing | P2 | 缺失：正数 / 倒数模式。 | 倒数日模块 | S | High | — | Days since vs days until. | — |
| CNT-12 | Show countdown in calendar | 在日历中显示倒数日 | 静态 | ❌ Missing | P2 | 缺失：在日历中显示倒数日。 | 倒数日模块 | S | High | — | Calendar integration. | — |
| CNT-13 | Show age on birthday | 生日显示岁数 | 静态 | ❌ Missing | P2 | 缺失：生日显示岁数。 | 倒数日模块 | S | High | — | Age computed from date. | — |
| CNT-14 | Countdown import | 导入倒数日 | 静态 | ❌ Missing | P2 | 缺失：导入倒数日。 | 倒数日模块 | S | Medium | — | Bulk import from file/other source. | — |
| CNT-15 | Countdown limits | 倒数日数量上限 | 静态 | ❌ Missing | P2 | 缺失：倒数日数量上限（Veyra 无需复刻）。 | — | - | High | — | Free tier cap. | — |
| CNT-16 | Countdown widget | 倒数日小组件 | 静态 | ❌ Missing | P2 | 缺失：倒数日小组件。 | WidgetKit | M | High | — | WidgetKit countdown widget. | — |
| CNT-17 | Countdown in list rows | 列表中的倒数日行 | 静态 | ❌ Missing | P2 | 缺失：列表中的倒数日行。 | 倒数日模块 | M | High | — | Countdowns can appear in task lists. | — |
| CNT-18 | Countdown in Eisenhower matrix | 四象限中的倒数日 | 静态 | ❌ Missing | P2 | 缺失：四象限中的倒数日。 | 四象限模块 | M | Low | ⚠️ 低置信：需 UI 走查 | Matrix can include countdowns. | — |
| CNT-19 | Countdown Siri/Shortcuts | 倒数日快捷指令 | 静态 | ❌ Missing | P2 | 缺失：倒数日 Siri / 快捷指令。 | AppIntents | S | Medium | — | Automation surface. | — |
| CNT-20 | Countdown archive restore | 恢复归档倒数日 | 静态 | ❌ Missing | P2 | 缺失：恢复归档倒数日。 | 倒数日模块 | S | High | — | Restore flow. | — |
| CNT-21 | Lunar countdown date. | 农历倒数日 | 公开源 | ❌ Missing | P2 | 公开源补充：倒数日支持农历日期。 | 倒数日模块 | M | High (public-source) | — | Lunar countdown date. | — |
| CNT-22 | Reminder before/on the countdown date. | 倒数日提醒 | 公开源 | ❌ Missing | P1 | 公开源补充：倒数日提醒（提前 N 天/当天）。 | 倒数日模块 | M | High (public-source) | — | Reminder before/on the countdown date. | — |
| CNT-23 | Countdown groups/sections. | 倒数日分组 | 公开源 | ❌ Missing | P2 | 公开源补充：倒数日分组。 | 倒数日模块 | M | High (public-source) | — | Countdown groups/sections. | — |

## Attachment · 附件（12 项：✅0 / 🟡0 / ❌11 / ✂️1；公开源 0）

| ID | 功能（EN） | 中文 | 来源 | 状态 | 优先级 | Gap（缺什么 / 已有什么） | 依赖 | 工作量 | 置信度 | 备注 | UI/UX 提示（研究） | 数据模型提示（研究） |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| ATT-01 | Attach file to task | 任务附件 | 静态 | ❌ Missing | P1 | 缺失：任务附件。 | 数据模型/系统权限 | L | High | — | Drag-drop or file picker. | ZTTATTACH |
| ATT-02 | Attachment types: image / file / audio / link | 附件类型：图片/文件/音频/链接 | 静态 | ❌ Missing | P1 | 缺失：附件类型（图片 / 文件 / 音频 / 链接）。 | 数据模型 | M | High | — | Type-specific preview cells. | — |
| ATT-03 | Image preview / edit / crop | 图片预览/编辑/裁剪 | 静态 | ❌ Missing | P2 | 缺失：图片预览 / 编辑 / 裁剪。 | UI | M | High | — | Crop, brightness, blur. | — |
| ATT-04 | Attachment size limits by tier | 附件大小限制 | 静态 | ❌ Missing | P2 | 缺失：附件大小限制（Veyra 本地存储无需分档）。 | — | - | High | ⚠️ 已解决：不设人为限制 | 10MB free / 20MB premium / 50MB team. | — |
| ATT-05 | Attachments per day / per task limits | 附件数量限制 | 静态 | ❌ Missing | P2 | 缺失：附件数量限制（Veyra 本地存储无需分档）。 | — | - | High | ⚠️ 已解决：不设人为限制 | Daily and per-task caps. | — |
| ATT-06 | Unsupported format handling | 不支持的文件类型 | 静态 | ❌ Missing | P1 | 缺失：不支持格式处理与提示。 | UI | S | High | — | Validation + error toast. | — |
| ATT-07 | Download attachment | 下载附件 | 静态 | ❌ Missing | P1 | 缺失：附件下载 / 在 Finder 中显示。 | 系统权限 | S | High | — | Downloads to Downloads folder. | — |
| ATT-08 | Attachment already exists | 附件已存在 | 静态 | ❌ Missing | P2 | 缺失：同名附件处理。 | 数据模型 | S | Medium | — | Duplicate detection. | — |
| ATT-09 | Add link attachment (URL) | 添加链接 | 静态 | ❌ Missing | P1 | 缺失：添加链接附件。 | 数据模型 | S | High | — | Link with title. | — |
| ATT-10 | Audio recording attachment | 录音附件 | 静态 | ❌ Missing | P2 | 缺失：录音附件。 | 系统权限 | M | Medium | — | Record/play audio. | — |
| ATT-11 | Attachment upload progress | 上传进度 | 静态 | ✂️ Cut | Cut | 不做：上传进度属云端能力。 | — | - | High | — | Per-file status. | — |
| ATT-12 | Attachment delete/remove | 删除附件 | 静态 | ❌ Missing | P1 | 缺失：删除附件。 | 数据模型 | S | High | — | Remove from task. | — |

## Template · 模板（12 项：✅0 / 🟡0 / ❌12 / ✂️0；公开源 1）

| ID | 功能（EN） | 中文 | 来源 | 状态 | 优先级 | Gap（缺什么 / 已有什么） | 依赖 | 工作量 | 置信度 | 备注 | UI/UX 提示（研究） | 数据模型提示（研究） |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| TPL-01 | Save task/note as template | 保存为模板 | 静态 | ❌ Missing | P1 | 缺失：保存任务 / 笔记为模板。 | 模板模块 | M | High | — | From detail '…' menu. | ZTTPROJECTTEMPLATE |
| TPL-02 | Add from template | 从模板添加 | 静态 | ❌ Missing | P1 | 缺失：从模板添加任务 / 笔记。 | 模板模块 | M | High | — | Create task/note from template. | — |
| TPL-03 | Task template vs note template | 任务模板/笔记模板 | 静态 | ❌ Missing | P1 | 缺失：任务模板 / 笔记模板区分。 | 模板模块 | S | High | — | Two template kinds. | — |
| TPL-04 | Manage templates | 管理模板 | 静态 | ❌ Missing | P1 | 缺失：管理模板（列表 / 重命名 / 排序）。 | 模板模块 | M | High | — | List, preview, edit, delete. | — |
| TPL-05 | Delete template | 删除模板 | 静态 | ❌ Missing | P1 | 缺失：删除模板。 | 模板模块 | S | High | — | Confirmation. | — |
| TPL-06 | Template name uniqueness | 模板名称唯一 | 静态 | ❌ Missing | P1 | 缺失：模板名称唯一性校验。 | 模板模块 | S | High | — | Duplicate rejected. | — |
| TPL-07 | Replace existing template | 替换同名模板 | 静态 | ❌ Missing | P1 | 缺失：替换同名模板。 | 模板模块 | S | High | — | Overwrite prompt. | — |
| TPL-08 | Template preview | 模板预览 | 静态 | ❌ Missing | P1 | 缺失：模板预览。 | 模板模块 | S | High | — | Preview before applying. | — |
| TPL-09 | Template contents (content + tags) | 模板内容（正文+标签） | 静态 | ❌ Missing | P1 | 缺失：模板内容（正文 + 标签 + 子任务 + 提醒）。 | 模板模块 | M | High | ⚠️ 已解决：含子任务+提醒，不含附件 | Template stores body and tags. | — |
| TPL-10 | Empty task cannot be template | 空任务不能存为模板 | 静态 | ❌ Missing | P1 | 缺失：空任务不能存为模板的守卫。 | 模板模块 | S | High | — | Validation. | — |
| TPL-11 | Template creation guidance | 模板创建指引 | 静态 | ❌ Missing | P2 | 缺失：模板创建指引。 | 模板模块 | S | Medium | — | In-app help. | — |
| TPL-12 | Template gallery/picker. | 模板图库 | 公开源 | ❌ Missing | P1 | 公开源补充：模板图库/选择器。 | 模板模块 | M | High (public-source) | — | Template gallery/picker. | — |

## Matrix · 四象限（13 项：✅0 / 🟡0 / ❌13 / ✂️0；公开源 1）

| ID | 功能（EN） | 中文 | 来源 | 状态 | 优先级 | Gap（缺什么 / 已有什么） | 依赖 | 工作量 | 置信度 | 备注 | UI/UX 提示（研究） | 数据模型提示（研究） |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| MTX-01 | Eisenhower Matrix view | 四象限视图 | 静态 | ❌ Missing | P2 | 缺失：艾森豪威尔四象限视图。 | 四象限模块 | L | High | — | 4 quadrants by urgency/importance. | — |
| MTX-02 | Quadrant: Urgent & Important | 重要且紧急 | 静态 | ❌ Missing | P2 | 缺失：重要且紧急象限。 | 四象限模块 | M | High | — | Q1. | — |
| MTX-03 | Quadrant: Not Urgent & Important | 重要不紧急 | 静态 | ❌ Missing | P2 | 缺失：重要不紧急象限。 | 四象限模块 | M | High | — | Q2. | — |
| MTX-04 | Quadrant: Urgent & Unimportant | 不重要但紧急 | 静态 | ❌ Missing | P2 | 缺失：不重要但紧急象限。 | 四象限模块 | M | High | — | Q3. | — |
| MTX-05 | Quadrant: Not Urgent & Unimportant | 不重要不紧急 | 静态 | ❌ Missing | P2 | 缺失：不重要不紧急象限。 | 四象限模块 | M | High | — | Q4. | — |
| MTX-06 | Add / edit / delete matrix view (profile) | 新建/编辑/删除四象限视图 | 静态 | ❌ Missing | P2 | 缺失：新建 / 编辑 / 删除四象限视图配置。 | 四象限模块 | M | High | — | Saved quadrant rule sets. | — |
| MTX-07 | Quadrant rule editor | 象限规则编辑 | 静态 | ❌ Missing | P2 | 缺失：象限规则编辑器。 | 四象限模块 | L | High | — | Rules assign tasks to quadrants. | — |
| MTX-08 | Matrix profile switcher | 四象限视图切换 | 静态 | ❌ Missing | P2 | 缺失：四象限视图切换器。 | 四象限模块 | S | High | — | Multiple saved matrices. | — |
| MTX-09 | Move task out of matrix | 移出四象限 | 静态 | ❌ Missing | P2 | 缺失：把任务移出四象限。 | 四象限模块 | S | Medium | — | Remove from matrix without deleting task. | — |
| MTX-10 | Matrix enable/disable | 启用四象限 | 静态 | ❌ Missing | P2 | 缺失：四象限启用 / 禁用开关。 | 四象限模块 | S | High | — | Feature toggle in settings. | — |
| MTX-11 | Matrix task cell | 四象限任务卡片 | 静态 | ❌ Missing | P2 | 缺失：四象限任务卡片。 | 四象限模块 | M | High | — | Compact card per task. | — |
| MTX-12 | Matrix widget | 四象限小组件 | 静态 | ❌ Missing | P2 | 缺失：四象限小组件。 | WidgetKit | M | High | — | WidgetKit matrix widget. | — |
| MTX-13 | Completed section inside a quadrant. | 四象限已完成区 | 公开源 | ❌ Missing | P1 | 公开源补充：四象限内的“已完成”分区。 | 四象限模块 | S | Medium (UI audit) | — | Completed section inside a quadrant. | — |

## Sticky · 桌面便签（12 项：✅0 / 🟡0 / ❌12 / ✂️0；公开源 1）

| ID | 功能（EN） | 中文 | 来源 | 状态 | 优先级 | Gap（缺什么 / 已有什么） | 依赖 | 工作量 | 置信度 | 备注 | UI/UX 提示（研究） | 数据模型提示（研究） |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| STK-01 | Sticky note window | 桌面便签 | 静态 | ❌ Missing | P2 | 缺失：桌面便签窗口。 | 便签模块 | L | High | — | Task pinned as floating desktop note. | — |
| STK-02 | Sticky style / theme | 便签样式 | 静态 | ❌ Missing | P2 | 缺失：便签样式 / 主题。 | 便签模块 | M | High | — | Color/texture themes. | — |
| STK-03 | Sticky color | 便签颜色 | 静态 | ❌ Missing | P2 | 缺失：便签颜色。 | 便签模块 | S | High | — | Per-note color. | — |
| STK-04 | Sticky font & size | 便签字体 | 静态 | ❌ Missing | P2 | 缺失：便签字体与字号。 | 便签模块 | S | Medium | — | Font presets. | — |
| STK-05 | Sticky spacing | 便签间距 | 静态 | ❌ Missing | P2 | 缺失：便签行距。 | 便签模块 | S | Medium | — | Layout spacing control. | — |
| STK-06 | Sticky alignment (left/right/top) | 便签对齐 | 静态 | ❌ Missing | P2 | 缺失：便签对齐（左 / 右 / 上）。 | 便签模块 | M | Medium | — | Auto-arrange sticky windows. | — |
| STK-07 | Restore default size when arranging | 排列时恢复默认大小 | 静态 | ❌ Missing | P2 | 缺失：排列时恢复默认大小。 | 便签模块 | S | Medium | — | Option for arrangement. | — |
| STK-08 | Pin sticky | 置顶便签 | 静态 | ❌ Missing | P2 | 缺失：置顶便签。 | 便签模块 | S | High | — | Keep note on top. | — |
| STK-09 | Open sticky in app | 在应用中打开便签 | 静态 | ❌ Missing | P2 | 缺失：在应用中打开便签。 | 便签模块 | S | High | — | Jump from sticky to task. | — |
| STK-10 | Sticky closed state | 便签关闭 | 静态 | ❌ Missing | P2 | 缺失：便签关闭状态。 | 便签模块 | S | Medium | — | Closed note persists as task. | — |
| STK-11 | Collapsed sticky | 折叠便签 | 静态 | ❌ Missing | P2 | 缺失：折叠便签。 | 便签模块 | S | Medium | — | Collapse to title bar. | — |
| STK-12 | Global hotkey to create a sticky note. | 便签快捷键 | 公开源 | ❌ Missing | P1 | 公开源补充：全局快捷键新建便签。 | 便签模块 | S | High (public-source) | — | Global hotkey to create a sticky note. | — |

## Summary · 摘要与回顾（9 项：✅0 / 🟡0 / ❌9 / ✂️0；公开源 1）

| ID | 功能（EN） | 中文 | 来源 | 状态 | 优先级 | Gap（缺什么 / 已有什么） | 依赖 | 工作量 | 置信度 | 备注 | UI/UX 提示（研究） | 数据模型提示（研究） |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| SUM-01 | Summary view (daily/weekly review) | 摘要视图 | 静态 | ❌ Missing | P1 | 缺失：摘要视图（每日 / 每周回顾）。 | 回顾模块 | L | High | — | Reflective review with prompts. | — |
| SUM-02 | Plan My Day | 规划今天 | 静态 | ❌ Missing | P1 | 缺失：规划今天（Plan My Day）。 | 回顾模块 | M | High | — | Guided daily planning flow. | — |
| SUM-03 | Weekly review | 每周总结 | 静态 | ❌ Missing | P1 | 缺失：每周总结。 | 回顾模块 | L | High | — | Weekly reflection prompts. | — |
| SUM-04 | Self-reflection prompts | 自我反思提示 | 静态 | ❌ Missing | P1 | 缺失：自我反思提示。 | 回顾模块 | S | High | — | Structured prompt fields. | — |
| SUM-05 | Conclusion and reflection | 结论与反思 | 静态 | ❌ Missing | P1 | 缺失：结论与反思记录。 | 回顾模块 | M | High | — | Note template sections. | — |
| SUM-06 | Review today | 每日总结 | 静态 | ❌ Missing | P1 | 缺失：每日总结。 | 回顾模块 | M | High | — | End-of-day review entry. | — |
| SUM-07 | Insert task summary | 插入任务摘要 | 静态 | ❌ Missing | P2 | 缺失：插入任务摘要。 | 回顾模块 | S | Medium | — | AI summary into note. | — |
| SUM-08 | Summary print | 摘要打印 | 静态 | ❌ Missing | P2 | 缺失：摘要打印。 | 回顾模块 | S | Medium | — | Print review. | — |
| SUM-09 | Filter the summary by list/tag/status. | 摘要过滤 | 公开源 | ❌ Missing | P1 | 公开源补充：摘要按清单/标签/状态过滤。 | 回顾模块 | M | High (public-source) | — | Filter the summary by list/tag/status. | — |

## ImportExport · 导入导出（13 项：✅0 / 🟡0 / ❌13 / ✂️0；公开源 3）

| ID | 功能（EN） | 中文 | 来源 | 状态 | 优先级 | Gap（缺什么 / 已有什么） | 依赖 | 工作量 | 置信度 | 备注 | UI/UX 提示（研究） | 数据模型提示（研究） |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| IMP-01 | Export tasks as Markdown | 导出 Markdown | 静态 | ❌ Missing | P1 | 缺失：导出 Markdown。 | 导入导出 | M | High | — | Per-list or filtered export. | — |
| IMP-02 | Export tasks as plain text / CSV-like | 导出纯文本 | 静态 | ❌ Missing | P1 | 缺失：导出纯文本 / CSV。 | 导入导出 | M | High | — | Plain text export. | — |
| IMP-03 | Export format picker | 导出格式选择 | 静态 | ❌ Missing | P1 | 缺失：导出格式选择。 | 导入导出 | S | High | — | Preview before export. | — |
| IMP-04 | Export preview | 导出预览 | 静态 | ❌ Missing | P1 | 缺失：导出预览。 | 导入导出 | S | High | — | Shows rendered output. | — |
| IMP-05 | Print task list | 打印任务列表 | 静态 | ❌ Missing | P2 | 缺失：打印任务列表。 | 导入导出 | S | High | — | Print title only or title+content. | — |
| IMP-06 | Print options (title only / title & content) | 打印选项 | 静态 | ❌ Missing | P2 | 缺失：打印选项（仅标题 / 标题+内容）。 | 导入导出 | S | High | — | Two print modes. | — |
| IMP-07 | Import holidays | 导入节日 | 静态 | ❌ Missing | P2 | 缺失：导入节日。 | 导入导出 | M | High | — | Holiday calendar import. | — |
| IMP-08 | Export habit data | 导出习惯数据 | 静态 | ❌ Missing | P2 | 缺失：导出习惯数据。 | 导入导出 | S | High | — | Habit CSV/export; 3/day. | — |
| IMP-09 | Export limits | 导出次数限制 | 静态 | ❌ Missing | P2 | 缺失：导出次数限制（Veyra 无需复刻）。 | — | - | Medium | — | Rate limit. | — |
| IMP-10 | Open exported file in Finder | 在 Finder 中查看 | 静态 | ❌ Missing | P1 | 缺失：在 Finder 中查看导出文件。 | 导入导出 | S | High | — | Post-export action. | — |
| IMP-11 | Share a task as text/image via the system share sheet. | 分享任务为文本/图片 | 公开源 | ❌ Missing | P1 | 公开源补充：把任务分享为文本/图片（系统分享面板）。 | 系统集成 | M | High (public-source) | — | Share a task as text/image via the system share sheet. | — |
| IMP-12 | Import from other apps (Things/Todoist/Reminders). | 从其他应用导入 | 公开源 | ❌ Missing | P1 | 公开源补充：从其他应用导入（Things/Todoist/Reminders 等公开格式）。 | 导入导出 | L | High (public-source) | — | Import from other apps (Things/Todoist/Reminders). | — |
| IMP-13 | Import Apple Reminders. | 导入 Apple Reminders | 公开源 | ❌ Missing | P2 | 公开源补充：导入 Apple Reminders。 | 系统权限/导入导出 | M | High (public-source) | — | Import Apple Reminders. | — |

## Onboarding · 引导（10 项：✅0 / 🟡1 / ❌9 / ✂️0；公开源 0）

| ID | 功能（EN） | 中文 | 来源 | 状态 | 优先级 | Gap（缺什么 / 已有什么） | 依赖 | 工作量 | 置信度 | 备注 | UI/UX 提示（研究） | 数据模型提示（研究） |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| ONB-01 | Welcome window | 欢迎窗口 | 静态 | ❌ Missing | P1 | 缺失：欢迎窗口。 | 引导模块 | M | High | — | First-launch feature tour. | — |
| ONB-02 | Feature carousel (reminders/calendar/matrix/pomo/habit) | 功能引导轮播 | 静态 | ❌ Missing | P1 | 缺失：功能引导轮播。 | 引导模块 | M | High | — | Five value propositions. | — |
| ONB-03 | Beginner guidance | 新手引导 | 静态 | ❌ Missing | P1 | 缺失：新手引导。 | 引导模块 | M | High | — | Step-by-step first-run guide. | — |
| ONB-04 | User guide window | 使用指南 | 静态 | ❌ Missing | P1 | 缺失：使用指南窗口。 | 引导模块 | M | High | — | In-app manual. | — |
| ONB-05 | New feature prompt | 新功能提示 | 静态 | ❌ Missing | P2 | 缺失：新功能提示。 | 引导模块 | S | High | — | Contextual feature discovery. | — |
| ONB-06 | Operation guide tooltips | 操作引导气泡 | 静态 | ❌ Missing | P2 | 缺失：操作引导气泡。 | 引导模块 | S | High | — | Coach marks. | — |
| ONB-07 | Help Center link | 帮助中心 | 静态 | ❌ Missing | P2 | 缺失：帮助中心链接。 | 引导模块 | S | High | — | External help. | — |
| ONB-08 | Feedback submission | 反馈与建议 | 静态 | ❌ Missing | P2 | 缺失：反馈提交入口。 | 引导模块 | S | High | — | In-app feedback. | — |
| ONB-09 | Empty-state guidance | 空状态引导 | 静态 | 🟡 Partial | P0 | 部分实现：列表有空状态；缺首次使用引导与示例数据。 | 引导模块 | M | High | — | Contextual empty states with CTA. | — |
| ONB-10 | Split-view guide | 分屏引导 | 静态 | ❌ Missing | P1 | 缺失：分屏引导。 | 引导模块 | S | High | — | Explains drag-to-calendar. | — |

## Automation · 自动化（23 项：✅0 / 🟡0 / ❌23 / ✂️0；公开源 0）

| ID | 功能（EN） | 中文 | 来源 | 状态 | 优先级 | Gap（缺什么 / 已有什么） | 依赖 | 工作量 | 置信度 | 备注 | UI/UX 提示（研究） | 数据模型提示（研究） |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| AUT-01 | AppIntents: add task (Siri/Shortcuts) | Siri/快捷指令添加任务 | 静态 | ❌ Missing | P1 | 缺失：AppIntents 添加任务（Siri / 快捷指令）。 | AppIntents | L | High | — | Core automation action. | — |
| AUT-02 | AppIntents: add multiple tasks | 批量添加任务意图 | 静态 | ❌ Missing | P1 | 缺失：批量添加任务意图。 | AppIntents | M | High | — | Multiple titles. | — |
| AUT-03 | AppIntents: add task to calendar | 添加任务到日历意图 | 静态 | ❌ Missing | P2 | 缺失：添加任务到日历意图。 | AppIntents | M | High | — | Creates calendar event. | — |
| AUT-04 | AppIntents: view tasks / view project | 查看任务/清单意图 | 静态 | ❌ Missing | P1 | 缺失：查看任务 / 清单意图。 | AppIntents | M | High | — | Opens filtered list. | — |
| AUT-05 | AppIntents: get tasks from list | 从清单获取任务 | 静态 | ❌ Missing | P1 | 缺失：从清单获取任务意图。 | AppIntents | M | High | — | Returns task list to Shortcuts. | — |
| AUT-06 | AppIntents: open list / open calendar | 打开清单/日历 | 静态 | ❌ Missing | P1 | 缺失：打开清单 / 日历意图。 | AppIntents | M | High | — | Navigation intents. | — |
| AUT-07 | AppIntents: open smart list / tag / folder | 打开智能清单/标签/文件夹 | 静态 | ❌ Missing | P2 | 缺失：打开智能清单 / 标签 / 文件夹意图。 | AppIntents | M | High | — | Entity-based navigation. | — |
| AUT-08 | AppIntents: check in habit | 习惯打卡意图 | 静态 | ❌ Missing | P2 | 缺失：习惯打卡意图。 | AppIntents | M | High | — | Habit automation. | — |
| AUT-09 | AppIntents: start pomo / focus | 开始专注意图 | 静态 | ❌ Missing | P1 | 缺失：开始专注意图。 | AppIntents | M | High | — | Start pomo/stopwatch/timer. | — |
| AUT-10 | AppIntents: simple action | 简单操作意图 | 静态 | ❌ Missing | P2 | 缺失：简单操作意图。 | AppIntents | S | Medium | — | Generic action intent. | — |
| AUT-11 | AppIntents: calendar grid / week view intents | 日历视图意图 | 静态 | ❌ Missing | P2 | 缺失：日历视图意图。 | AppIntents | M | High | — | Widget configuration intents. | — |
| AUT-12 | AppIntents: matrix view intent | 四象限视图意图 | 静态 | ❌ Missing | P2 | 缺失：四象限视图意图。 | AppIntents | M | High | — | Widget configuration. | — |
| AUT-13 | AppIntents: habit view intent | 习惯视图意图 | 静态 | ❌ Missing | P2 | 缺失：习惯视图意图。 | AppIntents | M | High | — | Widget configuration. | — |
| AUT-14 | AppIntent entities (task/list/folder/tag/smart list/timer) | 意图实体 | 静态 | ❌ Missing | P1 | 缺失：意图实体（任务 / 清单 / 文件夹 / 标签 / 智能清单 / 计时器）。 | AppIntents | L | High | — | Shortcuts parameter pickers. | — |
| AUT-15 | AppIntent enums (priority/date/type/status/focus type) | 意图枚举 | 静态 | ❌ Missing | P1 | 缺失：意图枚举（优先级 / 日期 / 类型 / 状态 / 专注类型）。 | AppIntents | M | High | — | Constrained parameter values. | — |
| AUT-16 | Siri phrase templates | Siri 短语 | 静态 | ❌ Missing | P1 | 缺失：Siri 短语模板。 | AppIntents | M | High | — | Localized phrase set. | — |
| AUT-17 | Handoff (NSUserActivityTypeBrowsingWeb + com.ticktick.handoff.view) | Handoff 接力 | 静态 | ❌ Missing | P2 | 缺失：Handoff 接力。 | 系统集成 | M | High | — | Continuity across devices. | — |
| AUT-18 | URL schemes: ticktick://, dida://, com.TickTick.task | URL Scheme | 静态 | ❌ Missing | P1 | 缺失：URL Scheme（veyra://）。 | URL Scheme | M | High | — | Deep links into tasks/lists. | — |
| AUT-19 | Widgets: task list | 任务小组件 | 静态 | ❌ Missing | P1 | 缺失：任务列表小组件。 | WidgetKit | L | High | — | WidgetKit. | — |
| AUT-20 | Widgets: calendar week/grid | 日历小组件 | 静态 | ❌ Missing | P1 | 缺失：日历周 / 月小组件。 | WidgetKit | L | High | — | WidgetKit. | — |
| AUT-21 | Widgets: habit / matrix / countdown / AI assistant | 其他小组件 | 静态 | ❌ Missing | P2 | 缺失：习惯 / 四象限 / 倒数日小组件。 | WidgetKit | M | High | — | WidgetKit. | — |
| AUT-22 | AppleScript commands | AppleScript 命令 | 静态 | ❌ Missing | P1 | 缺失：AppleScript 命令。 | AppleScript | M | High | — | Scriptable read/add/toggle. | — |
| AUT-23 | Services menu: Add to TickTick | 服务菜单：添加到 TickTick | 静态 | ❌ Missing | P1 | 缺失：系统服务菜单“添加到 Veyra”。 | 系统集成 | S | High | — | Text selection → task. | — |

## Integration · 集成（18 项：✅0 / 🟡0 / ❌4 / ✂️14；公开源 0）

| ID | 功能（EN） | 中文 | 来源 | 状态 | 优先级 | Gap（缺什么 / 已有什么） | 依赖 | 工作量 | 置信度 | 备注 | UI/UX 提示（研究） | 数据模型提示（研究） |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| INT-01 | Local calendar (macOS Calendar) display | 本地日历显示 | 静态 | ❌ Missing | P1 | 缺失：本地日历（macOS Calendar）只读显示。 | 系统权限 | L | High | — | Read-only or two-way local calendar. | — |
| INT-02 | Add CalDAV account | 添加 CalDAV 账号 | 静态 | ✂️ Cut | Cut | 不做：CalDAV 账号绑定属云端能力。 | — | - | High | — | Server/username/password. | — |
| INT-03 | Add iCloud account | 添加 iCloud 账号 | 静态 | ✂️ Cut | Cut | 不做：iCloud 账号绑定属云端能力。 | — | - | High | — | App-specific password. | — |
| INT-04 | Add Exchange account | 添加 Exchange 账号 | 静态 | ✂️ Cut | Cut | 不做：Exchange 账号绑定属云端能力。 | — | - | High | — | EWS/Exchange. | — |
| INT-05 | Google Calendar two-way sync | Google 日历双向同步 | 静态 | ✂️ Cut | Cut | 不做：Google Calendar 双向同步属云端能力。 | — | - | High | — | Premium; list-level connection. | — |
| INT-06 | Outlook calendar | Outlook 日历 | 静态 | ✂️ Cut | Cut | 不做：Outlook 日历同步属云端能力。 | — | - | High | — | Subscription. | — |
| INT-07 | WeCom / DingTalk / Feishu calendar subscription | 企业微信/钉钉/飞书日历订阅 | 静态 | ✂️ Cut | Cut | 不做：企业微信 / 钉钉 / 飞书日历订阅属云端能力。 | — | - | High | — | CalDAV-based regional calendars. | — |
| INT-08 | Subscribe calendar by URL (.ics) | 通过 URL 订阅日历 | 静态 | ✂️ Cut | Cut | 不做：通过 URL 订阅日历属网络能力。 | — | - | High | — | Public ICS subscription. | — |
| INT-09 | Subscribe to TickTick calendar from other apps | 在其他应用中订阅 TickTick 日历 | 静态 | ✂️ Cut | Cut | 不做：向其他应用提供日历订阅属网络能力。 | — | - | High | — | Secret ICS URL. | — |
| INT-10 | Manage calendar subscriptions | 管理日历订阅 | 静态 | ✂️ Cut | Cut | 不做：管理日历订阅属云端能力。 | — | - | High | — | List, resubscribe, unsubscribe. | — |
| INT-11 | Calendar authorization expiry handling | 日历授权过期处理 | 静态 | ✂️ Cut | Cut | 不做：日历授权过期处理属云端集成。 | — | - | High | — | Re-auth prompts. | — |
| INT-12 | Notion two-way sync | Notion 双向同步 | 静态 | ✂️ Cut | Cut | 不做：Notion 双向同步属第三方云集成。 | — | - | High | — | Premium; database mapping. | — |
| INT-13 | MCP servers / CLI | MCP 服务器/命令行 | 静态 | ✂️ Cut | Cut | 不做：MCP / CLI 属云端智能集成。 | — | - | High | — | Local automation surface (potentially usable). | — |
| INT-14 | Email to task | 邮件创建任务 | 静态 | ✂️ Cut | Cut | 不做：邮件转任务属云端集成。 | — | - | High | — | Premium: secret email address. | — |
| INT-15 | Safari web clipper extension | Safari 网页剪藏扩展 | 静态 | ✂️ Cut | Cut | 不做：Safari 网页剪藏属云集成。 | — | - | High | — | Save page as task. | — |
| INT-16 | Services menu integration | 系统服务菜单 | 静态 | ❌ Missing | P1 | 缺失：系统服务菜单集成。 | 系统集成 | S | High | — | Select text → Services → Add to TickTick. | — |
| INT-17 | AppleScript support | AppleScript 脚本支持 | 静态 | ❌ Missing | P1 | 缺失：AppleScript 支持。 | AppleScript | M | High | — | Full scripting suite. | — |
| INT-18 | Spotlight indexing | Spotlight 索引 | 静态 | ❌ Missing | P1 | 缺失：Spotlight 索引。 | 系统集成 | M | High | — | Tasks searchable in Spotlight. | — |

## Data · 数据模型（17 项：✅3 / 🟡2 / ❌11 / ✂️1；公开源 2）

| ID | 功能（EN） | 中文 | 来源 | 状态 | 优先级 | Gap（缺什么 / 已有什么） | 依赖 | 工作量 | 置信度 | 备注 | UI/UX 提示（研究） | 数据模型提示（研究） |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| DAT-01 | Task record fields (51 columns) | 任务表字段（51 列） | 静态 | 🟡 Partial | P0 | 部分实现：TaskItem 约 20 字段；缺状态 / 进度 / 颜色 / 时长等字段。 | 数据模型 | L | High | — | Rich task entity; sync columns can be dropped locally. | ZTTTASK |
| DAT-02 | Checklist item entity | 检查事项实体 | 静态 | ✅ Done | P0 | 已实现：ChecklistItem 独立实体。 | — | S | High | — | Separate from task rows. | ZTTCHECKLISTITEM |
| DAT-03 | Project (list) entity | 清单实体 | 静态 | ✅ Done | P0 | 已实现：ProjectItem。 | — | S | High | — | List configuration. | ZTTPROJECT |
| DAT-04 | Project group (folder) entity | 文件夹实体 | 静态 | ❌ Missing | P0 | 缺失：文件夹实体（ProjectGroup）。 | 数据模型 | L | High | — | Folder entity. | ZTTPROJECTGROUP |
| DAT-05 | Tag entity | 标签实体 | 静态 | ✅ Done | P0 | 已实现：TagItem。 | — | S | High | — | One-level tag hierarchy. | ZTTTAG |
| DAT-06 | Filter (smart list) entity | 过滤器实体 | 静态 | ❌ Missing | P0 | 缺失：过滤器（智能清单）实体。 | 数据模型 | L | High | — | Rule is serialized JSON. | ZTTFILTER |
| DAT-07 | Column/section entity | 分组/看板列实体 | 静态 | ❌ Missing | P0 | 缺失：分组 / 看板列实体。 | 数据模型 | L | High | — | Sections and kanban columns. | ZTTCOLUMN |
| DAT-08 | Habit entities | 习惯实体 | 静态 | ❌ Missing | P1 | 缺失：习惯实体。 | 数据模型 | L | High | — | Check-in/record/cycle tables. | ZTTHABIT* |
| DAT-09 | Focus/pomo entities | 专注实体 | 静态 | ❌ Missing | P1 | 缺失：专注 / 番茄实体。 | 数据模型 | L | High | — | Focus records + settings. | ZTTPOMOD |
| DAT-10 | Calendar subscription entities | 日历订阅实体 | 静态 | ✂️ Cut | Cut | 不做：日历订阅实体属云端能力。 | — | - | High | — | Read-only external events. | ZTTCALSUBSCRIPTION* |
| DAT-11 | Repeat instance entity | 重复实例实体 | 静态 | ❌ Missing | P1 | 缺失：重复实例实体（物化存储）。 | 数据模型 | XL | High | — | Materialized occurrences. | ZTTREPEATINSTANCE |
| DAT-12 | Sort order tables per dimension | 多维度排序表 | 静态 | ❌ Missing | P1 | 缺失：多维度排序表。 | 数据模型 | M | High | — | Separate order per sort mode. | ZTT*SORTORDER |
| DAT-13 | User settings entity | 用户设置实体 | 静态 | ❌ Missing | P0 | 缺失：用户设置实体（部分设置目前散落在 UserDefaults）。 | 数据模型 | M | High | — | Local preferences persisted in DB. | ZTTUSERSETTINGS |
| DAT-14 | SQLite/GRDB storage | GRDB 本地数据库 | 静态 | 🟡 Partial | P0 | 部分实现：SwiftData 本地存储；缺显式 schema 迁移与 GRDB 备选路径。 | 数据模型 | L | High | — | Local store, no cloud dependency. | — |
| DAT-15 | Soft delete / trash model | 软删除/垃圾桶模型 | 静态 | ❌ Missing | P0 | 缺失：软删除 / 垃圾桶模型。 | 数据模型 | M | High | — | Deletion status flag + trash view. | ZTTTASK.ZDELETIONSTATUS |
| DAT-16 | Full local data backup (feature ID; same scope as REQ-DAT-004). | 数据备份 | 公开源 | ❌ Missing | P1 | 公开源补充：完整数据备份（与 REQ-DAT-004 的 JSON 备份同源，需独立功能 ID）。 | 数据模型 | M | High (public-source) | — | Full local data backup (feature ID; same scope as REQ-DAT-004). | — |
| DAT-17 | Restore from a backup file. | 从备份恢复 | 公开源 | ❌ Missing | P1 | 公开源补充：从备份文件恢复（与 REQ-DAT-004 同源，需独立功能 ID）。 | 数据模型 | M | High (public-source) | — | Restore from a backup file. | — |

## Settings · 设置（43 项：✅4 / 🟡2 / ❌34 / ✂️3；公开源 0）

| ID | 功能（EN） | 中文 | 来源 | 状态 | 优先级 | Gap（缺什么 / 已有什么） | 依赖 | 工作量 | 置信度 | 备注 | UI/UX 提示（研究） | 数据模型提示（研究） |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| SET-01 | Settings window with tabs | 设置窗口（分页） | 静态 | 🟡 Partial | P0 | 部分实现：设置窗口为单页；缺分页标签（外观 / 通知 / 快捷键 / 数据 / 关于）。 | UI | M | High | — | Toolbar tabs: Account, General, Appearance, Display, Notifications, Shortcuts, Integrations, Premium, About. | — |
| SET-02 | Account tab | 账号设置 | 静态 | ✂️ Cut | Cut | 不做：账号设置属云端能力。 | — | - | High | — | Sign-in state, profile, subscription. | — |
| SET-03 | Appearance tab (theme) | 外观设置 | 静态 | ✅ Done | P0 | 已实现：外观（系统 / 浅色 / 深色）。 | — | S | High | — | Theme selection, light/dark. | — |
| SET-04 | Display tab | 显示设置 | 静态 | ❌ Missing | P1 | 缺失：显示设置页（字体大小 / 时间格式 / 周起始日）。 | UI | M | High | — | Font size, sidebar, list display defaults. | — |
| SET-05 | Notifications tab | 通知设置 | 静态 | 🟡 Partial | P0 | 部分实现：只有通知权限按钮；缺提醒样式 / 声音 / 默认提醒设置。 | UI | M | High | — | Notification style, email notifications, per-list defaults. | — |
| SET-06 | Shortcuts / hotkeys tab | 快捷键设置 | 静态 | ❌ Missing | P1 | 缺失：快捷键设置页。 | UI | M | High | — | List of actions with editable key equivalents. | — |
| SET-07 | Integrations & Import tab | 关联与导入 | 静态 | ❌ Missing | P1 | 缺失：关联与导入页。 | UI | M | High | — | Calendar accounts, Notion, import. | — |
| SET-08 | Premium tab | 会员设置 | 静态 | ✂️ Cut | Cut | 不做：会员设置属商业化能力。 | — | - | High | — | Plan, upgrade, manage subscription. | — |
| SET-09 | About tab | 关于 | 静态 | ❌ Missing | P1 | 缺失：关于页（版本 / 许可 / 更新）。 | UI | S | High | — | Version, links, copyright. | — |
| SET-10 | Features tab (enable/disable modules) | 功能开关 | 静态 | ❌ Missing | P1 | 缺失：功能开关（启用 / 禁用模块）。 | UI | M | High | ⚠️ 已解决：习惯/专注/倒数日/四象限/便签可禁用 | Turn modules (Calendar, Habit, Pomo, Countdown, Matrix, Sticky) on/off. | — |
| SET-11 | Date & Time preferences | 日期与时间设置 | 静态 | ❌ Missing | P1 | 缺失：日期与时间偏好。 | UI | M | High | — | Time format, start week, default date mode. | — |
| SET-12 | Auto dark mode | 自动夜间模式 | 静态 | ✅ Done | P0 | 已实现：自动深色模式（跟随系统）。 | — | S | High | — | Light/dark/auto schedule. | — |
| SET-13 | App icon picker | 应用图标 | 静态 | ❌ Missing | P2 | 缺失：应用图标选择。 | UI | M | High | — | Premium alternate icons. | — |
| SET-14 | Custom theme editor | 自定义主题 | 静态 | ❌ Missing | P2 | 缺失：自定义主题编辑器。 | UI | L | High | — | Background image + tint. | — |
| SET-15 | Theme color | 主题色 | 静态 | ❌ Missing | P2 | 缺失：主题色选择。 | UI | S | High | — | Accent color choice. | — |
| SET-16 | Interface style (flat / classic / modern) | 界面风格 | 静态 | ❌ Missing | P2 | 缺失：界面风格（扁平 / 经典 / 现代）。 | UI | L | High | — | App-wide visual style. | — |
| SET-17 | Language | 语言 | 静态 | ✅ Done | P0 | 已实现：语言（系统 / 英文 / 简体中文）。 | — | S | High | — | Follow system or explicit; restart required. | — |
| SET-18 | Font size | 字体大小 | 静态 | ❌ Missing | P1 | 缺失：字体大小。 | UI | S | High | — | App-wide text scaling. | — |
| SET-19 | Time zone settings | 时区设置 | 静态 | ❌ Missing | P1 | 缺失：时区设置。 | UI | M | High | — | Primary + additional time zones. | — |
| SET-20 | Start week on | 每周开始于 | 静态 | ❌ Missing | P0 | 缺失：每周起始日。 | UI | S | High | — | Calendar/list week start. | — |
| SET-21 | Time format | 时间格式 | 静态 | ❌ Missing | P1 | 缺失：时间格式（12 / 24 小时）。 | UI | S | High | — | 12/24h. | — |
| SET-22 | Show quick add bar | 显示快速添加条 | 静态 | ❌ Missing | P1 | 缺失：显示快速添加条开关。 | UI | S | High | — | List input row visibility. | — |
| SET-23 | Show input box | 显示添加输入框 | 静态 | ❌ Missing | P1 | 缺失：显示输入框开关。 | UI | S | High | — | Quick-add box visibility. | — |
| SET-24 | Input box setting | 输入框设置 | 静态 | ❌ Missing | P1 | 缺失：输入框设置。 | UI | S | High | — | Configure quick-add box behavior. | — |
| SET-25 | Quick Add global shortcut | 全局快速添加 | 静态 | ❌ Missing | P1 | 缺失：全局快速添加快捷键。 | 系统权限 | M | High | — | System-wide hotkey for capture. | — |
| SET-26 | Shortcut conflict detection | 快捷键冲突检测 | 静态 | ❌ Missing | P1 | 缺失：快捷键冲突检测。 | UI | M | High | — | Rejects duplicate bindings. | — |
| SET-27 | Shortcut change flow | 修改快捷键 | 静态 | ❌ Missing | P1 | 缺失：修改快捷键流程。 | UI | S | High | — | Record new key combo. | — |
| SET-28 | Global vs in-app shortcuts | 全局/应用内快捷键 | 静态 | ❌ Missing | P1 | 缺失：全局 / 应用内快捷键区分。 | UI | S | High | — | Two shortcut scopes. | — |
| SET-29 | Keyboard shortcuts list | 快捷键列表 | 静态 | ❌ Missing | P1 | 缺失：快捷键列表。 | UI | M | High | — | Grouped by section with search. | — |
| SET-30 | Siri shortcuts management | Siri 快捷指令 | 静态 | ❌ Missing | P2 | 缺失：Siri 快捷指令管理。 | AppIntents | S | High | — | Add/remove Siri phrases. | — |
| SET-31 | Collaboration notification defaults | 协作通知默认设置 | 静态 | ✂️ Cut | Cut | 不做：协作通知默认设置属协作能力。 | — | - | High | — | Which shared-list events notify. | — |
| SET-32 | Sticky preferences | 便签设置 | 静态 | ❌ Missing | P2 | 缺失：便签偏好设置。 | 便签模块 | S | High | — | Default style/size/arrangement. | — |
| SET-33 | Pomo preferences | 番茄设置 | 静态 | ❌ Missing | P1 | 缺失：番茄偏好设置。 | 专注模块 | M | High | — | Durations, sounds, auto-cycle. | — |
| SET-34 | Habit settings | 习惯设置 | 静态 | ❌ Missing | P1 | 缺失：习惯设置。 | 习惯模块 | M | High | — | Habit log, reminders, defaults. | — |
| SET-35 | Calendar preferences | 日历设置 | 静态 | ❌ Missing | P1 | 缺失：日历偏好设置。 | 日历模块 | M | High | — | Views, item style, time zones. | — |
| SET-36 | Reset to default settings | 恢复默认设置 | 静态 | ❌ Missing | P1 | 缺失：恢复默认设置。 | UI | S | High | — | Global reset with confirmation. | — |
| SET-37 | Feature disabled guard | 功能未启用提示 | 静态 | ❌ Missing | P2 | 缺失：功能未启用时的提示与引导。 | UI | S | High | — | Deep-links to the right setting. | — |
| SET-38 | Software update | 软件更新 | 静态 | ❌ Missing | P2 | 缺失：软件更新检查。 | 系统集成 | M | High | — | Sparkle-based updater. | — |
| SET-39 | Release notes | 版本说明 | 静态 | ❌ Missing | P2 | 缺失：版本说明。 | UI | S | High | — | In-app release notes. | — |
| SET-40 | Send crash report / log file | 发送崩溃报告/日志 | 静态 | ❌ Missing | P2 | 缺失：崩溃报告 / 日志导出。 | 系统集成 | M | High | — | Diagnostics export. | — |
| SET-41 | Sidebar count display | 侧边栏数量显示 | 静态 | ✅ Done | P1 | 已实现：侧边栏数量显示。 | — | S | Medium | — | Show/hide counts. | — |
| SET-42 | Show or hide list colors in task list | 任务列表显示清单颜色 | 静态 | ❌ Missing | P1 | 缺失：任务列表显示清单颜色开关。 | UI | S | Medium | — | Color toggle. | — |
| SET-43 | Click folder name behavior | 点击文件夹行为 | 静态 | ❌ Missing | P2 | 缺失：点击文件夹名称的行为设置。 | UI | S | Low | — | Preference for folder click target. | — |

## Account · 账号（20 项：✅0 / 🟡0 / ❌0 / ✂️20；公开源 0）

| ID | 功能（EN） | 中文 | 来源 | 状态 | 优先级 | Gap（缺什么 / 已有什么） | 依赖 | 工作量 | 置信度 | 备注 | UI/UX 提示（研究） | 数据模型提示（研究） |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| ACC-01 | Sign in with email | 邮箱登录 | 静态 | ✂️ Cut | Cut | 不做：邮箱登录属账号能力。 | — | - | High | — | Cut: cloud account. | — |
| ACC-02 | Sign in with Apple | Apple 登录 | 静态 | ✂️ Cut | Cut | 不做：Apple 登录属账号能力。 | — | - | High | — | Cut: OAuth. | — |
| ACC-03 | Sign in with Google | Google 登录 | 静态 | ✂️ Cut | Cut | 不做：Google 登录属账号能力。 | — | - | High | — | Cut: OAuth. | — |
| ACC-04 | Sign in with WeChat | 微信登录 | 静态 | ✂️ Cut | Cut | 不做：微信登录属账号能力。 | — | - | High | — | Cut: OAuth. | — |
| ACC-05 | Sign up | 注册 | 静态 | ✂️ Cut | Cut | 不做：注册属账号能力。 | — | - | High | — | Cut. | — |
| ACC-06 | Sign out | 退出登录 | 静态 | ✂️ Cut | Cut | 不做：退出登录属账号能力。 | — | - | High | — | Cut. | — |
| ACC-07 | Forgot password | 忘记密码 | 静态 | ✂️ Cut | Cut | 不做：忘记密码属账号能力。 | — | - | High | — | Cut. | — |
| ACC-08 | Change password | 修改密码 | 静态 | ✂️ Cut | Cut | 不做：修改密码属账号能力。 | — | - | High | — | Cut. | — |
| ACC-09 | Delete account | 删除账号 | 静态 | ✂️ Cut | Cut | 不做：删除账号属账号能力。 | — | - | High | — | Cut. | — |
| ACC-10 | Two-step verification | 两步验证 | 静态 | ✂️ Cut | Cut | 不做：两步验证属账号能力。 | — | - | High | — | Cut. | — |
| ACC-11 | Phone/Email verification | 手机/邮箱验证 | 静态 | ✂️ Cut | Cut | 不做：手机 / 邮箱验证属账号能力。 | — | - | High | — | Cut. | — |
| ACC-12 | Premium subscription | 高级会员订阅 | 静态 | ✂️ Cut | Cut | 不做：会员订阅属商业化能力。 | — | - | High | — | Cut: payment. | — |
| ACC-13 | Pricing / plans | 价格方案 | 静态 | ✂️ Cut | Cut | 不做：价格方案属商业化能力。 | — | - | High | — | Cut. | — |
| ACC-14 | Payment methods (Alipay/WeChat/PayPal/Stripe) | 支付方式 | 静态 | ✂️ Cut | Cut | 不做：支付方式属商业化能力。 | — | - | High | — | Cut. | — |
| ACC-15 | Manage / cancel subscription | 管理/取消订阅 | 静态 | ✂️ Cut | Cut | 不做：订阅管理属商业化能力。 | — | - | High | — | Cut. | — |
| ACC-16 | Restore purchases | 恢复购买 | 静态 | ✂️ Cut | Cut | 不做：恢复购买属商业化能力。 | — | - | High | — | Cut. | — |
| ACC-17 | Order history & invoices | 历史订单与发票 | 静态 | ✂️ Cut | Cut | 不做：订单与发票属商业化能力。 | — | - | High | — | Cut. | — |
| ACC-18 | Trial / grace period | 试用/宽限期 | 静态 | ✂️ Cut | Cut | 不做：试用 / 宽限期属商业化能力。 | — | - | High | — | Cut. | — |
| ACC-19 | Subscription status | 订阅状态 | 静态 | ✂️ Cut | Cut | 不做：订阅状态属商业化能力。 | — | - | High | — | Cut. | — |
| ACC-20 | Team plans | 团队版 | 静态 | ✂️ Cut | Cut | 不做：团队版属商业化能力。 | — | - | High | — | Cut: collaboration. | — |

## Collab · 协作（15 项：✅0 / 🟡0 / ❌0 / ✂️15；公开源 0）

| ID | 功能（EN） | 中文 | 来源 | 状态 | 优先级 | Gap（缺什么 / 已有什么） | 依赖 | 工作量 | 置信度 | 备注 | UI/UX 提示（研究） | 数据模型提示（研究） |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| CLB-01 | Share list by email | 邮件共享清单 | 静态 | ✂️ Cut | Cut | 不做：邮件共享清单属协作能力。 | — | - | High | — | Cut. | — |
| CLB-02 | Share list by link | 链接共享清单 | 静态 | ✂️ Cut | Cut | 不做：链接共享清单属协作能力。 | — | - | High | — | Cut. | — |
| CLB-03 | Member roles & permissions | 成员权限 | 静态 | ✂️ Cut | Cut | 不做：成员权限属协作能力。 | — | - | High | — | Cut. | — |
| CLB-04 | Assign task to member | 指派任务 | 静态 | ✂️ Cut | Cut | 不做：指派任务属协作能力。 | — | - | High | — | Cut (but local 'assignee' field could exist). | ZTTTASK.ZASSIGNEE |
| CLB-05 | Task comments in shared list | 共享清单评论 | 静态 | ✂️ Cut | Cut | 不做：共享清单评论属协作能力。 | — | - | High | — | Cut. | — |
| CLB-06 | Mentions (@) | 提及 | 静态 | ✂️ Cut | Cut | 不做：@提及属协作能力。 | — | - | High | — | Cut. | — |
| CLB-07 | Activity feed / notifications | 共享清单动态 | 静态 | ✂️ Cut | Cut | 不做：共享清单动态属协作能力。 | — | - | High | — | Cut. | — |
| CLB-08 | Auto-accept invites | 自动接受邀请 | 静态 | ✂️ Cut | Cut | 不做：自动接受邀请属协作能力。 | — | - | Medium | — | Cut. | — |
| CLB-09 | Transfer ownership | 转移所有权 | 静态 | ✂️ Cut | Cut | 不做：转移所有权属协作能力。 | — | - | High | — | Cut. | — |
| CLB-10 | Exit shared list | 退出共享清单 | 静态 | ✂️ Cut | Cut | 不做：退出共享清单属协作能力。 | — | - | High | — | Cut. | — |
| CLB-11 | Shared agenda (calendar) | 共享日程 | 静态 | ✂️ Cut | Cut | 不做：共享日程属协作能力。 | — | - | High | — | Cut: shared agenda with attendees. | — |
| CLB-12 | Team management | 团队管理 | 静态 | ✂️ Cut | Cut | 不做：团队管理属协作能力。 | — | - | High | — | Cut. | — |
| CLB-13 | Shared list notification defaults | 共享清单通知默认值 | 静态 | ✂️ Cut | Cut | 不做：共享清单通知默认值属协作能力。 | — | - | High | — | Cut. | — |
| CLB-14 | Permission request / approval | 权限申请 | 静态 | ✂️ Cut | Cut | 不做：权限申请 / 审批属协作能力。 | — | - | High | — | Cut. | — |
| CLB-15 | Shared list limits (free vs premium) | 共享人数上限 | 静态 | ✂️ Cut | Cut | 不做：共享人数上限属商业化能力。 | — | - | High | — | Cut. | — |

## AI · AI（15 项：✅0 / 🟡0 / ❌0 / ✂️15；公开源 0）

| ID | 功能（EN） | 中文 | 来源 | 状态 | 优先级 | Gap（缺什么 / 已有什么） | 依赖 | 工作量 | 置信度 | 备注 | UI/UX 提示（研究） | 数据模型提示（研究） |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| AI-01 | AI Assistant chat | AI 助手对话 | 静态 | ✂️ Cut | Cut | 不做：AI 助手对话属云端智能。 | — | - | High | — | Cut: server-side LLM. | — |
| AI-02 | AI task breakdown into subtasks | AI 拆解子任务 | 静态 | ✂️ Cut | Cut | 不做：AI 拆解子任务属云端智能。 | — | - | High | — | Cut. | — |
| AI-03 | AI suggested tasks | AI 推荐任务 | 静态 | ✂️ Cut | Cut | 不做：AI 推荐任务属云端智能。 | — | - | High | — | Cut. | — |
| AI-04 | AI completion suggestion | AI 完成建议 | 静态 | ✂️ Cut | Cut | 不做：AI 完成建议属云端智能。 | — | - | High | — | Cut. | — |
| AI-05 | AI daily plan / plan my day | AI 规划今天 | 静态 | ✂️ Cut | Cut | 不做：AI 规划今天属云端智能。 | — | - | High | — | Cut. | — |
| AI-06 | AI summarize today | AI 总结今天 | 静态 | ✂️ Cut | Cut | 不做：AI 总结今天属云端智能。 | — | - | High | — | Cut. | — |
| AI-07 | AI habit analysis | AI 习惯分析 | 静态 | ✂️ Cut | Cut | 不做：AI 习惯分析属云端智能。 | — | - | High | — | Cut. | — |
| AI-08 | AI focus insights | AI 专注洞察 | 静态 | ✂️ Cut | Cut | 不做：AI 专注洞察属云端智能。 | — | - | High | — | Cut. | — |
| AI-09 | AI chat history & pin | AI 会话历史 | 静态 | ✂️ Cut | Cut | 不做：AI 会话历史属云端智能。 | — | - | High | — | Cut. | — |
| AI-10 | AI usage limit | AI 用量限制 | 静态 | ✂️ Cut | Cut | 不做：AI 用量限制属商业化能力。 | — | - | High | — | Cut. | — |
| AI-11 | AI feedback / rating | AI 反馈 | 静态 | ✂️ Cut | Cut | 不做：AI 反馈属云端智能。 | — | - | High | — | Cut. | — |
| AI-12 | AI privacy consent | AI 隐私同意 | 静态 | ✂️ Cut | Cut | 不做：AI 隐私同意属云端智能。 | — | - | High | — | Cut. | — |
| AI-13 | AI approval for destructive actions | AI 破坏性操作确认 | 静态 | ✂️ Cut | Cut | 不做：AI 破坏性操作确认属云端智能。 | — | - | High | — | Cut: human-in-the-loop. | — |
| AI-14 | AI usage data sharing toggle | 改进 AI 数据开关 | 静态 | ✂️ Cut | Cut | 不做：AI 数据共享开关属云端智能。 | — | - | High | — | Cut. | — |
| AI-15 | AI assistant widget | AI 助手小组件 | 静态 | ✂️ Cut | Cut | 不做：AI 助手小组件属云端智能。 | — | - | High | — | Cut. | — |
