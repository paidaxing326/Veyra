# TickTick macOS 8.2.50 — Static Feature Inventory

> **Purpose.** Exhaustive, evidence-first inventory of the *local-first* feature surface of TickTick for macOS 8.2.50 (build 926), derived **only** from the installed app bundle. This is the input to the Veyra V1.0 parity plan (see `docs/product/V1_PRINCIPLE.md`).
>
> **Clean-room rule.** This document records behaviour, structure and short UI labels as evidence. It does **not** copy code, icons, images, fonts, or long help text. Veyra must re-implement and re-design, not clone assets.

**Target:** `/Applications/TickTick.app` · Bundle ID `com.TickTick.task.mac` · Universal (x86_64 + arm64) · Native Swift + Objective-C (AppKit) · 132 MB · Hardened Runtime + App Sandbox · Not encrypted.

---

## 1. Method and evidence levels

### 1.1 Sources mined

| # | Source | What it yields | Volume |
|---|---|---|---|
| 1 | `Resources/en.lproj/Localizable.strings` + `zh-Hans.lproj/Localizable.strings` (UTF-16) | UI labels, settings, menus, errors, empty states, onboarding, shortcuts | 3,598 keys each |
| 2 | `Intents.strings`, `AppShortcuts.strings`, `InfoPlist.strings`, `ServicesMenu.strings` | Siri/Shortcuts phrases, permission copy | ~200 keys |
| 3 | 433 `.nib` files (compiled NIBArchive) | Screen/view-controller inventory, class names, hierarchy | 433 documents |
| 4 | `Contents/MacOS/TickTick` + 36 frameworks (`nm`, `strings`) | ObjC/Swift class names → feature modules | 1,597 `TT*` classes in main binary |
| 5 | `Metadata.appintents/extract.actionsdata` | AppIntents actions, parameters, entities, enums, phrase templates | 6 actions, 9 entities, 10 enums |
| 6 | `Info.plist`, entitlements, `*.sdef`, widget/Safari/Intents plug-ins | URL schemes, services, scripting, permissions, extension points | — |
| 7 | `TTGRDBPod` binary strings | Local SQLite schema (62 tables) → data-model hints | 62 tables |
| 8 | `MainMenu.nib` string table | Menu titles and menu structure | 7 menus |

### 1.2 Evidence levels

| Level | Meaning | Example |
|---|---|---|
| `confirmed-ui-label` | A short label exists verbatim in `en.lproj` / `zh-Hans.lproj`. | `Snooze 30m` → `暂缓30分钟` |
| `confirmed-nib` | A compiled nib with a feature-revealing class name exists. | `TTEisenhowerMatrixViewController.nib` |
| `confirmed-class` | A class/protocol name exists in the main binary or a framework. | `TTHabitCheckInPopViewController` |
| `confirmed-plist` | A property list, entitlement, sdef, or appintents record declares it. | `CFBundleURLSchemes: ticktick` |
| `inferred` | Behaviour reconstructed from labels + classes + schema; not directly observed. | "countdown can be shown in matrix" |

### 1.3 Confidence

- **High** — 510 rows: label + nib/class/schema agree.
- **Medium** — 80 rows: single strong signal or behaviour implied by a settings description.
- **Low** — 6 rows: name suggests the feature; needs UI verification.

### 1.4 Tooling limits

- The binary is stripped of ObjC class symbols in `nm -gU`; class names were recovered from `strings` and from nib `IBClassName` entries.
- `MainMenu.nib` is a compiled NIBArchive; `ibtool` refuses it, so **key equivalents could not be decoded statically**. Menu *titles* were recovered; shortcuts are listed only where a localization key states them.
- No runtime attach (LLDB/Frida) is possible: Hardened Runtime + no `get-task-allow`. Everything here is static.
- UI must be re-verified manually for flows that are not expressed in strings (drag targets, exact hover behaviour, animation).

---

## 2. Domain taxonomy

| Domain | Rows | 中文 | Covers |
|---|---:|---|---|
| `Shell` | 22 | 外壳与导航 | 应用外壳、窗口、导航、菜单栏、Dock、标签栏、分屏 |
| `Task` | 50 | 任务 | 任务本体：创建、编辑、状态、优先级、日期、移动、复制、转换、关联 |
| `Subtask` | 15 | 子任务 | 子任务与检查事项（checklist item） |
| `Recurrence` | 28 | 重复 | 重复规则、锚点、结束条件、非公历日历、跳过与拆分 |
| `Reminder` | 22 | 提醒 | 提醒、稍后提醒、通知渠道与权限 |
| `List` | 35 | 清单 | 清单、文件夹、分组/看板列、归档、权限 |
| `View` | 35 | 视图 | 列表/看板/时间线视图、分组、排序、显示选项 |
| `Tag` | 12 | 标签 | 标签、层级、合并、解析 |
| `Filter` | 18 | 过滤器 | 智能清单与过滤器规则引擎 |
| `Search` | 7 | 搜索 | 搜索与结果组织 |
| `Calendar` | 35 | 日历 | 年/月/周/日/3日/多周/日程视图与日历显示选项 |
| `Note` | 11 | 笔记 | 笔记、Markdown、沉浸写作 |
| `Habit` | 31 | 习惯 | 习惯、打卡、周期、统计 |
| `Focus` | 32 | 专注 | 番茄、正计时、倒计时、专注记录与统计 |
| `Countdown` | 20 | 倒数日 | 倒数日/纪念日/生日 |
| `Attachment` | 12 | 附件 | 附件、图片、音频、链接 |
| `Template` | 11 | 模板 | 任务/笔记模板 |
| `Matrix` | 12 | 四象限 | 艾森豪威尔四象限 |
| `Sticky` | 11 | 便签 | 桌面便签 |
| `Summary` | 8 | 摘要/回顾 | 摘要、每日/每周回顾、规划今天 |
| `Settings` | 43 | 设置 | 设置项与偏好 |
| `Account` | 20 | 账号 | 账号、登录、订阅、支付（Veyra 明确不做） |
| `Collab` | 15 | 协作 | 共享清单、成员、指派、评论、动态（Veyra 明确不做） |
| `AI` | 15 | AI | AI 助手与推荐（Veyra 明确不做） |
| `Integration` | 18 | 集成 | 日历订阅、Notion、Safari、AppleScript、MCP |
| `ImportExport` | 10 | 导入导出 | 导入、导出、打印 |
| `Automation` | 23 | 自动化 | AppIntents、Siri、Shortcuts、URL Scheme、Widget、服务菜单 |
| `Onboarding` | 10 | 引导 | 欢迎、引导、帮助、空状态 |
| `Data` | 15 | 数据模型 | 从本地 schema 反推的数据模型提示 |
| **Total** | **596** | | |

---

## 3. Exhaustive feature inventory

Columns: `ID · Domain · Feature (EN) · 中文标签 · Evidence · Confidence · UI/UX notes · Data model hints`.
Evidence abbreviations: `label:` localization key or string; `nib:` compiled nib; `class:` ObjC/Swift class; `plist:` Info.plist/entitlements/appintents; `schema:` GRDB table/column; `intent:` AppIntents; `widget:` WidgetKit extension; `sdef:` AppleScript definition.


### 3.1 Shell — 应用外壳、窗口、导航、菜单栏、Dock、标签栏、分屏

| ID | Feature (EN) | 中文标签 | Evidence | Conf. | UI/UX notes | Data model hints |
|---|---|---|---|---|---|---|
| `SHE-01` | Main window with three-pane layout (sidebar / list / detail) | 主窗口三栏布局（侧边栏/列表/详情） | nib:TTMainViewController,TTMainSplitView,TTDetailContainerViewController; label:Split View | High | Sidebar → list → detail; detail can be side-peek or popover; split view with Calendar supported. | NavigationState, WindowState |
| `SHE-02` | Mini window (floating quick-capture window) | 辅助窗体（Mini 窗口） | label:Mini window,Show/Hide Mini Window; class:TTAddTaskBarWindow,TTQuickAddPopover | High | Global hotkey opens a small always-available capture window; separate from main window. | — |
| `SHE-03` | Show/Hide main window | 显示/隐藏主窗口 | label:Show/Hide Main Window | High | Global shortcut toggles main window visibility. | — |
| `SHE-04` | Shortcut open/close window | 快捷开启/关闭弹窗 | label:Shortcut open/close window | High | Dedicated shortcut for the floating/quick window. | — |
| `SHE-05` | Show app icon in Dock | 在Dock中显示应用图标 | label:Show app icon in Dock; plist:NSServices/docktileplugin | High | App can run as menu-bar-only (no Dock icon). | — |
| `SHE-06` | Launch at login | 开机时启动 | label:Launch at Login | High | Standard login item toggle. | — |
| `SHE-07` | Minimize app when auto launching | 自动启动时最小化应用 | label:Minimize app when auto launching | Medium | Behavioral sub-option of launch-at-login. | — |
| `SHE-08` | Choose window type when launching | 启动时打开的窗口类型 | label:Choose window type when launching | Medium | Lets user pick main window vs mini window at launch. | — |
| `SHE-09` | Menu bar (status item) mode with task list, calendar and focus panels | 菜单栏模式：任务列表/日历/专注面板 | nib:TTMenuBarContainerViewController,TTMenuBarTaskListViewController,TTMenuBarCalendarViewController,TTMenuBarFocusViewController | High | Status-item popover with three tabs; quick task add from menu bar. | — |
| `SHE-10` | Dock tile badge / task count on Dock icon | Dock 图标任务数角标 | nib:TickTickDockTilePlugIn; label:Choose task to be counted in Dock | High | Badge counts a chosen smart list (e.g. Today). | — |
| `SHE-11` | Tab bar with module tabs (Tasks / Calendar / Focus / Habit / Countdown / Matrix) | 底部模块标签栏（任务/日历/专注/习惯/倒数日/四象限） | label:tab_bar_Pomodoro,tab_bar_Habit Tracker,tab_bar_countdown,enable_tabbar_%@; nib:TabBarViewController,TabBarView | Medium | Modules can be enabled/disabled in settings; tab bar is the primary module switch. | — |
| `SHE-12` | Sidebar with smart lists, lists, tags, filters | 侧边栏（智能清单/清单/标签/过滤器） | label:Show & add tags on the left sidebar,Show & add filters on the left sidebar,All Smart Lists & Tags; nib:TTProjectListView,TTProjectListContainerViewController | High | Sectioned sidebar; sections can be shown/hidden; drag to reorder. | — |
| `SHE-13` | Sidebar count badge | 侧边栏数量 | label:Sidebar Count | Medium | Show/hide per-list task counts in sidebar. | — |
| `SHE-14` | Clickable area of folders | 文件夹可点击区域 | label:Clickable Area of Folders | Low | Preference controlling whether clicking the folder row navigates or expands. | — |
| `SHE-15` | Split view: task list + calendar side by side | 任务与日历并列显示（分屏） | label:Task and Calendar in One View,Close Split View,split_view_guide,upgrade_for_split_view; class:TTSideBySideListContainerViewController | High | Right-click Task tab → Show with Calendar; drag tasks onto calendar grid/timeline to schedule. | — |
| `SHE-16` | Side-by-side list container (two lists at once) | 双列表并列容器 | nib:TTSideBySideListContainerViewController,TTSideBySideContainerSplitView | Medium | Two task lists visible simultaneously; position toggle. | — |
| `SHE-17` | Task detail layout: side peek vs pop-up | 任务详情样式：侧边栏/弹窗 | label:task_detail_layout,task_detail_layout_side_peek,task_detail_layout_popup,task_detail_layout_desc | High | When window is too narrow, detail falls back to the chosen style. | — |
| `SHE-18` | Command menu / command palette | 指令菜单（命令面板） | label:Open Command Menu,Type a command or search; nib:TTCommandPanelViewController | High | Keyboard-driven command palette for navigation and actions. | — |
| `SHE-19` | Quick Access (global action menu) | 快速前往 | label:Quick Access,Global Action | Medium | Jump to any smart list/module from a single menu. | — |
| `SHE-20` | Full-screen mode | 全屏模式 | label:Enter Full Screen,Full-Screen Mode; nib MainMenu | High | Standard macOS full-screen toggling. | — |
| `SHE-21` | Pin app / keep window on top | 置顶应用 | label:Pin/Cancel Pin App | Low | Keeps the app window above others. | — |
| `SHE-22` | Multiple windows / task detail in separate window | 任务详情独立窗口 | nib:TTTaskDetailWindowController,TTBasicEditWindowController,TTStickyWindowController | High | Task and note detail can open in a separate window. | — |

### 3.2 Task — 任务本体：创建、编辑、状态、优先级、日期、移动、复制、转换、关联

| ID | Feature (EN) | 中文标签 | Evidence | Conf. | UI/UX notes | Data model hints |
|---|---|---|---|---|---|---|
| `TSK-01` | Create task with title | 新建任务（标题） | label:Add Task,New Task,Create a task; class:TTNewTaskTextField | High | Enter creates task inline; Cmd+Enter adds task and keeps focus. | ZTTTASK.ZTITLE |
| `TSK-02` | Inline add-task bar at bottom/top of list | 列表内快速添加条 | label:Show quick add bar; nib:TTAddTaskBarViewController,TTTaskListInputView,TTTaskListInputMenuViewController | High | Persistent input row at list bottom; can be hidden. | — |
| `TSK-03` | Add task below / above current task | 在上方/下方添加任务 | label:Add task below,add_task_below | High | Contextual insert relative to selected row. | — |
| `TSK-04` | Edit task title inline | 行内编辑标题 | label:Edit Task,Edit Tasks; nib:TTTaskListCellTextField | High | Double-click or Enter on selected row. | ZTTTASK.ZTITLE |
| `TSK-05` | Task description / note body | 任务描述 | label:Description,Write some description of this task,Enter details for this task; nib:TTTaskDetailDescriptionCell | High | Multi-line rich text; supports Markdown rendering. | ZTTTASK.ZDEZCRIPTION |
| `TSK-06` | Task detail panel with sections (title, description, subtasks, tags, attachments, activity) | 任务详情面板（分区） | nib:TTTaskDetailViewController,TTTaskDetailContentCell,TTTaskDetailDescriptionCell,TTTaskDetailTagCollectionCell | High | Single scrollable detail with sticky header; bottom action bar. | — |
| `TSK-07` | Set due date | 设置截止日期 | label:Set due date for the task,Set Date; nib:TTDatePickerViewController,TTDueDatePickerSetDateView | High | Date picker with natural-language input; all-day toggle. | ZTTTASK.ZSTARTDATE/ZENDDATE/ZALLDAY |
| `TSK-08` | Set start date / end date (task duration) | 设置开始/结束时间（任务时间段） | label:Start Date,End Date,Task Duration; upgrade_item_task_duration | High | Premium: tasks with both start and end time span a duration on calendar. | ZTTTASK.ZSTARTDATE,ZENDDATE |
| `TSK-09` | All-day task | 全天任务 | label:All Day,All day | High | No time component; reminder defaults differ. | ZTTTASK.ZALLDAY |
| `TSK-10` | Set time | 设置时间 | label:Set Time; nib:TTDueDatePickerSetTimeView | High | Time picker + timezone selector when enabled. | — |
| `TSK-11` | Task priority (none/low/medium/high) | 任务优先级（无/低/中/高） | label:Priority,No Priority,Low Priority,Medium Priority,High Priority; menu:Set High/Medium/Low/No Priority | High | Color-coded flags; menu shortcuts for each level. | ZTTTASK.ZPRIORITY |
| `TSK-12` | Task progress percentage | 任务进度 | label:Progress; nib:TTTaskProgressIndicator | Medium | Shown for tasks with subtasks/checklist; derived or manual. | ZTTTASK.ZPROGRESS |
| `TSK-13` | Task status (normal / completed / won't do / abandoned) | 任务状态（正常/已完成/已放弃/已取消） | label:Won't Do,Completed & Won't Do,task_done,Abandoned; enum TTIntentTaskStatusAppEnum(all,completed,inProgress,uncompleted,wontDo) | High | Won't Do is a distinct terminal state, excluded from normal lists but shown in Completed view. | ZTTTASK.ZSTATUS |
| `TSK-14` | Complete task | 标记为已完成 | label:Complete Task,Complete all,Complete All; menu:Complete Task | High | Checkbox toggle; Cmd+Enter on selected; completes all subtasks by default. | ZTTTASK.ZSTATUS,ZCOMPLETIONDATE |
| `TSK-15` | Reopen completed task | 重新开始（取消完成） | label:Reopen,Undo | High | Clears completion date; for recurring tasks may regenerate instance. | ZTTTASK.ZSTATUS |
| `TSK-16` | Edit completed date | 修改完成时间 | label:Edit Completed Date | Medium | Manual override of completion timestamp. | ZTTTASK.ZCOMPLETIONDATE |
| `TSK-17` | Delete task (move to Trash) | 删除任务（移入垃圾桶） | label:Delete tasks,Delete Selected Task(s); menu:Delete | High | Soft delete; restorable from Trash. | ZTTTASK.ZDELETIONSTATUS |
| `TSK-18` | Delete forever | 永久删除 | label:Delete Forever,Clear Trash,Tasks will be permanently deleted | High | Confirmation dialog; irreversible. | — |
| `TSK-19` | Duplicate task | 复制任务 | label:Duplicate Task,copy_task,Duplicate; nib:TTTaskDuplicateRequest | High | Copies fields; optional include completed status of checklist/subtasks. | — |
| `TSK-20` | Duplicate multiple tasks / merge into one | 多任务复制/合并为一个任务 | label:These %d tasks will be converted to subtasks of new merged one,New merged task,Please confirm the duplicate range | High | Merge N tasks into one task with N subtasks; attachments/comments dropped. | — |
| `TSK-21` | Move task to another list | 移动任务到其他清单 | label:Move to,Move; nib:TTTaskProjectMoverViewController | High | Move dialog with list picker; keeps or resets dates per option. | ZTTTASK.ZPROJECTID |
| `TSK-22` | Batch edit multiple tasks | 批量编辑多个任务 | label:Batch Management,batch edit more,Edit Tasks; nib:TTMultiTaskDetailViewController | High | Multi-select then change list/date/priority/tags at once. | — |
| `TSK-23` | Batch add tasks from pasted text (one per line) | 批量添加任务（按行） | label:Batch Add Tasks,Add tasks to %@ from clipboard,Each row will be transformed as a separate task | High | Paste multi-line text → one task per row. | — |
| `TSK-24` | Batch add from clipboard: first row title, rest description | 从剪贴板添加（首行标题，其余描述） | label:Add tasks from clipboard to the selected list in %@. The first row will be transformed as task title and others as description | High | Alternative clipboard import mode. | — |
| `TSK-25` | Convert task to note | 任务转换为笔记 | label:Convert to Note,Converted to Note | High | Notes are a separate content type in the same list. | ZTTTASK.ZKIND |
| `TSK-26` | Convert note to task | 笔记转换为任务 | label:Convert to Task,Converted to Task; rule: Tasks with subtasks cannot be converted into notes | High | Guarded: tasks with subtasks cannot become notes. | ZTTTASK.ZKIND |
| `TSK-27` | Convert task to calendar event | 任务转换为日程 | label:Convert to Event | Medium | Creates event in a connected calendar. | — |
| `TSK-28` | Task type (task vs note) attribute | 任务类型（任务/笔记） | label:Task Type,The type of task added,Set Type; enum TTIntentTaskTypeAppEnum(task,note) | High | List can be task-type or note-type; type change affects new items only. | ZTTTASK.ZKIND,ZTASKTYPE |
| `TSK-29` | Pin task | 置顶任务 | label:Pin,Pin tasks,Pin by Default,Pinned | High | Pinned tasks sort above others; manual pin per list. | ZTTTASK.ZPINNEDDATE |
| `TSK-30` | Task ordering / manual drag reorder | 手动拖拽排序 | label:Drag to arrange tasks,Arrange tasks,Dragging is not supported by the current sorting | High | Manual order only when sort is manual; otherwise drag disabled. | ZTTTASK.ZSORTORDER |
| `TSK-31` | Task indent / hierarchy display | 任务层级缩进显示 | label:Show Task Hierarchy,Hide Task Hierarchy,task_level_max_limit_desc | High | Hierarchy capped at 5 levels; deeper subtasks are clamped to level 5. | ZTTTASK.ZPARENTID,ZCHILDIDS |
| `TSK-32` | Collapse/expand all subtasks | 展开/折叠全部子任务 | label:Expand/Collapse all subtasks,Expand All,Collapse All | High | Per-list and per-task collapse state. | ZTTTASK.ZCOLLAPSED |
| `TSK-33` | Open task in separate window | 在独立窗口打开任务 | nib:TTTaskDetailWindowController,TTBasicEditWindowController | High | Double-click title opens detail window; supports multiple windows. | — |
| `TSK-34` | Task link / deep link | 任务深链 | label:Copy Task Link,Task linked,Link URL | High | Copy internal link; opens task when pasted. | — |
| `TSK-35` | Link task as subtask of another task (link parent) | 关联为主任务的子任务 | label:Link Parent Task,task_level_max_limit_title | High | Creates parent/child relation without moving content; warns at level cap. | ZTTTASK.ZPARENTID |
| `TSK-36` | Associate/link related task or note | 关联任务/笔记 | label:Associated task/note,Linked task/note,Recently Linked,no_tasks_to_link; nib:TTLinkParentViewController | Medium | Two-way related-content link list. | — |
| `TSK-37` | Task activity / change history | 任务动态（修改历史） | label:Task Activities,No changes on the task activities yet; nib:TTTaskDetailActivitiesCell | High | Premium: per-task audit trail of field changes. | — |
| `TSK-38` | Task comments | 任务评论 | label:Comments,Write a comment,Edit Comment; nib:TTTaskDetailCommentCell,TTCommentEditViewController | High | Comment threads on tasks (also used in shared lists). | — |
| `TSK-39` | Mention people in comment (@) | 评论中@提及 | nib:TTMentionCandidatePopover,TTRecentContactViewController | Medium | Autocomplete recent collaborators. | — |
| `TSK-40` | Task location field | 任务地点 | label:Add location,Location | Low | Free-text address shown in detail. | — |
| `TSK-41` | Task color / list color | 任务颜色（清单色） | label:List Color,colored_by_list,colored_by_custom_color,Color By | High | Task blocks can be colored by list/tag/priority/custom. | — |
| `TSK-42` | Task notes (quick memo) field | 任务备注 | label:Note,Add a note,Notes | High | Lightweight note attached to task (distinct from description in some surfaces). | — |
| `TSK-43` | Mark task as Won't Do | 标记为已放弃 | label:Won't Do,notification_activity_task_wonnt_do | High | Distinct from delete; kept in Completed & Won't Do section. | ZTTTASK.ZSTATUS |
| `TSK-44` | Postpone task to today | 顺延至今天 | label:Postpone,Postpone to Today,All tasks in this list will be postponed to today | High | Bulk-reschedule overdue tasks to today. | — |
| `TSK-45` | Task checkbox in list and calendar | 列表/日历中的完成框 | label:Show Checkbox,calendar_view_task_checkbox,Task Checkbox | High | Optional quick-complete checkbox on rows and calendar items. | — |
| `TSK-46` | Show task time on row | 列表显示任务时间 | label:Show Task Time | High | Toggle time text under title. | — |
| `TSK-47` | Show task only (hide note bodies) | 仅显示任务 | label:Show Task Only | Medium | List display option hiding note content. | — |
| `TSK-48` | Task summary preview | 任务摘要预览 | label:Task Summary Preview,Insert Task Summary | Medium | AI-generated summary block inserted into description. | — |
| `TSK-49` | Quick-add syntax: #tag, @list, ^date, !priority | 快速添加语法：#标签、@清单、^日期、!优先级 | label:Smart Recognition,shortcuts_quick_add_desc,Type these shortcuts into the task field to quickly add details like date, label, and list,Date parsing is enabled, click text to cancel | High | Symbols typed in the title are parsed and stripped; parsed chips are shown inline and clickable to cancel. | ZTTTASK.ZSTRINGOFTAGS,ZREPEATRULE,ZPRIORITY |
| `TSK-50` | Natural-language date/time parsing on input | 自然语言日期识别 | label:Smart Date Parsing,settings_smart_parsing_summary,Date Recognition; class:TTNLPDateParser,TTNaturalLanguageExtractor,nlp_macOS.framework | High | Recognises 'tomorrow', 'next friday', '9am' etc.; toggleable. | ZTTTASK.ZSTARTDATE |

### 3.3 Subtask — 子任务与检查事项（checklist item）

| ID | Feature (EN) | 中文标签 | Evidence | Conf. | UI/UX notes | Data model hints |
|---|---|---|---|---|---|---|
| `SUB-01` | Add subtask | 添加子任务 | label:Add Subtask,Add subtask; nib:TTSubtasksViewController,TTTaskDetailSubtaskCell | High | Nested under parent; max 5 levels. | ZTTCHECKLISTITEM / ZTTTASK.ZPARENTID |
| `SUB-02` | Checklist item (lightweight subtask) | 检查事项（轻量子任务） | label:Check Item,Checklist,Show Checklist Item,Hide Checklist Item,Reminder for Checklist Items | High | Checklist items are a separate entity with own reminder/date/status. | ZTTCHECKLISTITEM |
| `SUB-03` | Complete checklist item | 完成检查事项 | label:Complete/Undo a task,Check Item; intent CheckChecklistItemIntent | High | Checkbox per item; parent progress derived. | ZTTCHECKLISTITEM.ZSTATUS |
| `SUB-04` | Checklist item reminder | 检查事项提醒 | label:Reminder for Checklist Items,Create reminder for check items | High | Premium: separate reminder per checklist item. | ZTTCHECKLISTITEM.ZSTARTDATE |
| `SUB-05` | Checklist item due date/time | 检查事项日期时间 | label:Check Item; schema ZTTCHECKLISTITEM(ZSTARTDATE,ZALLDAY) | Medium | Items can carry their own date. | ZTTCHECKLISTITEM.ZSTARTDATE,ZALLDAY |
| `SUB-06` | Convert task to checklist item | 任务转为检查事项 | label:Only unfinished tasks without subtasks can be converted,Drag task into checklist will clear attachments | High | Drag a task into another task's checklist; attachments/defaults cleared. | — |
| `SUB-07` | Convert checklist item to task | 检查事项转为任务 | label:Convert to Task,Subtask | Medium | Promote item to standalone task. | — |
| `SUB-08` | Reorder checklist items (drag) | 拖拽排序检查事项 | label:Drag to arrange tasks; nib:TTTaskDetailChecklistKeyboardChangeBatch | High | Drag or keyboard reorder; batched change commits. | ZTTCHECKLISTITEM.ZSORTORDER |
| `SUB-09` | Checklist progress bar | 检查事项进度条 | nib:TTTaskProgressIndicator; label:Progress | Medium | Derived from completed/total items. | — |
| `SUB-10` | Delete checklist item(s) | 删除检查事项 | label:%d check items deleted,Delete Selected Task(s) | High | Multi-select delete with pluralized toast. | — |
| `SUB-11` | Checklist keyboard batch edit | 检查事项键盘批量编辑 | nib:TTTaskDetailChecklistKeyboardChangeBatch,TTTaskDetailChecklistItemChange | Medium | Keyboard-driven bulk toggle/edit with undo guard. | — |
| `SUB-12` | Checklist completion undo guard | 检查事项完成撤销保护 | nib:TTChecklistCompletionUndoGuardSnapshot,TTChecklistCompletionUndoOutcome | Medium | Snapshot allows undo of accidental bulk completion. | — |
| `SUB-13` | Nested subtask display | 多级子任务显示 | label:Show Task Hierarchy; rule: level cap 5 | High | Indentation + collapse chevrons. | — |
| `SUB-14` | Load more subtasks | 加载更多子任务 | nib:TTSubtasksLoadmoreCell,SubtasksLoadmoreCell | Medium | Virtualized long checklist lists. | — |
| `SUB-15` | Merge tasks into one task with subtasks | 合并为带子任务的任务 | label:Merge,New merged task,These %d tasks will be converted to subtasks | High | Merge keeps titles as subtasks; drops attachments/comments. | — |

### 3.4 Recurrence — 重复规则、锚点、结束条件、非公历日历、跳过与拆分

| ID | Feature (EN) | 中文标签 | Evidence | Conf. | UI/UX notes | Data model hints |
|---|---|---|---|---|---|---|
| `REC-01` | Repeat: none | 不重复 | label:No Repeat,No repeat,Repeat | High | Default. | ZTTTASK.ZREPEATRULE |
| `REC-02` | Repeat: daily / weekly / monthly / yearly | 按天/周/月/年重复 | label:Daily,Weekly,Monthly,Yearly; class:TTRecurrenceKit | High | Four base frequencies. | ZTTTASK.ZREPEATRULE |
| `REC-03` | Repeat every N days/weeks/months/years | 每 N 天/周/月/年重复 | label:Every %d days,Every %d weeks,Every %d months,Every %d years | High | Interval field with pluralization. | ZTTTASK.ZREPEATRULE |
| `REC-04` | Weekly repeat on selected weekdays | 按周几重复 | label:Pick Days,Every %d weeks on %@,Every weekday (Mon-Fri),Every Weekend | High | Multi-select weekday chips; weekend/weekday presets. | ZTTTASK.ZREPEATRULE |
| `REC-05` | Monthly repeat by day-of-month or weekday-of-month | 按月日或第几个周几重复 | label:the 1st Monday,the last Fri,the 9th day,and the last day | High | Two monthly modes; 'last day' supported. | ZTTTASK.ZREPEATRULE |
| `REC-06` | Yearly repeat | 按年重复 | label:Yearly,Every year | High | Same month/day each year. | ZTTTASK.ZREPEATRULE |
| `REC-07` | Custom repeat (advanced editor) | 自定义重复 | label:Custom Repeat; nib:TTDatePickerCustomRepeatVC,TTCountdownEditCustomRepeatVC | High | Full editor: frequency, interval, weekday set, month rule, end condition. | — |
| `REC-08` | Repeat end: never / by count / by date | 重复结束方式：永不/按次数/按日期 | label:Endlessly,End by count,End by date,Ends on,Repeat Times | High | Count decrements per occurrence; date inclusive. | ZTTTASK.ZREPEATRULE |
| `REC-09` | Repeat-from anchor (due date / completion date / calendar default) | 重复锚点（按 due date/按完成日/日历默认） | class:APRecurrenceFrom,TickRRule,RecurrenceGenerator; label:When time zone changes, time remains the same | High | Controls whether next occurrence is computed from original date or completion date. | ZTTTASK.ZREPEATFROM |
| `REC-10` | Skip current occurrence | 跳过此周期 | label:Skip the Recurrence,Skip This Version,Skipped,repeat_task_skip_toast | High | Advances to next without completing. | ZTTTASK.ZEXDATES |
| `REC-11` | Skip all remaining occurrences | 跳过全部周期 | label:Skip All,repeat_skip_all | High | Terminates series. | — |
| `REC-12` | Edit only this occurrence | 仅修改此周期 | label:Only This Recurrence,Edit Recurring Task | High | Detaches instance into its own task. | ZTTREPEATINSTANCE |
| `REC-13` | Edit this and all future occurrences | 修改此周期及以后 | label:All Future Recurrences | High | Splits series at this occurrence. | — |
| `REC-14` | Delete recurring task: this / future / all | 删除重复任务（本次/未来/全部） | label:Delete Recurring Task,Only This Recurrence,All Future Recurrences | High | Three-way choice dialog. | — |
| `REC-15` | Show future cycles in list | 显示未来重复周期 | label:Show Future Cycles,Hide Future Cycles,Show All Repeat Cycles | High | Expands upcoming instances inline. | ZTTREPEATINSTANCE |
| `REC-16` | Completion creates next occurrence automatically | 完成后自动生成下一次 | class:TaskRecurringAdapter,TTRepeatInstanceService,TTRepeatInstanceGeneratedNotification; label:Next cycle task created | High | On completion, a new open task is generated per rule. | ZTTREPEATINSTANCE |
| `REC-17` | Handle previous incomplete cycles before this recurrence | 处理此前未完成的周期 | label:There is %d incompleted cycle before this recurrence. Do you want to deal with it?,handle_repeat_task_msg | High | Prompts to complete/skip backlog when completing a later occurrence. | — |
| `REC-18` | Repeat change dialog (apply scope) | 重复规则变更作用范围 | nib:TTRepeatChangeAlertViewController,TTRepeatCyclePreviousViewController | High | Changing rule asks scope: this only vs all future. | — |
| `REC-19` | Workday repeat (Mon–Fri), skip official holidays | 工作日重复（跳过法定节假日） | label:Every Weekday,Every weekday (Mon-Fri),Skip Official Holidays,Official Working Days,Official Holidays; class:MonthlyWorkDayIterator,CustomDayIterator | High | Workday calendar aware; can skip official holidays. | — |
| `REC-20` | Last-workday repeat | 每月最后一个工作日重复 | label:Last workday,First workday | Medium | Month boundary workday rules. | — |
| `REC-21` | Lunar repeat (Chinese / Vietnamese / Korean) | 农历重复 | label:Chinese Lunar Repeat,Lunar Monthly,Lunar Yearly,Vietnamese Lunar Repeat,Korean Lunar Repeat | High | Lunar month/year recurrence; limited to n years/months/weeks/days. | — |
| `REC-22` | Hijri repeat (civil / Kuwaiti / Saudi) | 伊斯兰历重复 | label:Hijri Repeat,Hijri Monthly,Hijri Yearly,Hijri (Civil),Hijri (Kuwaiti),Hijri (Saudi) | High | Three Hijri calendar variants. | — |
| `REC-23` | Hebrew repeat | 希伯来历重复 | label:Hebrew Repeat,Hebrew Monthly,Hebrew Yearly | Medium | Hebrew calendar recurrence. | — |
| `REC-24` | Persian repeat | 波斯历重复 | label:Persian Repeat,Persian Monthly,Persian Yearly | Medium | Persian calendar recurrence. | — |
| `REC-25` | Indian repeat | 印度历重复 | label:Indian Repeat,Indian Monthly,Indian Yearly | Low | Indian calendar recurrence. | — |
| `REC-26` | Additional calendar display (lunar/Hijri/etc.) | 副日历显示（农历等） | label:Show Lunar Calendar,alternate_calendar,Additional Calendar | High | Shows secondary calendar date labels throughout UI. | — |
| `REC-27` | Timezone-aware recurrence | 时区感知重复 | label:When time zone changes, time remains the same,Time Zone Change,Time zone has changed | Medium | Wall-clock preserved across timezone changes. | ZTTTASK.ZTIMEZONENAME |
| `REC-28` | Repeat preview text (human-readable rule) | 重复规则可读文本 | label:repeat_every_1_week,Repeat every 1 week.,Every %d weeks on %@ | High | Rule summary sentence under picker. | — |

### 3.5 Reminder — 提醒、稍后提醒、通知渠道与权限

| ID | Feature (EN) | 中文标签 | Evidence | Conf. | UI/UX notes | Data model hints |
|---|---|---|---|---|---|---|
| `REM-01` | Set reminder on task | 任务提醒 | label:Set Reminder,Reminder,Remind at %@ | High | Absolute date+time reminder. | ZTTTASK.ZSTARTDATE |
| `REM-02` | No reminder | 无提醒 | label:No Reminder | High | Default state. | — |
| `REM-03` | Multiple reminders per task | 多提醒时间 | label:Add up to %d reminders to each task,More Reminders,pro_reminder_limit | High | Premium: up to N reminders per task. | ZTTTASK/ZTTPRESETPROJECT |
| `REM-04` | Custom reminder time | 自定义提醒时间 | label:Custom Reminder,Remind me at | High | Arbitrary datetime picker. | — |
| `REM-05` | Reminder presets relative to due time | 相对截止时间的提醒预设 | label:1 minute early,1 hour early,1 day early,1 week early,At time of event,On day of event,At end time,reminder_at_the_end | High | Offset presets in minutes/hours/days/weeks. | — |
| `REM-06` | Reminder on end date (all-day) | 结束当天提醒 | label:reminder_on_the_end_date,On the end date | Medium | All-day tasks may remind on the end date. | — |
| `REM-07` | All-day reminder custom offsets (days/weeks/hour) | 全天任务自定义提前量 | label:ALLDAY_REMINDER_CUSTOM_DAY,ALLDAY_REMINDER_CUSTOM_DAYS,ALLDAY_REMINDER_CUSTOM_WEEK,ALLDAY_REMINDER_CUSTOM_WEEKS | High | Custom offset builder for all-day tasks. | — |
| `REM-08` | Default reminder for all-day tasks | 全天任务默认提醒 | label:Set default reminder to all-day tasks,Default Reminders (All day task) | High | Global default applied at creation. | — |
| `REM-09` | Default reminder for timed tasks | 有时间任务默认提醒 | label:Set default reminder to tasks that have due time,Default Reminders (Due time task) | High | e.g. 0/5/10/30 min before. | — |
| `REM-10` | Snooze reminder | 稍后提醒 | label:Snooze,Snooze 15m,Snooze 30m,Snooze 1h,Snooze 3h,Snooze Tomorrow,snooze until %@ | High | Snooze presets plus custom until-time. | ZTTTASK.ZSNOOZEDREMINDDATE |
| `REM-11` | Reminder notification style | 消息提示样式 | label:Style of notification,settings_notification_style | Medium | Banner vs alert vs none. | — |
| `REM-12` | Reminder ringtone | 提醒铃声 | label:Reminder Ringtone,Ringtone | Medium | Selectable sound. | — |
| `REM-13` | Email notifications | 邮件提醒 | label:Email Notifications,Email_Notifications_desc | High | Premium: reminders by email, 50/day cap. | — |
| `REM-14` | Don't Disturb for calendar events | 勿扰（日历事件） | label:Don't disturb,comfirm_open_not_disturb_desc | Medium | Suppress subscribed-calendar reminders while on. | — |
| `REM-15` | Close/dismiss reminder | 不再提醒 | label:Close Reminder,Dismiss | High | Close alert without completing. | — |
| `REM-16` | Remind now | 立即提醒 | label:Remind Now | Medium | Fire a test reminder immediately. | — |
| `REM-17` | Remind me later | 稍后提醒 | label:Remind Me Later | Medium | Postpone prompt. | — |
| `REM-18` | Duplicate reminder guard | 重复提醒校验 | label:You've set a reminder to the same time already | Medium | Prevents identical reminder times. | — |
| `REM-19` | Notification center / in-app notification list | 应用内消息中心 | nib:TTNotificationViewController,TTNotificationCell; label:No notifications,Notifications | High | Aggregates task updates, team events, shared-list activity. | — |
| `REM-20` | Notification permission troubleshooting | 通知权限引导 | label:Please go to "System Preferences - Notifications" to set the notification switch on screen | High | Deep-links to System Settings. | — |
| `REM-21` | Badge / dock count source | 角标计数来源 | label:Choose task to be counted in Dock | Medium | Pick which smart list feeds the badge. | — |
| `REM-22` | Time-sensitive notification entitlement | 时效性通知权限 | plist:com.apple.developer.usernotifications.time-sensitive | High | Entitlement allows time-sensitive alerts. | — |

### 3.6 List — 清单、文件夹、分组/看板列、归档、权限

| ID | Feature (EN) | 中文标签 | Evidence | Conf. | UI/UX notes | Data model hints |
|---|---|---|---|---|---|---|
| `ORG-01` | Create list | 新建清单 | label:Add List,Create List,List Name | High | Name, color, type, folder. | ZTTPROJECT |
| `ORG-02` | Rename list | 重命名清单 | label:Edit List,Rename | High | Inline rename in sidebar. | ZTTPROJECT.ZNAME |
| `ORG-03` | Delete list | 删除清单 | label:Delete List,All tasks in this list will also be deleted | High | Soft delete to Trash; tasks removed. | ZTTPROJECT |
| `ORG-04` | List color | 清单颜色 | label:List Color,Color | High | Color picker; drives task block color when colored by list. | ZTTPROJECT.ZCOLOR |
| `ORG-05` | List type: task list vs note list | 清单类型（任务/笔记） | label:List Type,project_type_change_message | High | Changing type only affects newly created items. | ZTTPROJECT.ZKIND |
| `ORG-06` | List view mode (list / kanban / timeline) | 清单视图模式 | label:View Type,list_view_type,Kanban View,Timeline View,List View | High | Per-list view mode. | ZTTPROJECT.ZVIEWMODE |
| `ORG-07` | List sort type & sort option | 清单排序方式与选项 | label:Sort by,Group & Sort; schema ZTTPROJECT.ZSORTTYPE,ZSORTOPTION | High | Per-list saved sort/group settings. | ZTTPROJECT.ZSORTTYPE,ZSORTOPTION |
| `ORG-08` | List display settings | 清单显示设置 | nib:TTListDisplaySettingsVC,TTListDisplaySettingsWindowController | High | Per-list toggles: show notes, completed, hierarchy, checkbox, time, icons, overdue position. | — |
| `ORG-09` | Default list | 默认清单 | label:Default List,Default Add to,Default List cannot be deleted/hidden | High | Fallback list for new tasks; protected from deletion/hiding. | — |
| `ORG-10` | Hide list from sidebar | 在侧边栏隐藏清单 | label:Hide %@,If closed, this list will not be shown in the left sidebar | High | Hidden lists still exist; restorable in settings. | — |
| `ORG-11` | Show in Smart List toggle | 在智能清单中显示 | label:Show in Smart List,Do not show in Smart List,not_show_in_smart_list | High | Per-list: include in All/Today/Next 7 Days. | ZTTPROJECT.ZSHOWSINSMARTLIST |
| `ORG-12` | Show in Today/Next 7 Days toggle | 在今天/最近7天显示 | label:Show in "Today" & "Next 7 days",show_in_smart_list_hint | High | Narrower visibility control. | — |
| `ORG-13` | Archive list | 归档清单 | label:Archive List,Archived Lists,archive_confirm_message | High | Moved to Archived Lists folder; reminders suppressed. | ZTTPROJECT.ZCLOSED |
| `ORG-14` | Unarchive list | 取消归档清单 | label:Unarchive,unarchive_confirm_message | High | Restores to sidebar. | — |
| `ORG-15` | Archive together with other members | 与成员一起归档 | label:Archive together with other members,Unarchive together with other members | Medium | Shared-list option. | — |
| `ORG-16` | Duplicate list (choose completed-status policy) | 复制清单（选择是否保留完成状态） | label:Duplicate List,Please confirm the duplicate range,All tasks preserving completed status,All tasks without completed status,Only uncomplete tasks | High | Three copy policies. | — |
| `ORG-17` | List sections (groups) | 清单分组 | label:Add Section,Section,Move Section,Add Section Above/Below/Left/Right; nib:TTListSectionMenuViewController | High | Sections group tasks within a list; can be shown/hidden and reordered. | ZTTCOLUMN |
| `ORG-18` | Section name rules & limits | 分组名称规则与上限 | label:Please enter the section name. Press Enter to create.,The section name can't be empty.,section_name_not_valid,The section already exists.,Sorry, the number of sections in this list has reached the upper limit. | High | Forbidden chars, uniqueness, max count. | — |
| `ORG-19` | Delete section (with/without tasks) | 删除分组（含/不含任务） | label:Delete Section,delete_column_delete_%@,delete_only_section_and_move_%@,All tasks in this section will be deleted | High | Three-way delete: delete all / move tasks / delete section only. | — |
| `ORG-20` | Folder: create / rename / ungroup | 文件夹：新建/重命名/解散 | label:Add Folder,Folder Name,Edit Folder,Ungroup Folder,Ungroup; nib:TTFolderEditViewController | High | Folders group lists; ungroup moves lists to sidebar root. | ZTTPROJECTGROUP |
| `ORG-21` | Folder overview (show all tasks in folder) | 文件夹总览 | label:Show Overview,Hide Overview,Click folder name to view all tasks in the folder | High | Aggregate view of all lists in folder. | — |
| `ORG-22` | Folder expand/collapse | 展开/折叠文件夹 | label:Click folder name to view all tasks in the folder. Click the arrow on the right to expand/collapse the folder | High | Chevron in sidebar. | ZTTPROJECTGROUP.ZEXPANDED |
| `ORG-23` | Folder sort order | 文件夹排序 | label:Restore default project order,Reset to default project order | Medium | Manual or default ordering. | ZTTPROJECTGROUP.ZSORTORDER |
| `ORG-24` | Inbox (default capture list) | 收集箱 | label:Inbox,Edit "Inbox",Go to Inbox | High | Protected default list. | ZTTPROJECT.ZISINBOX |
| `ORG-25` | All Lists aggregate view | 所有清单聚合视图 | label:All Lists,All List,All Tasks | High | Virtual list containing all tasks. | — |
| `ORG-26` | List activities / audit log | 清单动态 | label:List Activities,With Premium, you can check list activities | High | Premium: per-list change history. | — |
| `ORG-27` | List URL / sharing link | 清单链接 | label:Enable Sharing Link,Close Sharing Link,Stop Shared Link,Copy Link | High | Public link join flow. | — |
| `ORG-28` | List permission levels (owner/admin/editor/commenter) | 清单权限 | nib:TTProjectSharingViewController,TTMemberListViewController; label:Can Edit,Can Comment,Read Only,Owner | High | Roles per member. | ZTTPROJECT.ZPERMISSION |
| `ORG-29` | Transfer list owner | 转移清单所有者 | label:Transfer List Owner,Failed to transfer the owner | Medium | Only current owner can transfer. | ZTTPROJECT |
| `ORG-30` | Exit shared list | 退出共享清单 | label:Exit Shared List,Are you sure you want to exit from the shared list | High | Removes membership, keeps local copy optionally. | — |
| `ORG-31` | List mute / notification settings | 清单通知设置 | label:Default Notifications for Shared Lists,muted; schema ZTTPROJECT.ZMUTED | High | Per-list notification overrides. | ZTTPROJECT.ZMUTED,ZNOTIFYOPTIONS |
| `ORG-32` | List pin to top | 清单置顶 | nib:TTProjectPinViewController,TTProjectPinnedItem; label:Pin by Default | Medium | Pins list to sidebar top. | ZTTPROJECTPINNEDSORTORDER |
| `ORG-33` | Trash view with restore and permanent delete | 垃圾桶视图（恢复/永久删除） | label:Trash,Trash_Restore,Restore,Delete Forever,Clear Trash,Tasks will be permanently deleted | High | Soft-deleted items retained; restore returns to original list. | ZTTTASK.ZDELETIONSTATUS |
| `ORG-34` | Completed view and show-completed filter | 已完成视图 | label:Completed,Go to Completed,Open "Completed",Show Completed,Completed Task Style | High | Terminal states grouped; distinct from normal lists. | ZTTTASK.ZSTATUS,ZCOMPLETIONDATE |
| `ORG-35` | Won't Do view | 已放弃视图 | label:Won't Do,Go to Won't do,Completed & Won't Do | High | Separate terminal bucket for abandoned tasks. | ZTTTASK.ZSTATUS |

### 3.7 View — 列表/看板/时间线视图、分组、排序、显示选项

| ID | Feature (EN) | 中文标签 | Evidence | Conf. | UI/UX notes | Data model hints |
|---|---|---|---|---|---|---|
| `VIEW-01` | List view (standard) | 列表视图 | label:List View,_List View | High | Rows with optional notes/time/checkbox. | ZTTPROJECT.ZVIEWMODE |
| `VIEW-02` | Detailed list cell | 详细列表行 | nib:TTTaskListDetailedCell,TTTaskListStandardCell | High | Two row styles: standard vs detailed. | — |
| `VIEW-03` | Kanban view | 看板视图 | label:Kanban View,KANBAN_NORMAL,KANBAN_WORKFLOW; nib:TTKanbanViewController,TTKanbanColumnViewController | High | Columns = sections; drag tasks between columns. | ZTTPROJECT.ZKANBANMODE |
| `VIEW-04` | Kanban column (section) header & add task | 看板列（分组）头部与添加任务 | nib:TTKanbanColumnSectionCell,TTKanbanColumnNewSectionView,TTKanbanCountdownCell | High | Column header with count and add button. | — |
| `VIEW-05` | Kanban display settings (size, completed column) | 看板显示设置 | nib:TTKanbanDisplaySettingsVC; label:Kanban Size,Kanban Size,section_completed_abandoned | High | Compact/normal/large cards; completed & won't-do column. | — |
| `VIEW-06` | Kanban size presets | 看板尺寸 | label:Kanban Size,Small,Large,Extra-Large | Medium | Card width/density presets. | — |
| `VIEW-07` | Kanban column move/insert/delete | 看板列移动/插入/删除 | label:Move column left,Move column right,Insert column left,Insert column right,Delete column; nib:TTMoveColumnWindowController,TTDeleteColumnWindowController | High | Column CRUD with task migration choices. | ZTTCOLUMN |
| `VIEW-08` | Kanban 'in progress' column hint | 进行中列提示 | label:move_to_inprogress_column_tips,We detected that 1 task have been in progress | Medium | Warns when moving multiple tasks to in-progress. | — |
| `VIEW-09` | Timeline view | 时间线视图 | label:Timeline View,Timeline Calendar View,timeline_upgrade_modal_content2; nib:TTTimelineViewController,TTTimelineCollectionView | High | Multi-week horizontal timeline; drag to reschedule. | ZTTPROJECT.ZTIMELINE |
| `VIEW-10` | Timeline zoom levels | 时间线缩放 | nib:TTTimelineZoomLevel,TTTimelineSettingsController; label:Multi-Week,Multi-Day | High | Zoom by day/week; horizontal scroll. | — |
| `VIEW-11` | Timeline category settings | 时间线分类设置 | nib:TTTimelineCategorysViewController,TTTimelineCategoryCell | Medium | Choose which lists/tags appear. | — |
| `VIEW-12` | Timeline collapsed items | 时间线折叠项 | nib:TTTimelineCollapsedItemView,TTTimelineSectionCollapseView | Medium | Collapse overflow rows. | — |
| `VIEW-13` | List view profiles (Add/Edit/Delete/Manage View) | 清单视图配置（多视图） | label:Add View,Edit View,Delete View,Manage View,View Name,This view name already exists; nib:TTMatrixProfileManageWindowController | High | Saved per-list view configurations. | — |
| `VIEW-14` | Group by (list/date/priority/tag/assignee...) | 分组方式 | label:Group by,Group & Sort,Toggle all groups,Hide Group | High | Grouping headers collapsible. | — |
| `VIEW-15` | Sort by (custom order/due date/priority/title/created/modified...) | 排序方式 | label:Sort by,sort_date,sort_rule_ascending_time,Oldest First,Newest First,Highest First,Lowest First | High | Sort field + direction. | ZTTPROJECT.ZSORTTYPE |
| `VIEW-16` | Sort direction ascending/descending | 升序/降序 | label:Ascending,Descending,Order,sort_direction_title | High | Per sort key. | — |
| `VIEW-17` | Restore default date/priority/tag order | 恢复默认排序 | label:Restore default date order,Restore default priority order,Restore default tag order | Medium | Per-key reset to defaults. | — |
| `VIEW-18` | Manual drag ordering (custom sort) | 手动排序 | label:Drag to arrange tasks,Drag to adjust the hidden time | High | Only in custom/manual sort; otherwise drag disabled. | ZTTTASK.ZSORTORDER |
| `VIEW-19` | Show completed / hide completed | 显示/隐藏已完成 | label:Show Completed,Hide Completed | High | Global and per-view toggle. | — |
| `VIEW-20` | Show notes / hide notes | 显示/隐藏笔记 | label:Show Notes,Hide Notes,Show(Hide Note) | High | Note bodies in list. | — |
| `VIEW-21` | Show checklist items inline | 显示检查事项 | label:Show Checklist Item,Hide Checklist Item | High | Nested items under task row. | — |
| `VIEW-22` | Show task hierarchy | 显示任务层级 | label:Show Task Hierarchy,Hide Task Hierarchy | High | Indentation and tree lines. | — |
| `VIEW-23` | Show overview (folder aggregate) | 显示文件夹总览 | label:Show Overview,Hide Overview | High | Folder-level aggregate row. | — |
| `VIEW-24` | Overdue section position | 已过期分组位置 | label:Overdue Section shows at,Overdue Tasks Show at,overdue_section_position | High | Choose top/bottom of list. | — |
| `VIEW-25` | Show overdue | 显示已过期 | label:Show Overdue | High | Toggle overdue visibility. | — |
| `VIEW-26` | Show date by (due date / start date / completion) | 日期显示方式 | label:Show Date by,show_date_by | Medium | Which date the row displays. | — |
| `VIEW-27` | Show day of week | 显示星期 | label:Show Day of the Week,Show Week Numbers(W) | Medium | Row date formatting option. | — |
| `VIEW-28` | Show item icons (task/note/habit/focus/countdown/course) | 显示类型图标 | label:Show Item Icons,calendar_icon_visibility_desc,calendar_icon_task/focus/habit/countdown/course | High | Icon per item type; task icon enables quick-complete. | — |
| `VIEW-29` | Item style (classic / modern / detailed / simple) | 内容样式 | label:Item Style,calendar_view_item_style,calendar_view_item_style_modern,Classic,Modern,Detailed,Simple | High | Calendar/list item density styles. | — |
| `VIEW-30` | Show week numbers | 显示周数 | label:Show Week Numbers(W),Week Numbers | Medium | ISO week numbers in headers. | — |
| `VIEW-31` | Show weekends | 显示周末 | label:Show Weekends | High | Hide weekend columns. | — |
| `VIEW-32` | Show age (birthdays/anniversaries) | 显示岁数 | label:Show Age,reminder_xx_years_old | Medium | Shows age on countdown items. | — |
| `VIEW-33` | Toggle all groups | 展开/折叠所有分组 | label:Toggle all groups,Expand/Collapse All | Medium | Bulk collapse. | — |
| `VIEW-34` | List display settings window | 列表显示设置窗口 | nib:TTListDisplaySettingsVC,TTListDisplaySettingsWindowController | High | Central place for list display toggles. | — |
| `VIEW-35` | Multi-select and batch actions | 多选与批量操作 | label:Select All,Deselect All,Batch Management,Delete Selected Task(s) | High | Cmd-click / shift-click multi-select. | — |

### 3.8 Tag — 标签、层级、合并、解析

| ID | Feature (EN) | 中文标签 | Evidence | Conf. | UI/UX notes | Data model hints |
|---|---|---|---|---|---|---|
| `TAG-01` | Create tag | 新建标签 | label:Add Tag,Input a tag, enter to create | High | Enter-to-create in tag field. | ZTTTAG |
| `TAG-02` | Tag a task | 给任务打标签 | label:Set tag for the task,Tags tagged on the task,Tag your to-dos, for example, #Shopping | High | #tag syntax in title; tag picker in detail. | ZTTTASK.ZSTRINGOFTAGS |
| `TAG-03` | Tag color | 标签颜色 | label:Color,Default Color; schema ZTTTAG.ZCOLOR | High | Per-tag color. | ZTTTAG.ZCOLOR |
| `TAG-04` | Rename tag | 重命名标签 | label:Edit Tag,Rename | High | Renames across all tasks. | ZTTTAG.ZNAME |
| `TAG-05` | Delete tag | 删除标签 | label:Delete Tag,tag_delete_confirm,After deletion, the tag will be removed from all tasks | High | Removes tag from tasks, keeps tasks. | — |
| `TAG-06` | Merge tags | 合并标签 | label:Merge Tags; nib:TTTagMergeViewController | High | Merge source tag into target. | — |
| `TAG-07` | Sub-tags / parent tag | 子标签/父标签 | label:Parent Tag,Add Sub-tag,The Brand New Tags; schema ZTTTAG.ZPARENTNAME | High | Tag hierarchy (one level). | ZTTTAG.ZPARENT |
| `TAG-08` | Tag management screen | 标签管理 | nib:TTTagManagementViewController,TTTagEditViewController | High | List/create/reorder tags. | — |
| `TAG-09` | Show all tags / omit empty tags | 显示全部/非空标签 | label:show_all_tags,hide_empty_tags,Show all tags that have task related to | High | Sidebar tag section filtering. | — |
| `TAG-10` | Tag order | 标签排序 | label:Restore default tag order | Medium | Manual tag ordering. | ZTTTAG.ZSORTORDER |
| `TAG-11` | Tag parsing from task title | 标题中识别标签 | label:Tag Parsing,Tag Recognition,Keep tags in task name,Remove Tags in Task Name | High | Recognize #tag and optionally strip from title. | — |
| `TAG-12` | Tag as list (click to filter) | 按标签筛选 | label:View Tag "%@",Open Tag,All Tags | High | Tag behaves like a smart list. | — |

### 3.9 Filter — 智能清单与过滤器规则引擎

| ID | Feature (EN) | 中文标签 | Evidence | Conf. | UI/UX notes | Data model hints |
|---|---|---|---|---|---|---|
| `FLT-01` | Built-in smart lists: Today, Next 7 Days, All, Assigned to Me, Completed, Trash, Summary | 内置智能清单：今天/最近7天/所有/指派给我/已完成/垃圾桶/摘要 | label:Today,Next 7 Days,All Tasks,Assigned to Me,Completed,Trash,Summary | High | Fixed smart lists in sidebar. | ZTTFILTER |
| `FLT-02` | Custom filter (smart list) | 自定义过滤器（智能清单） | label:Add Filter,Edit Filter,Delete Filter,Filter Name,Smart List | High | Rule-based saved query. | ZTTFILTER.ZRULE |
| `FLT-03` | Filter condition builder | 过滤条件构建器 | nib:TTFilterEditViewController,TTCSLAdvancedDetailViewController,TTCSLAdvancedItemView | High | Condition rows + logic (AND/OR/NOT). | — |
| `FLT-04` | Filter conditions: list, tag, date, priority, status, keyword, assignee | 过滤维度：清单/标签/日期/优先级/状态/关键词/指派人 | label:Display tasks filtered by list, date, priority, tag, and more; intent templates Find ${findType} where ${contentType} is ${status} | High | Content types and operators. | — |
| `FLT-05` | Date filter: exact / range / next N days / previous N days / overdue | 日期过滤：精确/区间/未来N天/过去N天/已过期 | label:is exactly ${date},Filter_The next %@ day,Filter_The previous %@ day,Overdue | High | Date operators and ranges. | — |
| `FLT-06` | Keyword contains | 关键词包含 | intent:Find ${findType} where ${contentType} contains ${keyword} | High | Title/note keyword matching. | — |
| `FLT-07` | Logic AND / OR / NOT | 逻辑与/或/非 | label:AND,OR,NOT,Logic,Can't choose "With Tags", "No Tags" and logic "NOT" at the same time.,Invalid rule, please check the logic! | High | Boolean combination; invalid combos rejected. | — |
| `FLT-08` | Include/exclude mode | 包含/排除 | label:Filter_Include,Include,Exclude | High | Inclusion vs exclusion semantics. | — |
| `FLT-09` | Filter name validation | 过滤器名称校验 | label:This filter name already exists,smartlist_name_not_valid | High | Unique, forbidden characters. | — |
| `FLT-10` | Show filter in sidebar | 在侧边栏显示过滤器 | label:Show & add filters on the left sidebar | High | Toggle section visibility. | — |
| `FLT-11` | Filter always show / show if not empty | 始终显示/非空时显示 | label:Always show,Always shown in the Smart List,Show if not empty,auto_smart_list_tip | High | Visibility modes for smart lists. | — |
| `FLT-12` | Show N days in advance | 提前 N 天显示 | label:Show %d days in advance in the Smart List,smart_list_xx_days_advance | High | Smart list appears before due date. | — |
| `FLT-13` | Show on the day | 当天显示 | label:Show on the day in the Smart List,smart_list_on_the_day | Medium | Alternative visibility mode. | — |
| `FLT-14` | Filter error/expiry handling | 过滤器失效处理 | label:Invalid filters. Go update them now.,Filters have expired because all lists you chose have been deleted or archived. Please reset.,filter_version_need_update | High | Explains broken references and version skew. | — |
| `FLT-15` | Filter sort/view settings | 过滤器排序/视图设置 | schema ZTTFILTER.ZSORTTYPE,ZVIEWMODE,ZSORTOPTION | High | Each filter remembers sort and view. | — |
| `FLT-16` | Save current view as filter | 保存为过滤器 | label:Save as filter,Save_as_filter | High | Create filter from current list settings. | — |
| `FLT-17` | Filter task types (task/note/all) | 过滤任务类型 | label:Task Type,all tasks,all tasks and notes,uncompleted tasks and notes | High | Type filter values. | — |
| `FLT-18` | Advanced search | 高级搜索 | label:Advanced Search,Search tasks, tags, lists and filters | High | Search-driven ad-hoc filtering. | — |

### 3.10 Search — 搜索与结果组织

| ID | Feature (EN) | 中文标签 | Evidence | Conf. | UI/UX notes | Data model hints |
|---|---|---|---|---|---|---|
| `SRCH-01` | Global search (tasks, tags, lists, filters) | 全局搜索 | label:Search,Search tasks, tags, lists and filters,empty_search_title | High | Cmd+F focuses search; results grouped by entity type. | — |
| `SRCH-02` | Search within current list | 当前清单内搜索 | label:Find Task,Find Tasks,Search Task,Input task keywords | High | Scope-limited search. | — |
| `SRCH-03` | Search result grouping (task/tag/list/filter) | 搜索结果分组 | label:Search tasks, tags, lists and filters; nib:TTSearchCandidateHeaderCell,TTSearchTaskCandidateCell | High | Sectioned result list with load-more. | — |
| `SRCH-04` | Recent searches | 最近搜索 | label:Recents,Recent | Medium | Recent query chips. | — |
| `SRCH-05` | Cloud search fallback | 云端搜索 | label:search_try_cloud,Try Cloud Search | Medium | Server-side search for old/other-device data. | — |
| `SRCH-06` | Search empty state | 搜索空状态 | label:Nothing found,No relevant content found,Try a different keyword | High | Friendly empty state with suggestions. | — |
| `SRCH-07` | Pinyin / CJK search | 拼音/中文搜索 | class:TTPinyinSearchHelper | High | Pinyin initial and full-pinyin matching. | — |

### 3.11 Calendar — 年/月/周/日/3日/多周/日程视图与日历显示选项

| ID | Feature (EN) | 中文标签 | Evidence | Conf. | UI/UX notes | Data model hints |
|---|---|---|---|---|---|---|
| `CAL-01` | Year view | 年视图 | label:Year View,calendar_view_year_heatmap,Calendar View: Year/Month/Week/Day; nib:TTYearCalViewController | High | 12 mini months; heatmap per day. | — |
| `CAL-02` | Year heatmap | 年视图热力图 | label:calendar_view_year_heatmap,Heatmap,calendar_view_year_heatmap_desc | High | Color intensity by item count. | — |
| `CAL-03` | Month view | 月视图 | label:Month View,Month,Calendar Month View; nib:TTMonthCalViewController | High | Grid with more-cell overflow. | — |
| `CAL-04` | Week view | 周视图 | label:Week View,Week,Calendar Week View; nib:TTWeekCalViewController | High | 7 columns + all-day row + time grid. | — |
| `CAL-05` | Day view | 日视图 | label:Day View,day_view,Calendar Day View; nib:TTDayCalViewController | High | Single-day timeline. | — |
| `CAL-06` | 3-day view | 3日视图 | label:3-Day View,_3-Day View,Calendar 3-Day View; nib:TTMultiDaysCalViewController | High | Three-day timeline. | — |
| `CAL-07` | Multi-week view | 多周视图 | label:Multi-Week,multi_week; nib:TTMultiWeeksCalViewController | Medium | 2–4 week grid. | — |
| `CAL-08` | Agenda view | 日程视图 | label:Agenda,agenda_view,Agenda Cal; nib:TTAgendaCalViewController | High | Chronological list grouped by day. | — |
| `CAL-09` | Calendar view switcher | 日历视图切换 | label:Switch Views,Click to switch views,calendar_tab_desc,Manage your task with six calendar views | High | Six view modes. | — |
| `CAL-10` | Default calendar view | 默认日历视图 | label:Choose which calendar view to open by default | High | Preference for initial view. | — |
| `CAL-11` | Drag tasks onto calendar to schedule | 拖拽任务到日历排期 | label:Arrange tasks without date in Calendar, drag tasks to timeline or grid to quick set date and time | High | Undated tasks tray → drag to date/time. | — |
| `CAL-12` | Drag to change duration | 拖拽调整时长 | nib:TTTimelineDraggingView,TTTimelineItemDraggingView | Medium | Resize/drag changes start/end. | — |
| `CAL-13` | All-day row | 全天区域 | nib:TTWeekCalendarAlldayViewItem,TTWeekAlldayItemsDayView,TTAgendaCalISpaceCell | High | All-day tasks render in top strip. | — |
| `CAL-14` | Calendar zoom | 日历缩放 | nib:TTCalendarZoomManager,TTCalendarZoomLevel,TTTimelineZoomLevel | Medium | Zoom in/out changes visible range. | — |
| `CAL-15` | Calendar sidebar (calendar list) | 日历侧边栏 | nib:TTCalendarSidebarViewController,TTCalendarSidebar | High | Choose which lists/calendars show. | — |
| `CAL-16` | Show/hide lists in calendar | 选择在日历中显示的清单 | label:Show with Calendar,show_calendar_in_list,Show in the Calendar,Task cannot be shown because its parent list is not appearing in Calendar | High | Per-list calendar visibility. | — |
| `CAL-17` | Calendar item style (classic/modern/detailed) | 日历条目样式 | label:Item Style,calendar_view_item_style,calendar_style_desc | High | Affects density and quick-complete checkbox. | — |
| `CAL-18` | Calendar color config | 日历颜色配置 | nib:TTCalColorConfigViewController,TTCalColorConfigCell | High | Per-list color in calendar. | — |
| `CAL-19` | Show task checkbox in calendar | 日历中显示完成框 | label:calendar_view_task_checkbox,Show Checkbox | High | Quick-complete from calendar. | — |
| `CAL-20` | Show focus records in calendar | 日历中显示专注记录 | label:show_focus_records_summary,Show Focus Records,calendar_icon_focus | High | Focus time blocks shown as items. | — |
| `CAL-21` | Show habits in calendar | 日历中显示习惯 | label:Show Habit,calendar_icon_habit,TTCalendarHabitPopViewController | High | Habit check-in dots/items. | — |
| `CAL-22` | Show countdowns in calendar | 日历中显示倒数日 | label:Show Countdown,show_countdown_in_calendar | High | Countdown items on date. | — |
| `CAL-23` | Show holidays | 显示节假日 | label:Show Holidays,Holidays,Official Holidays,Import Holiday | High | Official holiday labels/rows. | — |
| `CAL-24` | Show lunar calendar | 显示农历 | label:Show Lunar Calendar | High | Lunar date labels. | — |
| `CAL-25` | Show week numbers | 显示周数 | label:Show Week Numbers(W) | Medium | ISO week column. | — |
| `CAL-26` | Show weekends | 显示周末 | label:Show Weekends | High | Toggle weekend columns. | — |
| `CAL-27` | Start week on (weekday) | 每周开始于 | label:Start Week on | High | Saturday/Sunday/Monday. | — |
| `CAL-28` | Additional time zones | 多时区显示 | label:Additional Time Zone,Add Time Zone,additional_time_zone_desc; nib:TTTimeZoneOptionsViewController,TTTimeZoneListViewController | High | Multi-timezone rows in calendar. | — |
| `CAL-29` | Fixed time zone vs floating time | 固定时区/浮动时间 | label:Floating Time,Fixed Time Zone,When time zone changes, time remains the same | High | Floating events shift with local TZ; fixed stay. | ZTTTASK.ZTIMEZONENAME |
| `CAL-30` | Time format 12/24 hour | 12/24 小时制 | label:12 Hour,24 Hour,Time Format | High | Global time format. | — |
| `CAL-31` | Calendar display options window | 日历显示选项 | nib:TTCalendarDisplayOptionsViewController,TTCalendarDisplayOptionsWindowController | High | Central calendar preferences. | — |
| `CAL-32` | Calendar item context actions (complete/edit/delete) | 日历条目右键操作 | nib:TTCalendarItemInteractionCoordinator,TTCalendarItemInteraction | Medium | Right-click menu on calendar items. | — |
| `CAL-33` | Month picker | 月份选择器 | nib:TTMonthPickerViewController | Medium | Jump to arbitrary month. | — |
| `CAL-34` | Back to today | 回到今天 | label:Back to Today | High | Always-available jump. | — |
| `CAL-35` | Calendar date range navigation | 日期范围导航 | nib:TTDateRangePickerController,TTDateModelPickerViewController | Medium | Prev/next period. | — |

### 3.12 Note — 笔记、Markdown、沉浸写作

| ID | Feature (EN) | 中文标签 | Evidence | Conf. | UI/UX notes | Data model hints |
|---|---|---|---|---|---|---|
| `NOTE-01` | Create note | 新建笔记 | label:New Note,Note,Add a task/note | High | Notes live in note-type lists. | ZTTTASK.ZKIND |
| `NOTE-02` | Note list view | 笔记列表 | label:Note List,Note List | High | Card/list of notes with preview. | — |
| `NOTE-03` | Note detail | 笔记详情 | label:Note Detail,Click a note title to view its detail; nib:TTTaskDetailViewController | High | Rich text editor. | — |
| `NOTE-04` | Markdown formatting | Markdown 格式 | label:Markdown,Heading 1-6,Bold,Italic,Strikethrough,Bulleted List,Numbered List,Code,Quote,Horizontal Line; nib:TTMarkdownLinkViewController | High | Rich Markdown editor with slash commands. | — |
| `NOTE-05` | Markdown code block | 代码块 | nib:TTMarkdownCodeBlockCopyButton,TTMarkdownCodeBlockLanguageButton | Medium | Language label + copy button. | — |
| `NOTE-06` | Markdown link editing | 链接编辑 | nib:TTMarkdownLinkViewController; label:Edit Link,Link Name,Link URL | High | Insert/edit hyperlinks. | — |
| `NOTE-07` | Immersive writing mode | 沉浸写作 | label:Immersive Writing; nib:TTMDImmersiveViewController | High | Distraction-free full-screen editor. | — |
| `NOTE-08` | Note activities | 笔记动态 | label:Note Activities | Medium | Change history for notes. | — |
| `NOTE-09` | Note template | 笔记模板 | label:Note Template,empty_note_template_desc | High | Save note as template. | — |
| `NOTE-10` | Copy note link | 复制笔记链接 | label:Copy Note Link,copy_note_link | High | Deep link to note. | — |
| `NOTE-11` | Task summary insertion | 插入任务摘要 | label:Insert Task Summary,Task Summary Preview | Medium | AI summary block into note/task. | — |

### 3.13 Habit — 习惯、打卡、周期、统计

| ID | Feature (EN) | 中文标签 | Evidence | Conf. | UI/UX notes | Data model hints |
|---|---|---|---|---|---|---|
| `HAB-01` | Habit tracker module | 习惯打卡模块 | label:Habit,Habit Tracker,tab_bar_Habit Tracker; nib:TTHabitListViewController | High | Separate module with list + week strip. | ZTTHABIT |
| `HAB-02` | Create habit | 新建习惯 | label:Create Habit,Develop a habit | High | Name, icon, frequency, goal, reminder. | ZTTHABIT |
| `HAB-03` | Edit habit | 编辑习惯 | label:Edit Habit; nib:TTHabitEditWindowController | High | Note: desktop build may restrict editing in some contexts. | — |
| `HAB-04` | Archive / end habit | 归档/结束习惯 | label:Archived Habit,End and Archive,habit_end_and_archive | High | Archived habits restorable. | — |
| `HAB-05` | Delete habit | 删除习惯 | label:Delete Habit,Are you sure about deleting this habit? All previous data will be erased | High | Irreversible with all records. | — |
| `HAB-06` | Reset habit | 重置习惯 | label:Reset Habit,Sure to reset Habit of %@? All records except the habit log of the day will be erased | High | Keeps today's log only. | — |
| `HAB-07` | Check in / punch in | 打卡 | label:Check-in,Daily Check-in,I Did It,Checkin ${habit},Punch in ${habit} | High | One-tap check-in; supports multiple check-ins per day. | ZTTHABITCHECKIN |
| `HAB-08` | Skip habit | 跳过 | label:Skip,Skip_Habit,Skipped,habit_skipped | High | Skipped day does not break streak. | ZTTHABITSKIP |
| `HAB-09` | Habit log (per-day notes) | 打卡日志 | label:Habit Log,Delete Habit Log,Habit Log on %@,Auto pop-up of habit log | High | Free-text reflection attached to a check-in. | ZTTHABITRECORD |
| `HAB-10` | Habit frequency: daily / weekly / interval | 习惯频率：每天/每周/间隔 | label:Habit_Freq_Daily,Habit_Freq_Weekly,Habit_Freq_Repeat,Interval | High | Frequency editor. | ZTTHABIT |
| `HAB-11` | Goal days (cycle length) | 坚持天数（周期） | label:Goal Days,habit_duration_days,goal_days_description,What is Goal Days? | High | Cycle length in days; completion rate per cycle. | ZTTHABITCHECKCYCLE |
| `HAB-12` | Daily goal amount | 每日目标量 | label:Daily Goals,Goal Amount,How many times have been achieved on this day?,Reach a certain amount | High | Numeric target per day (e.g. 3 times). | — |
| `HAB-13` | Forever vs goal-days duration | 永不结束 vs 按周期 | label:Forever,habit_duration_forever,Goal Days | High | Two duration modes. | — |
| `HAB-14` | Habit reminder | 习惯提醒 | label:Habit Edit Remind View,reminders for this habit; nib:TTHabitEditRemindView | High | Per-habit reminder time(s). | ZTTHABITSETTINGS |
| `HAB-15` | Habit icon / emoji | 习惯图标 | label:Habit icon; nib:TTHabitEditIconViewController,TTEmojiPickerViewController | High | Emoji/icon per habit. | — |
| `HAB-16` | Habit sections (groups) | 习惯分组 | nib:TTHabitAddSectionViewController,HabitSectionCategory | High | Habits grouped in sections. | — |
| `HAB-17` | Today's habits view | 今日习惯 | label:Today Habit,Today's Habits,today_habit | High | Filtered list of habits due today. | — |
| `HAB-18` | Habit week strip | 习惯周视图 | nib:TTHabitListWeekView,TTHabitListWeekDayView | High | 7-day check-in dots per habit row. | — |
| `HAB-19` | Habit calendar view | 习惯日历视图 | nib:TTHabitDetailCalDayView | High | Month grid of check-ins. | — |
| `HAB-20` | Habit statistics (total/best/current streak, rates) | 习惯统计 | label:Total Check-Ins,Best Streak,Current streak,Monthly Check-In Rate,Total check-ins,habit_statistics_D | High | Charts and KPIs. | — |
| `HAB-21` | Habit detail overview | 习惯详情总览 | nib:TTHabitDetailViewController,TTHabitDetailOverviewCell | High | Overview + records + calendar. | — |
| `HAB-22` | Habit record detail | 打卡记录详情 | nib:TTHabitRecordViewController,TTHabitDetailRecordItemCell | High | Per-record value and note. | — |
| `HAB-23` | Habit check-in popup | 打卡弹窗 | nib:TTHabitCheckInPopViewController | High | Quick check-in popover with value/note. | — |
| `HAB-24` | Habit cycles view | 习惯周期视图 | nib:TTHabitCheckCyclesViewController | High | List of completed cycles. | ZTTHABITCHECKCYCLE |
| `HAB-25` | Habit log export | 打卡日志导出 | label:habit_export_succeeded,habit_export_failed,habit_daily_max_export_time | High | Export habit data; 3/day limit. | — |
| `HAB-26` | Habit limits (free vs premium) | 习惯数量上限 | label:pro_habit_limit,Sorry, you've reached the upper limit on habits. | High | Free tier cap; archive to add more. | — |
| `HAB-27` | Do not show habit log | 不显示打卡日志 | label:Do not show habit log,Habit Log is turned off | High | Per-habit toggle. | — |
| `HAB-28` | Habit check-in record limit (90 days back) | 补打卡时间限制 | label:Sorry, you can't check on a date that's over 90 days prior to today | High | Backdating limited to 90 days. | — |
| `HAB-29` | Habit record edit window (7 days) | 打卡记录可编辑窗口 | label:you_can_only_edit_records_within_7_days,You can only add records before now | High | Records editable only 7 days back. | — |
| `HAB-30` | Habit widget | 习惯小组件 | widget:TTHabitViewIntent | High | WidgetKit habit widget. | — |
| `HAB-31` | Desktop gap: editing an existing habit is restricted | 桌面端限制：编辑习惯受限 | label:Edit Habit is not supported on desktop apps right now. | High | Known platform gap in this build; Veyra can exceed it. | — |

### 3.14 Focus — 番茄、正计时、倒计时、专注记录与统计

| ID | Feature (EN) | 中文标签 | Evidence | Conf. | UI/UX notes | Data model hints |
|---|---|---|---|---|---|---|
| `FOC-01` | Focus module | 专注模块 | label:Focus,Focus Timer,Pomodoro,tab_bar_Pomodoro; nib:TTFocusViewController,TTFocusListContainerViewController | High | Separate module with list of focus types. | — |
| `FOC-02` | Pomodoro timer | 番茄钟 | label:Pomodoro,Pomo,Pomo Timer,Start Pomo | High | 25/5 default cycle. | ZTTPOMOD |
| `FOC-03` | Stopwatch | 正计时 | label:Stopwatch,Start Stopwatch,Stopwatch On | High | Count-up timer. | — |
| `FOC-04` | Countdown timer | 倒计时 | label:Timer,Countdown Mode,timer_mode_countdown | High | Simple countdown independent of pomo. | — |
| `FOC-05` | Custom focus duration | 自定义专注时长 | label:Custom Duration,How long to focus？(5-180min),Pomo Duration | High | 5–180 minutes. | — |
| `FOC-06` | Pomo number per session | 每次番茄数 | label:Pomo Number,Set Pomo,The number of Pomo should be no more than 10 | High | Up to 10 pomos per session. | — |
| `FOC-07` | Short break duration | 短休息时长 | label:Short Break,Short Break Duration | High | Configurable. | — |
| `FOC-08` | Long break duration | 长休息时长 | label:Long Break,Long Break Duration,Pomos per long break | High | Long break every N pomos. | — |
| `FOC-09` | Auto-pomo cycle | 自动番茄循环 | label:Auto-Pomo Cycle,Auto Mode,autofocus_cycle,Pomo will automatically end after specified times | High | Auto-start next pomo/break. | — |
| `FOC-10` | Focus ringtone / pomo-ending sound | 专注结束提示音 | label:Reminder Ringtone,Pomo-ending Sound,Break-ending Sound,White Noises | High | Sound selection. | — |
| `FOC-11` | White noise | 白噪音 | label:White Noises,You can set up a white noise during a Pomo | High | Background sound options (rain/cafe/etc.). | — |
| `FOC-12` | Focus immersive mode | 沉浸专注模式 | label:Immersive Writing; nib:TTFocusImmersiveViewController,TTFocusFullScreenManager | High | Full-screen focus view. | — |
| `FOC-13` | Focus window setting | 专注窗口设置 | label:Focus Window Setting | Medium | Floating vs full-screen behavior. | — |
| `FOC-14` | Link task to focus | 关联任务专注 | label:Set Task,focus_set_task,Pick a task to start focus | High | Focus record references task. | ZTTTASKAIRECORD |
| `FOC-15` | Estimated pomo / duration per task | 任务预计番茄/时长 | label:Estimated Pomo,Set Estimated Pomo/ Duration,estimation_pomo_duration | High | Task-level estimate used in focus. | ZTTTASK |
| `FOC-16` | Start focus from task list/detail | 从任务列表/详情开始专注 | label:If enabled, you can start a pomo from task list, task detail page and the top menu bar | High | Enable Pomo Timer setting. | — |
| `FOC-17` | Pause / resume focus | 暂停/继续专注 | label:Continue/Pause Focusing,Continue/Pause current focus,Paused this focus,Resumed this focus | High | Pause and resume. | — |
| `FOC-18` | Abandon focus | 放弃专注 | label:Abandon This Focus?,Abandon Pomo,Task abandoned | High | Confirmation; records <5 min not saved. | — |
| `FOC-19` | Complete focus early | 提前结束专注 | label:End the Pomo in Advance?,Complete ahead of time?,pomo_complete_ahead_msg | High | If <5 min left, prompt. | — |
| `FOC-20` | Focus note | 专注笔记 | label:Focus Note,focus_note_hint,What do you have in mind? | High | Note captured during focus. | — |
| `FOC-21` | Focus records list | 专注记录列表 | label:Focus Records,Focus Record,Show Focus Records; nib:TTFocusDetailRecordsViewController | High | Per-day record list. | — |
| `FOC-22` | Focus record detail | 专注记录详情 | nib:TTFocusRecordDetailViewController,TTFocusRecordEditViewController | High | Start/end/duration/task/note. | — |
| `FOC-23` | Add manual focus record | 手动添加专注记录 | label:Add Focus Record,Manually Record | High | Backfill a record. | — |
| `FOC-24` | Edit focus duration | 修改专注时长 | label:Edit Focus Duration,Confirm Focus Duration,Select the actual duration of this focus | High | Correct after-the-fact duration. | — |
| `FOC-25` | Delete focus record(s) | 删除专注记录 | label:Delete Focus Record,Delete Focus Records,delete_focus_records_msg | High | Bulk delete with confirmation. | — |
| `FOC-26` | Focus statistics (today/week/total, pomos, days) | 专注统计 | label:Pomo Statistics,Total Focus Duration,Total Pomos,Focused Days,Duration Today,Weekly Pomo,Today's Focus | High | Charts + KPIs. | — |
| `FOC-27` | Focus goals | 专注目标 | label:Focus Duration Goals,Daily Focus Goals,Pomo Goals | High | Daily duration/pomo goals. | — |
| `FOC-28` | Focus sync across devices | 专注状态跨设备同步 | label:Sync Across Devices,focus_auto_sync,focus_sync_pay_message | High | Cut: cloud-dependent. | — |
| `FOC-29` | End focus when switching apps | 切换应用时结束专注 | label:if_enabled_switching_to_other_apps_will_end_the_current_focus_ | High | Strict mode option. | — |
| `FOC-30` | Focus in menu bar | 菜单栏专注 | nib:TTMenuBarFocusViewController,TTFocusStatusBarView | High | Timer in status item. | — |
| `FOC-31` | Focus record archived timers | 常用专注归档 | label:Archived timers,No archived timers,You can archive the timers and restore them | High | Saved timer presets. | — |
| `FOC-32` | Add/edit timer preset | 新建/编辑常用专注 | label:Add Timer,Edit Timer,Timer Option; nib:TTTimerEditingViewController,TTTimerListViewController | High | Reusable focus timers. | — |

### 3.15 Countdown — 倒数日/纪念日/生日

| ID | Feature (EN) | 中文标签 | Evidence | Conf. | UI/UX notes | Data model hints |
|---|---|---|---|---|---|---|
| `CNT-01` | Countdown module | 倒数日模块 | label:Countdown,Countdowns,tab_bar_countdown; nib:TTCountdownViewController | High | Grid of countdown cards. | ZTT? (countdown table) |
| `CNT-02` | Add countdown / anniversary / birthday | 新建倒数日/纪念日/生日 | label:Add Countdown,Add Anniversary,Add Birthday | High | Three content types. | — |
| `CNT-03` | Edit countdown | 编辑倒数日 | label:Edit Countdown,Edit Anniversary,Edit Birthday | High | Date, repeat, icon, style, note. | — |
| `CNT-04` | Delete countdown | 删除倒数日 | label:Are you sure to delete the countdown?,confirm_deletion_the_anniversary_title | High | Confirmation. | — |
| `CNT-05` | Archive countdown | 归档倒数日 | label:Archived Countdowns,archived_countdowns | High | Archive/restore. | — |
| `CNT-06` | Countdown repeat (yearly / custom) | 倒数日重复 | label:Countdown Edit Custom Repeat,upgrade_for_more_countdown_custom_repeat_desc | High | Yearly by default; custom rules premium. | — |
| `CNT-07` | Countdown icon (emoji / icon / text) | 倒数日图标 | nib:TTCountdownEditIconViewController,TTCountdownEditIconEmojiViewController,TTCountdownEditIconTextViewController | High | Three icon types. | — |
| `CNT-08` | Countdown style / background image | 倒数日样式/背景 | nib:TTCountdownStylePickerViewController,TTCountdownBackgroundPickerViewController,TTCountdownStyleImageLibraryViewController | High | Premium styles and image library. | — |
| `CNT-09` | Countdown custom background edit | 自定义背景编辑 | nib:TTCountdownCustomBackgroundEditViewController | Medium | Crop/adjust image. | — |
| `CNT-10` | Countdown note | 倒数日备注 | label:Add a note…; nib:TTCountdownNotesViewController | High | Free-text note. | — |
| `CNT-11` | Countdown mode (count up / count down) | 正数/倒数模式 | label:Countdown Mode,Counting Mode,Day Calculation Mode,day_calculation_standard_desc | High | Days since vs days until. | — |
| `CNT-12` | Show countdown in calendar | 在日历中显示倒数日 | label:Show Countdown,show_countdown_in_calendar | High | Calendar integration. | — |
| `CNT-13` | Show age on birthday | 生日显示岁数 | label:Show Age,reminder_xx_years_old,reminder_1_year_old | High | Age computed from date. | — |
| `CNT-14` | Countdown import | 导入倒数日 | nib:TTCountdownImportViewController | Medium | Bulk import from file/other source. | — |
| `CNT-15` | Countdown limits | 倒数日数量上限 | label:pro_countdowns_upper_limit,upgrade_for_more_countdowns,More Anniversaries | High | Free tier cap. | — |
| `CNT-16` | Countdown widget | 倒数日小组件 | widget:TTCountdownListIntent,TTSingleCountdownIntent | High | WidgetKit countdown widget. | — |
| `CNT-17` | Countdown in list rows | 列表中的倒数日行 | nib:TTTaskListCountdownCell,TTKanbanCountdownCell | High | Countdowns can appear in task lists. | — |
| `CNT-18` | Countdown in Eisenhower matrix | 四象限中的倒数日 | nib:TTMatrixQuadrantTaskCell | Low | Matrix can include countdowns. | — |
| `CNT-19` | Countdown Siri/Shortcuts | 倒数日快捷指令 | intent:TTStartCountdown / widget intents | Medium | Automation surface. | — |
| `CNT-20` | Countdown archive restore | 恢复归档倒数日 | label:You can archive the countdowns and restore them at a later time. | High | Restore flow. | — |

### 3.16 Attachment — 附件、图片、音频、链接

| ID | Feature (EN) | 中文标签 | Evidence | Conf. | UI/UX notes | Data model hints |
|---|---|---|---|---|---|---|
| `ATT-01` | Attach file to task | 任务附件 | label:Upload Attachment,Attachment,Drop file here to upload; nib:TTTaskInputAttachmentView,TTAttachmentFileView | High | Drag-drop or file picker. | ZTTATTACH |
| `ATT-02` | Attachment types: image / file / audio / link | 附件类型：图片/文件/音频/链接 | nib:TTAttachmentImageCell,TTAttachmentFileView,TTAttachmentAudioCell,TTAttachmentOtherCell,TTAttachmentURLFileView | High | Type-specific preview cells. | — |
| `ATT-03` | Image preview / edit / crop | 图片预览/编辑/裁剪 | label:Choose an image,Change image,Edit image,image_crop,image_brightness; nib:TTAttachmentImageView | High | Crop, brightness, blur. | — |
| `ATT-04` | Attachment size limits by tier | 附件大小限制 | label:10MB size limit per file,20MB size limit per file,50MB size limit per file,free_file_over_size,pro_file_over_size | High | 10MB free / 20MB premium / 50MB team. | — |
| `ATT-05` | Attachments per day / per task limits | 附件数量限制 | label:Upload up to %d attachments every day,attachments_upload_limit_dialog_msg,over_attachment_number_limit | High | Daily and per-task caps. | — |
| `ATT-06` | Unsupported format handling | 不支持的文件类型 | label:File type is not supported,This file type is not supported. Support images, records & documents only. | High | Validation + error toast. | — |
| `ATT-07` | Download attachment | 下载附件 | label:Download,The file is saved in the "Downloads" folder. | High | Downloads to Downloads folder. | — |
| `ATT-08` | Attachment already exists | 附件已存在 | label:Attachment already exists | Medium | Duplicate detection. | — |
| `ATT-09` | Add link attachment (URL) | 添加链接 | label:Add Link,Link URL,Link Name,Edit Link,Remove Link | High | Link with title. | — |
| `ATT-10` | Audio recording attachment | 录音附件 | nib:TTAttachmentAudioCell,TTAudioPlayerManager | Medium | Record/play audio. | — |
| `ATT-11` | Attachment upload progress | 上传进度 | label:Uploading,Not uploaded,Failed to upload | High | Per-file status. | — |
| `ATT-12` | Attachment delete/remove | 删除附件 | label:Remove,Delete | High | Remove from task. | — |

### 3.17 Template — 任务/笔记模板

| ID | Feature (EN) | 中文标签 | Evidence | Conf. | UI/UX notes | Data model hints |
|---|---|---|---|---|---|---|
| `TPL-01` | Save task/note as template | 保存为模板 | label:Save as Template,Save as template | High | From detail '…' menu. | ZTTPROJECTTEMPLATE |
| `TPL-02` | Add from template | 从模板添加 | label:Add from Template,add_from_template,use a template | High | Create task/note from template. | — |
| `TPL-03` | Task template vs note template | 任务模板/笔记模板 | label:Task Template,Note Template | High | Two template kinds. | — |
| `TPL-04` | Manage templates | 管理模板 | label:Manage Template,Manage Template; nib:TTTaskTemplatePickerViewController,TTTaskTemplateEditViewController | High | List, preview, edit, delete. | — |
| `TPL-05` | Delete template | 删除模板 | label:Delete Template,Are you sure to delete the template "%@"? | High | Confirmation. | — |
| `TPL-06` | Template name uniqueness | 模板名称唯一 | label:template_name_exists,Sorry, this template name already exists. | High | Duplicate rejected. | — |
| `TPL-07` | Replace existing template | 替换同名模板 | label:same_name_teamplate_confirm_message,A template with the same name already exists. Are you sure to replace it? | High | Overwrite prompt. | — |
| `TPL-08` | Template preview | 模板预览 | nib:TTTemplatePreviewViewController,TTTemplateQuickLookItemView | High | Preview before applying. | — |
| `TPL-09` | Template contents (content + tags) | 模板内容（正文+标签） | label:content_and_tags_will_be_saved_to_the_template | High | Template stores body and tags. | — |
| `TPL-10` | Empty task cannot be template | 空任务不能存为模板 | label:Empty tasks cannot be saved as templates | High | Validation. | — |
| `TPL-11` | Template creation guidance | 模板创建指引 | label:How to create a template,How to edit a template,click_to_add_template_desktop | Medium | In-app help. | — |

### 3.18 Matrix — 艾森豪威尔四象限

| ID | Feature (EN) | 中文标签 | Evidence | Conf. | UI/UX notes | Data model hints |
|---|---|---|---|---|---|---|
| `MTX-01` | Eisenhower Matrix view | 四象限视图 | label:Eisenhower Matrix,Matrix,Open Matrix; nib:TTEisenhowerMatrixViewController | High | 4 quadrants by urgency/importance. | — |
| `MTX-02` | Quadrant: Urgent & Important | 重要且紧急 | label:Urgent & Important | High | Q1. | — |
| `MTX-03` | Quadrant: Not Urgent & Important | 重要不紧急 | label:Not Urgent & Important | High | Q2. | — |
| `MTX-04` | Quadrant: Urgent & Unimportant | 不重要但紧急 | label:Urgent & Unimportant | High | Q3. | — |
| `MTX-05` | Quadrant: Not Urgent & Unimportant | 不重要不紧急 | label:Not Urgent & Unimportant | High | Q4. | — |
| `MTX-06` | Add / edit / delete matrix view (profile) | 新建/编辑/删除四象限视图 | label:Add View,Edit View,Delete View,Manage View,This view name already exists; nib:TTMatrixProfileManageWindowController | High | Saved quadrant rule sets. | — |
| `MTX-07` | Quadrant rule editor | 象限规则编辑 | nib:TTEisenhowerMatrixQuadrantEditViewController,TTMatrixProfileRuleRow | High | Rules assign tasks to quadrants. | — |
| `MTX-08` | Matrix profile switcher | 四象限视图切换 | nib:TTMatrixProfileTitleButton,TTMatrixActionButton | High | Multiple saved matrices. | — |
| `MTX-09` | Move task out of matrix | 移出四象限 | label:Moved out of the Eisenhower Matrix | Medium | Remove from matrix without deleting task. | — |
| `MTX-10` | Matrix enable/disable | 启用四象限 | label:eisenhower_matrix_switch_description,Enable | High | Feature toggle in settings. | — |
| `MTX-11` | Matrix task cell | 四象限任务卡片 | nib:TTMatrixQuadrantTaskCell,TTMatrixQuadrantOutlineView | High | Compact card per task. | — |
| `MTX-12` | Matrix widget | 四象限小组件 | widget:TTMatrixViewIntent | High | WidgetKit matrix widget. | — |

### 3.19 Sticky — 桌面便签

| ID | Feature (EN) | 中文标签 | Evidence | Conf. | UI/UX notes | Data model hints |
|---|---|---|---|---|---|---|
| `STK-01` | Sticky note window | 桌面便签 | label:Sticky Note,New Sticky Note,Open as Sticky Note,Sticky_Note_Desc; nib:TTStickyWindowController,TTTaskStickyViewController | High | Task pinned as floating desktop note. | — |
| `STK-02` | Sticky style / theme | 便签样式 | label:Sticky Style,Sticky Style; nib:TTTaskStickyThemePickerViewController | High | Color/texture themes. | — |
| `STK-03` | Sticky color | 便签颜色 | label:sticky_color,Color | High | Per-note color. | — |
| `STK-04` | Sticky font & size | 便签字体 | nib:TTStickyFont,TTStickyFontLevel | Medium | Font presets. | — |
| `STK-05` | Sticky spacing | 便签间距 | nib:TTStickySpacingSettingsView,TTStickySpacingType,Default Grid Spacing | Medium | Layout spacing control. | — |
| `STK-06` | Sticky alignment (left/right/top) | 便签对齐 | label:StickyAlignType,Arrange by Left/Right/Top | Medium | Auto-arrange sticky windows. | — |
| `STK-07` | Restore default size when arranging | 排列时恢复默认大小 | label:reset_when_aligning,reset_when_aligning_desc | Medium | Option for arrangement. | — |
| `STK-08` | Pin sticky | 置顶便签 | label:sticky_pinned,sticky_unpinned | High | Keep note on top. | — |
| `STK-09` | Open sticky in app | 在应用中打开便签 | label:sticky_open_in_app,Open in the app | High | Jump from sticky to task. | — |
| `STK-10` | Sticky closed state | 便签关闭 | label:sticky_closed,Sticky note is closed. | Medium | Closed note persists as task. | — |
| `STK-11` | Collapsed sticky | 折叠便签 | nib:TTTaskCollapsedStickyViewController,TTTaskCollapsedStatusStorageHelper | Medium | Collapse to title bar. | — |

### 3.20 Summary — 摘要、每日/每周回顾、规划今天

| ID | Feature (EN) | 中文标签 | Evidence | Conf. | UI/UX notes | Data model hints |
|---|---|---|---|---|---|---|
| `SUM-01` | Summary view (daily/weekly review) | 摘要视图 | label:Summary,Go to Summary,Open "Summary"; nib:TTSummaryViewController,TTSummaryWindowController | High | Reflective review with prompts. | — |
| `SUM-02` | Plan My Day | 规划今天 | label:Plan My Day,View Plan My Day; nib:TTPlanMyDay? (label) | High | Guided daily planning flow. | — |
| `SUM-03` | Weekly review | 每周总结 | label:Weekly Review,weekly_review | High | Weekly reflection prompts. | — |
| `SUM-04` | Self-reflection prompts | 自我反思提示 | label:Self-Reflection,The most fulfilling thing of this week:,Reflection on yesterday's to-dos,Things that prevent me from achieving my goals: | High | Structured prompt fields. | — |
| `SUM-05` | Conclusion and reflection | 结论与反思 | label:Conclusion and reflection:,Expectations and milestones:,Takeaways and inspirations: | High | Note template sections. | — |
| `SUM-06` | Review today | 每日总结 | label:Review Today | High | End-of-day review entry. | — |
| `SUM-07` | Insert task summary | 插入任务摘要 | label:Insert Task Summary,Task Summary Preview | Medium | AI summary into note. | — |
| `SUM-08` | Summary print | 摘要打印 | nib:TTSummaryPrintView,TTSummaryTopBarView | Medium | Print review. | — |

### 3.21 Settings — 设置项与偏好

| ID | Feature (EN) | 中文标签 | Evidence | Conf. | UI/UX notes | Data model hints |
|---|---|---|---|---|---|---|
| `SET-01` | Settings window with tabs | 设置窗口（分页） | nib:TTSettingsWindowController,TTSettingsTabModel,TTSettingsTabCell,TTSettingsMoreViewController | High | Toolbar tabs: Account, General, Appearance, Display, Notifications, Shortcuts, Integrations, Premium, About. | — |
| `SET-02` | Account tab | 账号设置 | nib:TTAccountPreferencesViewController | High | Sign-in state, profile, subscription. | — |
| `SET-03` | Appearance tab (theme) | 外观设置 | nib:TTAppearanceSettingsViewcontroller,TTThemePreferencesViewController | High | Theme selection, light/dark. | — |
| `SET-04` | Display tab | 显示设置 | nib:TTDisplayPreferencesViewController,TTDisplayPrefItemView | High | Font size, sidebar, list display defaults. | — |
| `SET-05` | Notifications tab | 通知设置 | nib:TTNotificationPreferenceViewController | High | Notification style, email notifications, per-list defaults. | — |
| `SET-06` | Shortcuts / hotkeys tab | 快捷键设置 | nib:TTShortcutsPreferenceViewController,TTShortcutsSettingsViewcontroller | High | List of actions with editable key equivalents. | — |
| `SET-07` | Integrations & Import tab | 关联与导入 | nib:TTIntegrationsAndImportPreferenceViewController | High | Calendar accounts, Notion, import. | — |
| `SET-08` | Premium tab | 会员设置 | nib:TTPremiumPreferencesViewController,TTAccountSubscriptionPreferenceWindowController | High | Plan, upgrade, manage subscription. | — |
| `SET-09` | About tab | 关于 | nib:TTAboutPreferenceViewController | High | Version, links, copyright. | — |
| `SET-10` | Features tab (enable/disable modules) | 功能开关 | nib:TTFeatureModulesViewController,TTSettingsFeatureModuleView | High | Turn modules (Calendar, Habit, Pomo, Countdown, Matrix, Sticky) on/off. | — |
| `SET-11` | Date & Time preferences | 日期与时间设置 | nib:TTFuncPreferencesDateTimeViewController | High | Time format, start week, default date mode. | — |
| `SET-12` | Auto dark mode | 自动夜间模式 | nib:TTAutoDarkModeViewController,TTDarkTypePickerViewController | High | Light/dark/auto schedule. | — |
| `SET-13` | App icon picker | 应用图标 | nib:TTAppIconPreferencesViewConntroller,TTAppIconPreferencesFooterView,TTThemePreferencesAppIconItem | High | Premium alternate icons. | — |
| `SET-14` | Custom theme editor | 自定义主题 | nib:TTCustomThemeEditViewController,TTCustomThemeOptionsViewController | High | Background image + tint. | — |
| `SET-15` | Theme color | 主题色 | label:Theme Color,Theme,Colors | High | Accent color choice. | — |
| `SET-16` | Interface style (flat / classic / modern) | 界面风格 | label:app_style_flat,Flat,Classic,Modern,Interface Style; nib:TTAppStylePickerViewController | High | App-wide visual style. | — |
| `SET-17` | Language | 语言 | label:Language | High | Follow system or explicit; restart required. | — |
| `SET-18` | Font size | 字体大小 | label:Font Size,Extra-Large,Large,Small | High | App-wide text scaling. | — |
| `SET-19` | Time zone settings | 时区设置 | nib:TTTimeZoneOptionsViewController,TTTimeZoneListViewController; label:Time Zone Settings | High | Primary + additional time zones. | — |
| `SET-20` | Start week on | 每周开始于 | label:Start Week on | High | Calendar/list week start. | — |
| `SET-21` | Time format | 时间格式 | label:Time Format,12 Hour,24 Hour | High | 12/24h. | — |
| `SET-22` | Show quick add bar | 显示快速添加条 | label:Show quick add bar | High | List input row visibility. | — |
| `SET-23` | Show input box | 显示添加输入框 | label:Show Input Box | High | Quick-add box visibility. | — |
| `SET-24` | Input box setting | 输入框设置 | nib:TTInputBoxSettingWindowController,TTInputBoxSettingView | High | Configure quick-add box behavior. | — |
| `SET-25` | Quick Add global shortcut | 全局快速添加 | label:Quick Add,quick_add_global,Quick Add Description | High | System-wide hotkey for capture. | — |
| `SET-26` | Shortcut conflict detection | 快捷键冲突检测 | label:shortcut_occupied_tips,The shortcut is occupied, click to enter a new one. | High | Rejects duplicate bindings. | — |
| `SET-27` | Shortcut change flow | 修改快捷键 | label:shortcut_change_desc,To change the shortcut key, please click the button on the right side | High | Record new key combo. | — |
| `SET-28` | Global vs in-app shortcuts | 全局/应用内快捷键 | label:shortcuts_desc_global,Shortcuts that can respond even when the app is in the background. | High | Two shortcut scopes. | — |
| `SET-29` | Keyboard shortcuts list | 快捷键列表 | nib:TTShortcutsListViewController,TTShortcutsListView | High | Grouped by section with search. | — |
| `SET-30` | Siri shortcuts management | Siri 快捷指令 | nib:TTSiriShortcutsViewController,TTSiriShortcutsPreviewViewController | High | Add/remove Siri phrases. | — |
| `SET-31` | Collaboration notification defaults | 协作通知默认设置 | nib:TTCollaboratePreferenceViewController | High | Which shared-list events notify. | — |
| `SET-32` | Sticky preferences | 便签设置 | nib:TTStickyPreferenceViewController | High | Default style/size/arrangement. | — |
| `SET-33` | Pomo preferences | 番茄设置 | nib:TTPomoPreferenceViewController,TTPomoStatisticsViewController | High | Durations, sounds, auto-cycle. | — |
| `SET-34` | Habit settings | 习惯设置 | nib:TTHabitSettingsWindowController | High | Habit log, reminders, defaults. | — |
| `SET-35` | Calendar preferences | 日历设置 | nib:TTCalendarDisplayOptionsViewController,TTCalendarTimeZoneSettingsViewController | High | Views, item style, time zones. | — |
| `SET-36` | Reset to default settings | 恢复默认设置 | label:settings_restored,Default settings have been restored.,Restore default | High | Global reset with confirmation. | — |
| `SET-37` | Feature disabled guard | 功能未启用提示 | label:feature_disabled_go_to_settings_title,feature_disabled_go_to_settings_content | High | Deep-links to the right setting. | — |
| `SET-38` | Software update | 软件更新 | nib:TTSoftwareUpdateWindowController; label:Check for Updates,Software Update,Install Update,Skip This Version | High | Sparkle-based updater. | — |
| `SET-39` | Release notes | 版本说明 | nib:TTReleaseNoteWindowController,TTReleaseNotePresentation | High | In-app release notes. | — |
| `SET-40` | Send crash report / log file | 发送崩溃报告/日志 | label:Send Crash Report,Save log file,TTFeedbackLogUploader | High | Diagnostics export. | — |
| `SET-41` | Sidebar count display | 侧边栏数量显示 | label:Sidebar Count | Medium | Show/hide counts. | — |
| `SET-42` | Show or hide list colors in task list | 任务列表显示清单颜色 | label:show_or_hide_list_colors | Medium | Color toggle. | — |
| `SET-43` | Click folder name behavior | 点击文件夹行为 | label:Clickable Area of Folders | Low | Preference for folder click target. | — |

### 3.22 Account — 账号、登录、订阅、支付（Veyra 明确不做）

| ID | Feature (EN) | 中文标签 | Evidence | Conf. | UI/UX notes | Data model hints |
|---|---|---|---|---|---|---|
| `ACC-01` | Sign in with email | 邮箱登录 | label:Sign In,continue_with_email,Email | High | Cut: cloud account. | — |
| `ACC-02` | Sign in with Apple | Apple 登录 | label:Continue with Apple | High | Cut: OAuth. | — |
| `ACC-03` | Sign in with Google | Google 登录 | label:Continue with Google | High | Cut: OAuth. | — |
| `ACC-04` | Sign in with WeChat | 微信登录 | label:Continue with WeChat,WeChat Verification | High | Cut: OAuth. | — |
| `ACC-05` | Sign up | 注册 | label:Sign Up,Sign up failed,Create account | High | Cut. | — |
| `ACC-06` | Sign out | 退出登录 | label:Sign Out | High | Cut. | — |
| `ACC-07` | Forgot password | 忘记密码 | label:Forgot Password | High | Cut. | — |
| `ACC-08` | Change password | 修改密码 | nib:TTChangePasswordViewController | High | Cut. | — |
| `ACC-09` | Delete account | 删除账号 | nib:TTAccountDeletionViewController,TTAccountDeletionWindowController; label:I AM SURE I WANT TO DELETE ACCOUNT | High | Cut. | — |
| `ACC-10` | Two-step verification | 两步验证 | nib:TTSignIn2FAViewController; label:2-Step Verification,Authenticator App,Backup Code | High | Cut. | — |
| `ACC-11` | Phone/Email verification | 手机/邮箱验证 | nib:TTCheckAccountViewController,TTUniqueEmailViewController,TTPhoneSignUpViewController | High | Cut. | — |
| `ACC-12` | Premium subscription | 高级会员订阅 | nib:TTPremiumPreferencesViewController,TTAccountSubscriptionPreferenceWindowController | High | Cut: payment. | — |
| `ACC-13` | Pricing / plans | 价格方案 | nib:TTPaymentViewController,TTPaymentPricePickerRowViewController; label:Pricing Terms,Billed Monthly,Current Plan | High | Cut. | — |
| `ACC-14` | Payment methods (Alipay/WeChat/PayPal/Stripe) | 支付方式 | label:Alipay,WeChat Pay,PayPal,Stripe,Payment Method | High | Cut. | — |
| `ACC-15` | Manage / cancel subscription | 管理/取消订阅 | label:Manage Subscription,Cancel Subscription,Cancel anytime,Cancel Premium | High | Cut. | — |
| `ACC-16` | Restore purchases | 恢复购买 | label:Restore,Restore Purchases,Restore Succeeded,Restore Failed | High | Cut. | — |
| `ACC-17` | Order history & invoices | 历史订单与发票 | nib:TTOrderHistoryManager; label:Order History,Get an invoice | High | Cut. | — |
| `ACC-18` | Trial / grace period | 试用/宽限期 | nib:TTGracePeriodAlertViewController,TTGracePeriodAlertHelper | High | Cut. | — |
| `ACC-19` | Subscription status | 订阅状态 | nib:TTAccountSubscriptionPreferenceWindowController,TTSubscribeInOtherViewController | High | Cut. | — |
| `ACC-20` | Team plans | 团队版 | label:Upgrade for Team,Manage Team,Team "%@",Teammates | High | Cut: collaboration. | — |

### 3.23 Collab — 共享清单、成员、指派、评论、动态（Veyra 明确不做）

| ID | Feature (EN) | 中文标签 | Evidence | Conf. | UI/UX notes | Data model hints |
|---|---|---|---|---|---|---|
| `CLB-01` | Share list by email | 邮件共享清单 | label:Share List,Share,Invite,Send Email | High | Cut. | — |
| `CLB-02` | Share list by link | 链接共享清单 | label:Enable Sharing Link,Close Sharing Link,Stop Shared Link,Copy Link | High | Cut. | — |
| `CLB-03` | Member roles & permissions | 成员权限 | label:Can Edit,Can Comment,Read Only,Owner; nib:TTProjectSharingViewController,TTMemberListViewController | High | Cut. | — |
| `CLB-04` | Assign task to member | 指派任务 | label:Assign to,Assign task to certain member,Assignee,Assigned to Me | High | Cut (but local 'assignee' field could exist). | ZTTTASK.ZASSIGNEE |
| `CLB-05` | Task comments in shared list | 共享清单评论 | label:Comments,Write a comment,Add a comment | High | Cut. | — |
| `CLB-06` | Mentions (@) | 提及 | nib:TTMentionCandidatePopover; label:%@ mentioned you in "%@": %@ | High | Cut. | — |
| `CLB-07` | Activity feed / notifications | 共享清单动态 | label:Activities,Task Activities,List Activities,Shared list messages will appear here | High | Cut. | — |
| `CLB-08` | Auto-accept invites | 自动接受邀请 | label:Auto Accept Invites,Auto Accept Invites Desc | Medium | Cut. | — |
| `CLB-09` | Transfer ownership | 转移所有权 | label:Transfer List Owner | High | Cut. | — |
| `CLB-10` | Exit shared list | 退出共享清单 | label:Exit Shared List | High | Cut. | — |
| `CLB-11` | Shared agenda (calendar) | 共享日程 | label:Agenda,Add agenda to "%@",Owner %1$@ deleted agenda %2$@ | High | Cut: shared agenda with attendees. | — |
| `CLB-12` | Team management | 团队管理 | label:Manage Team,Team "%@",Teammates,Members | High | Cut. | — |
| `CLB-13` | Shared list notification defaults | 共享清单通知默认值 | label:Default Notifications for Shared Lists | High | Cut. | — |
| `CLB-14` | Permission request / approval | 权限申请 | label:Request to edit,Your request has been submitted to the owner,You have been allowed by %1$@ to edit | High | Cut. | — |
| `CLB-15` | Shared list limits (free vs premium) | 共享人数上限 | label:Group sharing with up to %d members.,More Sharing Members,Sorry, you've reached the maximum number of sharing members per list | High | Cut. | — |

### 3.24 AI — AI 助手与推荐（Veyra 明确不做）

| ID | Feature (EN) | 中文标签 | Evidence | Conf. | UI/UX notes | Data model hints |
|---|---|---|---|---|---|---|
| `AI-01` | AI Assistant chat | AI 助手对话 | label:AI Assistant,AI Chat,New chat,ai_agent_input_placeholder; nib:TTAISuggestionViewController,TTAIAssistantConversationCellView | High | Cut: server-side LLM. | — |
| `AI-02` | AI task breakdown into subtasks | AI 拆解子任务 | label:Breaking down into subtasks,ai_subtasks_generated,Break Down Again,ai_break_down_again | High | Cut. | — |
| `AI-03` | AI suggested tasks | AI 推荐任务 | label:AI Suggested Tasks,ai_recommend_key_tasks,ai_recommend_quick_wins,ai_recommend_upcoming,ai_recommend_long_pending | High | Cut. | — |
| `AI-04` | AI completion suggestion | AI 完成建议 | label:AI Completion Suggestion,Completion Suggestion,ai_complete,completion_guide_saved | High | Cut. | — |
| `AI-05` | AI daily plan / plan my day | AI 规划今天 | label:Plan my day,ai_agent_quick_action_plan,ai_agent_quick_prompt_plan | High | Cut. | — |
| `AI-06` | AI summarize today | AI 总结今天 | label:Summarize today,ai_agent_quick_prompt_summarize_today | High | Cut. | — |
| `AI-07` | AI habit analysis | AI 习惯分析 | label:Analyze my habits,ai_agent_quick_prompt_habit | High | Cut. | — |
| `AI-08` | AI focus insights | AI 专注洞察 | label:Focus insights,ai_agent_quick_prompt_focus | High | Cut. | — |
| `AI-09` | AI chat history & pin | AI 会话历史 | label:Chat deleted,ai_agent_history_empty,ai_conversation_pin_limit_alert | High | Cut. | — |
| `AI-10` | AI usage limit | AI 用量限制 | label:Usage Limit,ai_settings_usage_limit,ai_token_usage_exceed_limit,ai_assistant_usage_limit | High | Cut. | — |
| `AI-11` | AI feedback / rating | AI 反馈 | label:Feedback,Helpful,Not Helpful,ai_agent_rating_*,ai_feedback_content | High | Cut. | — |
| `AI-12` | AI privacy consent | AI 隐私同意 | label:ai_assistant_privacy,ai_assistant_privacy_intro,ai_assistant_privacy_read_data,ai_assistant_privacy_modify_data | High | Cut. | — |
| `AI-13` | AI approval for destructive actions | AI 破坏性操作确认 | label:ai_approval_delete_lists,ai_approval_delete_items,ai_approval_delete_habits | High | Cut: human-in-the-loop. | — |
| `AI-14` | AI usage data sharing toggle | 改进 AI 数据开关 | label:Help Improve AI,ai_settings_improve_ai_desc | High | Cut. | — |
| `AI-15` | AI assistant widget | AI 助手小组件 | widget:TTAIAssistantWidget | High | Cut. | — |

### 3.25 Integration — 日历订阅、Notion、Safari、AppleScript、MCP

| ID | Feature (EN) | 中文标签 | Evidence | Conf. | UI/UX notes | Data model hints |
|---|---|---|---|---|---|---|
| `INT-01` | Local calendar (macOS Calendar) display | 本地日历显示 | label:Local Calendar,Local Calendars,Local calendar authorization failed,add_local_calendar; plist NSCalendarsUsageDescription | High | Read-only or two-way local calendar. | — |
| `INT-02` | Add CalDAV account | 添加 CalDAV 账号 | label:Add CalDAV Account,My CalDAV account,caldav_server; nib:TTCalSubAddAccountViewController | High | Server/username/password. | — |
| `INT-03` | Add iCloud account | 添加 iCloud 账号 | label:Add iCloud Account,iCloud Calendar,My iCloud account,calendar_icloud_app_password_error; nib:TTCalSubAddICloudViewController | High | App-specific password. | — |
| `INT-04` | Add Exchange account | 添加 Exchange 账号 | label:Add Exchange Account,My Exchange account; nib:TTAddGoogleType/TTAccountCalendarSubscriber | High | EWS/Exchange. | — |
| `INT-05` | Google Calendar two-way sync | Google 日历双向同步 | label:Google Calendar,Google Calendar Integration,Integrate with Google,integrate_with_google_calendar_message,connect_google_calendar_desc_%@ | High | Premium; list-level connection. | — |
| `INT-06` | Outlook calendar | Outlook 日历 | label:Outlook Calendar,Outlook Email | High | Subscription. | — |
| `INT-07` | WeCom / DingTalk / Feishu calendar subscription | 企业微信/钉钉/飞书日历订阅 | label:WeCom Calendar,DingTalk Calendar,Feishu Calendar,wecom_calendar_desc,dingtalk_calendar_desc | High | CalDAV-based regional calendars. | — |
| `INT-08` | Subscribe calendar by URL (.ics) | 通过 URL 订阅日历 | label:Please input the calendar URL you want to subscribe:,Subscribe to third-party calendars,url_calendars_desc,Support adding calendars with URL subscriptions in iCal(.ics) format | High | Public ICS subscription. | — |
| `INT-09` | Subscribe to TickTick calendar from other apps | 在其他应用中订阅 TickTick 日历 | label:Subscribe to TickTick Calendar,settings_subscribe_%@_in_other,Subscribe %@ to Google, Outlook, and more. | High | Secret ICS URL. | — |
| `INT-10` | Manage calendar subscriptions | 管理日历订阅 | nib:TTCalSubscriptionPreferenceViewController,TTCalSubAccountsDetailViewController; label:Manage Subscriptions,Unsubscribe | High | List, resubscribe, unsubscribe. | — |
| `INT-11` | Calendar authorization expiry handling | 日历授权过期处理 | label:Authorization for calendar '%@' has expired. Please reauthorize it,Calendar_%@_Expired_Tips,Reauthorize | High | Re-auth prompts. | — |
| `INT-12` | Notion two-way sync | Notion 双向同步 | label:Notion Integration,Sync with Notion,Open in Notion,integrate_with_notion_premium_message | High | Premium; database mapping. | — |
| `INT-13` | MCP servers / CLI | MCP 服务器/命令行 | label:MCP Servers,MCP Servers Desc %@,%@ CLI Desc,Use %@ from the terminal, or your own AI Agent | High | Local automation surface (potentially usable). | — |
| `INT-14` | Email to task | 邮件创建任务 | label:Add tasks via email,Add tasks to %@ from email | High | Premium: secret email address. | — |
| `INT-15` | Safari web clipper extension | Safari 网页剪藏扩展 | plist:TickTick.Safari.Extension.appex,NSExtensionPointIdentifier com.apple.Safari.extension | High | Save page as task. | — |
| `INT-16` | Services menu integration | 系统服务菜单 | plist:NSServices Add to TickTick; label:Add to TickTick,ServicesMenu.strings | High | Select text → Services → Add to TickTick. | — |
| `INT-17` | AppleScript support | AppleScript 脚本支持 | plist:OSAScriptingDefinition TickTick.sdef; sdef:today tasks,next7days tasks,tasks in,search tasks,projects,start pomo,add task,toggle task | High | Full scripting suite. | — |
| `INT-18` | Spotlight indexing | Spotlight 索引 | class:TTSpotlightContentProvider,TTSpotlightUpdateCoordinator | High | Tasks searchable in Spotlight. | — |

### 3.26 ImportExport — 导入、导出、打印

| ID | Feature (EN) | 中文标签 | Evidence | Conf. | UI/UX notes | Data model hints |
|---|---|---|---|---|---|---|
| `IMP-01` | Export tasks as Markdown | 导出 Markdown | label:Export Markdown,export_markdown | High | Per-list or filtered export. | — |
| `IMP-02` | Export tasks as plain text / CSV-like | 导出纯文本 | label:Export Plain Text,export_plain_text | High | Plain text export. | — |
| `IMP-03` | Export format picker | 导出格式选择 | nib:TTTaskExportPreviewWindowController,TTTaskExportFormat,TTTaskExportDocument | High | Preview before export. | — |
| `IMP-04` | Export preview | 导出预览 | nib:TTTaskExportPreviewTextView,TTTaskExportPreviewWindowController | High | Shows rendered output. | — |
| `IMP-05` | Print task list | 打印任务列表 | nib:TTTaskListPrintView,TTTaskDetailPrintView,TTSummaryPrintView,TTAttributedPrintLayoutManager | High | Print title only or title+content. | — |
| `IMP-06` | Print options (title only / title & content) | 打印选项 | label:Print Title Only,Print Title & Content | High | Two print modes. | — |
| `IMP-07` | Import holidays | 导入节日 | label:Import Holiday,import_holidays,Official Holidays | High | Holiday calendar import. | — |
| `IMP-08` | Export habit data | 导出习惯数据 | label:habit_export_succeeded,habit_export_failed,habit_daily_max_export_time | High | Habit CSV/export; 3/day. | — |
| `IMP-09` | Export limits | 导出次数限制 | label:Daily maximum export number is 3 | Medium | Rate limit. | — |
| `IMP-10` | Open exported file in Finder | 在 Finder 中查看 | label:Show in Finder,The file is saved in the "Downloads" folder | High | Post-export action. | — |

### 3.27 Automation — AppIntents、Siri、Shortcuts、URL Scheme、Widget、服务菜单

| ID | Feature (EN) | 中文标签 | Evidence | Conf. | UI/UX notes | Data model hints |
|---|---|---|---|---|---|---|
| `AUT-01` | AppIntents: add task (Siri/Shortcuts) | Siri/快捷指令添加任务 | plist NSUserActivityTypes TTAddTaskIntent; appintents TTAddTaskIntent(title,desc,taskType,priority,tags,project,date,isAllDay,reminder,startDate,endDate) | High | Core automation action. | — |
| `AUT-02` | AppIntents: add multiple tasks | 批量添加任务意图 | plist:TTAddTasksIntent | High | Multiple titles. | — |
| `AUT-03` | AppIntents: add task to calendar | 添加任务到日历意图 | plist:TTAddTaskToCalendarIntent | High | Creates calendar event. | — |
| `AUT-04` | AppIntents: view tasks / view project | 查看任务/清单意图 | appintents TTViewTasksIntent(project); plist:TTViewProjectIntent,TTViewTasksIntent | High | Opens filtered list. | — |
| `AUT-05` | AppIntents: get tasks from list | 从清单获取任务 | plist:TTGetTasksFromListIntent; intent TTTaskListIntent | High | Returns task list to Shortcuts. | — |
| `AUT-06` | AppIntents: open list / open calendar | 打开清单/日历 | plist:TTOpenListIntent,TTOpenCalendarIntent; enum TTIntentCalendarTypeAppEnum(month,oneDay,week,agenda) | High | Navigation intents. | — |
| `AUT-07` | AppIntents: open smart list / tag / folder | 打开智能清单/标签/文件夹 | intent TTOpenListIntent with entities TTIntentSmartList/Tag/Folder; label:Open ${type} ${tag} | High | Entity-based navigation. | — |
| `AUT-08` | AppIntents: check in habit | 习惯打卡意图 | plist:TTCheckinHabitIntent; intent CheckHabitIntent; label:Checkin ${habit},Punch in ${habit} | High | Habit automation. | — |
| `AUT-09` | AppIntents: start pomo / focus | 开始专注意图 | appintents TTStartPomoWithDurationIntent(focusType,pomoDuration,timer,task); plist:TTStartPomoWithDurationIntent | High | Start pomo/stopwatch/timer. | — |
| `AUT-10` | AppIntents: simple action | 简单操作意图 | plist:TTSimpleActionIntent | Medium | Generic action intent. | — |
| `AUT-11` | AppIntents: calendar grid / week view intents | 日历视图意图 | plist:TTCalendarGridViewIntent,TTWeekViewIntent; widget extension | High | Widget configuration intents. | — |
| `AUT-12` | AppIntents: matrix view intent | 四象限视图意图 | plist:TTMatrixViewIntent | High | Widget configuration. | — |
| `AUT-13` | AppIntents: habit view intent | 习惯视图意图 | plist:TTHabitViewIntent | High | Widget configuration. | — |
| `AUT-14` | AppIntent entities (task/list/folder/tag/smart list/timer) | 意图实体 | appintents entities TTIntentTaskAppEntity,TTIntentListAppEntity,TTIntentFolderAppEntity,TTIntentTagAppEntity,TTIntentSmartListAppEntity,TTIntentTimerAppEntity,TTIntentUnifiedListAppEntity | High | Shortcuts parameter pickers. | — |
| `AUT-15` | AppIntent enums (priority/date/type/status/focus type) | 意图枚举 | appintents enums TTIntentPriorityAppEnum,TTIntentDateAppEnum,TTIntentTaskTypeAppEnum,TTIntentTaskStatusAppEnum,TTIntentFocusTypeAppEnum,TTIntentFindContentAppEnum | High | Constrained parameter values. | — |
| `AUT-16` | Siri phrase templates | Siri 短语 | AppShortcuts.strings: Adding a Task to ${applicationName}, What tasks in ${applicationName} need to be done today, Start Focus Timer in ${applicationName}, Open ${applicationName} Calendar, Complete ${habit} in ${applicationName}, Start Countdown in ${applicationName} | High | Localized phrase set. | — |
| `AUT-17` | Handoff (NSUserActivityTypeBrowsingWeb + com.ticktick.handoff.view) | Handoff 接力 | plist NSUserActivityTypes com.ticktick.handoff.view,NSUserActivityTypeBrowsingWeb | High | Continuity across devices. | — |
| `AUT-18` | URL schemes: ticktick://, dida://, com.TickTick.task | URL Scheme | plist CFBundleURLSchemes ticktick,dida,com.TickTick.task,com.ticktick.task | High | Deep links into tasks/lists. | — |
| `AUT-19` | Widgets: task list | 任务小组件 | widget:MainWidget,TTTaskListIntent | High | WidgetKit. | — |
| `AUT-20` | Widgets: calendar week/grid | 日历小组件 | widget:TTCalendarGridViewWidget,TTCalenadrWeekAppIntentProvider | High | WidgetKit. | — |
| `AUT-21` | Widgets: habit / matrix / countdown / AI assistant | 其他小组件 | widget:TTHabitViewIntent,TTMatrixViewIntent,TTCountdownListIntent,TTAIAssistantWidget | High | WidgetKit. | — |
| `AUT-22` | AppleScript commands | AppleScript 命令 | sdef: today tasks,next7days tasks,tasks in,search tasks,projects,start pomo,add task,toggle task | High | Scriptable read/add/toggle. | — |
| `AUT-23` | Services menu: Add to TickTick | 服务菜单：添加到 TickTick | plist NSServices NSMessage addTaskWithText; NSSendTypes NSStringPboardType | High | Text selection → task. | — |

### 3.28 Onboarding — 欢迎、引导、帮助、空状态

| ID | Feature (EN) | 中文标签 | Evidence | Conf. | UI/UX notes | Data model hints |
|---|---|---|---|---|---|---|
| `ONB-01` | Welcome window | 欢迎窗口 | nib:TTWelcomeWindowController,TTWelcomeViewController,TTWelcomeFeaturesViewController | High | First-launch feature tour. | — |
| `ONB-02` | Feature carousel (reminders/calendar/matrix/pomo/habit) | 功能引导轮播 | label:login_bannner_title_new_0..4 | High | Five value propositions. | — |
| `ONB-03` | Beginner guidance | 新手引导 | nib:TTBeginnerGuidanceViewController,TTBeginnerGuidanceHelper | High | Step-by-step first-run guide. | — |
| `ONB-04` | User guide window | 使用指南 | nib:TTUserGuideWindowController,TTGuideContentsViewController | High | In-app manual. | — |
| `ONB-05` | New feature prompt | 新功能提示 | nib:TTNewFeaturePromptWindowController,TTNewFeatureToolTipViewController,TTNewFeaturePrompter | High | Contextual feature discovery. | — |
| `ONB-06` | Operation guide tooltips | 操作引导气泡 | nib:TTArrowToolTipViewController,TTToolTipViewController | High | Coach marks. | — |
| `ONB-07` | Help Center link | 帮助中心 | label:Help Center,Help,Visit Homepage; menu:Help Center | High | External help. | — |
| `ONB-08` | Feedback submission | 反馈与建议 | label:Feedback,Feedback submitted,Submit feedback | High | In-app feedback. | — |
| `ONB-09` | Empty-state guidance | 空状态引导 | label:Have some brilliant ideas? Tap the input box to write them down.,No tasks here.,Click the input box to add | High | Contextual empty states with CTA. | — |
| `ONB-10` | Split-view guide | 分屏引导 | label:split_view_guide,split_view_feature_desc | High | Explains drag-to-calendar. | — |

### 3.29 Data — 从本地 schema 反推的数据模型提示

| ID | Feature (EN) | 中文标签 | Evidence | Conf. | UI/UX notes | Data model hints |
|---|---|---|---|---|---|---|
| `DAT-01` | Task record fields (51 columns) | 任务表字段（51 列） | schema ZTTTASK: title,content,description,startDate,endDate,allDay,priority,status,progress,parentId,childIds,projectId,tags,repeatRule,repeatFrom,repeatTaskId,timeZoneName,collapsed,floating,sortOrder,pinnedDate,completionDate,deletionStatus,kind,taskType,commentCount,assignee,closedUserId | High | Rich task entity; sync columns can be dropped locally. | ZTTTASK |
| `DAT-02` | Checklist item entity | 检查事项实体 | schema ZTTCHECKLISTITEM: title,status,startDate,allDay,completionDate,sortOrder,task FK | High | Separate from task rows. | ZTTCHECKLISTITEM |
| `DAT-03` | Project (list) entity | 清单实体 | schema ZTTPROJECT: name,color,kind,viewMode,kanbanMode,sortType,sortOption,showType,showsInSmartList,closed,inbox,muted,reminderType,permission,teamId,sortOrder,zoomLevel | High | List configuration. | ZTTPROJECT |
| `DAT-04` | Project group (folder) entity | 文件夹实体 | schema ZTTPROJECTGROUP: name,expanded,showAll,sortOrder,sortType,viewMode,sortOption,teamId | High | Folder entity. | ZTTPROJECTGROUP |
| `DAT-05` | Tag entity | 标签实体 | schema ZTTTAG: name,label,color,parentId,parentName,sortOrder,viewMode,sortOption,collapsed | High | One-level tag hierarchy. | ZTTTAG |
| `DAT-06` | Filter (smart list) entity | 过滤器实体 | schema ZTTFILTER: name,rule,sortOrder,sortType,viewMode,sortOption | High | Rule is serialized JSON. | ZTTFILTER |
| `DAT-07` | Column/section entity | 分组/看板列实体 | schema ZTTCOLUMN: name,sortOrder,isCompleted,projectId | High | Sections and kanban columns. | ZTTCOLUMN |
| `DAT-08` | Habit entities | 习惯实体 | schema ZTTHABIT,ZTTHABITCHECKIN,ZTTHABITRECORD,ZTTHABITSKIP,ZTTHABITCHECKCYCLE,ZTTHABITSETTINGS | High | Check-in/record/cycle tables. | ZTTHABIT* |
| `DAT-09` | Focus/pomo entities | 专注实体 | schema ZTTPOMOD,ZTTPOMOSETTINGS,TTTaskAIRecord | High | Focus records + settings. | ZTTPOMOD |
| `DAT-10` | Calendar subscription entities | 日历订阅实体 | schema ZTTCALSUBSCRIPTIONACCOUNT/CALENDAR/EVENT/PROJECT/ARCHIVEREVENT | High | Read-only external events. | ZTTCALSUBSCRIPTION* |
| `DAT-11` | Repeat instance entity | 重复实例实体 | schema ZTTREPEATINSTANCE,ZTTREPEATINSTANCEFETCHFLAG | High | Materialized occurrences. | ZTTREPEATINSTANCE |
| `DAT-12` | Sort order tables per dimension | 多维度排序表 | schema ZTTSORTORDER,ZTTTASKDUEDATESORTORDER,ZTTTASKPRIORITYSORTORDER,ZTTTASKTAGSORTORDER,ZTTTASKPROJECTSORTORDER,ZTTPROJECTPINNEDSORTORDER | High | Separate order per sort mode. | ZTT*SORTORDER |
| `DAT-13` | User settings entity | 用户设置实体 | schema ZTTUSERSETTINGS,ZTTUSER | High | Local preferences persisted in DB. | ZTTUSERSETTINGS |
| `DAT-14` | SQLite/GRDB storage | GRDB 本地数据库 | framework TTGRDBPod; doc REVERSE_ENGINEERING.md | High | Local store, no cloud dependency. | — |
| `DAT-15` | Soft delete / trash model | 软删除/垃圾桶模型 | schema ZTTTASK.ZDELETIONSTATUS; label:Trash,Restore,Delete Forever | High | Deletion status flag + trash view. | ZTTTASK.ZDELETIONSTATUS |

---

## 4. Settings inventory (condensed)

TickTick keeps settings in a tabbed window (`TTSettingsWindowController`). The tabs and their load-bearing options:

| Tab | Nib / class | Options found |
|---|---|---|
| Account | `TTAccountPreferencesViewController` | sign-in state, profile, subscription entry, delete account |
| General | `TTSettingsMoreViewController`, `TTFuncPreferencesDateTimeViewController` | language, time format, start week on, launch at login, show Dock icon, mini window, input box, quick add |
| Appearance | `TTAppearanceSettingsViewcontroller`, `TTThemePreferencesViewController` | theme, theme color, app icons, custom theme editor, interface style (flat/classic/modern), auto dark mode |
| Display | `TTDisplayPreferencesViewController` | font size, sidebar count, list colors, list display defaults |
| Notifications | `TTNotificationPreferenceViewController` | notification style, email notifications, reminder ringtone, default reminders (all-day / timed), shared-list defaults |
| Shortcuts | `TTShortcutsPreferenceViewController`, `TTShortcutsSettingsViewcontroller` | global vs in-app hotkeys, per-action rebinding, Siri shortcuts |
| Integrations & Import | `TTIntegrationsAndImportPreferenceViewController` | local calendar, CalDAV/iCloud/Exchange/Google/Outlook, URL subscription, Notion, holiday import |
| Premium | `TTPremiumPreferencesViewController` | plan, pricing, manage/cancel, restore, order history |
| About | `TTAboutPreferenceViewController` | version, help, homepage, copyright, release notes |
| Features | `TTFeatureModulesViewController` | enable/disable Calendar, Habit, Pomo, Countdown, Matrix, Sticky, split view |

Cross-cutting preferences recovered as strings (all `confirmed-ui-label`):

- **Date & time:** `Time Format` (12/24h), `Start Week on`, `Time Zone Settings`, `Additional Time Zone`, `Fixed Time Zone` vs `Floating Time`, `Show Lunar Calendar`, `Show Holidays`, `Show Week Numbers(W)`, `Show Weekends`.
- **Task defaults:** `Default List`, `Default Priority`, `Default Tag`, `Default Date` / `Default Date Mode`, `Default Reminders (All day task)`, `Default Reminders (Due time task)`, `New task settings`.
- **Input:** `Smart Date Parsing`, `Smart Recognition`, `Tag Parsing`, `URL Parsing`, `Remove Tags in Task Name`, `Keep tags in task name`, `Input Box Setting`.
- **Views:** `Show Completed`, `Show Notes`, `Show Checklist Item`, `Show Task Hierarchy`, `Show Overview`, `Show Checkbox`, `Show Task Time`, `Show Item Icons`, `Overdue Section shows at`, `Show quick add bar`, `Show Input Box`.
- **Focus:** `Enable Pomo Timer`, `Pomo Duration`, `Short/Long Break Duration`, `Pomos per long break`, `Auto Mode`, `Auto-Pomo Cycle`, `Pomo-ending Sound`, `White Noises`, `Focus Window Setting`, `Sync Across Devices`, "end focus when switching apps".
- **Habit:** `Auto pop-up of habit log`, `Do not show habit log`, per-habit reminders, habit sections.
- **Sticky:** `Sticky Style`, `Sticky Color`, `Sticky Font`, `Sticky Spacing`, `Restore Default Size when arranging`.

---

## 5. Menu inventory (`MainMenu.nib`)

Recovered menu titles in order. Key equivalents are stored in the nib as `NSKeyEquiv` but are not decodable from the compiled archive; the shortcut column is filled only where localization confirms it.

| Menu | Items |
|---|---|
| **TickTick** (app) | About TickTick · Preferences… · Check for Updates… · Services ▸ · Hide TickTick · Hide Others · Show All · Quit TickTick |
| **File** | New Task (Add Task) · Open "Pomodoro" · Main Window · Close Window · Print… |
| **Edit** | Undo · Redo · Cut · Copy · Paste · Select All · Spelling ▸ (Correct Spelling Automatically / Check Grammar With Spelling / Check Spelling While Typing) · Speech ▸ (Start Speaking / Stop Speaking) |
| **List** | Open "Today" · Open "Tomorrow" · Open "Next 7 Days" · Open "All" · Open "Inbox" · Open "Assignee" · Open "Calendar" · Open "Completed" · Open "Habit" · Open "Matrix" · Open "Summary" · Open "Trash" |
| **Task** | Set Date · Set Today · Set Tomorrow · Set Next Week · Clear Date · Set No/Low/Medium/High Priority · Complete Task |
| **Window** | Minimize · Zoom · Enter Full Screen · Bring All to Front |
| **Help** | Help Center · Visit Homepage |

Additional menu-ish surfaces: `Open Command Menu` (command palette), `Quick Access`, `Global Action`, and the status-item menu with Tasks / Calendar / Focus panels.

---

## 6. Shortcuts

### 6.1 Confirmed by localization

| Shortcut | Action | Evidence |
|---|---|---|
| `⌘↩` (Command+Enter) | Add task / add description | `Command+↩︎Add task`, `cmd_enter_add_task` |
| `⇧↩` (Shift+Enter) | Add description | `Shift+↩︎Add description` |
| `G` then `T` | Sequence shortcut shown in shortcuts UI | nib `TTShortcutsPreferenceCell` placeholder `G then T` |
| Global hotkey | Open Quick Add / main window | `Quick Add`, `Quick Add Description`, `shortcut_openclose_window` |
| Rebindable | Any action in Shortcuts settings | `shortcut_change_desc`, `shortcut_occupied_tips` |

### 6.2 Documented shortcut groups

| Group | Description |
|---|---|
| Navigation | "Easy access to features, settings, and more." |
| Switch Views | "Easily switch views in the list and calendar." |
| Quick Add | "Type these shortcuts into the task field to quickly add details like date, label, and list." |
| Edit Task | "These shortcuts only work when your cursor is on the task." |
| Global | "Shortcuts that can respond even when the app is in the background." |

> **Unknown:** exact key combinations for the ~40 in-app actions. They live in `MainMenu.nib` / `TTShortcutsListModel` as `NSKeyEquiv` values and need a manual UI pass or a NIBArchive decoder to extract.

---

## 7. Empty states

| Surface | EN | 中文 |
|---|---|---|
| List, no tasks | "No tasks here." / "Have no idea where to organize the tasks? Add them here." | 在输入框中记下来 |
| Today, all done | "It's all clear today" | 今天的任务都完成了 |
| Today, no tasks | "No tasks today" | 今天没有任务 |
| Tomorrow, no tasks | "No tasks tomorrow" | 明天没有任务 |
| Next 7 days | "No tasks for the next 7 days" | 最近7天没有任务 |
| Completed | "No tasks completed yet" | — |
| Filter | "No tasks in this filter" | — |
| Assigned to me | "No tasks assigned to me" | 没有分配给我的任务 |
| Trash | "Trash can is tidy" | 垃圾桶很整洁 |
| Search | "Nothing found" / "What do you want to search" | 没有找到相关内容 |
| Notes | "No notes" / "No notes here." | — |
| Habits | "You have a free day" | 今天没有要打卡的习惯哦 |
| Habits done | "Today's habits are all done." | 今天的习惯都完成了 |
| Focus records | "No focus record yet" | — |
| Countdowns | "Keep track of every special day." / "Track memories and upcoming moments." | 记录每一个重要日子 |
| Timers | "No timer yet" / "No archived timers" | — |
| Templates | "No templates saved yet" | — |
| Notifications | "No notifications" / "No reminders for today" | — |
| Network | "Oops, network error" | — |
| Weekly review | "Have a nice weekend" / "It's late, rest early" / "Relax with a cup of tea" | — |

Design pattern: every empty state pairs a **short emotional headline** with a **contextual CTA** (add task / open input box / switch list).

---

## 8. Error messages (representative, not exhaustive)

| Category | Message pattern | 中文 |
|---|---|---|
| Validation | "The name is empty." / "Please enter a title" | 名称不能为空 |
| Validation | "This list name already exists" / "This tag name already exists" / "This view name already exists" | 名称已存在 |
| Validation | "List name can't contain \ / " # : * ? < > and |." | 名称包含非法字符 |
| Limits | "Sorry, you can add up to %d habits. Archive some to add more." | 习惯数量已达上限 |
| Limits | "Sorry, you can have up to %d countdowns." | 倒数日数量已达上限 |
| Limits | "Add up to %d reminders to each task." | 每个任务最多 N 个提醒 |
| Limits | "10MB size limit per file" / "20MB …" / "50MB …" | 单文件大小限制 |
| Attachments | "File type is not supported. Support images, records & documents only." | 文件类型不支持 |
| Recurrence | "Lunar dates only support repeats like every n years/months/weeks/days." | 农历仅支持… |
| Recurrence | "There is %d incompleted cycle before this recurrence. Do you want to deal with it?" | 此前有未完成周期 |
| Hierarchy | "After linking to the parent task, the hierarchy will reach its limit." | 任务层级已达上限 |
| Sync/network | "Task network error — Sorry, can't find this task due to network error." | 网络异常 |
| Database | "Database Is Busy — Another TickTick instance may be running or upgrading the database." | 数据库正被占用 |
| Data | "Abnormal data detected" / "Clear And Restart" | 检测到异常数据 |
| Permissions | "Local calendar authorization failed" / "Authorization for calendar has expired. Please reauthorize." | 日历授权失败/过期 |
| Payment | "Purchase Failed" / "Subscription Payment Failed" | 购买失败 |

---

## 9. Onboarding and help

- **Welcome window** (`TTWelcomeWindowController`) with a feature carousel: reminders/repeats, calendar, Eisenhower matrix, pomo, habits.
- **Beginner guidance** (`TTBeginnerGuidanceViewController`) — step-by-step first run.
- **User guide window** (`TTUserGuideWindowController`) — in-app manual.
- **New-feature prompter** (`TTNewFeaturePromptWindowController`, `TTNewFeatureToolTipViewController`) — contextual discovery.
- **Coach marks** (`TTArrowToolTipViewController`, `TTToolTipViewController`).
- **Help Center** external link + **Feedback** form.

---

## 10. Notification model

| Class | Examples | Channel |
|---|---|---|
| Task reminders | due-time reminders, all-day reminders, checklist-item reminders | local notification (+ email on premium) |
| Snooze | 15m / 30m / 1h / 3h / tomorrow / custom until | local notification |
| Shared-list activity | task assigned, completed, reopened, won't-do, member joined/left, mention, comment | in-app notification center |
| Team events | invited to team, joined, declined, removed, team expired | in-app + email |
| System | calendar authorization expired, app update available, database busy | alert / toast |
| Focus | pomo ended, break ended, stopwatch auto-stopped | local notification + sound |
| Habit | daily habit reminder, goal achieved | local notification |

Notification style is configurable (`Style of notification`, `settings_notification_style`), and the app holds the `time-sensitive` entitlement.

---

## 11. Import / export / print

| Capability | Direction | Evidence |
|---|---|---|
| Export Markdown | out | `Export Markdown`, `export_markdown` |
| Export Plain Text | out | `Export Plain Text`, `export_plain_text` |
| Export preview | out | `TTTaskExportPreviewWindowController`, `TTTaskExportFormat` |
| Print (title only / title + content) | out | `Print Title Only`, `Print Title & Content`, `TTTaskListPrintView` |
| Habit export | out | `habit_export_succeeded`, `habit_daily_max_export_time` |
| Import holidays | in | `Import Holiday`, `import_holidays` |
| Calendar subscription (ICS/CalDAV) | in | `Subscribe to third-party calendars`, `Add CalDAV Account` |
| Clipboard → tasks | in | `Batch Add Tasks`, clipboard import variants |
| CSV import | — | **Not found.** No CSV import surface in this build. |

---

## 12. Widgets, Siri, Shortcuts (summary)

Full detail in `TICKTICK_AUTOMATION.md`. Headlines:

- **AppIntents actions:** `TTAddTaskIntent`, `TTAddTasksIntent`, `TTAddTaskToCalendarIntent`, `TTViewTasksIntent`, `TTViewProjectIntent`, `TTGetTasksFromListIntent`, `TTOpenListIntent`, `TTOpenCalendarIntent`, `TTCheckinHabitIntent`, `TTStartPomoWithDurationIntent`, `TTSimpleActionIntent`, `CheckTaskIntent`, plus widget-configuration intents.
- **Entities:** Task, List, Folder, Tag, Smart List, Timer, Unified List.
- **Enums:** priority, date (none/today/tomorrow/nextMonday/nextMonth), task type, task status, focus type (pomodoro/stopwatch/timer), calendar type (month/oneDay/week/agenda).
- **Widgets:** task list, calendar week/grid, habit, matrix, countdown, AI assistant.
- **URL schemes:** `ticktick://`, `dida://`, `com.TickTick.task`, `com.ticktick.task`.
- **AppleScript:** `today tasks`, `next7days tasks`, `tasks in`, `search tasks`, `projects`, `start pomo`, `add task`, `toggle task`.
- **Services:** "Add to TickTick" (`addTaskWithText`, accepts `NSStringPboardType`).

---

## 13. Data model hints

See the `Data` domain rows and `docs/reverse-engineering/schema.md`. The load-bearing implication for Veyra:

1. `ZTTTASK` (51 columns) is a **superset**: it mixes behaviour fields with sync/team fields. Veyra can keep ~25 behaviour fields and drop `ZSYNCSTATUS`, `ZETAG`, `ZACCOUNTID`, `ZASSIGNEE`, `ZCOMMENTCOUNT`, `ZTEAM*`.
2. `ZTTCHECKLISTITEM` is a separate entity, not a task with a parent flag. Checklist items carry their own date, all-day, completion, sort order.
3. `ZTTCOLUMN` serves both **list sections** and **kanban columns**.
4. `ZTTREPEATINSTANCE` materializes occurrences; this is how "show future cycles" and per-occurrence edits work.
5. Per-dimension sort tables (`ZTTTASKDUEDATESORTORDER`, `ZTTTASKPRIORITYSORTORDER`, …) mean **sort order is stored per sort mode**, not as a single `sortOrder`.
6. `ZTTFILTER.ZRULE` is a serialized rule; filters are queries, not lists.

---

## 14. Unknowns / could not confirm

| # | Unknown | Why | How to resolve |
|---|---|---|---|
| U-01 | Exact keyboard shortcuts for ~40 in-app actions | `MainMenu.nib` is compiled; `NSKeyEquiv` not decoded | Manual UI pass, or a NIBArchive value-table decoder |
| U-02 | Whether "Note" and "Task description" are the same storage | `ZTTTASK.ZKIND` suggests one table; UI distinguishes them | Inspect a note and a task in the app |
| U-03 | Exact drag targets in calendar (resize vs move) | Not expressible in strings | Manual test |
| U-04 | Whether checklist items can have their own reminder on free tier | Copy says "Upgrade to Premium" for check-item reminders | Manual test |
| U-05 | Real limits (lists/tasks/habits/countdowns/reminders) per tier | Copy shows `%d` placeholders | Manual test or account probe |
| U-06 | Whether "Timeline" is premium-only | Copy is an upgrade prompt | Manual test |
| U-07 | Behaviour of "Floating Time" vs "Fixed Time Zone" across DST | Two settings interact | Manual DST test |
| U-08 | Whether templates can include subtasks/checklist | Copy says "content and tags" only | Manual test |
| U-09 | Whether the Safari extension is still functional | Extension ships, but Safari 18+ may require new API | Manual test |
| U-10 | Whether MCP/CLI is enabled in this build | Labels exist, but no server binary found | Inspect runtime |
| U-11 | Whether CSV import exists anywhere | No labels found | Manual check of Import menus |
| U-12 | Exact set of languages (46 `.lproj` dirs) vs UI-selectable languages | `Language` label only | Manual check |

---

## 15. Coverage self-assessment

- **596 feature rows** across **29 domains**.
- **510 High / 80 Medium / 6 Low** confidence.
- Every label in `Localizable.strings` that names a discrete user-facing capability has at least one row; pure formatting strings (`the 3rd Friday`, `Oct Last day`), marketing copy, and payment/legal boilerplate are intentionally collapsed into parent rows.
- The weakest areas are **exact interaction details** (drag, hover, animation) and **shortcut keys**, both of which need a manual UI pass.

---

## 16. What this means for Veyra

Veyra V1.0 should treat this inventory as a **coverage checklist**, not a spec. Recommended reading order:

1. `Task`, `Subtask`, `Recurrence`, `Reminder` — the daily-use core; get these to parity first.
2. `List`, `View`, `Tag`, `Filter`, `Search` — information architecture and retrieval.
3. `Calendar`, `Habit`, `Focus`, `Countdown` — the modules that make TickTick feel complete.
4. `Note`, `Template`, `Matrix`, `Sticky`, `Summary` — differentiators.
5. `Settings`, `Automation`, `Integration` — platform integration quality.
6. `Account`, `Collab`, `AI` — **explicitly Cut** per `V1_PRINCIPLE.md`; record as known gaps, do not fake.

Every row that is Cut must still appear in the Veyra backlog with status `Cut`, so the parity ledger is complete.
