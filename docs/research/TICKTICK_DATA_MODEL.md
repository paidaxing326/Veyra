# TickTick 数据模型（Open API + 本地 Schema 对照）

| 项目 | 内容 |
|---|---|
| 目的 | 为 Veyra 设计干净、可迁移的本地数据模型提供参考 |
| 来源 | 官方 Open API 文档 + 本机 `TTGRDBPod` 表结构（REA 静态提取） |
| 日期 | 2026-11-28 |
| 边界 | 只描述**语义与关系**；不复制 `ZTTTASK` 的 51 列，不复制任何代码/迁移脚本 |
| 用法 | 作为 `Veyra/Models` 的设计输入；最终以 Veyra PRD/架构文档为准 |

> 重要：TickTick 的本地 schema 是为云同步、团队协作、AI、统计等设计的，很多字段对 local-first 的 Veyra 没有价值。Veyra 应该**按行为建模**，而不是按表结构建模。

---

## 1. 实体关系图（ER）

```mermaid
erDiagram
    ProjectGroup ||--o{ Project : contains
    Project ||--o{ Task : contains
    Project ||--o{ Column : has
    Task ||--o{ ChecklistItem : has
    Task ||--o{ Task : parent_of
    Task }o--o{ Tag : tagged_with
    Task ||--o{ Attachment : has
    Task ||--o{ Reminder : has
    Task ||--o{ FocusSession : focused_by
    Task ||--o{ RepeatInstance : expands_to
    Habit ||--o{ HabitCheckin : has
    Habit }o--o| HabitSection : belongs_to
    Countdown ||--o{ Reminder : has
    Filter ||--o{ FilterRule : has
    Project ||--o{ Note : contains
```

说明：

- `ProjectGroup` 只做分组，不直接持有 Task。
- `Column` 是 Project 内的分组/看板列；Task 通过 `columnId` 归属。
- `Task` 自关联（`parentId`）表达最多 5 层子任务。
- `ChecklistItem` 是轻量检查项，与子任务不同；它影响父任务进度。
- `Tag` 多对多；本地可用 join table 或 JSON 数组（Veyra 建议 join table，便于查询）。
- `Filter` 是保存的查询，不是数据容器。
- `Habit` 与 Task 解耦，但可通过 `recordEnable` / 关联任务自动打卡。
- `Countdown` 独立于 Task，但可显示在日历/智能清单。

---

## 2. Task（任务）

### 2.1 Open API 字段

| 字段 | 类型 | 说明 |
|---|---|---|
| `id` | string | 任务 ID |
| `projectId` | string | 所属清单 |
| `title` | string | 标题 |
| `isAllDay` | boolean | 是否全天 |
| `startDate` | date-time | 开始时间 |
| `dueDate` | date-time | 截止时间 |
| `completedTime` | date-time | 完成时间 |
| `content` | string | 任务内容（正文/描述） |
| `desc` | string | 检查项描述（Open API 语义） |
| `items` | ChecklistItem[] | 子任务/检查项 |
| `priority` | int | 0=无, 1=低, 3=中, 5=高 |
| `reminders` | string[] | iCal TRIGGER 列表 |
| `tags` | string[] | 标签名列表 |
| `repeatFlag` | string | RRULE，例如 `RRULE:FREQ=DAILY;INTERVAL=1` |
| `repeatFrom` | enum 0/1/2 | 重复推进语义 |
| `sortOrder` | int | 排序值 |
| `status` | int | -1=放弃, 0=正常, 2=完成 |
| `assigneeUsername` | string | 指派人（团队，Veyra Cut） |
| `timeZone` | string | IANA 时区 |
| `kind` | string | TEXT / NOTE / CHECKLIST |
| `parentId` | string | 父任务 ID（空字符串=无父级） |
| `focusSummaries` | FocusSummary[] | 专注汇总 |

### 2.2 本地 schema 中值得保留的行为字段

| 字段 | 意义 | Veyra 是否保留 |
|---|---|---|
| `ZALLDAY` | 全天 | 是 |
| `ZCOLLAPSED` | 子任务折叠状态 | 是（UI 状态，可放偏好） |
| `ZFLOATING` | 无日期/浮动任务 | 是（可由 dueDate 为空推导） |
| `ZIMGMODE` | 图片/附件展示模式 | 可选 |
| `ZPROGRESS` | 进度百分比 | 是 |
| `ZSORTORDER` | 手动排序 | 是 |
| `ZSTATUS` | 状态 | 是 |
| `ZTASKTYPE` | 任务类型 | 可并入 kind |
| `ZCOLUMN` / `ZCOLUMNID` | 看板列 | 是 |
| `ZPROJECT` / `ZPROJECTID` | 清单 | 是 |
| `ZCOMPLETIONDATE` | 完成时间 | 是 |
| `ZCREATIONDATE` | 创建时间 | 是 |
| `ZENDDATE` | 结束时间 | 是 |
| `ZLASTMODIFIEDDATE` | 修改时间 | 是 |
| `ZPINNEDDATE` | 置顶时间 | 是 |
| `ZSNOOZEDREMINDDATE` | 稍后提醒时间 | 是 |
| `ZSTARTDATE` | 开始时间 | 是 |
| `ZCONTENT` / `ZDEZCRIPTION` | 正文/描述 | 是（合并为一个富文本字段） |
| `ZKIND` | 类型 | 是 |
| `ZPARENTID` | 父任务 | 是 |
| `ZREPEATFROM` / `ZREPEATRULE` | 重复 | 是 |
| `ZREPEATTASKID` | 重复系列 ID | 是（Veyra 用 seriesID） |
| `ZSTRINGOFTAGS` | 标签 | 是（建议 join table） |
| `ZTIMEZONENAME` | 时区 | 是 |
| `ZTITLE` | 标题 | 是 |
| `ZCHILDIDS` | 子任务 ID 列表 | 可选（关系可推导） |
| `ZEXDATES` | 排除日期 | 是（重复例外） |
| `ZFOCUSSUMMARIES` | 专注汇总 | 可选（可聚合） |
| `ZNOTIONBLOCKS` | Notion 块 | 否（Cut） |

### 2.3 明确丢弃的云/团队字段

`ZSYNCSTATUS`、`ZETAG`、`ZACCOUNTID`、`ZSERVERSTARTDATE`、`ZSERVERENDDATE`、`ZASSIGNEE`、`ZCLOSEDUSERID`、`ZCOMMENTCOUNT`、`ZTEAM*`、`ZATTENDID`、`ZNOTIONBLOCKSTRING`、`ZNOTIONBLOCKS`。

> 这些字段的存在说明 TickTick 的本地库是“同步副本”，不是“单一数据源”。Veyra 是本地单一数据源，不需要同步状态机。

---

## 3. ChecklistItem（检查项 / 子任务）

| 字段 | 类型 | 说明 |
|---|---|---|
| `id` | string | 检查项 ID |
| `title` | string | 标题 |
| `status` | int | 0=正常, 1=完成 |
| `completedTime` | date-time | 完成时间 |
| `isAllDay` | boolean | 是否全天 |
| `sortOrder` | int | 排序 |
| `startDate` | date-time | 开始时间 |
| `timeZone` | string | 时区 |

### 3.1 检查项 vs 子任务

| 维度 | ChecklistItem | Subtask（Task + parentId） |
|---|---|---|
| 能力 | 标题、完成、时间、提醒 | 完整任务（标题/正文/标签/优先级/重复/子任务…） |
| 层级 | 1 层 | 最多 5 层 |
| 进度 | 影响父任务进度 | 不影响父任务进度（官方 FAQ） |
| 适用 | 购物清单、步骤 | 可独立安排的工作包 |

> Veyra 建议：同时支持两者。`ChecklistItem` 用轻量表；`Subtask` 复用 Task 表 + `parentID`。不要把两者混成一个 `children` 数组。

---

## 4. Project（清单）

### 4.1 Open API 字段

| 字段 | 类型 | 说明 |
|---|---|---|
| `id` | string | 清单 ID |
| `name` | string | 名称 |
| `color` | string | 颜色 |
| `sortOrder` | int | 排序 |
| `closed` | boolean | 是否关闭/归档 |
| `groupId` | string | 文件夹 ID |
| `viewMode` | string | list / kanban / timeline |
| `permission` | string | read / write / comment（团队，Cut） |
| `kind` | string | TASK / NOTE |

### 4.2 本地 schema 中值得保留的字段

| 字段 | 意义 | Veyra |
|---|---|---|
| `ZCLOSED` | 关闭/归档 | 是 |
| `ZISINBOX` | 是否收集箱 | 是（且不可删） |
| `ZMUTED` | 静音通知 | 是 |
| `ZSHOWSINSMARTLIST` | 是否参与智能清单 | 是 |
| `ZSORTORDER` | 排序 | 是 |
| `ZSORTTYPE` | 排序类型 | 是 |
| `ZVIEWMODE` | 视图模式 | 是 |
| `ZKANBANMODE` | 看板模式 | 可选 |
| `ZSHOWTYPE` | 显示类型 | 可选 |
| `ZREMINDERTYPE` | 提醒类型 | 可选 |
| `ZZOOMLEVEL` | 缩放级别 | 可选（偏好） |
| `ZGROUPID` | 文件夹 | 是 |
| `ZNAME` / `ZCOLOR` | 名称/颜色 | 是 |
| `ZKIND` | TASK/NOTE | 是（如果做 Notes） |

### 4.3 Veyra 建议

- `Project` 是任务的主容器；`Inbox` 是一个特殊 `Project`（`isInbox = true`），不可删除/隐藏。
- `viewMode` 每个清单独立记忆。
- `closed` 用于归档；不要与 `deleted` 混用。
- `muted` 控制通知；与全局通知设置正交。
- `showsInSmartList` 控制 Today/Next 7 等跨清单视图是否包含该清单。

---

## 5. ProjectGroup（文件夹）

| 字段 | 类型 | 说明 |
|---|---|---|
| `id` | string | 文件夹 ID |
| `name` | string | 名称 |
| `sortOrder` | int | 排序 |
| `showAll` | boolean | 是否显示全部清单 |
| `viewMode` | string | list / kanban / timeline |

### 5.1 约束

- TickTick 的文件夹是**一层**（拖一个清单到另一个清单上创建文件夹；不能无限嵌套）。Veyra 建议也只做一层，避免树形复杂度。
- 文件夹本身不承载任务；删除文件夹不应删除清单（或需确认）。
- 文件夹可折叠/展开。

---

## 6. Column（看板列 / 分组）

| 字段 | 类型 | 说明 |
|---|---|---|
| `id` | string | 列 ID |
| `projectId` | string | 所属清单 |
| `name` | string | 列名 |
| `sortOrder` | int | 排序 |

### 6.1 本地 schema 扩展

| 字段 | 意义 | Veyra |
|---|---|---|
| `ZISCOMPLETED` | 是否“已完成”列 | 可选 |
| `ZISINPROGRESS` | 是否“进行中”列 | 可选 |
| `ZISINITIAL` | 是否默认列 | 可选 |

### 6.2 语义

- Column 是 **Project 内的分组**，在 Kanban 中显示为列，在 List 中显示为分组标题。
- 一个 Task 最多属于一个 Column（或无 Column）。
- Column 的排序决定看板列顺序。
- Column 不承载任务的所有权；删除 Column 时任务应移到“无分组”或另一个列（需定义）。

---

## 7. Tag（标签）

| 字段 | 类型 | 说明 |
|---|---|---|
| `name` | string | 标签内部名 |
| `label` | string | 显示名 |
| `sortOrder` | int | 排序 |
| `color` | string | 颜色 |
| `parent` | string | 父标签名 |
| `type` | int | 1=个人, 2=团队 |

### 7.1 语义

- Tag 跨清单存在；一个任务可有多个标签。
- 支持二级嵌套（parent）。
- 标签可重命名、改色、排序、删除（删除不删任务）。
- Veyra 建议：`Tag` 表 + `TaskTag` join table；不要用逗号分隔字符串（查询/迁移困难）。

---

## 8. Filter（过滤器 / 智能清单）

### 8.1 Open API / 本地字段

Open API 没有直接暴露 Filter 的 CRUD（Filter Tasks 端点接受查询条件），本地 schema 有 `ZTTFILTER`：

| 字段 | 意义 | Veyra |
|---|---|---|
| `ZNAME` | 名称 | 是 |
| `ZRULE` | 条件规则（字符串/JSON） | 是（建议 JSON 条件树） |
| `ZSORTTYPE` | 排序类型 | 是 |
| `ZSORTOPTION` | 排序选项（BLOB） | 是 |
| `ZVIEWMODE` | 视图模式 | 可选 |
| `ZSORTORDER` | 排序 | 是 |
| `ZTIMELINE` | 时间线配置（BLOB） | 可选 |

### 8.2 条件树建议

```json
{
  "type": "and",
  "conditions": [
    { "field": "list", "op": "in", "value": ["work"] },
    { "field": "priority", "op": ">=", "value": 3 },
    { "field": "dueDate", "op": "between", "value": ["2026-11-28", "2026-12-04"] },
    { "field": "tag", "op": "contains", "value": "urgent" },
    { "field": "title", "op": "contains", "value": "report" }
  ]
}
```

### 8.3 语义

- 普通过滤：单条件组合（清单/标签/日期/优先级/关键词）。
- 高级过滤：AND/OR 任意组合。
- 过滤器可排序/分组。
- 过滤器是“保存的查询”，不是数据副本；任务变化会实时反映。
- 智能清单是内置 Filter；Veyra 可用同一套条件树实现。

---

## 9. Habit（习惯）

### 9.1 Open API 字段

| 字段 | 类型 | 说明 |
|---|---|---|
| `id` | string | 习惯 ID |
| `name` | string | 名称 |
| `iconRes` | string | 图标资源 |
| `color` | string | 颜色 |
| `sortOrder` | int | 排序 |
| `status` | int | 状态 |
| `encouragement` | string | 鼓励语 |
| `totalCheckIns` | int | 总打卡数 |
| `createdTime` | date-time | 创建时间 |
| `modifiedTime` | date-time | 修改时间 |
| `archivedTime` | date-time | 归档时间 |
| `type` | string | 习惯类型（正/负？） |
| `goal` | number | 目标值 |
| `step` | number | 步长 |
| `unit` | string | 单位 |
| `repeatRule` | string | RRULE |
| `reminders` | string[] | 提醒 |
| `recordEnable` | boolean | 是否记录 |
| `sectionId` | string | 分组 |
| `targetDays` | int | 目标天数 |
| `targetStartDate` | int | 目标开始日（YYYYMMDD） |
| `completedCycles` | int | 完成周期 |
| `exDates` | string[] | 排除日期 |
| `style` | int | 样式 |

### 9.2 本地 schema 扩展

| 字段 | 意义 | Veyra |
|---|---|---|
| `ZCHECKEDSTYLE` | 打卡样式 | 是 |
| `ZCURRENTSTREAK` | 当前连续 | 是（可聚合） |
| `ZLONGESTSTREAK` | 最长连续 | 是（可聚合） |
| `ZRECORDEENABLED` | 记录启用 | 是 |
| `ZREMINDDATES` | 提醒日期（BLOB） | 是 |
| `ZEXDATES` | 排除日期 | 是 |

### 9.3 打卡记录

`HabitCheckin`：

| 字段 | 说明 |
|---|---|
| `habitId` | 习惯 ID |
| `checkinTime` | 打卡时间 |
| `checkinStamp` | 日期戳（去重） |
| `isChecked` | 是否打卡 |
| `isValid` | 是否有效 |
| `value` | 数值（可量化习惯） |
| `goal` | 当日目标 |
| `status` | 状态 |
| `opTime` | 操作时间 |

`HabitRecord`（习惯记录/笔记）：

| 字段 | 说明 |
|---|---|
| `habitId` | 习惯 ID |
| `stamp` | 日期戳 |
| `emojiType` | 表情 |
| `content` | 内容 |
| `opTime` | 操作时间 |

> Veyra 建议：Habit + HabitCheckin 两张表；记录可先放在 Checkin.note。连续天数可由查询聚合，不必存字段（避免不一致）。

---

## 10. Focus（专注）

### 10.1 本地 schema

`ZTTPOMODORO`（专注记录）：

| 字段 | 说明 |
|---|---|
| `taskId` | 关联任务 |
| `type` | 类型（番茄/正计时） |
| `startDate` / `endDate` | 开始/结束 |
| `pauseDuration` | 暂停时长 |
| `adjustedFocusDuration` | 调整后的专注时长 |
| `added` | 是否手动添加 |
| `pomoStatus` | 状态 |
| `note` | 备注 |
| `slices` | 时间切片（BLOB） |

`ZTTPOMOSETTINGS`（专注设置）：

| 字段 | 说明 |
|---|---|
| `pomodoroDuration` | 番茄时长 |
| `shortBreakDuration` | 短休息 |
| `longBreakDuration` | 长休息 |
| `longBreakInterval` | 长休息间隔 |
| `autoPomo` | 自动开始番茄 |
| `autoBreak` | 自动开始休息 |
| `dailyPomoGoals` | 每日番茄目标 |
| `dailyFocusDuration` | 每日专注目标 |
| `autoPomodoroCycle` | 自动循环 |

`ZTTTIMER`（计时器预设）：

| 字段 | 说明 |
|---|---|
| `name` | 名称 |
| `iconRes` / `color` | 图标/颜色 |
| `pomodoroDuration` | 时长 |
| `objType` / `objId` | 关联对象 |
| `type` | 类型 |
| `sortOrder` | 排序 |
| `status` | 状态 |
| `todayDuration` / `totalDuration` | 今日/累计 |
| `monthStatistics` / `weekStatistics` / `yearStatistics` | 统计（字符串） |
| `overview` | 概览 |

### 10.2 Open API Focus

| 字段 | 说明 |
|---|---|
| `id` | 专注 ID |
| `taskId` | 任务 ID |
| `habitId` | 习惯 ID |
| `timerId` | 计时器 ID |
| `startTime` | 开始时间 |
| `duration` | 时长（秒） |
| `pomoCount` | 番茄数 |
| `estimatedPomo` | 预计番茄 |
| `estimatedDuration` | 预计时长 |
| `pomoDuration` | 番茄时长 |
| `stopwatchDuration` | 秒表时长 |

> Veyra 建议：`FocusSession` 表（开始/结束/时长/类型/任务ID/备注）+ `FocusSettings`（全局偏好）。统计用聚合查询，不存预计算字段（除非性能需要）。

---

## 11. Countdown（倒数日）

### 11.1 Open API 字段

| 字段 | 类型 | 说明 |
|---|---|---|
| `id` | string | 倒数日 ID |
| `type` | int | 类型 |
| `iconRes` | string | 图标 |
| `color` | string | 颜色 |
| `name` | string | 名称 |
| `date` | int | 日期（YYYYMMDD） |
| `ignoreYear` | boolean | 忽略年份 |
| `showCalendarType` | int | 日历显示类型 |
| `reminders` | string[] | 提醒 |
| `annoyingAlert` | int | 持续提醒 |
| `repeatFlag` | string | RRULE |
| `remark` | string | 备注 |
| `status` | int | 状态 |
| `sortOrder` | int | 排序 |
| `style` | string | 样式 |
| `styleColor` | string[] | 样式颜色 |
| `dateDisplayFormat` | string | 日期显示格式 |
| `timerMode` | int | 计时模式 |
| `showAge` | boolean | 显示年龄 |
| `daysOption` | int | 天数选项（是否当天算第 1 天） |
| `showRemark` | boolean | 显示备注 |
| `createdTime` | date-time | 创建时间 |
| `modifiedTime` | date-time | 修改时间 |

### 11.2 本地 schema 扩展

`ZTTCOUNTDOWN` 增加：`ZDATESTAMP`、`ZTARGETDATE`、`ZIGNOREYEAR`、`ZCALENDARTYPE`、`ZRECURRENCERULE`、`ZREMINDERS`、`ZDATEDISPLAYFORMAT`、`ZSHOWINSMARTLISTTYPE`、`ZTYPE`、`ZSTATUS`、`ZSTYLE`、`ZSTYLECOLORS`、`ZBACKGROUND`、`ZREMARK`、`ZSORTORDER`、`ZARCHIVEDTIME`、`ZPINNEDTIME`、`ZTIMERMODE`、`ZSHOWAGE`、`ZDAYSOPTION`、`ZLATESTCUSTOMBACKGROUNDPATH`、`ZLATESTCUSTOMBACKGROUNDCROP`。

> Veyra 建议：`Countdown` 表；日期用 `Date`（而不是 YYYYMMDD int，便于时区/计算）；重复用 RRULE；样式用 enum/JSON；背景图存本地文件路径。

---

## 12. Attachment / Comment / Reminder / RepeatInstance

### 12.1 Attachment

| 字段 | 说明 |
|---|---|
| `taskId` | 所属任务 |
| `fileName` | 文件名 |
| `localFilePath` | 本地路径 |
| `fileSize` | 大小 |
| `fileType` | 类型 |
| `status` | 状态 |
| `remoteFileUrl` | 远程 URL（云，Cut） |
| `referencedAttachmentId` | 引用 ID |

> Veyra 建议：附件存本地 Application Support 目录，数据库只存相对路径 + 元数据；导出时打包。

### 12.2 Comment

| 字段 | 说明 |
|---|---|
| `id` | 评论 ID |
| `userId` | 用户 ID（团队，Cut） |
| `title` | 评论内容 |
| `createdTime` | 创建时间 |
| `modifiedTime` | 修改时间 |
| `replyCommentId` | 回复目标 |
| `replyUserId` | 回复用户 |

> Veyra 可保留“任务备注/评论”作为本地字段，但不做多人评论。

### 12.3 Reminder

| 字段 | 说明 |
|---|---|
| `taskId` | 所属任务 |
| `rule` | iCal TRIGGER / 规则 |

> Veyra 建议：`Reminder` 表（taskID, trigger, isEnabled, lastTriggeredAt）；支持多个提醒。

### 12.4 RepeatInstance

| 字段 | 说明 |
|---|---|
| `referenceId` | 关联任务/系列 |
| `instanceType` | 实例类型 |
| `startDate` / `endDate` | 实例区间 |

> Veyra 建议：重复任务可“按需生成”实例（完成时生成下一次），不必预生成所有实例；但日历“显示所有重复实例”需要能枚举未来实例。两种策略：
> 1. **懒生成**：只存规则，按需计算/生成（推荐，省空间）。
> 2. **预生成**：存 RepeatInstance（适合复杂编辑/例外）。
> Veyra 建议懒生成 + `exDates` 例外表。

---

## 13. 枚举与值格式

### 13.1 Priority

| 值 | 含义 | 颜色（TickTick 观察） |
|---|---|---|
| 0 | 无 | 灰 |
| 1 | 低 | 蓝 |
| 3 | 中 | 橙 |
| 5 | 高 | 红 |

> 注意：Open API 用 0/1/3/5，不是 0/1/2/3。Veyra 内部可用 0–3，但导入/导出要映射。

### 13.2 Status

| 值 | 含义 |
|---|---|
| -1 | 放弃（Won't Do） |
| 0 | 正常 |
| 2 | 完成 |

### 13.3 RepeatFrom

| 值 | 含义 | 适用 |
|---|---|---|
| 0 | 按原定日期推进 | 固定日程（每周五例会） |
| 1 | 按完成日期推进，保留原时间 | 间隔型（每 3 天锻炼） |
| 2 | 日历默认，跳过过期，推进到下一个适用实例 | 日常/每周/每月（推荐） |

### 13.4 Kind

| 值 | 含义 |
|---|---|
| TEXT | 普通任务 |
| NOTE | 笔记 |
| CHECKLIST | 检查清单 |

### 13.5 ViewMode

| 值 | 含义 |
|---|---|
| list | 列表 |
| kanban | 看板 |
| timeline | 时间线 |

### 13.6 Project Kind

| 值 | 含义 |
|---|---|
| TASK | 任务清单 |
| NOTE | 笔记清单 |

### 13.7 Tag Type

| 值 | 含义 |
|---|---|
| 1 | 个人 |
| 2 | 团队（Cut） |

### 13.8 日期/时间格式

- Open API：`yyyy-MM-dd'T'HH:mm:ssZ`（ISO 8601 带时区）。
- 倒数日：`YYYYMMDD` int（Open API）。
- 本地 schema：Core Data TIMESTAMP（GMT 秒数）。
- Veyra 建议：Swift `Date` + `TimeZone`；持久化 ISO 8601 或 Unix 秒（带时区）；不要存“本地时间字符串”。

### 13.9 RRULE / TRIGGER

- `repeatFlag`：RFC 5545 RRULE 字符串，例如 `RRULE:FREQ=DAILY;INTERVAL=1`、`RRULE:FREQ=WEEKLY;BYDAY=MO,WE,FR`。
- `reminders`：iCal TRIGGER，例如 `TRIGGER:P0DT9H0M0S`（提前 9 小时）、`TRIGGER:PT0S`（准时）。
- Veyra 建议：用 Swift 的 `RRULE` 库或自研；存储字符串，计算用 `Calendar` + `DateComponents`；注意 DST/时区/月末/闰年。

---

## 14. Veyra 推荐Schema（SwiftData 风格）

```swift
@Model final class Task {
    var id: UUID
    var title: String
    var notes: String          // 富文本/Markdown
    var dueDate: Date?
    var startDate: Date?
    var isAllDay: Bool
    var priority: Priority     // none/low/medium/high
    var status: Status         // active/completed/abandoned
    var projectID: UUID?
    var parentID: UUID?
    var columnID: UUID?
    var sortOrder: Int
    var isPinned: Bool
    var progress: Int          // 0–100
    var repeatRule: String?    // RRULE
    var repeatFrom: RepeatFrom // 0/1/2
    var seriesID: UUID?
    var occurrenceIndex: Int
    var timeZone: String
    var kind: TaskKind
    var completedAt: Date?
    var createdAt: Date
    var modifiedAt: Date
    var deletedAt: Date?
    @Relationship var tags: [Tag]
    @Relationship var checklistItems: [ChecklistItem]
    @Relationship var reminders: [Reminder]
    @Relationship var attachments: [Attachment]
}
```

### 14.1 设计原则

1. **ID 用 UUID**，不要用整数自增（便于同步/导出/合并，虽然 Veyra 不同步）。
2. **软删除**：`deletedAt` 而不是物理删除；垃圾箱可恢复。
3. **时间用 Date + TimeZone**，不要存本地字符串。
4. **排序用 sortOrder + createdAt 兜底**，避免严格弱序问题。
5. **关系用外键/join table**，不要用逗号分隔字符串。
6. **重复用规则 + 懒生成**，不要预生成无限实例。
7. **UI 状态（折叠/选中/滚动位置）与领域模型分离**，可放 UserDefaults 或单独表。
8. **可迁移**：SwiftData 轻量迁移；复杂迁移写 Versioned Schema。

---

## 15. 从 TickTick 到 Veyra 的字段映射

| TickTick | Veyra | 说明 |
|---|---|---|
| `Task.id` | `Task.id` | 字符串 → UUID |
| `Task.title` | `Task.title` | 直接映射 |
| `Task.content` / `desc` | `Task.notes` | 合并 |
| `Task.isAllDay` | `Task.isAllDay` | 直接 |
| `Task.startDate` / `dueDate` | `Task.startDate` / `dueDate` | 直接 |
| `Task.priority` | `Task.priority` | 0/1/3/5 → 0–3 |
| `Task.status` | `Task.status` | -1/0/2 → enum |
| `Task.projectId` | `Task.projectID` | 直接 |
| `Task.parentId` | `Task.parentID` | 直接 |
| `Task.repeatFlag` | `Task.repeatRule` | RRULE 字符串 |
| `Task.repeatFrom` | `Task.repeatFrom` | 0/1/2 |
| `Task.tags` | `Task.tags` | 多对多 |
| `Task.items` | `Task.checklistItems` | 关系 |
| `Task.reminders` | `Task.reminders` | 多对多 |
| `Task.timeZone` | `Task.timeZone` | IANA |
| `Task.kind` | `Task.kind` | TEXT/NOTE/CHECKLIST |
| `Task.sortOrder` | `Task.sortOrder` | 直接 |
| `Project.*` | `Project.*` | 去掉 permission/team |
| `Column.*` | `Column.*` | 直接 |
| `Tag.*` | `Tag.*` | 去掉 type=team |
| `Habit.*` | `Habit.*` | 去掉 sync |
| `Countdown.*` | `Countdown.*` | 日期转 Date |

---

## 16. 迁移与版本化建议

1. **Schema v1**：Task/Project/Tag/ChecklistItem/Reminder/Filter/Habit/FocusSession/Countdown/Attachment。
2. **迁移策略**：SwiftData `VersionedSchema` + `SchemaMigrationPlan`；每个版本只做加法，避免破坏性改列。
3. **导入器**：CSV → 映射 → 校验 → 事务写入；失败回滚。
4. **导出器**：JSON（完整）+ CSV（任务）+ iCal（日历）；JSON 为备份真源。
5. **备份**：导出前自动备份；恢复前校验版本/校验和。
6. **测试**：模型 round-trip（写入→读取→比较）、时区/DST、重复规则、软删除、级联删除规则。

---

## 17. 未决问题

1. **Task 与 Note 的关系**：TickTick 有 `kind=NOTE` 的 Project 和 Task；Veyra 是否要独立 Note 模型？建议先不做 Notes，P1 再加。
2. **Column 与 Section 的关系**：列表分组、看板列、时间线分组是否同一实体？建议是（Column），但列表“按时间/优先级分组”是动态分组，不应写 Column。
3. **重复实例的存储**：懒生成 vs 预生成；建议懒生成 + exDates，但“显示所有重复实例”需要可枚举。
4. **子任务与检查项的边界**：Veyra 是否两者都做？建议 P0 做检查项，P1 做子任务。
5. **标签层级**：二级嵌套是否 V1.0 必需？建议 P1。
6. **附件存储**：本地 Application Support vs iCloud Drive；Veyra local-first，建议 Application Support + 导出打包。
7. **时区策略**：任务级时区 vs 全局时区；建议任务级（Open API 有 timeZone），UI 默认全局。
8. **软删除保留期**：垃圾箱 30 天 vs 永久；建议 30 天 + 手动清空。

---

## 18. 结论

TickTick 的数据模型可以压缩成一句话：

> **Project 是容器，Task 是核心，ChecklistItem/Tag/Reminder/Attachment 是任务的附属，Habit/Focus/Countdown 是独立模块，Filter 是查询。**

Veyra 不需要照搬 62 张表；建议从 10–12 张核心表开始：

- `Project`、`ProjectGroup`、`Column`
- `Task`、`ChecklistItem`、`Tag`、`TaskTag`
- `Reminder`、`Attachment`
- `Filter`
- `Habit`、`HabitCheckin`
- `FocusSession`
- `Countdown`

这足以覆盖 V1.0 的 P0/P1 本地功能；云/团队/AI 相关表全部 Cut。这样既保持模型清晰，又为后续 P1/P2 留出扩展空间。
