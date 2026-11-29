# TickTick macOS 公开功能全景（Public Feature Inventory）

| 项目 | 内容 |
|---|---|
| 研究对象 | TickTick / 滴答清单 macOS 8.2.50（build 926），并对照 App Store 当前 8.2.60 |
| 研究日期 | 2026-11-28 |
| 研究角色 | Public-source research + read-only UI audit |
| 证据等级 | A = 官方文档/定价页；B = App Store 元数据/版本历史；C = 只读 UI 观察；D = 静态元数据（Info.plist/REA） |
| 条目规模 | 351 条功能条目，16 个功能域 |
| 边界 | 只记录行为、信息架构、交互模式；不复制代码、图标、文案、图片、名称 |

> 与 `TICKTICK_STATIC_INVENTORY.md` 的关系：静态清单来自本地化字符串、nib、符号和表结构（596 行，偏“存在什么”）；本清单来自官方公开资料与只读 UI 走查（351 行，偏“行为是什么、用户怎么用”）。两者互补，不互相替代。

> 本文是 Veyra V1.0「穷尽滴答清单」研究的公开资料部分。它不替代 `TICKTICK_UI_AUDIT.md` 的界面走查，也不替代 `TICKTICK_DATA_MODEL.md` 的数据模型。三份文档共同构成 V1.0 的需求输入。

---

## 1. 研究方法与证据等级

### 1.1 公开来源

1. **App Store**：中国区（`dida365` 品牌）与美国区（`TickTick` 品牌）的 Mac 应用描述、评分、语言、版本历史。
2. **官方帮助中心**：`help.dida365.com`（98 篇中文文章）与 `help.ticktick.com`（97 篇英文文章）。帮助中心是本次研究的主要行为来源，覆盖任务、日历、四象限、专注、习惯、倒数日、协作、导入、快捷键等。
3. **官方功能页 / 首页**：`dida365.com`、`ticktick.com`、`/about/features`。
4. **官方定价页**：`/about/upgrade`，给出免费版与高级版的硬性额度。
5. **Open API 文档**：`developer.dida365.com/docs/openapi.md` 与 `developer.ticktick.com/docs/openapi.md`，用于字段、枚举、关系和 RRULE/提醒格式。
6. **应用包元数据**：`Info.plist` 中的 URL scheme、Services、NSUserActivityTypes、AppleScript 定义等（只读，不反编译代码）。
7. **只读 UI 走查**：见 `TICKTICK_UI_AUDIT.md`。不修改用户数据、不创建/删除任务、不改设置、不退出登录。

### 1.2 证据等级

| 等级 | 含义 | 用法 |
|---|---|---|
| A | 官方帮助/定价/API 明确写出 | 可直接作为行为规格 |
| B | App Store 描述、版本历史、商店元数据 | 可作为功能存在性与版本差异证据 |
| C | 本机只读观察（截图/菜单/AX 树） | 可作为当前构建的 UI 证据 |
| D | 静态元数据（Info.plist、bundle 结构、REA 符号） | 只能证明“存在”，不能证明“可用” |

### 1.3 复述原则

- 本文所有描述均为**改写后的行为说明**，不是原文翻译。
- 短标签（如 “Kanban View”）仅作为证据引用。
- 不记录用户个人任务、清单名称、账号信息。
- 截图只保存在 `/tmp` 或 `docs/research/screenshots/`（git-ignored），不提交。

---

## 2. 版本与地区差异

### 2.1 版本

| 项 | 值 |
|---|---|
| 本机安装 | 8.2.50（build 926） |
| App Store 当前 | 8.2.60（2026-11-24） |
| 最低系统 | macOS 12.0 |
| 架构 | Universal（x86_64 + arm64） |
| 语言 | 40+ 种（App Store 列表 42 个语言代码；bundle 内 46 个本地化记录） |
| 价格 | 免费下载 + 订阅高级版 |

### 2.2 中国区（dida365）与全球区（TickTick）

| 维度 | 中国区 dida365 | 全球区 TickTick |
|---|---|---|
| 品牌/域名 | 滴答清单，dida365.com | TickTick，ticktick.com |
| 订阅价格 | ¥139/年（定价页） | US$49.99/年（定价页） |
| 免费额度 | 9 清单、99 任务/清单、19 子项/任务、2 提醒、1 附件/天、5 习惯、5 倒数日 | 同左 |
| 特色集成 | 微信公众号/提醒、企业微信/钉钉/飞书日历、课表导入 | Notion、Spark、Telegram、Google/Outlook/iCloud/Exchange/CalDAV |
| 特色内容 | 成就值/勋章、常用专注、智能识别、持续提醒 | MCP、CLI、AI Voice、录音总结 |
| 日历语义 | 农历、法定工作日/节假日、农历重复 | 公历为主，支持多时区 |
| App Store 描述重点 | 微信、协作、AI、国内场景 | 多端同步、日历集成、MCP/CLI、AI |

> 结论：核心任务模型（任务/清单/标签/日历/重复/提醒）在两个地区一致；差异主要在**云端集成、支付渠道、地区日历语义和运营功能**。Veyra 作为 local-first 应用，应优先复刻“核心任务模型 + 本地日历 + 本地提醒 + 本地视图”，把地区差异记录为可选模块。

### 2.3 近期版本演进（App Store 版本历史）

| 版本 | 日期 | 关键变化 |
|---|---|---|
| 8.2.60 | 2026-11-24 | AI Assistant 桌面小组件、浮动按钮、快捷键、聊天置顶 |
| 8.2.50 | 2026-11-04 | 四象限多视图、按指派人过滤 |
| 8.2.40 | 2026-10-21 | 新增 AI Assistant |
| 8.2.20 | 2026-09-21 | Siri AI 创建任务（macOS 27） |
| 8.2.10 | 2026-09-18 | 修复与改进 |
| 8.2.01 | 2026-09-07 | 编辑器改进：隐藏格式标记、更多高亮色、标题折叠 |
| 8.2.00 | 2026-09-02 | 分组/排序新增创建时间、修改时间、最新优先 |
| 8.0.81 | 2026-08-26 | 同上 |
| 8.0.40 | 2026-04-13 | 倒数日：日计数选项、自定义重复（月末/年度特殊日期） |
| 8.0.21 | 2026-03-02 | 倒数日笔记 |
| 8.0.20 | 2026-02-10 | 深色模式自定义强调色 |
| 8.0.10 | 2026-01-28 | 8.0 改版：推荐任务、年视图、现代日历样式、习惯/倒数日自定义颜色 |

> 版本史说明：8.0 是一次信息架构与视觉重构；8.2 的重点是把“任务视图”扩展到“日历 + 四象限 + AI”。Veyra V1.0 应以 8.0 的信息架构为骨架，以 8.2 的多视图为增强目标，而不是逐版本追平 AI。

---

## 3. 官方免费 / 高版权益边界

来源：`https://ticktick.com/about/upgrade`、`https://dida365.com/about/upgrade`（访问日期 2026-11-28）。

| 能力 | 免费版 | 高级版 |
|---|---|---|
| 清单数 | 9 | 299 |
| 任务/笔记数 | 每清单 99 | 每清单 999 |
| 附件 | 1/天，单个 10 MB | 199/天，每任务 39 个，单个 20 MB |
| 检查项 | 每任务 19 | 每任务 199 |
| 提醒 | 每任务 2 个 | 每任务 5 个 |
| 共享成员 | 2 | 29 |
| 习惯 | 5 | 299 |
| 倒数日 | 5 | 299 |
| 日历视图 | 基础 | 完整 |
| 时间线视图 | 不含 | 含 |
| 第三方日历/集成 | 不含 | 含 |
| 四象限 | 基础 | 无限 |
| 小组件 | 基础 | 无限 |
| 主题 | 基础 | 无限 |
| 统计 | 基础 | 无限 |
| AI / MCP / CLI / 录音总结 | 不含 | 含 |

**对 Veyra 的意义**：Veyra 不做订阅，因此不应把“免费额度”当作产品限制；但要把高级版能力中的**本地可实现部分**（完整日历、时间线、无限清单、完整过滤、模板、统计）纳入 V1.0 目标，把**云能力**（同步、协作、AI、集成、支付）明确 Cut。这一点与 `V1_PRINCIPLE.md` 一致。

---


**来源代号**：

| 代号 | 含义 |
|---|---|
| `APP-US` | App Store 美国区描述/版本历史 |
| `APP-CN` | App Store 中国区描述/版本历史 |
| `PRICE-US` / `PRICE-CN` | 官方定价页（免费/高级额度） |
| `FEAT-US` / `FEAT-CN` | 官方功能页 |
| `API-US` / `API-CN` | Open API 文档 |
| `H-xxxxxxxx` | 帮助中心文章（完整 URL 见 §7.1 或 CSV） |
| `UI` | 本次只读 UI 走查（`TICKTICK_UI_AUDIT.md`） |
| `PLIST` | 应用包 `Info.plist` 元数据 |
| `SCHEMA` | 本机 `TTGRDBPod` 表结构（REA 提取） |
| `SYM` | REA 符号表（`docs/reverse-engineering/symbols.md`） |
| `DOC` | 其他官方文档 |

> 完整 URL、Mac 支持度、Veyra 优先级、备注见同目录 CSV：`ticktick_public_features.csv`。


## 4. 功能全景（351 条）

> 阅读方式：`ID` 用于 PRD/测试引用；`Free/Premium` 是官方文档或定价页给出的门槛；`Mac` 表示 macOS 8.2.50 是否支持（Yes/Partial/No）；`Veyra` 是建议优先级（P0/P1/P2/Cut），最终以 PRD 为准。


### Capture & Quick Add (23)

| ID | Feature | Behavior (paraphrased) | Src | Free/Premium | Mac | Veyra |
|---|---|---|---|---|---|---|
| TT-001 | Global quick add | A configurable global hotkey opens a compact capture window from any app; the task is saved without leaving the current context. | APP-US | Free | Yes | P0 |
| TT-002 | Inline add bar | Every list and smart list has a permanent input row at the top; Enter creates the task in that context. | H-6444c973 | Free | Yes | P0 |
| TT-003 | Description while adding (Shift+Enter) | Shift+Enter opens a description field inside the capture flow; ⌘Enter confirms the task with the description. | H-6444c973 | Free | Yes | P0 |
| TT-004 | Quick-add metadata chips | The capture popover exposes date, priority, and list chips plus an Add button, so a task can be filed without opening the detail editor. | APP-US | Free | Yes | P0 |
| TT-005 | Natural-language date parsing | Dates and times written in the title (for example, a relative day plus a clock time) are detected and proposed as the due date; the recognized chip can be removed. | H-64a3e436 | Free | Yes | P0 |
| TT-006 | Smart recognition toggle | Users can disable automatic date parsing globally if they prefer manual scheduling. | H-64a3e436 | Free | Yes | P0 |
| TT-007 | Task defaults | New tasks can inherit a default date, list, priority, and reminder, reducing repeated input. | H-6444c973 | Free | Yes | P1 |
| TT-008 | Quick-add dropdown actions | The input dropdown offers priority, attachment, and template insertion without leaving the capture row. | H-6444c973 | Free | Yes | P1 |
| TT-009 | Input box style | The capture row can switch between compact and expanded styles. | H-6444c973 | Free | Yes | P2 |
| TT-010 | Add from template | A saved template can be inserted while typing, or chosen from the input dropdown. | H-6444c970 | Premium | Yes | P1 |
| TT-011 | Paste multiple tasks | Pasting multiline text creates multiple tasks in one action. | H-6444c973 | Free | Yes | P1 |
| TT-012 | Add via email | Sending or forwarding email to a personal address creates a task from the message. | FEAT-US | Premium | Partial | Cut |
| TT-013 | Add via Siri / Shortcuts | Siri and Apple Shortcuts can create tasks and open smart lists. | H-6444c89b | Free | Partial | P1 |
| TT-014 | Add via URL scheme | A ticktick:// URL can add a task with title, dates, priority, list, content, and subtasks; x-callback-url is supported. | H-6444c89b | Free | Yes | P1 |
| TT-015 | macOS Services: Add to TickTick | Selected text in any app can be sent to TickTick through the system Services menu. | PLIST | Free | Yes | P1 |
| TT-016 | Add via widget | A widget button opens capture directly. | H-6444c792 | Free | Yes | P1 |
| TT-017 | Add via WeChat (CN) | Messages forwarded to the official WeChat assistant become tasks. | H-62c3ef21 | Free | Partial | Cut |
| TT-018 | Add via Telegram | A Telegram bot can create tasks from chat messages. | H-6a1e963d | Free | Partial | Cut |
| TT-019 | Voice add | Voice input transcribes a spoken task; recording mode keeps the audio and text on mobile. | H-6444c973 | Premium | No | Cut |
| TT-020 | AI voice capture | AI extracts dates, priorities, and multiple tasks from natural speech. | H-69cb93c9 | Premium | Partial | Cut |
| TT-021 | AI assistant task creation | A conversational assistant creates, breaks down, and organizes tasks. | H-6a9fd046 | Premium | Partial | Cut |
| TT-022 | Duplicate task | An existing task can be cloned as a starting point for a similar task. | H-6444c970 | Free | Yes | P0 |
| TT-023 | Convert note to task | A note can be converted into a task without re-typing. | H-6444c970 | Free | Yes | P1 |

### Task & Detail (39)

| ID | Feature | Behavior (paraphrased) | Src | Free/Premium | Mac | Veyra |
|---|---|---|---|---|---|---|
| TT-024 | Task title | A one-line title is the primary identifier; long titles wrap in list rows and remain editable in the detail pane. | H-6444c970 | Free | Yes | P0 |
| TT-025 | Task description | A long-form body holds notes, context, and rich text; it is separate from the title. | H-6444c970 | Free | Yes | P0 |
| TT-026 | Rich text formatting | Bold, italic, underline, highlight colors, and headings are available from a formatting toolbar. | H-6aaf89e5 | Free | Yes | P1 |
| TT-027 | Markdown input | Markdown syntax triggers the same styles while typing; existing formatting can be changed or removed. | H-6aaf89e5 | Free | Yes | P1 |
| TT-028 | Slash command menu | Typing / in the detail editor opens a command menu for headings, lists, attachments, subtasks, and more. | H-6aaf89e5 | Free | Yes | P1 |
| TT-029 | Collapsible headings | Long notes can collapse sections by heading so the editor stays navigable. | H-6aaf89e5 | Free | Yes | P2 |
| TT-030 | Task links | Typing [[ inserts a link to another task from a searchable dropdown. | H-6878affa | Free | Yes | P1 |
| TT-031 | Check items / subtasks | A task can switch between description text and a checklist; each item has its own completion state. | H-6444c970 | Free | Yes | P0 |
| TT-032 | Checklist item reminder | An individual check item can carry a reminder time. | H-6444c970 | Free | Yes | P1 |
| TT-033 | Five-level subtasks | Subtasks can contain subtasks up to five levels deep; every level supports the normal task fields. | H-6444c943 | Free | Yes | P1 |
| TT-034 | Expand/collapse subtasks | The parent row exposes a chevron to expand or collapse its children. | H-6444c943 | Free | Yes | P0 |
| TT-035 | Link/unlink parent task | A task can be attached to or detached from a parent without deleting either task. | H-6444c943 | Free | Yes | P1 |
| TT-036 | Drag to make subtask | Dragging a task slightly below and to the right of another nests it; dragging out unlinks it. | H-6878affa | Free | Yes | P1 |
| TT-037 | Four priority levels | Priority is none, low, medium, or high; the level is shown as a colored flag/bar. | H-6444c970 | Free | Yes | P0 |
| TT-038 | Due date and time | A task can have a date only or a date with a specific time. | H-6444c970 | Free | Yes | P0 |
| TT-039 | All-day task | A task can span a whole day without a clock time, rendered in the calendar's all-day lane. | H-6444c970 | Free | Yes | P0 |
| TT-040 | Duration (start and end) | A task can have a start and end time within one day or across multiple days. | H-6444c970 | Free | Yes | P0 |
| TT-041 | Multi-day duration | All-day mode can extend a task over one or more days. | H-6444c970 | Free | Yes | P0 |
| TT-042 | Move to list | A task can be moved to another list from the detail pane or a context menu, with list search. | H-6444c970 | Free | Yes | P0 |
| TT-043 | Tags | A task can carry multiple tags; tags can be created inline or selected from existing ones. | H-6444c94b | Free | Yes | P0 |
| TT-044 | Pin task | A pinned task stays at the top of its list for quick access. | H-6444c970 | Free | Yes | P1 |
| TT-045 | Progress percentage | A task can record a completion percentage; if check items exist, progress is computed from completed items. | H-6444c970 | Free | Yes | P1 |
| TT-046 | Attachments | Images, audio, files, and video can be attached to a task. | H-6444c970 | Freemium | Yes | P1 |
| TT-047 | Comments | Comments can be used as notes on a private task or as collaboration on a shared list. | H-6444c970 | Free | Yes | P2 |
| TT-048 | Copy task link | A deep link to the task can be copied and pasted into another task. | H-6444c970 | Free | Yes | P1 |
| TT-049 | Save as template | A task and its structure can be saved as a reusable template. | H-6444c970 | Premium | Yes | P1 |
| TT-050 | Task activities | A history view shows field changes and edits; useful for recovery and audit. | H-6444c970 | Free | Yes | P2 |
| TT-051 | Won't do | A task can be abandoned without deleting it; abandoned tasks live in a dedicated list and can be restarted. | H-6444c970 | Free | Yes | P1 |
| TT-052 | Restart abandoned task | A task marked won't-do can be returned to active status. | H-6444c970 | Free | Yes | P1 |
| TT-053 | Convert to note | A task can be converted into a note when the content is more reference than action. | H-6444c970 | Free | Yes | P1 |
| TT-054 | Start focus from task | A focus session can start from the task detail menu with a chosen duration. | H-6444c970 | Free | Yes | P1 |
| TT-055 | Customizable detail action menu | The detail pane's action menu can be reordered; unused actions can be unpinned. | H-6444c970 | Free | Yes | P2 |
| TT-056 | Task kind | Tasks can be plain text, notes, or checklist-style records. | API-US | Free | Yes | P1 |
| TT-057 | Floating / unscheduled task | A task can exist without a date and still be organized by list, tag, or project. | H-6444c929 | Free | Yes | P0 |
| TT-058 | Note indicator | A small icon marks tasks that contain a description or attachment. | UI | Free | Yes | P0 |
| TT-059 | Checkbox completion | Clicking the round checkbox completes the task; it can be reopened from Completed. | UI | Free | Yes | P0 |
| TT-060 | Complete multiple tasks | Multiple selected tasks can be completed in one action. | API-US | Free | Yes | P1 |
| TT-061 | Undo / redo | ⌘Z and ⇧⌘Z undo and redo recent changes. | UI | Free | Yes | P0 |
| TT-062 | Task default reminder | A default reminder can be applied to every new task. | H-6444c96d | Free | Yes | P1 |

### Recurrence (19)

| ID | Feature | Behavior (paraphrased) | Src | Free/Premium | Mac | Veyra |
|---|---|---|---|---|---|---|
| TT-063 | Daily repeat | Repeat every day or every N days from an anchor date. | H-6444c940 | Free | Yes | P0 |
| TT-064 | Weekly repeat | Repeat on selected weekdays, every week or every N weeks. | H-6444c940 | Free | Yes | P0 |
| TT-065 | Monthly repeat | Repeat on a day of month, the last day, or a specific weekday pattern. | H-6444c940 | Free | Yes | P0 |
| TT-066 | Yearly repeat | Repeat once a year on a calendar date. | H-6444c940 | Free | Yes | P0 |
| TT-067 | Custom repeat interval | Arbitrary intervals such as every 3 days or every 2 weeks are supported. | H-6444c940 | Free | Yes | P0 |
| TT-068 | Repeat by due date | The next occurrence is calculated from the original due date (repeatFrom 0). | API-US | Free | Yes | P0 |
| TT-069 | Repeat by completion date | The next occurrence is calculated from when the previous occurrence was completed, preserving the time of day (repeatFrom 1). | API-US | Free | Yes | P0 |
| TT-070 | Repeat by specific dates | A custom set of dates can define occurrences instead of a rule. | H-6444c940 | Free | Yes | P1 |
| TT-071 | Repeat ends on date | A recurrence can stop after a chosen end date. | H-6444c940 | Free | Yes | P0 |
| TT-072 | Repeat ends after N occurrences | A recurrence can stop after a chosen number of occurrences. | H-6444c940 | Free | Yes | P0 |
| TT-073 | Edit single occurrence | In the calendar, changing one occurrence offers an only-this-recurrence option. | H-6444c940 | Free | Yes | P1 |
| TT-074 | Show all repeat cycles | A calendar view option expands every future occurrence instead of only the next one. | H-6444c940 | Free | Yes | P1 |
| TT-075 | Remove repeat | The repeat rule can be cleared from the date editor without deleting the task. | H-6444c940 | Free | Yes | P0 |
| TT-076 | Repeat preview text | The editor summarizes the rule and next occurrence in natural language. | H-6444c940 | Free | Yes | P0 |
| TT-077 | Workday / holiday repeat | CN edition documents recurrence aligned to official working days and holidays. | FEAT-CN | Free | Yes | P2 |
| TT-078 | Lunar repeat | CN edition documents lunar yearly and monthly recurrence. | FEAT-CN | Free | Yes | P2 |
| TT-079 | Ebbinghaus repeat | CN feature page lists Ebbinghaus-curve repetition as a reminder option. | FEAT-CN | Premium | Yes | P2 |
| TT-080 | Repeat calendar default | The default calendar recurrence skips expired occurrences and advances to the next applicable one (repeatFrom 2). | API-US | Free | Yes | P0 |
| TT-081 | Repeat on countdowns | Countdowns support recurrence rules for recurring anniversaries. | H-680f3020 | Free | Yes | P1 |

### Reminders & Notifications (18)

| ID | Feature | Behavior (paraphrased) | Src | Free/Premium | Mac | Veyra |
|---|---|---|---|---|---|---|
| TT-082 | Multiple reminders | A task can carry several reminder triggers; free accounts allow 2, premium 5. | PRICE-US | Freemium | Yes | P0 |
| TT-083 | Custom reminder time | Any reminder can be set to an absolute date-time or a relative offset. | H-6444c96d | Free | Yes | P0 |
| TT-084 | Default reminder | A preferred reminder offset can be applied automatically to new tasks. | H-6444c96d | Free | Yes | P1 |
| TT-085 | Reminder pop-up actions | A reminder offers dismiss, done, snooze, and start-focus actions. | H-6444c96d | Free | Yes | P0 |
| TT-086 | System notification outside app | Reminders appear as macOS notifications even when the app is not frontmost. | H-6444c96d | Free | Yes | P0 |
| TT-087 | Lock-screen notification | Notifications can appear on the lock screen, subject to system permission. | H-6444c96d | Free | Partial | P1 |
| TT-088 | Email reminder | Reminder emails can be enabled from web settings. | H-6444c96d | Premium | Partial | Cut |
| TT-089 | Daily reminder | A daily digest reminds the user to review the day's plan. | FEAT-US | Premium | Partial | P2 |
| TT-090 | Constant reminder | The reminder repeats until the user acts; on iOS 26 it can use a system alarm that bypasses silent mode. | H-68ca8502 | Free | Partial | P1 |
| TT-091 | End-time reminder | For duration tasks, a reminder can fire at the end time. | H-6444c96d | Free | Yes | P1 |
| TT-092 | Location reminder | A reminder fires when the device arrives at a chosen location. | H-6444c96d | Free | No | Cut |
| TT-093 | Reminder ringtone | A ringtone can be selected for task reminders. | H-6444c96d | Free | Partial | P1 |
| TT-094 | Priority-based ringtone | Different ringtones can distinguish priority levels. | H-6444c96d | Free | Partial | P2 |
| TT-095 | Notification permission settings | The app links to system notification permissions and explains when alerts are blocked. | H-6444c96d | Free | Yes | P0 |
| TT-096 | Snooze duration | Snooze behavior and duration are configurable. | H-68ca8502 | Free | Yes | P1 |
| TT-097 | WeChat reminder (CN) | CN users can receive reminders through WeChat. | FEAT-CN | Free | Partial | Cut |
| TT-098 | Checklist item reminder | A check item can have its own reminder, independent of the parent task. | H-6444c970 | Free | Yes | P1 |
| TT-099 | Notification deep link | Clicking a notification opens the relevant task or view. | H-6444c96d | Free | Yes | P0 |

### Organization (41)

| ID | Feature | Behavior (paraphrased) | Src | Free/Premium | Mac | Veyra |
|---|---|---|---|---|---|---|
| TT-100 | Regular lists | User-created lists are the primary container for tasks; each has a name, color, icon, and optional folder. | H-6444c952 | Free | Yes | P0 |
| TT-101 | Smart lists | Built-in filtered lists such as All, Today, Tomorrow, Next 7 Days, Inbox, and Assigned to Me. | H-6444c952 | Free | Yes | P0 |
| TT-102 | Inbox | A permanent default list for uncategorized tasks; it cannot be hidden or deleted. | H-6444c952 | Free | Yes | P0 |
| TT-103 | Folders / project groups | Lists can be grouped into folders to keep the sidebar manageable. | H-6444c955 | Free | Yes | P1 |
| TT-104 | Create folder by dragging | Dropping one list onto another offers to create a folder containing both. | H-6444c955 | Free | Yes | P1 |
| TT-105 | List color | Each list can have a color used for its icon and task accents. | H-6444c952 | Free | Yes | P0 |
| TT-106 | List emoji icon | An emoji can be set as the list icon, either from the icon picker or by typing it at the start of the name. | H-6444c952 | Free | Yes | P1 |
| TT-107 | List background | Mobile apps can set a color, gradient, or image background per list. | H-6444c952 | Free | No | P2 |
| TT-108 | List sort type | Each list can remember its own sort and grouping configuration. | H-6444c952 | Free | Yes | P0 |
| TT-109 | List view mode | A list can be viewed as list, kanban, or timeline; the choice is remembered per list. | H-6444c969 | Premium | Yes | P1 |
| TT-110 | Close / archive list | A list can be closed without deleting its tasks. | API-US | Free | Yes | P1 |
| TT-111 | Mute list | Notifications for a list can be muted. | SCHEMA | Free | Yes | P1 |
| TT-112 | Show list in smart list | A list can be included or excluded from cross-list smart views. | SCHEMA | Free | Yes | P1 |
| TT-113 | Tags | Tags are lightweight cross-list labels; a task can have several. | H-6444c94b | Free | Yes | P0 |
| TT-114 | Nested tags | Tags can have a parent tag, producing a second level. | H-6444c94b | Free | Yes | P1 |
| TT-115 | Tag sorting | Tags can be reordered manually in the sidebar. | H-6444c94b | Free | Yes | P2 |
| TT-116 | Tag color | Tags can carry a color for visual scanning. | API-US | Free | Yes | P1 |
| TT-117 | Normal filter | A saved filter combines list, tag, date, priority, and keyword conditions. | H-6444c948 | Free | Yes | P1 |
| TT-118 | Advanced filter | Filters support AND/OR logic across multiple conditions. | H-6444c948 | Premium | Yes | P1 |
| TT-119 | Filter preview | A preview shows the matching tasks before the filter is saved. | H-6444c948 | Premium | Yes | P1 |
| TT-120 | Filter sorting | A filter can carry its own sort and grouping. | H-6444c948 | Premium | Yes | P1 |
| TT-121 | Custom groups / sections | Regular lists can define custom sections; tasks can be dragged between them. | H-6447bdf4 | Free | Yes | P1 |
| TT-122 | Smart groups | Group tasks by list, time, priority, tag, assignee, or created time without manual sections. | H-6447bdf4 | Free | Yes | P1 |
| TT-123 | Group by time buckets | Time grouping buckets tasks into today, tomorrow, next 7 days, later, and overdue. | H-6447bdf4 | Free | Yes | P1 |
| TT-124 | Group by priority | Priority grouping produces high, medium, low, and none buckets. | H-6447bdf4 | Free | Yes | P1 |
| TT-125 | Group by tag | Tasks are grouped by their tags. | H-6447bdf4 | Free | Yes | P1 |
| TT-126 | Group by created time | Tasks are grouped by when they were created, newest or oldest first. | H-6447bdf4 | Free | Yes | P1 |
| TT-127 | Group by assignee | Shared lists can group tasks by assigned member. | H-6447bdf4 | Premium | Yes | Cut |
| TT-128 | Drag tasks between lists/sections | Tasks can be dragged onto a sidebar list or into another section. | H-6878affa | Free | Yes | P0 |
| TT-129 | Drag onto smart list sets date | Dropping a task onto Today/Next 7 Days assigns the matching due date. | H-6878affa | Free | Yes | P1 |
| TT-130 | Drag onto tag applies tag | Dropping a task onto a tag adds that tag. | H-6878affa | Free | Yes | P1 |
| TT-131 | Multi-select | Ctrl-click selects individual tasks, Shift-click selects a range, and drag-box selects a group. | H-6878affa | Free | Yes | P1 |
| TT-132 | Batch edit toolbar | A floating toolbar lets selected tasks change date, priority, list, and tags together. | H-6878affa | Free | Yes | P1 |
| TT-133 | Batch complete/delete/move | Bulk actions can complete, delete, or move several tasks at once. | API-US | Free | Yes | P1 |
| TT-134 | Calendar batch operations | Windows/web support multi-select and bulk edit in calendar; Mac currently does not. | H-6878affa | Free | No | P2 |
| TT-135 | List/task activities | A history surface shows recent changes to lists and tasks. | H-6444c970 | Free | Yes | P2 |
| TT-136 | Trash | Deleted tasks are retained in Trash and can be restored. | UI | Free | Yes | P0 |
| TT-137 | Completed list | A dedicated view lists completed tasks grouped by completion date. | UI | Free | Yes | P0 |
| TT-138 | Won't do list | Abandoned tasks are collected in a separate list. | H-6444c970 | Free | Yes | P1 |
| TT-139 | All tasks | A cross-list view shows every task in one place. | UI | Free | Yes | P1 |
| TT-140 | Assigned to me | A smart list collects tasks assigned to the current user across shared lists. | H-6444c952 | Premium | Yes | Cut |

### Views (22)

| ID | Feature | Behavior (paraphrased) | Src | Free/Premium | Mac | Veyra |
|---|---|---|---|---|---|---|
| TT-141 | List view | Three-column layout: category sidebar, task list, and detail pane. | H-6444c969 | Free | Yes | P0 |
| TT-142 | Kanban view | Tasks are grouped into columns by a chosen grouping; cards can be dragged between columns. | H-6444c963 | Free | Yes | P1 |
| TT-143 | Timeline view | A lightweight Gantt-style timeline shows tasks by duration and start date. | H-6444c95d | Premium | Yes | P1 |
| TT-144 | Switch view per list | Each list can be switched independently between list, kanban, and timeline. | H-6444c969 | Premium | Yes | P1 |
| TT-145 | View switcher in list menu | The list's more menu exposes the three view icons plus display settings. | UI | Premium | Yes | P1 |
| TT-146 | Group & sort menu | A single sort button opens grouping and sorting submenus with custom options. | UI | Free | Yes | P0 |
| TT-147 | Manual drag sorting | Tasks can be reordered by dragging when manual sort is active. | H-6444c966 | Free | Yes | P0 |
| TT-148 | Pin in list view | Pinned tasks stay above the rest of the list. | H-6444c966 | Free | Yes | P1 |
| TT-149 | Batch editing in list view | Multi-selection exposes bulk actions. | H-6444c966 | Free | Yes | P1 |
| TT-150 | Separate mobile/desktop views | Mobile and desktop can remember different view configurations. | H-6444c966 | Free | Yes | P2 |
| TT-151 | Kanban sections | Columns are sections with names, counts, and add buttons. | H-6444c963 | Free | Yes | P1 |
| TT-152 | Kanban section colors | Sections can carry colors for scanning. | H-6444c963 | Free | Yes | P2 |
| TT-153 | Kanban drag and sort | Cards can be dragged within a column or across columns. | H-6444c963 | Free | Yes | P1 |
| TT-154 | Kanban add task | Each column has an add control for quick capture into that section. | H-6444c963 | Free | Yes | P0 |
| TT-155 | Kanban group & sort | Kanban supports the same grouping options, e.g. time-based columns. | H-6447bdf4 | Free | Yes | P1 |
| TT-156 | Timeline add task | Tasks can be created directly in the timeline. | H-6444c95d | Premium | Yes | P1 |
| TT-157 | Timeline schedule tasks | Unscheduled tasks can be placed on the timeline. | H-6444c95d | Premium | Yes | P1 |
| TT-158 | Timeline drag duration | Dragging a bar's edge changes duration; dragging the bar changes start time. | H-6444c95d | Premium | Yes | P1 |
| TT-159 | Timeline display ratio | The timeline zoom level can be adjusted to show more or fewer days. | H-6444c95d | Premium | Yes | P1 |
| TT-160 | Timeline scroll | Horizontal scrolling reveals earlier or later dates. | H-6444c95d | Premium | Yes | P1 |
| TT-161 | Timeline arrange tasks | A timeline menu command schedules tasks that lack dates. | UI | Premium | Yes | P1 |
| TT-162 | Timeline group list | The left column lists sections/groups and can collapse them. | UI | Premium | Yes | P1 |

### Calendar (33)

| ID | Feature | Behavior (paraphrased) | Src | Free/Premium | Mac | Veyra |
|---|---|---|---|---|---|---|
| TT-163 | Day view | A 24-hour time grid with an all-day lane and a current-time indicator. | H-6444c936 | Premium | Yes | P1 |
| TT-164 | Week view | Seven day columns with an all-day row and a shared time grid. | H-6444c932 | Premium | Yes | P1 |
| TT-165 | Month view | A month grid with day cells, lunar/festival labels, and task chips. | H-6444c92d | Premium | Yes | P1 |
| TT-166 | Year view | Twelve month mini-calendars for a year-at-a-glance overview. | H-69280cba | Premium | Yes | P1 |
| TT-167 | Agenda view | A chronological list of upcoming tasks grouped by day. | H-66825bf7 | Premium | Yes | P1 |
| TT-168 | Multi-day view | A configurable 5-day horizontal view. | H-6444c923 | Premium | Yes | P1 |
| TT-169 | Multi-week view | A configurable 2-week horizontal view. | H-6444c923 | Premium | Yes | P1 |
| TT-170 | Mini month picker | Calendar sidebar shows a compact month grid for navigation. | UI | Premium | Yes | P1 |
| TT-171 | Lunar dates | Month and day cells show lunar day names and festivals in the CN edition. | UI | Premium | Yes | P2 |
| TT-172 | Year heatmap | Year view can visualize activity density per day. | H-69280cba | Premium | Yes | P2 |
| TT-173 | Modern calendar style | A streamlined calendar style can be selected in view options. | H-64a62cb8 | Premium | Yes | P1 |
| TT-174 | Show all repeat cycles | The calendar can expand all future occurrences of a recurring task. | H-6444c940 | Premium | Yes | P1 |
| TT-175 | Drag to reschedule | Dragging a task to another day/time updates its schedule. | H-6444c932 | Premium | Yes | P0 |
| TT-176 | Drag to change duration | Dragging edges changes start/end without opening the editor. | H-6444c95d | Premium | Yes | P1 |
| TT-177 | Option-drag duplicate | Holding Option while dragging copies the task to a new slot. | H-6878affa | Premium | Yes | P1 |
| TT-178 | Show checkboxes with Option | Holding Option reveals completion checkboxes in the calendar. | H-6878affa | Premium | Yes | P1 |
| TT-179 | Arrow-key date navigation | Arrow keys move the calendar by day, week, or month. | H-6878affa | Premium | Yes | P1 |
| TT-180 | Shift-scroll horizontal | Shift+wheel scrolls horizontally through dates in day/week/multi-day views. | H-6878affa | Premium | Yes | P1 |
| TT-181 | Command-scroll zoom | Command+wheel zooms the timeline in day, week, and multi-day views. | H-6878affa | Premium | Yes | P1 |
| TT-182 | Split view | The task list and calendar can be shown side by side. | H-6891aaa1 | Premium | Yes | P1 |
| TT-183 | Calendar filter lists | The calendar sidebar can include/exclude lists. | H-6444c923 | Premium | Yes | P1 |
| TT-184 | Calendar color options | Task colors, habit colors, and countdown colors can be customized. | H-6444c923 | Premium | Yes | P1 |
| TT-185 | Additional time zone | A second time zone can be displayed alongside the local one. | H-6444c923 | Premium | Yes | P2 |
| TT-186 | Calendar view options | A dedicated panel controls color, filters, style, time zone, and other display settings. | H-6444c923 | Premium | Yes | P1 |
| TT-187 | Postpone tasks | A calendar command pushes tasks to a later date. | H-6444c923 | Premium | Yes | P1 |
| TT-188 | Calendar subscriptions | Google, Outlook, iCloud, Exchange, CalDAV, local, and third-party calendars can be subscribed. | H-6444c8b2 | Premium | Partial | Cut |
| TT-189 | Show tasks with calendar | A split view pairs the task list with the calendar for planning. | H-6891aaa1 | Premium | Yes | P1 |
| TT-190 | All-day lane | All-day and multi-day tasks occupy a separate lane above the time grid. | UI | Premium | Yes | P0 |
| TT-191 | Current-time indicator | A red line marks the current time in day/week views. | UI | Premium | Yes | P1 |
| TT-192 | Today / previous / next controls | The calendar header provides Today and arrow navigation. | UI | Premium | Yes | P0 |
| TT-193 | Calendar add button | A plus button creates a task at the current calendar date. | UI | Premium | Yes | P0 |
| TT-194 | Calendar view menu | A dropdown lists day, week, month, year, agenda, multi-day, and multi-week. | UI | Premium | Yes | P0 |
| TT-195 | Calendar more menu | Display settings, schedule tasks, and calendar subscription live under the more menu. | UI | Premium | Yes | P1 |

### Search, Filter & Sort (15)

| ID | Feature | Behavior (paraphrased) | Src | Free/Premium | Mac | Veyra |
|---|---|---|---|---|---|---|
| TT-196 | Global search | ⌘F opens a search panel from anywhere in the app. | H-6a339e43 | Free | Yes | P0 |
| TT-197 | Search scope | Search can target tasks, lists, tags, and filters; the Mac app currently lacks the tabbed scope switcher. | H-6a339e43 | Free | Partial | P0 |
| TT-198 | Search result filters | Task results can be narrowed by list, tag, priority, and date. | H-6a339e43 | Free | Yes | P1 |
| TT-199 | Save search as filter | A refined search can be saved as a filter for reuse. | H-6a339e43 | Premium | Yes | P1 |
| TT-200 | Search empty state | The search panel explains what can be searched when no query is entered. | UI | Free | Yes | P0 |
| TT-201 | Sort by date | Tasks can be ordered by due date ascending or descending. | H-6447bdf4 | Free | Yes | P0 |
| TT-202 | Sort by priority | Tasks can be ordered by priority level. | H-6447bdf4 | Free | Yes | P0 |
| TT-203 | Sort by title | Tasks can be ordered alphabetically. | APP-US | Free | Yes | P1 |
| TT-204 | Sort by created time | Tasks can be ordered by creation time, newest or oldest first. | H-6447bdf4 | Free | Yes | P1 |
| TT-205 | Sort by modified time | Tasks can be ordered by last modification time. | H-6447bdf4 | Free | Yes | P1 |
| TT-206 | Custom/manual sort | Tasks can be manually ordered by dragging. | H-6444c966 | Free | Yes | P0 |
| TT-207 | Sort direction | Ascending/descending is available for keyed sorts. | H-6447bdf4 | Free | Yes | P0 |
| TT-208 | Restore default order | A command restores the default date ordering after custom sorting. | H-6447bdf4 | Free | Yes | P1 |
| TT-209 | Filter empty state | A filter with no matches should explain the condition and offer adjustment. | UI | Free | Yes | P0 |
| TT-210 | Search CJK/pinyin | Search should handle Chinese text; the app's search stack includes pinyin support. | SYM | Free | Yes | P1 |

### Habit (18)

| ID | Feature | Behavior (paraphrased) | Src | Free/Premium | Mac | Veyra |
|---|---|---|---|---|---|---|
| TT-211 | Habit tracker module | A dedicated habit module can be enabled from Settings → Features. | H-6444c8f6 | Free | Yes | P1 |
| TT-212 | Habit gallery | A gallery of common habits provides starting templates. | H-6444c8f1 | Free | Yes | P1 |
| TT-213 | Custom habit | Users can create habits with a name, icon, color, frequency, goal, and reminder. | H-6444c8f1 | Free | Yes | P1 |
| TT-214 | Habit frequency | Habits can repeat daily or on selected weekdays. | H-6444c8f1 | Free | Yes | P1 |
| TT-215 | Habit goal and unit | A habit can target a numeric goal with a step and unit, or a simple yes/no check-in. | H-6444c8f1 | Free | Yes | P1 |
| TT-216 | Habit reminder | Habits can remind at a configured time. | H-6444c8e0 | Free | Yes | P1 |
| TT-217 | Manual check-in | A habit can be checked in manually for a day. | H-6444c8e0 | Free | Yes | P1 |
| TT-218 | Automatic check-in | A linked task or action can check in a habit automatically. | H-6444c8e0 | Free | Yes | P2 |
| TT-219 | Complete all | All habits due today can be checked in at once. | H-6444c8e0 | Free | Yes | P2 |
| TT-220 | Habit sections | Habits can be organized into sections. | H-6444c8f6 | Free | Yes | P1 |
| TT-221 | Habit statistics | Habit detail shows completion trends and totals. | H-6444c8db | Free | Yes | P1 |
| TT-222 | Habit heatmap | A year heatmap visualizes daily check-ins. | H-6444c8db | Free | Yes | P2 |
| TT-223 | Habit weekly/monthly review | Week and month views summarize check-in status. | H-6444c8db | Free | Yes | P1 |
| TT-224 | Habit records | A habit can store a note or record for a check-in. | H-6444c8db | Free | Yes | P2 |
| TT-225 | Archive habit | A habit can be archived without deleting its history. | API-US | Free | Yes | P1 |
| TT-226 | Reorder habit | Habits can be reordered manually. | API-US | Free | Yes | P2 |
| TT-227 | Habit streaks | Current and longest streaks are tracked. | SCHEMA | Free | Yes | P1 |
| TT-228 | Habit widget | macOS offers a Today Habits widget. | H-6444c792 | Free | Yes | P1 |

### Focus & Pomodoro (18)

| ID | Feature | Behavior (paraphrased) | Src | Free/Premium | Mac | Veyra |
|---|---|---|---|---|---|---|
| TT-229 | Pomodoro timer | A focus timer runs work and break intervals, with a visual countdown. | H-6444c914 | Free | Yes | P1 |
| TT-230 | Stopwatch mode | A count-up stopwatch records open-ended focus. | UI | Free | Yes | P1 |
| TT-231 | Timer presets | Pomodoro, short break, long break, and custom durations are configurable. | SCHEMA | Free | Yes | P1 |
| TT-232 | Auto pomodoro / auto break | The next interval can start automatically. | SCHEMA | Free | Yes | P1 |
| TT-233 | Daily focus goal | A daily pomodoro or focus-duration goal can be set. | SCHEMA | Free | Yes | P1 |
| TT-234 | White noise | Focus can play background noise. | H-6444c90d | Premium | Partial | P2 |
| TT-235 | Full-screen focus | The focus screen can take over the display. | H-6444c90d | Premium | Partial | P2 |
| TT-236 | Floating focus window | A compact floating timer stays visible over other apps. | H-6444c90d | Premium | Partial | P1 |
| TT-237 | Strict mode | Strict mode prevents abandoning a session early. | H-6444c90d | Premium | Partial | P2 |
| TT-238 | Focus note | A note can be attached to a focus session. | H-6444c911 | Premium | Partial | P1 |
| TT-239 | Edit focus duration | A completed session's duration can be corrected after the fact. | H-6444c911 | Free | Yes | P1 |
| TT-240 | Focus statistics | Trend chart, timeline, most-focused time, and year grid summarize focus. | H-6444c906 | Free | Yes | P1 |
| TT-241 | Focus records | A chronological log shows each session's time range and duration. | UI | Free | Yes | P1 |
| TT-242 | Start focus from task | Focus can start from a task's detail menu. | H-6444c911 | Free | Yes | P1 |
| TT-243 | Start focus from reminder | A reminder pop-up can start a focus session directly. | H-6444c911 | Premium | Partial | P1 |
| TT-244 | Focus widget | macOS offers a focus widget. | H-6444c792 | Free | Yes | P1 |
| TT-245 | Apple Health sync | Focus time can sync to Apple Health. | H-67e11a27 | Premium | Partial | P2 |
| TT-246 | Common focus presets | CN edition lets users save frequently used focus configurations. | H-63eaedfd | Premium | Yes | P2 |

### Countdown (15)

| ID | Feature | Behavior (paraphrased) | Src | Free/Premium | Mac | Veyra |
|---|---|---|---|---|---|---|
| TT-247 | Countdown module | A dedicated countdown module can be enabled from Settings → Features. | H-680b4ce7 | Premium | Yes | P1 |
| TT-248 | Add countdown | A countdown has a name, date, icon, color, and reminder. | H-680f3020 | Free | Yes | P1 |
| TT-249 | Lunar countdown date | CN edition can use lunar dates for countdowns. | H-680b454d | Free | Yes | P2 |
| TT-250 | Repeat countdown | A countdown can recur yearly or on a custom rule. | H-680f3020 | Free | Yes | P1 |
| TT-251 | Countdown reminder | A reminder can fire before or on the countdown date. | H-680f3020 | Free | Yes | P1 |
| TT-252 | Countdown styles | Visual styles, colors, and background images can be customized. | H-680f39ba | Free | Yes | P2 |
| TT-253 | Countdown notes | A note can capture context or a memory. | H-680f39ba | Free | Yes | P1 |
| TT-254 | Show age | A countdown can display the age of a person or event. | H-680f3020 | Free | Yes | P2 |
| TT-255 | Counting mode | The countdown can count days, weeks, or years. | H-680f39ba | Free | Yes | P1 |
| TT-256 | Day calculation option | Users can choose whether the anniversary date counts as day one. | H-64a62cb8 | Free | Yes | P2 |
| TT-257 | Show countdown in smart list | A countdown can appear in smart lists. | H-680f3020 | Free | Yes | P1 |
| TT-258 | Show countdown on calendar | A countdown can appear on the calendar. | H-680f3020 | Free | Yes | P1 |
| TT-259 | Pin / archive / delete countdown | Countdowns can be pinned, archived, or deleted. | H-680f3989 | Free | Yes | P1 |
| TT-260 | Countdown groups | Countdowns can be grouped for organization. | H-680f3989 | Free | Yes | P2 |
| TT-261 | Countdown widget | macOS offers a countdown widget. | H-6444c792 | Free | Yes | P1 |

### Eisenhower Matrix (10)

| ID | Feature | Behavior (paraphrased) | Src | Free/Premium | Mac | Veyra |
|---|---|---|---|---|---|---|
| TT-262 | Eisenhower matrix module | A 2×2 matrix splits tasks by importance and urgency. | H-6444c91f | Free | Yes | P1 |
| TT-263 | Default matrix rule | The default rule maps priority to the matrix quadrants. | H-6444c918 | Free | Yes | P1 |
| TT-264 | Time + priority rule | An alternative rule combines due date and priority. | H-6444c918 | Free | Yes | P1 |
| TT-265 | Custom matrix rules | Rules can combine list, tag, time, priority, and assignee conditions. | H-6444c918 | Premium | Yes | P1 |
| TT-266 | Multiple matrix views | Users can create and switch between matrix views for work and personal contexts. | H-6adb05c9 | Premium | Yes | P1 |
| TT-267 | Drag between quadrants | Tasks can be dragged between quadrants. | H-6444c91c | Free | Yes | P1 |
| TT-268 | Add task in quadrant | A task can be created directly in a quadrant. | H-6444c91c | Free | Yes | P1 |
| TT-269 | Completed section in quadrant | Completed tasks are collapsed under each quadrant. | UI | Free | Yes | P1 |
| TT-270 | Matrix widget | macOS offers an Eisenhower Matrix widget. | H-6444c792 | Free | Yes | P1 |
| TT-271 | Matrix assignee filter | Shared-list tasks can be filtered by assignee inside matrix rules. | H-64a62cb8 | Premium | Yes | Cut |

### Notes, Summary & Templates (16)

| ID | Feature | Behavior (paraphrased) | Src | Free/Premium | Mac | Veyra |
|---|---|---|---|---|---|---|
| TT-272 | Notes module | A note list is a separate kind of project for reference content rather than tasks. | H-6444c7a3 | Free | Yes | P1 |
| TT-273 | Note editor | Notes use the same rich-text editor as task descriptions. | H-6444c7a3 | Free | Yes | P1 |
| TT-274 | Note list / kanban | Notes can be viewed as a list or kanban board. | H-6444c7a3 | Free | Yes | P1 |
| TT-275 | Templates | Reusable task templates capture routine workflows. | H-6444c970 | Premium | Yes | P1 |
| TT-276 | Template gallery | A template can be applied from the input dropdown or slash menu. | H-6444c970 | Premium | Yes | P1 |
| TT-277 | Summary view | A summary aggregates completed and undone tasks for a period. | H-6444c7a3 | Free | Yes | P1 |
| TT-278 | Summary filters | Summary scope can be narrowed by list, tag, date, and status. | H-6444c7a3 | Free | Yes | P1 |
| TT-279 | Insert summary | A summary block can be inserted into a note. | H-6444c7a3 | Free | Yes | P2 |
| TT-280 | Summary content and format | The summary's fields and layout can be configured. | H-6444c7a3 | Free | Yes | P2 |
| TT-281 | Export summary | A summary can be exported as text or an image. | H-6444c7a3 | Free | Yes | P1 |
| TT-282 | Desktop sticky notes | A task can be opened as a floating sticky note on the desktop. | H-6444c798 | Free | Yes | P1 |
| TT-283 | Sticky note settings | Default color, font size, grid spacing, and size can be configured. | H-6444c798 | Free | Yes | P1 |
| TT-284 | Pin sticky note | A sticky note can stay above other windows. | H-6444c798 | Free | Yes | P1 |
| TT-285 | Arrange sticky notes | Sticky notes can be arranged by top, left, or right with shortcuts. | H-6444c798 | Free | Yes | P2 |
| TT-286 | Single-line sticky note | Double-clicking a note's top collapses it to a single draggable line. | H-6444c798 | Free | Yes | P2 |
| TT-287 | Sticky note hotkey | A global hotkey can create a new sticky note. | H-6444c798 | Free | Yes | P1 |

### Collaboration (10)

| ID | Feature | Behavior (paraphrased) | Src | Free/Premium | Mac | Veyra |
|---|---|---|---|---|---|---|
| TT-288 | Share list | A list can be shared with other people by link or invitation. | H-6444c8c8 | Premium | Partial | Cut |
| TT-289 | Assign task | A task can be assigned to a member of a shared list. | API-US | Premium | Partial | Cut |
| TT-290 | Task comments | Shared lists support comments and replies. | API-US | Premium | Partial | Cut |
| TT-291 | Task activity history | Collaborators can see who changed what and when. | H-6444c970 | Premium | Partial | Cut |
| TT-292 | Team collaboration | Teams can share lists, assign work, and track progress. | H-6444c8c4 | Premium | Partial | Cut |
| TT-293 | List permission | Shared lists carry read, write, or comment permission levels. | API-US | Premium | Partial | Cut |
| TT-294 | Assigned to me | A smart list aggregates tasks assigned to the user. | H-6444c952 | Premium | Partial | Cut |
| TT-295 | Comment as private note | Even on a private list, comments can serve as an internal note. | H-6444c970 | Free | Yes | P2 |
| TT-296 | Share task as text/image | A task can be shared as text, image, or schedule. | H-6444c970 | Free | Yes | P1 |
| TT-297 | Copy link to task | A deep link can be shared to another task or app. | H-6444c970 | Free | Yes | P1 |

### Import, Export & Integrations (22)

| ID | Feature | Behavior (paraphrased) | Src | Free/Premium | Mac | Veyra |
|---|---|---|---|---|---|---|
| TT-298 | Data backup | The web app can generate a full backup of the user's data. | H-6444c881 | Premium | Partial | P1 |
| TT-299 | Import backup | A previously generated backup can be restored. | H-6444c881 | Premium | Partial | P1 |
| TT-300 | Import from other apps | Todoist, Microsoft To Do, Wunderlist, OmniFocus, Toodledo, iCal, and others can be imported. | H-6444c891 | Free | Partial | P1 |
| TT-301 | Import Apple Reminders | iOS can import Apple Reminders directly. | H-6444c891 | Free | No | P2 |
| TT-302 | CSV / iCal exchange | Public exchange formats are supported for import/export workflows. | H-6444c891 | Free | Partial | P1 |
| TT-303 | Calendar subscription | Third-party calendars can be subscribed and shown inside TickTick. | H-6444c8b2 | Premium | Partial | Cut |
| TT-304 | Google Calendar integration | Google Calendar can be connected for two-way scheduling. | H-6444c8ae | Premium | Partial | Cut |
| TT-305 | Outlook Calendar integration | Outlook Calendar can be connected. | H-6673c6b4 | Premium | Partial | Cut |
| TT-306 | iCloud Calendar integration | iCloud Calendar can be connected. | H-6673ee98 | Premium | Partial | Cut |
| TT-307 | Exchange Calendar integration | Exchange Calendar can be connected. | H-66739967 | Premium | Partial | Cut |
| TT-308 | CalDAV integration | CalDAV accounts can be connected. | H-667399e9 | Premium | Partial | Cut |
| TT-309 | Local calendar | A local calendar account can be shown without cloud sync. | H-6673f218 | Premium | Partial | P2 |
| TT-310 | Third-party calendar subscription | TickTick can be subscribed from third-party calendar apps. | H-6444c8a9 | Premium | Partial | Cut |
| TT-311 | Notion integration | Notion databases can sync two-way with a list. | H-6736acdb | Premium | Partial | Cut |
| TT-312 | Spark integration | Spark email can be turned into a task. | H-64a69a8c | Premium | Partial | Cut |
| TT-313 | Telegram integration | Telegram messages can create tasks. | H-6a1e963d | Free | Partial | Cut |
| TT-314 | MCP server | TickTick exposes an MCP server for AI clients. | H-69b3c1fe | Premium | Partial | Cut |
| TT-315 | TickTick CLI | A command-line tool can list, create, complete, and delete tasks. | H-6a166ce7 | Premium | Partial | Cut |
| TT-316 | Open API | A public REST API covers tasks, projects, columns, tags, habits, focus, countdown, and comments. | API-US | Premium | Partial | P2 |
| TT-317 | AppleScript support | The app ships an AppleScript scripting definition and can be automated. | PLIST | Free | Yes | P1 |
| TT-318 | URL scheme commands | The ticktick:// scheme supports add, show, and search commands. | H-6444c89b | Free | Yes | P1 |
| TT-319 | Apple Health import | Health data can be imported and focus time can sync to Health. | H-67e11a27 | Premium | Partial | P2 |

### Settings & Appearance (32)

| ID | Feature | Behavior (paraphrased) | Src | Free/Premium | Mac | Veyra |
|---|---|---|---|---|---|---|
| TT-320 | Settings window | ⌘, opens a dedicated 800×680 settings window with a sidebar taxonomy. | UI | Free | Yes | P0 |
| TT-321 | Account pane | Profile, premium status, sign-out, and account deletion. | UI | Free | Yes | Cut |
| TT-322 | Features module toggles | Users can enable/disable optional modules such as Habit, Focus, Countdown, Matrix, Notes. | H-6444c8f6 | Free | Yes | P1 |
| TT-323 | Smart list visibility | Smart lists can be shown, hidden, or shown only when not empty. | H-6444c952 | Free | Yes | P1 |
| TT-324 | Notifications & permissions | A settings pane manages notification permissions and reminder behavior. | UI | Free | Yes | P0 |
| TT-325 | Date & time settings | Time zone, week start, and time format can be configured. | UI | Free | Yes | P0 |
| TT-326 | Appearance settings | Theme, light/dark mode, accent color, and font size can be configured. | UI | Free | Yes | P0 |
| TT-327 | Themes | 40+ themes personalize the workspace. | FEAT-US | Free | Yes | P2 |
| TT-328 | Dark mode | The app follows or overrides system appearance with a dark theme. | H-64a62cb8 | Free | Yes | P0 |
| TT-329 | Custom dark accent | Dark mode can use a user-chosen accent color. | H-64a62cb8 | Free | Yes | P2 |
| TT-330 | Language | The app ships in 40+ languages, including English and Simplified Chinese. | APP-US | Free | Yes | P0 |
| TT-331 | Font size zoom | ⌘+ and ⌘- adjust interface font size; ⌘0 resets. | H-6878affa | Free | Yes | P1 |
| TT-332 | Shortcut customization | Shortcuts can be viewed and modified; some system shortcuts are locked. | H-6444c79d | Free | Yes | P1 |
| TT-333 | Shortcut list | The app exposes a searchable shortcut reference. | H-6444c79d | Free | Yes | P1 |
| TT-334 | Menu bar item | A macOS status item provides quick access to the app. | UI | Free | Yes | P1 |
| TT-335 | Dock tile | A dock tile plugin exposes app state on the Dock icon. | SYM | Free | Yes | P2 |
| TT-336 | Widgets (macOS) | Seven macOS widgets: Tasks, Matrix, Today Habits, Daily View, Monthly Calendar, Countdown, AI Assistant. | H-6444c792 | Free | Yes | P1 |
| TT-337 | Siri / App Intents | The app declares intents for adding tasks, opening lists, checking in habits, starting focus, and more. | PLIST | Free | Yes | P1 |
| TT-338 | Handoff | The app declares a handoff activity for continuing between devices. | PLIST | Free | Yes | Cut |
| TT-339 | Quick note / sticky note | Desktop sticky notes float above other windows. | H-6444c798 | Free | Yes | P1 |
| TT-340 | Print task | A task can be printed from its detail menu. | UI | Free | Yes | P2 |
| TT-341 | Export task | A task can be exported from its detail menu. | UI | Free | Yes | P1 |
| TT-342 | Share task | A task can be shared as text, image, or schedule. | H-6444c970 | Free | Yes | P1 |
| TT-343 | Menu bar shortcuts | Standard menus expose ⌘N, ⌘F, ⌘S, ⌘Z, ⇧⌘Z, ⇧⌘M, ⌘1/2/3, ⌃0–3, ⌘P, and view shortcuts. | UI | Free | Yes | P0 |
| TT-344 | Context menus | Right-click task, list, and column objects for contextual actions. | UI | Free | Yes | P0 |
| TT-345 | Hover actions | Task rows reveal drag handles and quick actions on hover. | UI | Free | Yes | P0 |
| TT-346 | Empty states | Dedicated illustrations and guidance appear for habits, search, detail, and other empty surfaces. | UI | Free | Yes | P1 |
| TT-347 | Two-step verification | Account security can use email, authenticator app, or backup codes. | H-67d8d9f2 | Free | Partial | Cut |
| TT-348 | Delete account | The account and data can be deleted from settings. | H-656946f0 | Free | Partial | Cut |
| TT-349 | Premium upgrade | Subscription plans unlock higher limits and premium features. | PRICE-US | Premium | Yes | Cut |
| TT-350 | Education offer | Students can apply for an education discount. | H-6444c884 | Premium | Partial | Cut |
| TT-351 | Cross-platform apps | The product spans macOS, iOS, Android, Windows, Web, Watch, and widgets. | H-6444c78e | Free | Partial | Cut |
---

## 5. 表格之外的关键行为规格

以下条目不适合塞进功能表，但对 Veyra 的实现与验收很关键。它们来自帮助中心、Open API 与 UI 走查的交叉验证。

### 5.1 任务时间模型

- 任务有三种时间形态：**无日期**、**截止日期（可含时间）**、**时间段（开始 + 结束）**。
- 全天任务与时间段任务在日历中的渲染位置不同：全天任务进入 all-day lane，时间段任务进入时间网格。
- 时间段可以跨天；跨天任务在日/周视图中显示为连续块。
- 重复任务有三种推进语义（Open API `repeatFrom`）：
  - `0`：按原定日期推进（例如每周五 13:00，即使上周五延迟完成，下个仍是周五）。
  - `1`：按完成日期推进，保留原时间（例如每 3 天锻炼一次，周六完成则下周二）。
  - `2`：默认日历递归，跳过过期实例，推进到下一个适用实例（日常/每周/每月推荐）。
- 重复结束有两种方式：**按日期结束**、**按次数结束**。两者的差异在延迟完成时最明显：按日期结束仍回到原定日；按次数结束则以实际完成日为锚点。
- 日历中修改单个重复实例时，应提供“仅此实例 / 所有实例”的选择；这是 Veyra 目前最容易漏掉的交互。
- 时区：固定时区任务会随设备时区换算显示；浮动时间任务保持墙钟时间不变。Veyra 至少要保存 `timeZone` 并在跨时区时正确显示。

### 5.2 提醒模型

- 提醒是**触发器列表**，不是单一时间。Open API 示例为 iCal `TRIGGER` 字符串（如 `TRIGGER:P0DT9H0M0S`、`TRIGGER:PT0S`），支持相对偏移与绝对时间。
- 一个任务可有多个提醒；提醒可以相对截止时间提前，也可以在任务结束时触发。
- 提醒动作：关闭、完成、稍后提醒、开始专注。macOS 还需要处理系统通知权限、专注模式、锁屏、应用未运行等状态。
- 持续提醒会重复直到用户处理；这是“可靠性”卖点，Veyra 可用本地通知 + 重复调度实现类似效果，但不必复刻 iOS 的系统闹钟模式。
- 子任务（checklist item）也可以单独提醒；这意味着提醒的归属对象不只是 Task。

### 5.3 任务内容模型

- 任务标题与正文分离；正文是富文本/Markdown，不是纯字符串。
- 正文支持标题、粗体、斜体、下划线、高亮、列表、折叠标题、任务链接（`[[`）。
- 任务与“笔记”可互转；笔记是独立的内容容器，但复用同一套编辑器。
- 检查项（checklist item）与子任务（subtask）是两个概念：
  - 检查项更轻，影响任务进度；
  - 子任务拥有完整任务能力，最多 5 层；
  - 当两者同时存在时，只有检查项影响父任务进度（官方 FAQ）。
- 任务进度可手动设置；有检查项时按完成比例自动计算。
- 任务可被标记为“放弃”（won't do），进入独立列表，可重新激活；这与删除不同。

### 5.4 组织模型

- 核心容器是 **Project（清单）**；ProjectGroup（文件夹）只做分组，不承载任务。
- 清单有 `viewMode`（list/kanban/timeline）、颜色、图标、排序、是否显示在智能清单等属性。
- Column（看板列/分组）属于 Project；在列表视图中，Column 也可以作为分组显示。
- Tag 是跨清单的轻量标签，支持二级嵌套、颜色、排序。
- Filter 是保存的查询条件，支持普通条件与 AND/OR 高级条件；它本质上是“查询编译器”，不是硬编码视图。
- 智能清单是内置的 Filter（Today/Tomorrow/Next 7 Days/Inbox/Assigned to Me/All/Completed/Won't Do/Trash 等）。
- 拖拽是组织操作的第一类公民：拖到清单、拖到标签、拖到智能清单（自动设日期）、拖成子任务、拖到看板列。

### 5.5 视图模型

- 三种项目视图：List / Kanban / Timeline；每个清单可独立记忆视图。
- 日历视图：Day / Week / Month / Year / Agenda / Multi-Day / Multi-Week；通过下拉切换，部分有单键快捷键（D/W/M/Y/A）。
- 日历与任务列表可以分屏（Split View），也可以只显示日历。
- 日历视图选项包括：颜色、任务颜色、习惯/倒数日颜色、清单过滤、样式、附加时区、显示所有重复实例、批量操作（Mac 不支持多选）、推迟任务。
- 时间线是“轻量甘特图”：左侧分组，右侧日期轴；拖动改开始时间，拖边缘改时长；可调显示比例。
- 看板列 = 分组；看板也支持 Group & Sort（例如按时间生成 Today/Tomorrow/Next 7 Days 列）。

### 5.6 搜索 / 过滤 / 排序

- 搜索入口 ⌘F；搜索对象包括任务、清单、标签、过滤器。**Mac 版当前不支持搜索类型 tab 切换**（官方文档明确标注），这是一个已知平台差异。
- 搜索结果可用清单、标签、优先级、日期进一步过滤，并可保存为 Filter。
- 排序维度：日期、标题、优先级、创建时间、修改时间、自定义手动排序；支持升降序。
- 分组维度：清单、时间（今天/明天/最近7天/以后/过期）、优先级、标签、创建时间、指派人（共享清单）、自定义分组。
- 自定义分组只对普通清单可用；智能清单不支持自定义分组。
- 排序与分组是两个独立概念：分组决定“桶”，排序决定“桶内顺序”。

### 5.7 日历与重复的交互

- 日历是重复任务的主要“实例编辑”界面：拖动单个实例、修改单个实例、查看所有未来实例。
- 日历显示所有重复实例时，性能与可读性会下降；Veyra 需要设上限或按需展开。
- 月视图显示农历/节日（中国区），日视图显示 24 小时时间轴与当前时间红线。
- 年视图支持热力图（按完成密度着色），用于年度回顾。
- 日历订阅是云端能力，Veyra 不做；但“本地日历账户”可以作为未来 P2 的本地替代方案。

### 5.8 平台与系统集成

- URL scheme：`ticktick://`、`dida://`、`com.TickTick.task`、`com.ticktick.task`。
- macOS Services：选中文本 → “Add to TickTick”。
- App Intents / Siri：添加任务、打开清单/日历/习惯/四象限、开始专注、打卡习惯等。
- Handoff：跨设备接续（云端/多设备能力，Veyra 可 Cut）。
- AppleScript：bundle 带 `TickTick.sdef`，可被脚本控制。
- Widgets：macOS 7 个（Tasks、Matrix、Today Habits、Daily View、Monthly Calendar、Countdown、AI Assistant）。
- 菜单栏：有状态项（本机菜单栏可见对勾图标）。
- Dock：有 dock tile plugin。

### 5.9 可访问性与本地化

- 40+ 语言；中英双语是 Veyra 的硬要求。
- 字体缩放（⌘+/⌘-/⌘0）是全局能力。
- 颜色不是唯一信息载体：优先级同时用旗标/条形与颜色表达。
- 空状态有插画与引导语；错误状态需要覆盖“无权限、无网络、无结果、列表为空、重复结束”等。
- 颜色对比度：浅色主题以白底 + 浅灰分隔为主，强调色为蓝色；深色主题需单独校验（Veyra 的 DESIGN.md 已有对比度规则）。

---

## 6. 对 Veyra 的启示（按优先级）

### 6.1 P0：不做就不能替代日常使用

- 任务 CRUD、标题/正文、清单、标签、子任务/检查项、完成/重开、删除/垃圾箱、已完成。
- 快速添加（⌘N、行内输入、Enter 保存、Shift+Enter 描述）。
- 重复任务（日/周/月/年/自定义、repeatFrom 0/1/2、结束日期/次数、单实例编辑）。
- 本地提醒（多个提醒、自定义时间、通知权限、点击打开任务）。
- Today / Next 7 Days / Inbox / All / Completed / Trash。
- 搜索、基础过滤、排序、分组。
- 月历（月视图）、全天/时间段、拖拽改期。
- 中英双语、深色模式、键盘操作、空状态。
- JSON 备份/恢复（本地数据可逆）。

### 6.2 P1：显著提升效率，但可在 V1.0 后半程

- 看板、时间线、周日程、年视图、多日/多周视图。
- 高级过滤/智能清单、保存搜索、按创建/修改时间分组排序。
- 习惯、专注/番茄钟、倒数日、四象限。
- 笔记/摘要、模板、桌面便签。
- 菜单栏、小组件、Siri/Shortcuts、URL scheme、AppleScript。
- 批量编辑、拖拽成子任务、任务链接、富文本/Markdown。
- 统计（完成趋势、专注时长、习惯热力图）。

### 6.3 P2：高级用户/锦上添花

- 主题系统（40+）、列表背景、自定义强调色。
- 农历/节假日重复、Ebbinghaus 重复、常用专注预设。
- 时间线高级排程、日历附加时区、年视图热力图。
- 健康数据、AppleScript 深度自动化、打印/导出。

### 6.4 Cut：V1.0 明确不做

- 账号/OAuth/登录、云同步、冲突合并、多端实时同步。
- 团队协作、评论、指派、共享清单、权限。
- AI 助手、AI 语音、录音总结、MCP、CLI。
- 订阅/支付/会员权益、教育优惠。
- 邮件转任务、微信/Telegram/Spark/Notion 集成。
- Google/Outlook/iCloud/Exchange/CalDAV 日历订阅。
- 移动端/Web/Windows/Watch。

> 这些 Cut 项仍保留在功能表中，目的是让 V1.0 的“覆盖率”可审计：每一条都有明确状态，而不是假装不存在。

---

## 7. 来源索引

访问日期均为 **2026-11-28**。

| 来源 | URL | 用途 |
|---|---|---|
| App Store 中国区 | https://apps.apple.com/cn/app/id966085870?platform=mac | 中文描述、语言、价格、版本历史 |
| App Store 美国区 | https://apps.apple.com/us/app/ticktick-to-do-list-calendar/id966085870?platform=mac | 英文描述、版本历史 |
| 定价页（全球） | https://ticktick.com/about/upgrade | 免费/高级额度、功能门槛 |
| 定价页（中国） | https://dida365.com/about/upgrade | 中国区价格与额度 |
| 功能页（全球） | https://ticktick.com/about/features | 官方功能叙事 |
| 功能页（中国） | https://dida365.com/about/features | 中国区功能叙事 |
| 帮助中心（全球） | https://help.ticktick.com | 97 篇行为文档 |
| 帮助中心（中国） | https://help.dida365.com | 98 篇行为文档 |
| Open API（全球） | https://developer.ticktick.com/docs/openapi.md | 数据模型、枚举、RRULE |
| Open API（中国） | https://developer.dida365.com/docs/openapi.md | 同上 |
| 官网（全球） | https://ticktick.com | 产品定位 |
| 官网（中国） | https://dida365.com | 产品定位 |
| 本机 Info.plist | file:///Applications/TickTick.app/Contents/Info.plist | URL scheme、Services、Intents、AppleScript |
| REA 静态分析 | docs/design/REVERSE_ENGINEERING.md | 模块、表、符号、插件 |

### 7.1 关键帮助文章

| 主题 | 英文 | 中文 |
|---|---|---|
| 添加任务 | https://help.ticktick.com/articles/6444c9738506e195a1e6a575 | https://help.dida365.com/articles/62c659851e3a8b2ac64c836e |
| 任务详情 | https://help.ticktick.com/articles/6444c9708506e195a1e6a56c | https://help.dida365.com/articles/62c65c2d1e3a8b2ac64c83f8 |
| 编辑与排版 | https://help.ticktick.com/articles/6aaf89e53c1f6db0a1d6e55e | https://help.dida365.com/articles/6aacfbba035abcbe8d77e172 |
| 提醒 | https://help.ticktick.com/articles/6444c96d8506e195a1e6a563 | https://help.dida365.com/articles/62c65ac71e3a8b2ac64c8397 |
| 重复任务 | https://help.ticktick.com/articles/6444c9408506e195a1e6a4f7 | https://help.dida365.com/articles/62c65ae81e3a8b2ac64c83a9 |
| 日历 | https://help.ticktick.com/articles/6444c9368506e195a1e6a4e5 | https://help.dida365.com/articles/62c544ab5084b6294bef6109 |
| 周视图 | https://help.ticktick.com/articles/6444c9328506e195a1e6a4dc | https://help.dida365.com/articles/62c649001e3a8b2ac64c81c7 |
| 月视图 | https://help.ticktick.com/articles/6444c92d8506e195a1e6a4d3 | https://help.dida365.com/articles/62c648371e3a8b2ac64c81ae |
| 年视图 | https://help.ticktick.com/articles/69280cbad38139f8af7e2b09 | https://help.dida365.com/articles/6920035dfd36d294de7a6e5d |
| 四象限 | https://help.ticktick.com/articles/6444c91f8506e195a1e6a4b8 | https://help.dida365.com/articles/62c544c95084b6294bef612d |
| 四象限规则 | https://help.ticktick.com/articles/6444c9188506e195a1e6a4a6 | https://help.dida365.com/articles/62c5575d1e3a8b2ac64c7f8b |
| 番茄专注 | https://help.ticktick.com/articles/6444c9148506e195a1e6a49d | https://help.dida365.com/articles/62c544d75084b6294bef613f |
| 专注统计 | https://help.ticktick.com/articles/6444c9068506e195a1e6a479 | https://help.dida365.com/articles/62c570271e3a8b2ac64c80c8 |
| 习惯 | https://help.ticktick.com/articles/6444c8f68506e195a1e6a45e | https://help.dida365.com/articles/62c544b25084b6294bef6117 |
| 习惯统计 | https://help.ticktick.com/articles/6444c8db8506e195a1e6a443 | https://help.dida365.com/articles/638d4bc7a078ed9016ad3b41 |
| 倒数日 | https://help.ticktick.com/articles/680b4ce76484e12ab3c1ffb5 | https://help.dida365.com/articles/680dfafb1c42a13a390ba095 |
| 列表视图 | https://help.ticktick.com/articles/6444c9668506e195a1e6a551 | https://help.dida365.com/articles/62c657801e3a8b2ac64c8341 |
| 看板视图 | https://help.ticktick.com/articles/6444c9638506e195a1e6a548 | https://help.dida365.com/articles/62c6574e1e3a8b2ac64c8317 |
| 时间线 | https://help.ticktick.com/articles/6444c95d8506e195a1e6a53f | https://help.dida365.com/articles/62c6575a1e3a8b2ac64c8323 |
| 过滤器 | https://help.ticktick.com/articles/6444c9488506e195a1e6a509 | https://help.dida365.com/articles/62c656ce1e3a8b2ac64c82f2 |
| 搜索 | https://help.ticktick.com/articles/6a339e43db3c2b8936cb55aa | https://help.dida365.com/articles/6a339aa06dd5c0432b3bd943 |
| 分组与排序 | https://help.ticktick.com/articles/6447bdf4405e2314d178ecbf | https://help.dida365.com/articles/643f4c0191756bb588468491 |
| 多级任务 | https://help.ticktick.com/articles/6444c9438506e195a1e6a500 | https://help.dida365.com/articles/62c65b421e3a8b2ac64c83cf |
| 桌面快捷键 | https://help.ticktick.com/articles/6444c79d8506e195a1e6a1a1 | https://help.dida365.com/articles/62c54ec75084b6294bef61ee |
| 桌面交互 | https://help.ticktick.com/articles/6878affa2b48f89cec47a158 | https://help.dida365.com/articles/68789cb05dba685da4cc9013 |
| 小组件 | https://help.ticktick.com/articles/6444c7928506e195a1e6a186 | https://help.dida365.com/articles/62c549a65084b6294bef61bc |
| 桌面便签 | https://help.ticktick.com/articles/6444c7988506e195a1e6a198 | https://help.dida365.com/articles/6348c508e1bd73cf6d315806 |
| 备份与导入 | https://help.ticktick.com/articles/6444c8818506e195a1e6a3a1 | https://help.dida365.com/articles/62c677f81e3a8b2ac64c8664 |
| 从其他应用导入 | https://help.ticktick.com/articles/6444c8918506e195a1e6a3c5 | https://help.dida365.com/articles/62c41b4ec3bb3bd197e6e94b |
| Siri/URL Scheme | https://help.ticktick.com/articles/6444c89b8506e195a1e6a3d7 | https://help.dida365.com/articles/62c41b13c3bb3bd197e6e93b |
| API | https://help.ticktick.com/articles/6444c8968506e195a1e6a3ce | https://help.dida365.com/articles/6630a1c947c89fff9258e291 |
| 智能识别 | https://help.ticktick.com/articles/64a3e4365edc1b48e9935bcd | https://help.dida365.com/articles/64a3eb1f31d66f601dcba008 |
| 设计理念 | https://help.ticktick.com/articles/643f7e348506e195a1e69ebd | https://help.dida365.com/articles/62c6764b1e3a8b2ac64c85ef |
| AI 助手 | https://help.ticktick.com/articles/6a9fd0463c1f6db0a1d6e231 | https://help.dida365.com/articles/6a9fb888035abcbe8d77de71 |
| MCP | https://help.ticktick.com/articles/69b3c1fec49e6120e1f41e92 | https://help.dida365.com/articles/69b3c45adf6b009a1adc9a31 |
| Notion | https://help.ticktick.com/articles/6736acdb3600fcadb49f5947 | https://help.dida365.com/articles/6736ac4347c89fff925901b4 |
| 微信（中国） | — | https://help.dida365.com/articles/62c3ef210223aebb27da24ce |
| 企业微信/钉钉/飞书日历（中国） | — | https://help.dida365.com/articles/66308f3347c89fff9258e216 |
| 课表导入（中国） | — | https://help.dida365.com/articles/62c54f035084b6294bef6200 |

---

## 8. 已知未知与后续验证

以下问题公开资料没有给出确定答案，需要在 Veyra 的实现/验收中自行定义，或通过进一步的只读测试确认：

1. **Mac 版全局快捷键的默认值与可配置范围**：帮助文档只说“全局快捷键”，没有列出默认键位；本机应用内 ⌘N 已确认。
2. **Mac 版通知点击的深链行为**：文档说会打开任务，但未说明应用未运行/窗口最小化时的表现。
3. **导出格式**：帮助中心只明确“摘要导出为文本/图片”和“备份/导入”，没有明确任务 CSV/iCal 导出；Veyra 应以自己的 JSON 备份为主。
4. **免费版的完整功能边界**：定价页只列出额度，部分功能（模板、时长、评论、活动）在表格中未标注 Premium，但实际可能受限；需要按构建实测。
5. **看板/时间线在免费版的可用性**：定价页写“List & Kanban Views”免费、“Timeline View”高级；日历视图写“Calendar View”高级，但免费版有基础日历。Veyra 不做付费墙，建议全部实现。
6. **农历/节假日重复的精确规则**：中文文档提到，但未给出完整算法；Veyra 可先做公历，农历作为 P2。
7. **跨时区与 DST 的边界**：Open API 有 `timeZone`，帮助文档有固定/浮动时区；具体 DST 行为需要测试。
8. **“所有”视图与智能清单的完整列表**：UI 中有 All、Completed、Won't Do、Trash、Assigned to Me；是否还有 Recently Assigned 等隐藏项，需要进一步确认。
9. **Mac 版搜索类型 tab**：官方明确“Mac 不支持”，Veyra 可以做得更好（支持 tab）。
10. **Mac 版日历多选/批量操作**：官方明确“Windows/web 支持，Mac 不支持”；Veyra 可以实现。

---

## 9. 结论

TickTick macOS 8.2.50/8.2.60 的功能面可以概括为：

- **一个核心任务模型**：Project → Task → ChecklistItem/Subtask，外加 Tag、Filter、Column。
- **四个时间视图**：Today/Next 7 Days、Calendar（7 种）、Timeline、Eisenhower Matrix。
- **四个习惯/专注/倒数日模块**：Habit、Focus/Pomodoro、Countdown、Notes/Summary。
- **三套组织手段**：List/Folder、Tag、Filter/Smart List。
- **一个强调“捕获 → 计划 → 执行 → 回顾”的闭环**：Quick Add、Calendar、Complete/Repeat、Search/Completed/Summary。

Veyra V1.0 的正确策略不是“把 351 条全部做一遍”，而是：

1. 先把 P0 的本地闭环做到可靠（任务、重复、提醒、日历月视图、搜索、双语、备份）。
2. 再用 P1 补齐“视图与模块”（看板、时间线、周日程、习惯、专注、倒数日、四象限、笔记/模板/便签）。
3. 把 P2 与 Cut 明确记录，保证覆盖率可审计、范围不失控。

这样既满足“尽可能穷尽”的研究目标，又不会把 V1.0 变成无边界的大重构。
