# Veyra 技术架构设计

| 项目 | 内容 |
|---|---|
| 文档版本 | 0.1.0 |
| 日期 | 2026-11-28 |
| 状态 | M1 执行版 |
| 代码基线 | commit `e08cc13`；M0 22 个测试通过；M1 验收套件 79 个（新增 57），当前 11 个失败，见 `docs/acceptance/TEST_REPORT.md` |
| 平台 | macOS 14.0+，Swift 6，Xcode 26+ |
| 构建 | XcodeGen + `project.yml` + `Makefile` |

> 本文档描述**现状**与**目标**。标注“现状”的是当前代码已经存在的；标注“目标”的是 M1/M2 要落地的设计。不要把目标当成已实现能力。

---

## 1. 架构原则

1. **Domain 纯 Swift**：`Veyra/Domain/` 不 import SwiftUI、SwiftData、AppKit；可独立测试，可复用。
2. **单向数据流**：View → AppModel/ViewModel → Repository → SwiftData；Domain 只做纯计算。
3. **Snapshot 边界**：筛选、排序、重复计算使用 `TaskSnapshot`，不把 `@Model` 传入 Domain。
4. **协议隔离持久化**：M1 用 SwiftData，但 Repository 用协议定义，为 GRDB 留退路。
5. **本地优先**：App target 不 import `Network`，不发起任何网络请求；用代码审查 + 测试 + 抓包三重保证。
6. **macOS 14 API 下限**：不使用 macOS 15+ 独有 API；SwiftUI 不足处用 AppKit 补。
7. **Swift 6 严格并发**：`AppModel` 是 `@MainActor`；Domain 类型 `Sendable`；异步边界显式标注。
8. **行为参考、代码自研**：REA 只提供行为/结构线索，不复制代码、资产、字符串。

---

## 2. 现状架构（M0 scaffold）

### 2.1 分层

```
VeyraApp (SwiftUI @main)
  └─ ContentView (NavigationSplitView)
      ├─ SidebarView            侧边栏：智能列表 / 项目 / 标签
      └─ detail: HStack
          ├─ TaskListView 或 CalendarView
          └─ TaskDetailView（选中任务时）
  └─ Settings (SettingsView)

AppModel (@MainActor, ObservableObject)
  ├─ ModelContainer / ModelContext
  ├─ @Published tasks / projects / tags / checklistItems
  ├─ filteredTasks（计算属性）
  └─ CRUD 方法

SwiftData
  ├─ TaskItem
  ├─ ProjectItem
  ├─ TagItem
  └─ ChecklistItem

Domain
  ├─ RecurrenceRule / RecurrenceEngine
  ├─ TaskSnapshot
  ├─ TaskFilter / TaskFilterEngine
  └─ TaskSort
```

### 2.2 现状评价

**做得好的地方**：

- Domain 与 UI 基本分离；`RecurrenceEngine`、`TaskFilterEngine`、`TaskSort` 都能在无 UI 环境测试。
- 使用 `TaskSnapshot` 作为筛选/排序输入，避免了 Domain 依赖 SwiftData。
- 22 个测试覆盖了重复、筛选、排序、持久化的主路径。
- SwiftUI + AppKit 的技术选型正确；macOS 14 下沉足够。

**主要债务**：

| 债务 | 位置 | 影响 | M1 处理 |
|---|---|---|---|
| `AppModel` 同时负责状态、持久化、业务规则 | `AppModel.swift` | 难测试、难替换存储 | 拆 Repository + Service |
| View 直接绑定 `@Model` | `TaskDetailView` | 删除后 `onDisappear` 风险；UI 与存储耦合 | M1 保留绑定，但删除路径必须安全；M2 引入 ViewModel |
| `fatalError` | `AppModel.init` | 容器失败直接崩溃 | 改为错误状态 |
| 无 schema 迁移 | `AppModel.init` | 升级可能丢数据 | `VersionedSchema` |
| 重复完成不推进 | `toggleCompletion` | 核心功能缺失 | P0-03 |
| 排序比较器不满足严格弱序 | `TaskSort.compare` | 降序/相等/空值顺序不稳定 | P0-10 |
| 标签是 `[String]` | `TaskItem.tags` | 重命名不同步 | P0-06 |
| 无 UI 测试目标 | `project.yml` | 验收靠手工 | M1.2 新增 `VeyraUITests` |
| `filteredTasks` 用 `Dictionary(uniqueKeysWithValues:)` | `AppModel.filteredTasks` | 重复 id 会崩溃 | 改为 `Dictionary(_:uniquingKeysWith:)` 或去重 |
| `deleteProject` 不更新 `modifiedAt` | `AppModel.deleteProject` | 修改时间失真 | 更新受影响任务的 `modifiedAt` |
| 验收套件已暴露 5 个 P0 缺陷 | `docs/acceptance/TEST_REPORT.md` | 完成不推进、repeatFrom、DST、排序 | M1.1 逐条修复 |

---

## 3. 目标架构

### 3.1 分层图

```
┌─────────────────────────────────────────────────────────────┐
│ App Layer                                                    │
│  VeyraApp · ContentView · Settings scene · Commands          │
├─────────────────────────────────────────────────────────────┤
│ Presentation Layer (SwiftUI + AppKit bridges)                │
│  SidebarView · TaskListView · CalendarView · TaskDetailView   │
│  QuickAddView · SettingsView · ContextMenu · NSStatusItem     │
├─────────────────────────────────────────────────────────────┤
│ Application Layer                                            │
│  AppModel (@MainActor)                                       │
│  TaskRepository · ProjectRepository · TagRepository          │
│  ChecklistRepository · RecurrenceService                     │
│  NotificationScheduler · BackupService · SearchService       │
├─────────────────────────────────────────────────────────────┤
│ Domain Layer (pure Swift, Sendable)                          │
│  TaskSnapshot · RecurrenceRule · RecurrenceEngine            │
│  TaskQuery · TaskSort · SmartFilter · HabitStreak            │
├─────────────────────────────────────────────────────────────┤
│ Persistence Layer                                            │
│  SwiftData: ModelContainer · ModelContext · @Model entities  │
│  Protocol: TaskStore / ProjectStore / TagStore               │
│  Future: GRDBStore (same protocols)                          │
├─────────────────────────────────────────────────────────────┤
│ Platform                                                     │
│  UserNotifications · WidgetKit · AppIntents · AppKit         │
└─────────────────────────────────────────────────────────────┘
```

### 3.2 依赖规则

- 上层可以依赖下层；下层不得依赖上层。
- Domain 不依赖任何 Apple UI/持久化框架（只依赖 Foundation）。
- Persistence 实现 Application 定义的协议；Application 不知道底层是 SwiftData 还是 GRDB。
- View 不直接调用 `ModelContext`；通过 `AppModel` 或 ViewModel。
- 允许 View 使用 `@Bindable` 绑定 `@Model` 作为 M1 过渡，但**所有写操作必须经过 AppModel 的方法**，以便测试和审计。

### 3.3 模块与文件映射（目标）

```
Veyra/
  App/
    VeyraApp.swift
  Views/
    ContentView.swift
    SidebarView.swift
    TaskListView.swift
    TaskRowView.swift
    TaskDetailView.swift
    QuickAddView.swift
    CalendarView.swift
    SettingsView.swift
    Components/                 # 可复用小组件
  ViewModels/                   # M2 逐步引入
    TaskListViewModel.swift
    TaskDetailViewModel.swift
  Application/
    AppModel.swift              # 状态编排，薄
    Services/
      RecurrenceService.swift
      NotificationScheduler.swift
      BackupService.swift
      SearchService.swift
      ImportExportService.swift
  Persistence/
    PersistenceController.swift
    Repositories/
      TaskRepository.swift
      ProjectRepository.swift
      TagRepository.swift
      ChecklistRepository.swift
    Mappings/
      TaskMapping.swift
  Models/
    TaskItem.swift
    ProjectItem.swift
    TagItem.swift
    ChecklistItem.swift
    HabitItem.swift            # P2
    FocusSession.swift         # P2
    CountdownItem.swift        # P2
    AttachmentItem.swift       # P2
    SmartFilterItem.swift      # P1
  Domain/
    Recurrence.swift
    TaskSnapshot.swift
    TaskFilter.swift
    TaskQuery.swift             # 目标
    TaskSort.swift
    SmartFilter.swift           # P1
    HabitStreak.swift           # P2
  Resources/
    Assets.xcassets
    Localizable.xcstrings       # P1
VeyraTests/
  Domain/
  Persistence/
  Application/
  Fixtures/
VeyraUITests/                   # M1.2 新增
```

### 3.4 当前文件 → 目标位置

| 当前 | 目标 | 说明 |
|---|---|---|
| `Veyra/Domain/Recurrence.swift` | 保留，扩展 | 引擎核心 |
| `Veyra/Domain/TaskFilter.swift` | 保留，新增 `TaskQuery` | 固定列表 → 可组合查询 |
| `Veyra/Domain/TaskSort.swift` | 保留，重写比较器 | 修严格弱序/空值 |
| `Veyra/Persistence/AppModel.swift` | 拆为 `Application/AppModel.swift` + `Persistence/*` | 当前 240 行混合职责 |
| `Veyra/Views/TaskDetailView.swift` | 保留，M2 抽 ViewModel | 先修删除安全 |
| `Veyra/Views/CalendarView.swift` | 保留，扩展数据源 | 增加 `OccurrenceProvider` |

---

## 4. 数据模型

### 4.1 设计约定

1. **主键**：`UUID`，不用自增整数；方便导出/导入/同步（未来）。
2. **时间**：`Date` 存绝对时间点；展示用 `Calendar`/`TimeZone`。
3. **全天**：目标用 `Day(year, month, day)` 表示日历日，不存 `Date`；M1 过渡期用 `startOfDay` + `isAllDay` 归一化。
4. **软删除**：目标 `deletedAt: Date?`；M1 先不做废纸篓，但字段预留。
5. **关系**：当前用 `UUID?` 外键；目标标签/项目用 relationship，避免字符串漂移。
6. **去规范化**：`repeatFrom` 当前同时存在 `recurrenceJSON` 和 `TaskItem.repeatFrom`，必须保证一致；目标只保留规则，`repeatFrom` 作为计算属性。
7. **可序列化**：所有导出实体 `Codable`；JSON 有 `schemaVersion`。
8. **排序**：`sortOrder` 目标改为 `Double`，支持拖拽插入；M1 先用 `Int` 也可以。

```swift
struct Day: Codable, Hashable, Sendable {
    var year: Int
    var month: Int
    var day: Int
}

enum TaskSchedule: Codable, Hashable, Sendable {
    case timed(Date, timeZoneID: String?)
    case allDay(Day)
}
```

### 4.2 Task

#### 现状（`TaskItem`）

| 字段 | 类型 | 说明 |
|---|---|---|
| `id` | `UUID` | `@Attribute(.unique)` |
| `title` | `String` | 无长度限制 |
| `notes` | `String` | |
| `createdAt` | `Date` | |
| `modifiedAt` | `Date` | |
| `completedAt` | `Date?` | 非空即完成 |
| `dueDate` | `Date?` | 截止 |
| `startDate` | `Date?` | 开始 |
| `isAllDay` | `Bool` | |
| `priority` | `Int` | 0–3 |
| `sortOrder` | `Int` | |
| `isPinned` | `Bool` | |
| `projectID` | `UUID?` | 无 relationship |
| `tags` | `[String]` | 无 relationship |
| `recurrenceJSON` | `Data?` | `RecurrenceRule` JSON |
| `repeatFrom` | `Int` | 与 JSON 重复 |
| `parentID` | `UUID?` | 当前未使用 |

#### 目标

| 字段 | 类型 | 说明 | M1 | M2 |
|---|---|---|---|---|
| `id` | `UUID` | 主键 | ✅ 现有 | |
| `title` | `String` | 1–500 字符 | ✅ | 校验 |
| `notes` | `String` | 建议 ≤ 100k | ✅ | |
| `createdAt` / `modifiedAt` | `Date` | UTC | ✅ | |
| `completedAt` | `Date?` | 完成时间 | ✅ | |
| `schedule` | `TaskSchedule` | `.timed(Date, tzID)` / `.allDay(Day)` | 过渡：`dueDate + isAllDay` | ✅ |
| `startDate` | `Date?` | 开始 | ✅ | |
| `priority` | `Priority` | 0–3 枚举 | ✅ Int | 枚举 |
| `sortOrder` | `Double` | 手动排序 | Int | Double |
| `isPinned` | `Bool` | 置顶 | ✅ | |
| `project` | `Project?` | relationship | `projectID` | ✅ |
| `tags` | `[Tag]` | many-to-many | `[String]` | ✅ |
| `checklist` | `[ChecklistItem]` | relationship | `taskID` | ✅ |
| `recurrence` | `RecurrenceRule?` | 规则 | JSON | Codable |
| `seriesID` | `UUID?` | 重复系列 | 新增 | |
| `occurrenceIndex` | `Int` | 系列中第几次 | 新增 | |
| `seriesStart` | `Date?` | 系列锚点 | 新增 | |
| `deletedAt` | `Date?` | 软删除 | 预留 | 废纸篓 |
| `reminderOffsetMinutes` | `Int?` | 提醒偏移 | 新增 | |
| `timeZoneID` | `String?` | 创建时区 | 新增 | |
| `parentID` | `UUID?` | 父任务（嵌套任务 P2） | 移除或保留 | P2 |

**M1 实施建议**：不要一次性重构 `TaskSchedule`。先新增 `seriesID`、`occurrenceIndex`、`seriesStart`、`deletedAt`、`reminderOffsetMinutes`、`timeZoneID`，保留 `dueDate/isAllDay`；在 `TaskSnapshot` 中增加 `dueDay: Day?` 计算属性。M2 再把 `schedule` 落地。

### 4.3 Project

#### 现状（`ProjectItem`）

| 字段 | 类型 |
|---|---|
| `id` | `UUID` |
| `name` | `String` |
| `colorHex` | `String` |
| `sortOrder` | `Int` |
| `createdAt` | `Date` |
| `isArchived` | `Bool` |

#### 目标

| 字段 | 类型 | 说明 | 优先级 |
|---|---|---|---|
| `id` | `UUID` | | P0 |
| `name` | `String` | 大小写不敏感唯一 | P0 |
| `colorHex` | `String` | 侧边栏/详情展示 | P0 |
| `sortOrder` | `Double` | | P1 |
| `createdAt` | `Date` | | P0 |
| `isArchived` | `Bool` | 归档 | P1 |
| `groupID` | `UUID?` | 项目组 | P1 |
| `viewMode` | `String` | list/board | P2 |
| `sortOption` | `TaskSort?` | 项目默认排序 | P2 |

### 4.4 Tag

#### 现状（`TagItem`）

| 字段 | 类型 |
|---|---|
| `id` | `UUID` |
| `name` | `String` |
| `colorHex` | `String` |
| `createdAt` | `Date` |

#### 目标

| 字段 | 类型 | 说明 | 优先级 |
|---|---|---|---|
| `id` | `UUID` | | P0 |
| `name` | `String` | 规范化小写，唯一 | P0 |
| `displayName` | `String` | 展示名，保留大小写 | P1 |
| `colorHex` | `String` | | P0 |
| `createdAt` | `Date` | | P0 |
| `parentTagID` | `UUID?` | 层级标签 | P2 |

**关键决策**：M1 用 `TagItem` 作为标签的唯一来源，任务通过 relationship 或 `tagIDs: [UUID]` 关联；不再用 `[String]` 作为事实来源。若 SwiftData many-to-many 在 macOS 14 有问题，退化为 `tagIDs: [UUID]` + 查表，仍然比字符串可靠。

### 4.5 ChecklistItem

#### 现状

| 字段 | 类型 |
|---|---|
| `id` | `UUID` |
| `title` | `String` |
| `isCompleted` | `Bool` |
| `sortOrder` | `Int` |
| `taskID` | `UUID` |
| `createdAt` | `Date` |

#### 目标

| 字段 | 类型 | 说明 |
|---|---|---|
| `id` | `UUID` | |
| `title` | `String` | 1–500 |
| `isCompleted` | `Bool` | |
| `completedAt` | `Date?` | 新增 |
| `sortOrder` | `Double` | 新增，支持插入 |
| `task` | `Task?` | relationship |
| `createdAt` | `Date` | |

### 4.6 Habit（P2）

参考 REA 提取的 `ZTTHABIT` 行为字段，设计独立模型，不复制列名：

| 字段 | 类型 | 说明 |
|---|---|---|
| `id` | `UUID` | |
| `name` | `String` | |
| `icon` | `String` | SF Symbol |
| `colorHex` | `String` | |
| `goal` | `Double` | 目标值 |
| `unit` | `String` | 次/分钟/页等 |
| `recurrence` | `RecurrenceRule` | 频率 |
| `targetDays` | `Int` | 每周目标天数 |
| `createdAt` | `Date` | |
| `archivedAt` | `Date?` | |
| `checkins` | `[HabitCheckin]` | relationship |
| `streak` | 计算属性 | 由 checkins 推导 |

`HabitCheckin`: `id`, `habitID`, `date: Day`, `value: Double`, `createdAt`.

### 4.7 FocusSession（P2）

| 字段 | 类型 | 说明 |
|---|---|---|
| `id` | `UUID` | |
| `taskID` | `UUID?` | 关联任务 |
| `startedAt` | `Date` | |
| `endedAt` | `Date?` | |
| `duration` | `TimeInterval` | 有效专注 |
| `pausedDuration` | `TimeInterval` | |
| `type` | `FocusType` | focus/shortBreak/longBreak |
| `note` | `String` | |

### 4.8 Countdown（P2）

| 字段 | 类型 | 说明 |
|---|---|---|
| `id` | `UUID` | |
| `name` | `String` | |
| `targetDate` | `Date` | |
| `repeatYearly` | `Bool` | |
| `reminders` | `[ReminderOffset]` | |
| `colorHex` | `String` | |
| `icon` | `String` | |
| `sortOrder` | `Double` | |
| `isPinned` | `Bool` | |

### 4.9 Attachment（P2）

| 字段 | 类型 | 说明 |
|---|---|---|
| `id` | `UUID` | |
| `taskID` | `UUID` | |
| `filename` | `String` | |
| `localPath` | `String` | sandbox 容器内相对路径 |
| `fileSize` | `Int64` | |
| `fileType` | `String` | UTI |
| `createdAt` | `Date` | |

> 需要 `com.apple.security.files.userSelectedReadWrite` entitlement；文件复制到 app container，不保存外部路径的绝对引用。

### 4.10 SmartFilter（P1）

| 字段 | 类型 | 说明 |
|---|---|---|
| `id` | `UUID` | |
| `name` | `String` | |
| `rule` | `Data` | `FilterCondition` JSON |
| `sortOrder` | `Double` | |
| `icon` | `String` | |
| `colorHex` | `String` | |

`FilterCondition`：

```swift
indirect enum FilterCondition: Codable, Equatable, Sendable {
    case project(UUID)
    case tag(UUID)
    case priority(Int)
    case dueWithin(days: Int)
    case isCompleted(Bool)
    case and([FilterCondition])
    case or([FilterCondition])
    case not(FilterCondition)
}
```

### 4.11 Reminder（P1）

| 字段 | 类型 | 说明 |
|---|---|---|
| `id` | `UUID` | |
| `taskID` | `UUID` | |
| `offsetMinutes` | `Int` | 0=到期，负数=提前 |
| `isEnabled` | `Bool` | |
| `lastScheduledAt` | `Date?` | |

M1 只需要 `Task.reminderOffsetMinutes: Int?`（单一提醒）；P1 再拆成多条。

### 4.12 ER 关系（目标）

```
Project 1 ── * Task * ── * Tag
                │
                ├── * ChecklistItem
                ├── * Attachment (P2)
                └── * Reminder (P1)

Task 1 ── * FocusSession (P2)
Task 1 ── * Habit? 否，Habit 独立
SmartFilter 独立
```

### 4.13 约束与索引

- `Tag.name` 唯一（大小写不敏感，应用层规范化 + 唯一约束）。
- `Project.name` 唯一（大小写不敏感）。
- `Task.id`、`Project.id`、`Tag.id`、`ChecklistItem.id` 唯一。
- 查询索引（SwiftData 在 macOS 14 下索引能力有限，M1 先靠内存过滤；GRDB 阶段补）：
  - `Task.dueDate`
  - `Task.projectID`
  - `Task.completedAt`
  - `ChecklistItem.taskID`
  - `Tag.name`
- 外键：M1 用 `UUID?` + 应用层级联；GRDB 阶段加 `FOREIGN KEY ... ON DELETE CASCADE`。

> 注意：`#Index` 宏在较新的 SwiftData 才提供；macOS 14 目标不能依赖。不要为了索引引入 macOS 15+ API。

### 4.14 Schema 迁移

**M1 发布前必须做**：

```swift
enum VeyraSchemaV1: VersionedSchema {
    static var versionIdentifier = Schema.Version(1, 0, 0)
    static var entities: [any PersistentModel.Type] {
        [TaskItem.self, ProjectItem.self, TagItem.self, ChecklistItem.self]
    }
}

enum VeyraSchemaV2: VersionedSchema {
    static var versionIdentifier = Schema.Version(2, 0, 0)
    static var entities: [any PersistentModel.Type] { ... }
}

enum VeyraMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [VeyraSchemaV1.self, VeyraSchemaV2.self]
    }
    static var stages: [MigrationStage] {
        [.lightweight(fromVersion: VeyraSchemaV1.self, toVersion: VeyraSchemaV2.self)]
    }
}
```

迁移原则：

- 只做加法；新字段可选或有默认值。
- 不改名、不改类型；必须改时用 custom migration。
- 每次迁移都有 fixture 测试：V1 store → V2 启动 → 数据完整。
- 迁移前自动导出 JSON 备份到 `Application Support/Veyra/Backups/`（P1）。

---

## 5. 重复引擎设计

### 5.1 现状

`RecurrenceRule` 字段：

| 字段 | 类型 | 说明 |
|---|---|---|
| `frequency` | `RecurrenceFrequency` | daily/weekly/monthly/yearly |
| `interval` | `Int` | ≥1 |
| `weekdays` | `Set<Int>` | 1=周日…7=周六 |
| `monthDays` | `Set<Int>` | 正数=日，负数=倒数 |
| `count` | `Int?` | 次数 |
| `until` | `Date?` | 截止 |
| `repeatFrom` | `RepeatFrom` | 0/1/2 |

`RecurrenceEngine`：

- `occurrences(start:rule:limit:)`：从 `start` 所在日开始逐日扫描，最多 10,000 次迭代。
- `nextOccurrence(after:rule:anchor:completion:)`：先算 `afterDate`，再调用 `occurrences(limit: 1)`。
- `matches(_:anchor:rule:)`：按频率匹配。

### 5.2 现状缺陷（M1 必须修）

| # | 缺陷 | 复现 | 影响 | 对应测试 |
|---|---|---|---|---|
| R-1 | `count` 从查询起点算，不从系列锚点算 | 规则 count=3，从第 3 次开始查，仍返回 3 条 | 系列会多生成 | P1 缺口 / REC-026 |
| R-2 | `until` 与“当天 00:00”比较，晚于 00:00 的 occurrence 被丢弃 | until=2026-01-05 00:00，09:00 的任务被排除 | 少生成 | REC-023 |
| R-3 | `repeatFrom = 1` 没有把完成日作为新锚点，只把它当下界 | 每 3 天，1/1 到期，1/5 完成 → 1/6，而不是 1/8 | 重复推进错 | BUG-02 |
| R-4 | 周间隔按“从 anchor 起的天数/7”，不是按日历周 | anchor 周一 1/5，每 2 周周日 → 1/11，而不是 1/18 | 周重复错 | BUG-09 |
| R-5 | 无 `seriesID`，无法判断某次 occurrence 是否已生成 | 重复任务多次完成会重复创建 | 数据重复 | BUG-01 |
| R-6 | 无虚拟 occurrence，日历看不到未来重复 | 日历只有已落库任务 | 体验缺失 | — |
| R-7 | 全天任务用 `Date`，跨时区会漂移 | 旅行后日期变前一天/后一天 | 数据错 | REC-045 |
| R-8 | `nextOccurrence` 不检查系列是否结束（`until`/`count` 已耗尽） | 仍可能返回 | 边界错 | REC-051 |
| R-9 | 完成重复任务不生成下一次 | `toggleCompletion` 只写 `completedAt` | P0 功能缺失 | BUG-01 |
| R-10 | DST 切换日墙钟漂移 | 09:00 → 03-08 变 10:00、11-01 变 08:00 | 提醒/展示错 | BUG-05 |

### 5.3 目标模型

```swift
struct RecurrenceSeries: Equatable, Sendable {
    var id: UUID
    var anchor: Date              // 第一次 occurrence 的日期/时间
    var rule: RecurrenceRule
    var timeZoneID: String
    var completedCount: Int       // 已完成的 occurrence 数
    var endedAt: Date?            // 用户手动结束系列
}

struct Occurrence: Equatable, Sendable {
    var seriesID: UUID
    var index: Int                // 从 anchor 起第几次，0-based
    var date: Date
    var isAllDay: Bool
    var taskID: UUID?             // 已落库的实例；nil = 虚拟
}
```

### 5.4 目标 API（M2）

> **M1 兼容策略**：现有验收测试直接调用 `RecurrenceEngine.occurrences(start:rule:limit:)` 和 `nextOccurrence(after:rule:anchor:completion:)`。M1 保留这两个签名，只修正内部语义；不要为了“目标 API”破坏 Testing 已写的 79 个用例。M2 再引入协议化 API。

```swift
public protocol RecurrenceProviding: Sendable {
    /// 返回 [range.start, range.end] 内的 occurrence，按日期升序。
    func occurrences(
        for series: RecurrenceSeries,
        in range: DateInterval,
        calendar: Calendar
    ) -> [Occurrence]

    /// 返回严格晚于 date 的下一次 occurrence。
    func nextOccurrence(
        for series: RecurrenceSeries,
        after date: Date,
        completion: Date?,
        calendar: Calendar
    ) -> Occurrence?
}
```

### 5.5 生成算法

```
func occurrences(series, range, calendar) -> [Occurrence] {
    guard rule.isEffective else { return [] }
    let tz = TimeZone(identifier: series.timeZoneID) ?? calendar.timeZone
    var cal = calendar
    cal.timeZone = tz

    let anchorDay = cal.startOfDay(for: series.anchor)
    let time = cal.dateComponents([.hour, .minute, .second], from: series.anchor)
    let untilEnd = rule.until.map { cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: $0)) }

    var result: [Occurrence] = []
    var index = 0
    var cursor = anchorDay

    while result.count < 10_000 {
        // 1) 终止条件
        if let count = rule.count, index >= count { break }
        if let untilEnd, cursor > untilEnd { break }
        if cursor > range.end { break }

        // 2) 匹配
        if matches(cursor, anchor: anchorDay, rule: rule, calendar: cal) {
            let occurrenceDate = makeOccurrenceDate(day: cursor, time: time, calendar: cal)
            if occurrenceDate >= range.start && occurrenceDate <= range.end {
                result.append(Occurrence(seriesID: series.id, index: index, date: occurrenceDate, isAllDay: time.hour == nil, taskID: nil))
            }
            index += 1
        }

        // 3) 前进
        guard let next = cal.date(byAdding: .day, value: 1, to: cursor) else { break }
        cursor = next
    }
    return result
}
```

**优化**：日/周/月/年可以按频率跳跃，而不是逐日扫描；M1 先逐日（最多 366 天/年，够用），M2 再优化到按月跳。

### 5.6 重复匹配语义

#### Daily

```
days = calendar.dateComponents([.day], from: anchorDay, to: day).day
return days % interval == 0
```

- `anchorDay` 当天算第 0 天，匹配。
- 负数不会出现（cursor ≥ anchor）。

#### Weekly

```
weekStart(anchor) = anchorDay - ((weekday(anchor) - firstWeekday + 7) % 7)
weekStart(day)    = day - ((weekday(day) - firstWeekday + 7) % 7)
weeks = daysBetween(weekStart(anchor), weekStart(day)) / 7
return weeks % interval == 0 && allowedWeekdays.contains(weekday(day))
```

- 周以 `calendar.firstWeekday` 为起点。
- 只生成 `day >= anchorDay` 的 occurrence；anchor 所在周中早于 anchor 的星期不生成。
- `weekdays` 为空时默认 `weekday(anchor)`。

#### Monthly

```
months = (year - anchorYear) * 12 + (month - anchorMonth)
return months % interval == 0 && monthDayMatches(day, monthDays)
```

`monthDayMatches`：

- 正数 `d`：`day == d`；如果该月没有这一天，**跳过**（不夹到月末）。
- 负数 `-n`：`day == daysInMonth - n + 1`；`-1` = 最后一天。
- `monthDays` 为空时默认 `anchorDay`。
- 例：每月 31 日 → 1/31、3/31、5/31，2 月/4 月跳过。
- 例：每月 -1 → 1/31、2/28（或 29）、3/31。

#### Yearly

```
yearDiff = year - anchorYear
return yearDiff % interval == 0 && month == anchorMonth && day == anchorDay
```

- 2 月 29 日：非闰年跳过，不夹到 2/28。
- 12 月 31 日：每年匹配。
- “每年最后一天”用 P1 的 `monthDays: [-1]` + yearly 组合或新增 `yearlyLastDay` 规则。

### 5.7 时间与 DST

**规则**：

1. 所有日期推进用 `calendar.date(byAdding: .day, value: 1, to:)`，**禁止** `date + 86400`。
2. 定时 occurrence 用 `calendar.date(bySettingHour:minute:second:of:)` 或 `date(byAdding: timeComponents, to: startOfDay)`。
3. 春令时缺口（02:30 不存在）：`Calendar` 通常返回 03:30；测试确认并固定策略为“向前跳到下一个有效时间”。
4. 秋令时重叠（01:30 出现两次）：`Calendar` 通常返回第一次（较早偏移）；测试确认并固定策略为“第一次”。
5. 全天 occurrence 没有 time；用 `Day` 比较，不受 DST 影响。
6. 规则保存 `timeZoneID`；展示时用当前时区格式化，但 occurrence 计算用规则时区（M2 完整支持）。

**测试用例**：

| 用例 | 时区 | 期望 |
|---|---|---|
| 2026-03-08 02:30 每日 | America/Los_Angeles | 03:30 或下一有效时间，不崩溃 |
| 2026-11-01 01:30 每日 | America/Los_Angeles | 第一次 01:30（PDT），不是第二次 |
| 2026-03-08 全天 | America/Los_Angeles | 仍是 3/8，不受 23 小时影响 |
| 2026-11-01 全天 | America/Los_Angeles | 仍是 11/1，不受 25 小时影响 |

### 5.8 `repeatFrom` 语义

| 值 | 名称 | 锚点 | 下一次 occurrence |
|---|---|---|---|
| 0 | 原日期（originalDate） | 系列原始锚点 | 严格晚于**当前实例的 due date**，按原网格 |
| 1 | 完成日期（completionDate） | **完成日** | 以完成日为新锚点，按规则生成严格晚于完成日的下一次；保留原时间 |
| 2 | 日历默认（calendarDefault） | 系列原始锚点 | 严格晚于**今天（完成日）**，按原网格跳过已过期 |

**关键**：

- `repeatFrom = 0` 不改变网格；即使下一次已过期，也保留它（任务立即逾期）。
- `repeatFrom = 1` 改变锚点；完成日成为新起点。日间隔 3、1/5 完成 → 1/8（不是原网格的 1/7）。
- `repeatFrom = 2` 不改变网格；从今天之后找原网格的下一次。日间隔 3、1/5 完成 → 1/7（原网格 1/4、1/7、1/10…）。
- 调用 `nextOccurrence` 时，`date` 参数的语义必须明确：
  - `repeatFrom = 0`：`date` = 当前实例的 due date。
  - `repeatFrom = 1`：`date` = 完成日（或 `completion`）。
  - `repeatFrom = 2`：`date` = 今天（完成日）。
- 目标 API 用 `completion` 单独传，不再让调用方猜。

**例子 A**：每日 interval=3，due=1/1，1/5 完成。

| repeatFrom | 下一次 | 说明 |
|---|---|---|
| 0 | 1/4 | 原网格 1/1、1/4、1/7…；严格晚于 due 1/1 |
| 1 | 1/8 | 完成日 1/5 作为新锚点，+3 天 |
| 2 | 1/7 | 今天 1/5 之后，原网格的下一个是 1/7 |

**例子 B**：每日 interval=1，due=1/10，1/12 完成。

| repeatFrom | 下一次 | 说明 |
|---|---|---|
| 0 | 1/11 | 原网格；1/11 已过期，任务立即逾期 |
| 1 | 1/13 | 完成日 +1 天 |
| 2 | 1/13 | 今天之后 |

> 这是 TickTick 公开行为语义的合理推断；M1 以自动化测试固定，不以“和 TickTick 完全一致”为验收标准。

### 5.9 完成与系列推进

```
func complete(_ task: Task, at now: Date) {
    task.completedAt = now
    task.modifiedAt = now

    guard let series = task.series else { return }

    guard let next = recurrence.nextOccurrence(
        for: series,
        after: task.dueDate ?? now,
        completion: now,
        calendar: calendar
    ) else {
        series.endedAt = now
        return
    }

    let nextTask = task.copyAsNextOccurrence(
        dueDate: next.date,
        seriesID: series.id,
        occurrenceIndex: next.index
    )
    // 复制所有子任务并重置为未完成；新任务 completedAt = nil
    context.insert(nextTask)
    series.completedCount += 1
    save()
}
```

> M1 实现时把 `nextOccurrence(for:...)` 换成现有 `nextOccurrence(after:rule:anchor:completion:)`；语义相同，不要改 Testing 已调用的签名。

**规则**：

1. 原任务保留 `completedAt`，进入 Completed 列表。
2. 新任务 `createdAt = now`，`modifiedAt = now`，`completedAt = nil`。
3. 新任务复制标题、备注、项目、标签、优先级、重复规则、提醒设置。
4. 子任务复制为未完成；已完成的子任务也复制为未完成（下一次是新的尝试）。
5. `seriesID` 相同；`occurrenceIndex = next.index`。
6. `count` 由系列 `index` 判断，不由 `completedCount` 单独判断（用户可能跳过某次）。
7. 撤销原任务完成：不删除已生成的下一次；UI 提示“下一次已生成，可手动删除”。
8. 删除当前实例：不影响系列；未来虚拟实例仍按规则生成（P1）。
9. “删除所有未来”：设置 `series.endedAt`（P1）。

### 5.10 虚拟 occurrence 与日历

M1 的日历可以先只显示已落库任务；M1.5/P1 引入 `OccurrenceProvider`：

```
protocol OccurrenceProviding {
    func occurrences(in range: DateInterval, calendar: Calendar) -> [Occurrence]
}
```

实现：

1. 查询已落库的重复实例（`seriesID != nil`）。
2. 对每个未结束的系列，调用 `RecurrenceEngine` 生成范围内 occurrence。
3. 按 `seriesID + Day` 去重；已落库的优先。
4. 返回 `[Occurrence]`，`taskID` 为空表示虚拟。
5. 用户编辑/完成虚拟 occurrence 时，先 materialize 成 `TaskItem`。

**稳定 identity**：

```swift
struct OccurrenceIdentity: Hashable {
    let seriesID: UUID
    let day: Day
}
```

### 5.11 边界用例矩阵

| ID | 用例 | 期望 | 现状 |
|---|---|---|---|
| R-01 | 每日 interval=2，1/1 起 | 1/1、1/3、1/5 | ✅ |
| R-02 | 每周 weekdays=[2,4,6]，1/1 起 | 1/2、1/5、1/7… | ✅ |
| R-03 | 每月 15 日 | 1/15、2/15、3/15 | ✅ |
| R-04 | 每月 31 日 | 1/31、3/31、5/31（跳过 2/4） | ✅ |
| R-05 | 每月 -1 | 1/31、2/28、3/31 | ✅ |
| R-06 | 每年 2/29 | 仅闰年 | ❌ 缺测试 |
| R-07 | 每年 12/31 | 每年 | ❌ 缺测试 |
| R-08 | count=3 | 共 3 次 | ⚠️ 从查询起点算 |
| R-09 | until=1/5 00:00，occurrence 09:00 | 包含 1/5 | ❌ 被排除 |
| R-10 | repeatFrom=0，due 1/1，1/5 完成，interval=3 | 1/4 | ❌ 未实现 |
| R-11 | repeatFrom=1，due 1/1，1/5 完成，interval=3 | 1/8 | ❌ BUG-02 |
| R-12 | repeatFrom=2，due 1/1，1/5 完成，interval=3 | 1/7 | ❌ 语义含糊 |
| R-13 | DST 春令时 02:30 | 不崩溃，时间有效 | ❌ 缺测试 |
| R-14 | DST 秋令时 01:30 | 第一次 01:30 | ❌ 缺测试 |
| R-15 | 全天任务跨时区 | 日历日不变 | ❌ 缺测试 |
| R-16 | 周间隔 2，anchor 周三 | 按日历周 | ❌ 可能错位 |
| R-17 | 时区改变后重算 | 语义不变 | ❌ 缺测试 |
| R-18 | 非法规则 count=0 | 无 occurrence | ✅ `isEffective` |
| R-19 | 1000 次 occurrence 性能 | < 50ms | ❌ 缺基准 |
| R-20 | 月末 30 日在 2 月 | 跳过 | ✅ |

---

## 6. 筛选、排序、搜索设计

### 6.1 现状

`TaskFilter`：

```swift
enum TaskFilter {
    case inbox
    case today
    case upcoming(Int)
    case all
    case project(UUID)
    case tag(String)
    case priority(Int)
    case search(String)
}
```

`TaskFilterEngine.matches`：

- 所有 filter 先排除 `isCompleted`。
- Today：due 或 start < 明天 0 点。
- Upcoming：due 或 start 在 `[明天, 明天+days)`。
- Search：标题/备注/标签 `localizedCaseInsensitiveContains`。

`TaskSort.compare`：

- 置顶优先、未完成优先。
- 按 option 比较，方向取反。
- 问题：降序且相等时返回 `true`；降序时 `nil` due date 排到最前。

### 6.2 目标查询模型

```swift
struct TaskQuery: Equatable, Sendable {
    var scope: Scope
    var searchText: String
    var showCompleted: Bool
    var priorities: Set<Int>
    var dueRange: DateInterval?
    var sort: TaskSort

    enum Scope: Equatable, Sendable {
        case inbox
        case today
        case upcoming(Int)
        case all
        case project(UUID)
        case tag(UUID)
        case smartFilter(UUID)
    }
}
```

- `TaskFilter` 保留作为侧边栏映射，内部转 `TaskQuery`。
- `TaskQueryEngine.matches(_ snapshot: TaskSnapshot, query: TaskQuery, now: Date, calendar: Calendar) -> Bool`。
- 搜索与筛选可组合：`query.searchText` 非空时先按 scope 过滤，再按 token AND 匹配。
- `showCompleted` 只影响 All/搜索/项目/标签，不影响 Today/Upcoming（它们默认只看未完成）。

### 6.3 搜索

**M1**：

- 输入按空白切 token；每个 token 必须匹配标题/备注/标签之一（AND）。
- 使用 `localizedStandardContains`（大小写/变音符号不敏感）。
- 中文子串天然支持；不需要分词。
- 空查询返回当前 scope 全部。
- 搜索范围显示在标题中（“Search in All Tasks”）。

**P1**：

- 拼音首字母/全拼（参考 `TTPinyinSearchHelper` 的行为，不复制实现）。
- 搜索历史。
- 搜索结果高亮。
- FTS5（GRDB 阶段）。

**性能**：

- `AppModel` 缓存 `snapshots: [TaskSnapshot]`，在 `refresh()`/`save()` 后重建。
- `filteredTasks` 每次渲染只算一次；避免在 `ForEach` 内重复 map。
- 10k 任务：先在内存过滤；50k 任务再考虑 GRDB/FTS。

### 6.4 排序

**M1 兼容策略**：现有验收测试直接调用 `TaskSort.compare(_:_:) -> Bool`，并断言“相等键在两个方向都返回 false”。M1 保留这个 Bool API，内部用 `ComparisonResult` 计算键；不要为了“更漂亮”的 API 破坏 Testing 已写的测试。M2 再评估是否改为 `ComparisonResult`。

**目标结构**：

```swift
enum TaskSortOption: String, CaseIterable, Codable, Sendable {
    case dueDate, priority, title, created, modified, sortOrder
}

enum TaskSortDirection: String, Codable, Sendable {
    case ascending, descending
}

struct TaskSort: Equatable, Sendable {
    var option: TaskSortOption
    var direction: TaskSortDirection
    var pinFirst: Bool = true
    var completedPlacement: CompletedPlacement = .bottom
    var nilPlacement: NilPlacement = .last
}
```

**比较器规则**：

1. `pinFirst`：置顶永远在前，不受 direction 影响。
2. `completedPlacement`：未完成在前（默认），不受 direction 影响。
3. 主键比较：
   - Due Date：`nil` 按 `nilPlacement`（默认最后），**不受 direction 影响**；非空按时间。
   - Priority：数值大的优先（High > Medium > Low > None）；direction 可反转。
   - Title：`localizedStandardCompare`；direction 可反转。
   - Created/Modified：时间；direction 可反转。
   - Sort Order：数值；direction 可反转。
4. 相等时按 `createdAt` 升序兜底；`createdAt` 也相等时视为等价（不强制按 `id` 排序，避免破坏现有验收测试的“等价”语义）。
5. **相等必须返回 `false`**（两个方向都 false），不能在降序时把 `false` 取反成 `true`。
6. 方向只作用于“非等价”的键比较；`nil` 哨兵、pin、completed 分组不参与反转。

**M1 修复示例**：

```swift
func compare(_ a: TaskSnapshot, _ b: TaskSnapshot) -> Bool {
    if a.isPinned != b.isPinned { return a.isPinned }
    if a.isCompleted != b.isCompleted { return !a.isCompleted }

    // 无截止日期是“桶”，不是可排序值：无论升降序都排在最后。
    if option == .dueDate {
        switch (a.dueDate, b.dueDate) {
        case (nil, .some): return false
        case (.some, nil): return true
        default: break
        }
    }

    var result = compareKeys(a, b)          // ComparisonResult
    if result == .orderedSame {
        result = compareDates(a.createdAt, b.createdAt)
    }
    if result == .orderedSame { return false }

    return direction == .ascending
        ? result == .orderedAscending
        : result == .orderedDescending
}

private func compareKeys(_ a: TaskSnapshot, _ b: TaskSnapshot) -> ComparisonResult {
    switch option {
    case .dueDate:
        switch (a.dueDate, b.dueDate) {
        case let (l?, r?):
            return l < r ? .orderedAscending : l > r ? .orderedDescending : .orderedSame
        case (nil, .some):
            return .orderedDescending   // nil 最后，不受方向影响
        case (.some, nil):
            return .orderedAscending
        case (nil, nil):
            return .orderedSame
        }
    case .priority:
        if a.priority != b.priority {
            return a.priority > b.priority ? .orderedAscending : .orderedDescending
        }
        return .orderedSame
    case .title:
        return comparisonResult(a.title.localizedStandardCompare(b.title))
    case .created:
        return compareDates(a.createdAt, b.createdAt)
    case .modified:
        return compareDates(a.modifiedAt, b.modifiedAt)
    case .sortOrder:
        return a.sortOrder == b.sortOrder
            ? .orderedSame
            : a.sortOrder < b.sortOrder ? .orderedAscending : .orderedDescending
    }
}

func comparisonResult(_ value: Int) -> ComparisonResult {
    switch value {
    case ..<0: return .orderedAscending
    case 0: return .orderedSame
    default: return .orderedDescending
    }
}

func compareDates(_ lhs: Date, _ rhs: Date) -> ComparisonResult {
    lhs < rhs ? .orderedAscending : lhs > rhs ? .orderedDescending : .orderedSame
}

```

> 注意：`compare` 先比较业务键；若等价，再比较 `createdAt`；`createdAt` 也相等时返回 `false`（两个方向都等价）。不要用 `id` 作为第二兜底，否则现有验收测试“相同 due + 相同 createdAt 必须等价”会失败。

### 6.5 智能筛选（P1）

- `FilterCondition` 树 → `TaskQuery`（内存）或 SQL（GRDB）。
- 校验：最多 50 个节点；禁止空 `and`/`or`；未知类型拒绝导入。
- SQL 使用参数绑定，不拼接字符串。
- 示例：

```sql
SELECT * FROM task
WHERE completed_at IS NULL
  AND project_id = ?
  AND priority IN (?, ?)
ORDER BY pinned DESC, due_date ASC
```

---

## 7. UI 架构

### 7.1 现状

- `ContentView`：`NavigationSplitView` 两栏（sidebar + detail），detail 内部 `HStack` 放列表/日历 + 详情。
- `SidebarView`：`List(selection:)` 三个 Section；项目/标签用 `TextField` + `onSubmit` 新增。
- `TaskListView`：`List(selection:)` + `.searchable`；`TaskRowView` 显示完成、标题、截止、优先级、标签。
- `TaskDetailView`：`Form` + `@Bindable task`；`RecurrenceEditor` 只暴露频率/间隔/repeatFrom。
- `QuickAddView`：`NavigationStack` + `Form`，`sheet` 呈现。
- `CalendarView`：42 格 `LazyVGrid`，只按 `dueDate` 过滤。
- `SettingsView`：简单 `Form`，版本号硬编码。

### 7.2 目标布局

```
NavigationSplitView {
    SidebarView()
        .navigationSplitViewColumnWidth(min: 210, ideal: 250, max: 320)
} content: {
    // 列表或日历
    if model.showingCalendar {
        CalendarView()
    } else {
        TaskListView()
    }
} detail: {
    // 选中任务详情；无选中时显示空状态
    if let task = model.selectedTask {
        TaskDetailView(task: task)
    } else {
        ContentUnavailableView("Select a Task", systemImage: "sidebar.right")
    }
}
```

- 三栏真正分离，避免 `HStack` 中详情挤压列表。
- `columnVisibility` 持久化（`@SceneStorage`）。
- 侧边栏可折叠。
- 详情面板最小 320、理想 380、最大 460。

### 7.3 AppKit 集成点

| 需求 | 方案 | 阶段 |
|---|---|---|
| 侧边栏上下文菜单 | `NSMenu` / SwiftUI `.contextMenu` | M1 |
| 列表拖拽 | `.draggable` / `.dropDestination`；复杂时 `NSOutlineView` | P1 |
| 菜单栏快速捕获 | `MenuBarExtra` / `NSStatusItem` | P1 |
| 窗口工具栏 | `NSToolbar` / SwiftUI `.toolbar` | M1 |
| 系统通知 | `UserNotifications` | M1 |
| 文件选择 | `NSOpenPanel` / `NSSavePanel` | M1 |
| 可访问性 | `NSAccessibility` identifiers | M1 |
| 深链 | `onOpenURL` + `veyra://` | P2 |

### 7.4 状态与 ViewModel

**M1**：

- `AppModel` 继续作为 `@StateObject`，用 `@Published` 驱动。
- View 可以用 `@Bindable` 绑定 `TaskItem`，但写操作调用 `AppModel` 方法。
- `TaskDetailView` 的 `onDisappear` 必须先判断 `task.isDeleted` 或捕获删除状态；M1 先修这个 bug。

**M2**：

- `TaskListViewModel`：输入 `TaskQuery`，输出 `[TaskSnapshot]`、计数、空状态。
- `TaskDetailViewModel`：输入 `TaskID`，输出 snapshot + 编辑命令。
- `AppModel` 变薄，只做协调。
- 好处：UI 测试可以不依赖 SwiftData。

### 7.5 键盘与焦点

- `.commands` 中注册：`⌘N`、`⌘F`、`⌘⌫`、`⌘1–4`、`⇧⌘C`。
- `@FocusState` 管理：搜索框、标题、子任务输入。
- `Space` 完成任务：在 `TaskRowView` 上 `.onKeyPress(" ")`（macOS 14+）或 `NSEvent` 监听。
- 删除后焦点落到列表下一行；列表为空时落到侧边栏。
- `Esc` 关闭 sheet/取消编辑。

### 7.6 可访问性

- 所有按钮加 `.accessibilityLabel`。
- 任务行加 `.accessibilityElement(children: .combine)` 和 `.accessibilityIdentifier("task.row.<uuid>")`。
- 完成按钮 identifier：`task.complete.<uuid>`。
- 侧边栏项：`sidebar.inbox`、`sidebar.today`、`sidebar.upcoming`、`sidebar.all`、`sidebar.project.<uuid>`、`sidebar.tag.<uuid>`。
- 搜索框：`search.field`。
- 排序菜单：`sort.menu`。
- 使用 `Accessibility Inspector` 检查；XCUITest 用 identifier 定位。

### 7.7 本地化

- M1 英文；P1 加 `Localizable.xcstrings`，支持 `zh-Hans`。
- 所有用户可见字符串用 `String(localized:)` 或 `Text("key")`，不硬编码。
- 日期/数字用 `DateFormatter`/`FormatStyle`，不手动拼。
- 中文测试：标题、标签、搜索、通知文案。

### 7.8 深色模式与视觉

- 使用系统颜色（`.primary`、`.secondary`、`.accentColor`），不自定义固定色。
- 优先级颜色：红/橙/蓝/灰，提供 `AccessibilityContrast` 检查。
- 空状态用 `ContentUnavailableView`。
- 动画：列表增删、完成勾选、详情切换；尊重“减少动态效果”。

---

## 8. 持久化与迁移

### 8.1 SwiftData 现状

```swift
let schema = Schema([TaskItem.self, ProjectItem.self, TagItem.self, ChecklistItem.self])
let configuration = ModelConfiguration("Veyra", schema: schema, isStoredInMemoryOnly: inMemory)
container = try ModelContainer(for: schema, configurations: [configuration])
context = ModelContext(container)
context.autosaveEnabled = false
```

- `@Attribute(.unique)` 在 `id` 上。
- `AppModel` 持有 context，`refresh()` 全量 fetch。
- `save()` 与 `saveOnly()` 完全重复。
- 容器失败 `fatalError`。

### 8.2 目标持久化层

```swift
protocol TaskStore: Sendable {
    func fetchAll() throws -> [TaskRecord]
    func fetch(id: UUID) throws -> TaskRecord?
    func upsert(_ record: TaskRecord) throws
    func delete(id: UUID) throws
    func count() throws -> Int
}
```

- `TaskRecord` 是 Domain 的 `Codable` 值类型，不依赖 SwiftData。
- `SwiftDataTaskStore` 负责映射 `TaskItem` ↔ `TaskRecord`。
- `AppModel` 依赖 `TaskStore`，测试用 `InMemoryTaskStore`。
- 好处：迁移到 GRDB 时只换实现；UI 测试不碰真实数据库。

### 8.3 ModelContext 策略

- 主 context 在 `@MainActor`；`autosaveEnabled = false`，所有写操作显式 `save()`。
- 批量导入/迁移用后台 context，避免阻塞 UI。
- 删除前 `context.delete`，保存后 `refresh()`。
- 错误不吞：`save()` 失败设置 `errorMessage`，并记录 `os.Logger`。
- 不在 View 的 `onDisappear` 里对可能已删除的对象调用方法。

### 8.4 迁移策略

1. **V1（M1 发布）**：当前四个模型 + 新增字段（`seriesID`、`occurrenceIndex`、`deletedAt` 等）。
2. **V1.1**：标签 relationship、项目 relationship。
3. **V2**：`TaskSchedule` / `Day`、Habit/Focus/Countdown/Attachment。
4. 每次迁移：
   - 复制一份生产数据库 fixture。
   - 用旧 schema 启动、写入数据、关闭。
   - 用新 schema 启动、验证。
   - 自动备份 JSON。
5. 迁移失败：不静默清空；显示恢复界面，保留原文件。

### 8.5 SwiftData 的限制

| 限制 | 影响 | 对策 |
|---|---|---|
| 无 FTS5 | 中文/拼音搜索只能内存 | M1 内存；P1 GRDB |
| `#Index` 在 macOS 14 不可用 | 大数据量查询慢 | 内存过滤；GRDB 补索引 |
| 复杂关系/级联有限 | 标签/项目同步麻烦 | 应用层级联；relationship |
| 迁移 API 较新 | 升级风险 | fixture 测试；JSON 备份 |
| 性能随数据量下降 | 50k 任务可能卡 | 基准测试；GRDB 预案 |

### 8.6 SwiftData → GRDB 迁移路径

**触发条件**（满足任一）：

- 任务数 > 50,000，筛选/排序 > 300ms。
- 需要 FTS5/拼音搜索。
- Widget 需要共享数据库。
- 需要精细索引/外键/迁移控制。
- 需要导出 SQL 调试。

**步骤**：

1. **协议化**：`TaskStore`/`ProjectStore`/`TagStore` 已就位；SwiftData 实现不改行为。
2. **双读影子**：`GRDBStore` 与 `SwiftDataStore` 并行一个版本；读 GRDB、写两者；对比校验。
3. **迁移工具**：读 SwiftData → 写 GRDB，事务内完成；校验任务数、项目数、标签数、关键字段 hash。
4. **切换默认**：`PersistenceController` 根据 `storeType` 选择；保留 SwiftData 只读回退。
5. **清理**：两个版本后移除 SwiftData 代码。

**GRDB schema 草案**：

```sql
CREATE TABLE task (
  id TEXT PRIMARY KEY,
  title TEXT NOT NULL,
  notes TEXT NOT NULL DEFAULT '',
  created_at TEXT NOT NULL,
  modified_at TEXT NOT NULL,
  completed_at TEXT,
  due_date TEXT,
  start_date TEXT,
  is_all_day INTEGER NOT NULL DEFAULT 0,
  priority INTEGER NOT NULL DEFAULT 0,
  sort_order REAL NOT NULL DEFAULT 0,
  is_pinned INTEGER NOT NULL DEFAULT 0,
  project_id TEXT REFERENCES project(id) ON DELETE SET NULL,
  recurrence_json BLOB,
  series_id TEXT,
  occurrence_index INTEGER NOT NULL DEFAULT 0,
  deleted_at TEXT
);
CREATE INDEX idx_task_due ON task(due_date);
CREATE INDEX idx_task_project ON task(project_id);
CREATE INDEX idx_task_completed ON task(completed_at);

CREATE TABLE task_tag (
  task_id TEXT NOT NULL REFERENCES task(id) ON DELETE CASCADE,
  tag_id TEXT NOT NULL REFERENCES tag(id) ON DELETE CASCADE,
  PRIMARY KEY (task_id, tag_id)
);

CREATE VIRTUAL TABLE task_fts USING fts5(
  title, notes, content='task', content_rowid='rowid'
);
```

- `PRAGMA journal_mode=WAL;`
- `PRAGMA foreign_keys=ON;`
- 日期用 ISO-8601 UTC 字符串或 Unix 秒；团队统一。
- Widget 通过 App Group 读取同一 GRDB 文件（只读）。

### 8.7 JSON 备份格式

```json
{
  "schemaVersion": 1,
  "exportedAt": "2026-11-28T07:00:00Z",
  "app": "Veyra",
  "tasks": [
    {
      "id": "…",
      "title": "写周报",
      "notes": "",
      "createdAt": "2026-11-01T09:00:00Z",
      "modifiedAt": "2026-11-28T07:00:00Z",
      "completedAt": null,
      "dueDate": "2026-11-28T10:00:00Z",
      "startDate": null,
      "isAllDay": false,
      "priority": 2,
      "sortOrder": 0,
      "isPinned": false,
      "projectID": "…",
      "tags": ["work"],
      "recurrence": { "frequency": "weekly", "interval": 1, "weekdays": [2, 4], "repeatFrom": 0 },
      "seriesID": null,
      "occurrenceIndex": 0
    }
  ],
  "projects": [],
  "tags": [],
  "checklistItems": []
}
```

- 导入时校验 `schemaVersion`；未知字段忽略；缺 `id/title/createdAt` 报错。
- 合并模式按 `id` upsert；替换模式清空后写入，事务内完成。
- 导出前 `save()`，确保一致。

---

## 9. 通知、Widget、AppIntents 路线图

### 9.1 本地通知（M1）

**协议**：

```swift
protocol NotificationScheduling: Sendable {
    func requestAuthorization() async -> Bool
    func schedule(_ request: ScheduledNotification) async
    func cancel(identifiers: [String]) async
    func pendingIdentifiers() async -> [String]
}

struct ScheduledNotification: Sendable, Equatable {
    let identifier: String
    let title: String
    let body: String
    let fireDate: Date
    let taskID: UUID
    let occurrenceIndex: Int
}
```

**实现**：

- `UNUserNotificationCenter.current()`。
- 请求授权：第一次用户启用提醒时；不在启动时弹。
- `UNCalendarNotificationTrigger(dateMatching:repeats:false)`，用本地 `Calendar` 组件。
- 标识：`task.<uuid>.<occurrenceIndex>`。
- 点击通知：`UNUserNotificationCenterDelegate` → `model.select(taskID)`；需要 `NSApplication` 生命周期。
- 重新调度时机：
  - 启动
  - 完成任务
  - 修改规则/截止日期
  - 删除任务
  - 时区变化（`NSSystemTimeZoneDidChange`）
  - 日历日变化（`NSCalendarDayChanged`）
- 只调度未来 30 天，避免 pending 过多。
- 权限拒绝：`NotificationSettings` 显示引导；应用内 Today/过期标记仍有效。

**测试**：

- `MockNotificationScheduler` 记录 schedule/cancel 调用。
- 单元测试：完成任务 → 生成下一次 → 旧通知取消、新通知安排。
- UI 测试：签名构建上收到通知（手工/半自动）。
- 边界：时区变化、DST、`until`、`count`。

### 9.2 Widget（M2）

- 新增 `VeyraWidgets` extension target（`project.yml`）。
- WidgetKit：`TimelineProvider` + `Entry`。
- 数据：App Group `group.com.veyra.app`；每次保存写一份轻量 JSON 快照（Today、Next 7、计数）。
- Widget：
  - Small：Today 前三条 + 数量。
  - Medium：Next 7 Days。
  - Small：统计（完成数）。
- 深链：`veyra://today`、`veyra://task/<uuid>`；`onOpenURL` 处理。
- 刷新：`WidgetCenter.reloadAllTimelines()`；节流（例如 5 分钟）。
- 限制：extension 不能直接用主 app 的 SwiftData 容器（除非 App Group 共享）；M2 用 JSON 快照最简单。

### 9.3 AppIntents（M2）

- `AppShortcutsProvider` + `AppShortcut`，短语本地化。
- Intents：
  - `CreateTaskIntent`：标题、截止、优先级、项目。
  - `CompleteTaskIntent`：`TaskEntity` 参数。
  - `ShowTodayIntent`：打开 Today。
  - `OpenTaskIntent`：按 ID 打开。
- `AppEntity` `TaskEntity` + `EntityQuery`，从 store 查询。
- 测试：Shortcuts app 手工跑；`AppIntents` 单元测试验证参数解析。
- 权限：无需额外 sandbox 权限；但需签名。

### 9.4 菜单栏（P1）

- `MenuBarExtra("Veyra", systemImage: "checklist")`。
- 快速添加：小窗口，标题 + 截止 + 项目。
- 显示 Today 数量。
- 开机启动：`SMAppService`（macOS 13+）或 `LaunchAtLogin`（待定）。

### 9.5 不做

- iOS/watchOS/Web/Windows。
- 云推送。
- 第三方日历订阅。

---

## 10. 测试策略（摘要）

> 详细矩阵见 `TESTING.md`。

| 层 | 目标 | 工具 | 覆盖率 |
|---|---|---|---|
| Domain | 重复/筛选/排序/智能筛选纯逻辑 | XCTest | ≥80% |
| Persistence | CRUD/关系/迁移/导入导出 | XCTest + in-memory/temp store | ≥70% |
| Application | AppModel 状态/命令 | XCTest + mock store | ≥70% |
| UI | P0 用户流 | XCUITest | 关键路径 100% |
| Performance | 10k/50k 任务 | XCTest measure + Instruments | 基线 |
| Clean-room | 无资产/字符串/网络 | grep + 人工审计 | 发布前 |

**测试辅助**：

- `TestContainer`：内存容器 + 固定时区/日历。
- `makeTask(...)`：快速构造 snapshot。
- `date(year,month,day,hour,minute,calendar)`：避免系统时区影响。
- `Fixtures/`：V1 数据库、JSON 导出、重复规则样例。

---

## 11. Clean-room 边界

### 11.1 REA 证据如何进入设计

| REA 证据 | 用途 | 不能做什么 |
|---|---|---|
| `ZTTTASK` 列 | 理解任务有哪些行为字段 | 不复制列名、类型、索引 |
| `TTRecurrenceKit` 符号 | 理解重复需要哪些能力（weekday、month-end、repeatFrom） | 不复制实现 |
| `TTFilterKit.QueryBuilder` | 理解智能筛选可编译为查询 | 不复制 SQL 生成器 |
| `TTTaskComparator` | 理解排序维度 | 不复制比较器 |
| `TTPinyinSearchHelper` | 理解拼音搜索需求 | 不复制算法 |
| Nib/Asset 清单 | 理解屏幕结构 | 不复制 nib、图片、字体、字符串 |
| `TTGRDBPod` schema | 理解本地存储形态 | 不复制表结构 |

### 11.2 允许 / 禁止

**允许**：

- 参考公开文档、用户可见行为、公开 API 语义。
- 记录“有哪些能力/边界情况”的高层笔记。
- 使用公开算法（例如 RFC 5545 RRULE、农历公开算法）。
- 自己命名、自己设计 UI。

**禁止**：

- 复制反编译代码、汇编、伪代码。
- 复制字符串表、图标、字体、nib、asset catalog。
- 复制私有 API endpoint、数据库文件、协议。
- 使用 TickTick/滴答清单/Dida365 作为产品名、Bundle ID、图标、关键词。
- 把 `docs/reverse-engineering/raw/` 的 JSON 提交到仓库（已 git-ignore）。

### 11.3 审计

发布前执行：

```bash
# 1. 商标/字符串
grep -RniE "ticktick|dida365|滴答清单" --exclude-dir=.git --exclude-dir=.build --exclude-dir=.tools .

# 2. 网络
grep -RniE "URLSession|URLRequest|Network|NWConnection|Alamofire" Veyra/

# 3. 资产
find Veyra/Resources -type f | sort

# 4. 依赖
# 检查 Package.resolved / project.yml 的第三方依赖与许可证
```

- 结果记录在 `docs/engineering/CLEAN_ROOM_AUDIT.md`（建议新增）。
- 任何不确定的相似性，默认删除/重写。

> **诚实说明**：本文档中的“clean-room”指不复制代码/资产/字符串，只参考行为与公开语义。严格法律意义上的 clean-room 需要隔离团队、独立实现和法律审查；Veyra 目前是“行为参考型重实现”，公开发布前应咨询律师。

---

## 12. 架构决策记录（ADR）

| ID | 决策 | 状态 | 理由 |
|---|---|---|---|
| ADR-001 | SwiftUI + AppKit 混合 | 接受 | 原生体验；AppKit 补 SwiftUI 不足 |
| ADR-002 | M1 用 SwiftData，Repository 协议隔离 | 接受 | 快速交付；保留 GRDB 退路 |
| ADR-003 | 重复完成生成新实例 | 接受 | 保留完成历史；避免单任务来回改 dueDate |
| ADR-004 | 全天任务目标用 `Day` 存储 | 接受 | 避免时区漂移；M1 过渡 |
| ADR-005 | 不做网络/遥测 | 接受 | 隐私卖点；降低复杂度 |
| ADR-006 | 行为参考、代码自研 | 接受 | 法律与工程边界 |
| ADR-007 | JSON 备份带 `schemaVersion` | 接受 | 可迁移、可审计 |
| ADR-008 | 搜索先内存，FTS5 等 GRDB | 接受 | 10k 任务足够；避免过早优化 |

---

## 13. 开放问题

| ID | 问题 | 影响 | 决策时点 |
|---|---|---|---|
| Q-01 | M1 UI 英文还是简体中文？ | 文案/测试/发布 | M1.1 前 |
| Q-02 | 直接下载还是 App Store？ | sandbox/通知/公证 | M2 前 |
| Q-03 | License 用 MIT/Apache-2.0/其他？ | 公开发布 | M1 发布前 |
| Q-04 | 重复任务未来虚拟实例在 M1 还是 P1？ | 日历体验/复杂度 | M1.1 |
| Q-05 | 项目组是否提前到 M1？ | 侧边栏设计 | M1.2 |
| Q-06 | 撤销/重做是否 M1？ | 数据安全/复杂度 | M1.2 |
| Q-07 | 是否支持多提醒？ | 通知模型 | M2 |
| Q-08 | 是否支持时区旅行？ | 重复/通知 | M2 |
| Q-09 | 是否需要 GRDB？ | 性能/搜索 | M2 后 |
| Q-10 | 是否需要 Sparkle 自动更新？ | 发布 | M2 |

---

## 14. 附：当前代码热点

| 文件 | 行数 | 作用 | M1 动作 |
|---|---|---|---|
| `Veyra/Persistence/AppModel.swift` | 242 | 状态 + 持久化 + CRUD | 拆分；修 fatalError；加重复推进 |
| `Veyra/Domain/Recurrence.swift` | 177 | 规则 + 引擎 | 修 count/until/repeatFrom；加测试 |
| `Veyra/Domain/TaskSort.swift` | 72 | 排序 | 重写比较器 |
| `Veyra/Domain/TaskFilter.swift` | 75 | 筛选 | 加 Completed；转 TaskQuery |
| `Veyra/Views/TaskDetailView.swift` | 235 | 详情/重复编辑 | 修删除；补字段 |
| `Veyra/Views/CalendarView.swift` | 126 | 月历 | 加全天/开始日期 |
| `Veyra/Views/QuickAddView.swift` | 73 | 快速添加 | 加 Enter/全天/标签 |
| `Veyra/Views/SidebarView.swift` | 65 | 侧边栏 | 加计数/重命名/确认 |
| `VeyraTests/**` | 1282 | 79 tests（11 fail） | 补 UI/迁移/性能 |
