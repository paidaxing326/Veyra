import Foundation
import SwiftData
import CryptoKit
import UniformTypeIdentifiers

// MARK: - Backup envelope

/// The on-disk shape of a Veyra backup (`.veyra`, UTF-8 JSON).
///
/// `format` + `formatVersion` + `schemaVersion` are the contract: a reader refuses
/// anything it does not understand instead of guessing. `dataSHA256` is the SHA-256
/// of the canonical JSON encoding of `data` (sorted keys, no extra whitespace), so a
/// truncated or hand-edited file is rejected before anything touches the store.
public struct BackupEnvelope: Codable, Equatable, Sendable {
    public var format: String
    public var formatVersion: Int
    public var schemaVersion: Int
    public var appVersion: String
    public var createdAt: Date
    public var counts: BackupCounts
    public var dataSHA256: String
    public var data: BackupData

    public init(
        format: String,
        formatVersion: Int,
        schemaVersion: Int,
        appVersion: String,
        createdAt: Date,
        counts: BackupCounts,
        dataSHA256: String,
        data: BackupData
    ) {
        self.format = format
        self.formatVersion = formatVersion
        self.schemaVersion = schemaVersion
        self.appVersion = appVersion
        self.createdAt = createdAt
        self.counts = counts
        self.dataSHA256 = dataSHA256
        self.data = data
    }
}

/// Per-entity counts stored beside the payload.
///
/// The reader recomputes these from `data` and refuses the file when they disagree.
public struct BackupCounts: Codable, Equatable, Sendable {
    public var tasks: Int
    public var projects: Int
    public var projectGroups: Int
    public var sections: Int
    public var tags: Int
    public var taskTags: Int
    public var checklistItems: Int
    public var filters: Int
    public var notes: Int
    public var templates: Int
    public var habits: Int
    public var habitCheckins: Int
    public var focusSessions: Int
    public var countdowns: Int
    public var attachments: Int
    public var repeatExceptions: Int
    public var stickies: Int
    public var matrixProfiles: Int
    public var matrixQuadrants: Int
    public var activityItems: Int

    public init(data: BackupData) {
        tasks = data.tasks.count
        projects = data.projects.count
        projectGroups = data.projectGroups.count
        sections = data.sections.count
        tags = data.tags.count
        taskTags = data.taskTags.count
        checklistItems = data.checklistItems.count
        filters = data.filters.count
        notes = data.notes.count
        templates = data.templates.count
        habits = data.habits.count
        habitCheckins = data.habitCheckins.count
        focusSessions = data.focusSessions.count
        countdowns = data.countdowns.count
        attachments = data.attachments.count
        repeatExceptions = data.repeatExceptions.count
        stickies = data.stickies.count
        matrixProfiles = data.matrixProfiles.count
        matrixQuadrants = data.matrixQuadrants.count
        activityItems = data.activityItems.count
    }

    public var total: Int {
        tasks + projects + projectGroups + sections + tags + taskTags
            + checklistItems + filters + notes + templates + habits
            + habitCheckins + focusSessions + countdowns + attachments
            + repeatExceptions + stickies + matrixProfiles + matrixQuadrants
            + activityItems
    }

    private enum CodingKeys: String, CodingKey {
        case tasks, projects, projectGroups, groups, sections, tags, taskTags
        case checklistItems, filters, repeatExceptions, notes, templates, attachments
        case habits, habitCheckins, focusSessions, countdowns, stickies
        case matrixProfiles, matrixQuadrants, activityItems, activities
    }

    /// Accepts both the current key names and the round-1 aliases
    /// (`groups` → `projectGroups`, `activities` → `activityItems`).
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        tasks = try container.decodeIfPresent(Int.self, forKey: .tasks) ?? 0
        projects = try container.decodeIfPresent(Int.self, forKey: .projects) ?? 0
        if let value = try container.decodeIfPresent(Int.self, forKey: .projectGroups) {
            projectGroups = value
        } else {
            projectGroups = try container.decodeIfPresent(Int.self, forKey: .groups) ?? 0
        }
        sections = try container.decodeIfPresent(Int.self, forKey: .sections) ?? 0
        tags = try container.decodeIfPresent(Int.self, forKey: .tags) ?? 0
        taskTags = try container.decodeIfPresent(Int.self, forKey: .taskTags) ?? 0
        checklistItems = try container.decodeIfPresent(Int.self, forKey: .checklistItems) ?? 0
        filters = try container.decodeIfPresent(Int.self, forKey: .filters) ?? 0
        repeatExceptions = try container.decodeIfPresent(Int.self, forKey: .repeatExceptions) ?? 0
        notes = try container.decodeIfPresent(Int.self, forKey: .notes) ?? 0
        templates = try container.decodeIfPresent(Int.self, forKey: .templates) ?? 0
        attachments = try container.decodeIfPresent(Int.self, forKey: .attachments) ?? 0
        habits = try container.decodeIfPresent(Int.self, forKey: .habits) ?? 0
        habitCheckins = try container.decodeIfPresent(Int.self, forKey: .habitCheckins) ?? 0
        focusSessions = try container.decodeIfPresent(Int.self, forKey: .focusSessions) ?? 0
        countdowns = try container.decodeIfPresent(Int.self, forKey: .countdowns) ?? 0
        stickies = try container.decodeIfPresent(Int.self, forKey: .stickies) ?? 0
        matrixProfiles = try container.decodeIfPresent(Int.self, forKey: .matrixProfiles) ?? 0
        matrixQuadrants = try container.decodeIfPresent(Int.self, forKey: .matrixQuadrants) ?? 0
        if let value = try container.decodeIfPresent(Int.self, forKey: .activityItems) {
            activityItems = value
        } else {
            activityItems = try container.decodeIfPresent(Int.self, forKey: .activities) ?? 0
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(tasks, forKey: .tasks)
        try container.encode(projects, forKey: .projects)
        try container.encode(projectGroups, forKey: .projectGroups)
        try container.encode(sections, forKey: .sections)
        try container.encode(tags, forKey: .tags)
        try container.encode(taskTags, forKey: .taskTags)
        try container.encode(checklistItems, forKey: .checklistItems)
        try container.encode(filters, forKey: .filters)
        try container.encode(repeatExceptions, forKey: .repeatExceptions)
        try container.encode(notes, forKey: .notes)
        try container.encode(templates, forKey: .templates)
        try container.encode(attachments, forKey: .attachments)
        try container.encode(habits, forKey: .habits)
        try container.encode(habitCheckins, forKey: .habitCheckins)
        try container.encode(focusSessions, forKey: .focusSessions)
        try container.encode(countdowns, forKey: .countdowns)
        try container.encode(stickies, forKey: .stickies)
        try container.encode(matrixProfiles, forKey: .matrixProfiles)
        try container.encode(matrixQuadrants, forKey: .matrixQuadrants)
        try container.encode(activityItems, forKey: .activityItems)
    }

    /// A compact, user-facing breakdown for the restore preview.
    public var summaryItems: [(label: String, count: Int)] {
        [
            ("tasks", tasks), ("projects", projects), ("projectGroups", projectGroups),
            ("sections", sections), ("tags", tags), ("taskTags", taskTags),
            ("checklistItems", checklistItems),
            ("filters", filters), ("notes", notes), ("templates", templates),
            ("habits", habits), ("habitCheckins", habitCheckins),
            ("focusSessions", focusSessions), ("countdowns", countdowns),
            ("attachments", attachments), ("repeatExceptions", repeatExceptions),
            ("stickies", stickies), ("matrixProfiles", matrixProfiles),
            ("matrixQuadrants", matrixQuadrants), ("activityItems", activityItems)
        ]
    }
}

/// Every user-created record in the store.
///
/// Arrays are required (an absent array is a corrupt backup) so a partial file can
/// never be mistaken for a complete library. Derived rows — the task↔tag join
/// table — are rebuilt from `tasks` after a restore and are not stored here.
public struct BackupData: Codable, Equatable, Sendable {
    public var tasks: [BackupTask]
    public var projects: [BackupProject]
    public var tags: [BackupTag]
    public var taskTags: [BackupTaskTag]
    public var checklistItems: [BackupChecklistItem]
    public var projectGroups: [BackupGroup]
    public var sections: [BackupSection]
    public var filters: [BackupFilter]
    public var repeatExceptions: [BackupRepeatException]
    public var notes: [BackupNote]
    public var templates: [BackupTemplate]
    public var attachments: [BackupAttachment]
    public var habits: [BackupHabit]
    public var habitCheckins: [BackupHabitCheckin]
    public var focusSessions: [BackupFocusSession]
    public var countdowns: [BackupCountdown]
    public var stickies: [BackupSticky]
    public var matrixProfiles: [BackupMatrixProfile]
    public var matrixQuadrants: [BackupMatrixQuadrant]
    public var activityItems: [BackupActivity]

    public init(
        tasks: [BackupTask] = [],
        projects: [BackupProject] = [],
        tags: [BackupTag] = [],
        taskTags: [BackupTaskTag] = [],
        checklistItems: [BackupChecklistItem] = [],
        projectGroups: [BackupGroup] = [],
        sections: [BackupSection] = [],
        filters: [BackupFilter] = [],
        repeatExceptions: [BackupRepeatException] = [],
        notes: [BackupNote] = [],
        templates: [BackupTemplate] = [],
        attachments: [BackupAttachment] = [],
        habits: [BackupHabit] = [],
        habitCheckins: [BackupHabitCheckin] = [],
        focusSessions: [BackupFocusSession] = [],
        countdowns: [BackupCountdown] = [],
        stickies: [BackupSticky] = [],
        matrixProfiles: [BackupMatrixProfile] = [],
        matrixQuadrants: [BackupMatrixQuadrant] = [],
        activityItems: [BackupActivity] = []
    ) {
        self.tasks = tasks
        self.projects = projects
        self.tags = tags
        self.taskTags = taskTags
        self.checklistItems = checklistItems
        self.projectGroups = projectGroups
        self.sections = sections
        self.filters = filters
        self.repeatExceptions = repeatExceptions
        self.notes = notes
        self.templates = templates
        self.attachments = attachments
        self.habits = habits
        self.habitCheckins = habitCheckins
        self.focusSessions = focusSessions
        self.countdowns = countdowns
        self.stickies = stickies
        self.matrixProfiles = matrixProfiles
        self.matrixQuadrants = matrixQuadrants
        self.activityItems = activityItems
    }

    private enum CodingKeys: String, CodingKey {
        case tasks, projects, tags, taskTags, checklistItems, projectGroups, groups
        case sections, filters, repeatExceptions, notes, templates, attachments
        case habits, habitCheckins, focusSessions, countdowns, stickies
        case matrixProfiles, matrixQuadrants, activityItems, activities
    }

    /// Accepts both current and round-1 key names so a backup written by the
    /// first M1.6-A build still opens after the 20-entity contract rename.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        tasks = try container.decodeIfPresent([BackupTask].self, forKey: .tasks) ?? []
        projects = try container.decodeIfPresent([BackupProject].self, forKey: .projects) ?? []
        tags = try container.decodeIfPresent([BackupTag].self, forKey: .tags) ?? []
        taskTags = try container.decodeIfPresent([BackupTaskTag].self, forKey: .taskTags) ?? []
        checklistItems = try container.decodeIfPresent([BackupChecklistItem].self, forKey: .checklistItems) ?? []
        if let value = try container.decodeIfPresent([BackupGroup].self, forKey: .projectGroups) {
            projectGroups = value
        } else {
            projectGroups = try container.decodeIfPresent([BackupGroup].self, forKey: .groups) ?? []
        }
        sections = try container.decodeIfPresent([BackupSection].self, forKey: .sections) ?? []
        filters = try container.decodeIfPresent([BackupFilter].self, forKey: .filters) ?? []
        repeatExceptions = try container.decodeIfPresent([BackupRepeatException].self, forKey: .repeatExceptions) ?? []
        notes = try container.decodeIfPresent([BackupNote].self, forKey: .notes) ?? []
        templates = try container.decodeIfPresent([BackupTemplate].self, forKey: .templates) ?? []
        attachments = try container.decodeIfPresent([BackupAttachment].self, forKey: .attachments) ?? []
        habits = try container.decodeIfPresent([BackupHabit].self, forKey: .habits) ?? []
        habitCheckins = try container.decodeIfPresent([BackupHabitCheckin].self, forKey: .habitCheckins) ?? []
        focusSessions = try container.decodeIfPresent([BackupFocusSession].self, forKey: .focusSessions) ?? []
        countdowns = try container.decodeIfPresent([BackupCountdown].self, forKey: .countdowns) ?? []
        stickies = try container.decodeIfPresent([BackupSticky].self, forKey: .stickies) ?? []
        matrixProfiles = try container.decodeIfPresent([BackupMatrixProfile].self, forKey: .matrixProfiles) ?? []
        matrixQuadrants = try container.decodeIfPresent([BackupMatrixQuadrant].self, forKey: .matrixQuadrants) ?? []
        if let value = try container.decodeIfPresent([BackupActivity].self, forKey: .activityItems) {
            activityItems = value
        } else {
            activityItems = try container.decodeIfPresent([BackupActivity].self, forKey: .activities) ?? []
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(tasks, forKey: .tasks)
        try container.encode(projects, forKey: .projects)
        try container.encode(tags, forKey: .tags)
        try container.encode(taskTags, forKey: .taskTags)
        try container.encode(checklistItems, forKey: .checklistItems)
        try container.encode(projectGroups, forKey: .projectGroups)
        try container.encode(sections, forKey: .sections)
        try container.encode(filters, forKey: .filters)
        try container.encode(repeatExceptions, forKey: .repeatExceptions)
        try container.encode(notes, forKey: .notes)
        try container.encode(templates, forKey: .templates)
        try container.encode(attachments, forKey: .attachments)
        try container.encode(habits, forKey: .habits)
        try container.encode(habitCheckins, forKey: .habitCheckins)
        try container.encode(focusSessions, forKey: .focusSessions)
        try container.encode(countdowns, forKey: .countdowns)
        try container.encode(stickies, forKey: .stickies)
        try container.encode(matrixProfiles, forKey: .matrixProfiles)
        try container.encode(matrixQuadrants, forKey: .matrixQuadrants)
        try container.encode(activityItems, forKey: .activityItems)
    }

    /// Keys that must be present (as arrays) in `data`. Used for precise
    /// "missing field" errors before `JSONDecoder` reports a generic key error.
    static let requiredKeys: [(key: String, legacy: String?, optional: Bool)] = [
        ("tasks", nil, false),
        ("projects", nil, false),
        ("tags", nil, false),
        // Round-1 backups predate the join table; absent means empty.
        ("taskTags", nil, true),
        ("checklistItems", nil, false),
        ("projectGroups", "groups", false),
        ("sections", nil, false),
        ("filters", nil, false),
        ("repeatExceptions", nil, false),
        ("notes", nil, false),
        ("templates", nil, false),
        ("attachments", nil, false),
        ("habits", nil, false),
        ("habitCheckins", nil, false),
        ("focusSessions", nil, false),
        ("countdowns", nil, false),
        ("stickies", nil, false),
        ("matrixProfiles", nil, false),
        ("matrixQuadrants", nil, false),
        ("activityItems", "activities", false)
    ]

    /// Total number of records, used by the restore preview.
    public var recordCount: Int {
        tasks.count + projects.count + tags.count + taskTags.count
            + checklistItems.count + projectGroups.count + sections.count + filters.count
            + repeatExceptions.count + notes.count + templates.count + attachments.count
            + habits.count + habitCheckins.count + focusSessions.count + countdowns.count
            + stickies.count + matrixProfiles.count + matrixQuadrants.count
            + activityItems.count
    }
}

// MARK: - Backup records

public struct BackupProject: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    public var colorHex: String
    public var sortOrder: Int
    public var createdAt: Date
    public var isArchived: Bool
    public var groupID: UUID?

    public init(
        id: UUID,
        name: String,
        colorHex: String,
        sortOrder: Int,
        createdAt: Date,
        isArchived: Bool,
        groupID: UUID?
    ) {
        self.id = id
        self.name = name
        self.colorHex = colorHex
        self.sortOrder = sortOrder
        self.createdAt = createdAt
        self.isArchived = isArchived
        self.groupID = groupID
    }

    init(_ item: ProjectItem) {
        self.init(
            id: item.id,
            name: item.name,
            colorHex: item.colorHex,
            sortOrder: item.sortOrder,
            createdAt: item.createdAt,
            isArchived: item.isArchived,
            groupID: item.groupID
        )
    }

    func makeModel() -> ProjectItem {
        ProjectItem(
            id: id,
            name: name,
            colorHex: colorHex,
            sortOrder: sortOrder,
            createdAt: createdAt,
            isArchived: isArchived,
            groupID: groupID
        )
    }

    func matches(_ item: ProjectItem) -> Bool {
        name == item.name && colorHex == item.colorHex && sortOrder == item.sortOrder
            && isArchived == item.isArchived && groupID == item.groupID
            && createdAt == item.createdAt
    }
}

public struct BackupGroup: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    public var sortOrder: Int
    public var isCollapsed: Bool
    public var createdAt: Date
    public var modifiedAt: Date
    public var deletedAt: Date?

    public init(
        id: UUID,
        name: String,
        sortOrder: Int,
        isCollapsed: Bool,
        createdAt: Date,
        modifiedAt: Date,
        deletedAt: Date?
    ) {
        self.id = id
        self.name = name
        self.sortOrder = sortOrder
        self.isCollapsed = isCollapsed
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
        self.deletedAt = deletedAt
    }

    init(_ item: ProjectGroup) {
        self.init(
            id: item.id,
            name: item.name,
            sortOrder: item.sortOrder,
            isCollapsed: item.isCollapsed,
            createdAt: item.createdAt,
            modifiedAt: item.modifiedAt,
            deletedAt: item.deletedAt
        )
    }

    func makeModel() -> ProjectGroup {
        ProjectGroup(
            id: id,
            name: name,
            sortOrder: sortOrder,
            isCollapsed: isCollapsed,
            createdAt: createdAt,
            modifiedAt: modifiedAt,
            deletedAt: deletedAt
        )
    }

    func apply(to item: ProjectGroup) {
        item.name = name
        item.sortOrder = sortOrder
        item.isCollapsed = isCollapsed
        item.createdAt = createdAt
        item.modifiedAt = modifiedAt
        item.deletedAt = deletedAt
    }

    func matches(_ item: ProjectGroup) -> Bool {
        name == item.name && sortOrder == item.sortOrder && isCollapsed == item.isCollapsed
            && deletedAt == item.deletedAt && createdAt == item.createdAt
    }
}

public struct BackupSection: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    public var projectID: UUID
    public var kind: SectionKind
    public var sortOrder: Int
    public var isCollapsed: Bool
    public var createdAt: Date
    public var modifiedAt: Date
    public var deletedAt: Date?

    public init(
        id: UUID,
        name: String,
        projectID: UUID,
        kind: SectionKind,
        sortOrder: Int,
        isCollapsed: Bool,
        createdAt: Date,
        modifiedAt: Date,
        deletedAt: Date?
    ) {
        self.id = id
        self.name = name
        self.projectID = projectID
        self.kind = kind
        self.sortOrder = sortOrder
        self.isCollapsed = isCollapsed
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
        self.deletedAt = deletedAt
    }

    init(_ item: SectionItem) {
        self.init(
            id: item.id,
            name: item.name,
            projectID: item.projectID,
            kind: item.kind,
            sortOrder: item.sortOrder,
            isCollapsed: item.isCollapsed,
            createdAt: item.createdAt,
            modifiedAt: item.modifiedAt,
            deletedAt: item.deletedAt
        )
    }

    func makeModel() -> SectionItem {
        SectionItem(
            id: id,
            name: name,
            projectID: projectID,
            kind: kind,
            sortOrder: sortOrder,
            isCollapsed: isCollapsed,
            createdAt: createdAt,
            modifiedAt: modifiedAt,
            deletedAt: deletedAt
        )
    }

    func apply(to item: SectionItem) {
        item.name = name
        item.projectID = projectID
        item.kind = kind
        item.sortOrder = sortOrder
        item.isCollapsed = isCollapsed
        item.createdAt = createdAt
        item.modifiedAt = modifiedAt
        item.deletedAt = deletedAt
    }

    func matches(_ item: SectionItem) -> Bool {
        name == item.name && projectID == item.projectID && kind == item.kind
            && sortOrder == item.sortOrder && isCollapsed == item.isCollapsed
            && deletedAt == item.deletedAt && createdAt == item.createdAt
    }
}

public struct BackupTag: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    public var colorHex: String
    public var createdAt: Date

    public init(id: UUID, name: String, colorHex: String, createdAt: Date) {
        self.id = id
        self.name = name
        self.colorHex = colorHex
        self.createdAt = createdAt
    }

    init(_ item: TagItem) {
        self.init(
            id: item.id,
            name: item.name,
            colorHex: item.colorHex,
            createdAt: item.createdAt
        )
    }

    func makeModel() -> TagItem {
        TagItem(id: id, name: name, colorHex: colorHex, createdAt: createdAt)
    }

    func matches(_ item: TagItem) -> Bool {
        name == item.name && colorHex == item.colorHex && createdAt == item.createdAt
    }
}

/// One row of the task↔tag join table.
///
/// The join table is derived from `TaskItem.tags`, but the backup contract includes it
/// explicitly so a restore can preserve row IDs and a reader can audit tag links.
public struct BackupTaskTag: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var taskID: UUID
    public var tagName: String
    public var createdAt: Date

    public init(id: UUID, taskID: UUID, tagName: String, createdAt: Date) {
        self.id = id
        self.taskID = taskID
        self.tagName = tagName
        self.createdAt = createdAt
    }

    init(_ item: TaskTag) {
        self.init(
            id: item.id,
            taskID: item.taskID,
            tagName: item.tagName,
            createdAt: item.createdAt
        )
    }

    func makeModel() -> TaskTag {
        TaskTag(id: id, taskID: taskID, tagName: tagName, createdAt: createdAt)
    }

    func matches(_ item: TaskTag) -> Bool {
        taskID == item.taskID && tagName == item.tagName && createdAt == item.createdAt
    }
}

public struct BackupTask: Codable, Equatable, Identifiable, Sendable {
    private enum CodingKeys: String, CodingKey {
        case id, title, notes, createdAt, modifiedAt, completedAt, dueDate, startDate
        case isAllDay, priority, sortOrder, isPinned, projectID, tags, recurrence
        case reminderMinutesBefore, seriesID, occurrenceIndex, parentID, wontDoAt
        case deletedAt, endDate, sectionID, kind, reminderOffsets
    }

    private nonisolated(unsafe) static let allDayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone.current
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    private nonisolated(unsafe) static let localISOFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        formatter.timeZone = TimeZone.current
        return formatter
    }()

    public var id: UUID
    public var title: String
    public var notes: String
    public var createdAt: Date
    public var modifiedAt: Date
    public var completedAt: Date?
    public var dueDate: Date?
    public var startDate: Date?
    public var isAllDay: Bool
    public var priority: Int
    public var sortOrder: Int
    public var isPinned: Bool
    public var projectID: UUID?
    public var tags: [String]
    public var recurrence: RecurrenceRule?
    public var reminderMinutesBefore: Int?
    public var seriesID: UUID?
    public var occurrenceIndex: Int
    public var parentID: UUID?
    public var wontDoAt: Date?
    public var deletedAt: Date?
    public var endDate: Date?
    public var sectionID: UUID?
    public var kind: TaskKind
    public var reminderOffsets: [Int]

    public init(
        id: UUID,
        title: String,
        notes: String,
        createdAt: Date,
        modifiedAt: Date,
        completedAt: Date?,
        dueDate: Date?,
        startDate: Date?,
        isAllDay: Bool,
        priority: Int,
        sortOrder: Int,
        isPinned: Bool,
        projectID: UUID?,
        tags: [String],
        recurrence: RecurrenceRule?,
        reminderMinutesBefore: Int?,
        seriesID: UUID?,
        occurrenceIndex: Int,
        parentID: UUID?,
        wontDoAt: Date?,
        deletedAt: Date?,
        endDate: Date?,
        sectionID: UUID?,
        kind: TaskKind,
        reminderOffsets: [Int]
    ) {
        self.id = id
        self.title = title
        self.notes = notes
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
        self.completedAt = completedAt
        self.dueDate = dueDate
        self.startDate = startDate
        self.isAllDay = isAllDay
        self.priority = priority
        self.sortOrder = sortOrder
        self.isPinned = isPinned
        self.projectID = projectID
        self.tags = tags
        self.recurrence = recurrence
        self.reminderMinutesBefore = reminderMinutesBefore
        self.seriesID = seriesID
        self.occurrenceIndex = occurrenceIndex
        self.parentID = parentID
        self.wontDoAt = wontDoAt
        self.deletedAt = deletedAt
        self.endDate = endDate
        self.sectionID = sectionID
        self.kind = kind
        self.reminderOffsets = reminderOffsets
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        notes = try container.decode(String.self, forKey: .notes)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        modifiedAt = try container.decode(Date.self, forKey: .modifiedAt)
        completedAt = try container.decodeIfPresent(Date.self, forKey: .completedAt)
        isAllDay = try container.decode(Bool.self, forKey: .isAllDay)
        dueDate = try Self.decodeDate(container, .dueDate, allDay: isAllDay)
        startDate = try Self.decodeDate(container, .startDate, allDay: isAllDay)
        priority = try container.decode(Int.self, forKey: .priority)
        sortOrder = try container.decode(Int.self, forKey: .sortOrder)
        isPinned = try container.decode(Bool.self, forKey: .isPinned)
        projectID = try container.decodeIfPresent(UUID.self, forKey: .projectID)
        tags = try container.decode([String].self, forKey: .tags)
        recurrence = try container.decodeIfPresent(RecurrenceRule.self, forKey: .recurrence)
        reminderMinutesBefore = try container.decodeIfPresent(Int.self, forKey: .reminderMinutesBefore)
        seriesID = try container.decodeIfPresent(UUID.self, forKey: .seriesID)
        occurrenceIndex = try container.decode(Int.self, forKey: .occurrenceIndex)
        parentID = try container.decodeIfPresent(UUID.self, forKey: .parentID)
        wontDoAt = try container.decodeIfPresent(Date.self, forKey: .wontDoAt)
        deletedAt = try container.decodeIfPresent(Date.self, forKey: .deletedAt)
        endDate = try container.decodeIfPresent(Date.self, forKey: .endDate)
        sectionID = try container.decodeIfPresent(UUID.self, forKey: .sectionID)
        kind = try container.decode(TaskKind.self, forKey: .kind)
        reminderOffsets = try container.decode([Int].self, forKey: .reminderOffsets)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(title, forKey: .title)
        try container.encode(notes, forKey: .notes)
        try container.encode(createdAt, forKey: .createdAt)
        try container.encode(modifiedAt, forKey: .modifiedAt)
        try container.encodeIfPresent(completedAt, forKey: .completedAt)
        try container.encode(isAllDay, forKey: .isAllDay)
        try Self.encodeDate(dueDate, allDay: isAllDay, into: &container, key: .dueDate)
        try Self.encodeDate(startDate, allDay: isAllDay, into: &container, key: .startDate)
        try container.encode(priority, forKey: .priority)
        try container.encode(sortOrder, forKey: .sortOrder)
        try container.encode(isPinned, forKey: .isPinned)
        try container.encodeIfPresent(projectID, forKey: .projectID)
        try container.encode(tags, forKey: .tags)
        try container.encodeIfPresent(recurrence, forKey: .recurrence)
        try container.encodeIfPresent(reminderMinutesBefore, forKey: .reminderMinutesBefore)
        try container.encodeIfPresent(seriesID, forKey: .seriesID)
        try container.encode(occurrenceIndex, forKey: .occurrenceIndex)
        try container.encodeIfPresent(parentID, forKey: .parentID)
        try container.encodeIfPresent(wontDoAt, forKey: .wontDoAt)
        try container.encodeIfPresent(deletedAt, forKey: .deletedAt)
        try container.encodeIfPresent(endDate, forKey: .endDate)
        try container.encodeIfPresent(sectionID, forKey: .sectionID)
        try container.encode(kind, forKey: .kind)
        try container.encode(reminderOffsets, forKey: .reminderOffsets)
    }

    private static func decodeDate(
        _ container: KeyedDecodingContainer<CodingKeys>,
        _ key: CodingKeys,
        allDay: Bool
    ) throws -> Date? {
        guard container.contains(key) else { return nil }
        if allDay {
            guard let raw = try container.decodeIfPresent(String.self, forKey: key) else {
                return nil
            }
            if let date = allDayFormatter.date(from: raw) {
                return Calendar.current.startOfDay(for: date)
            }
            if let date = localISOFormatter.date(from: raw) {
                return Calendar.current.startOfDay(for: date)
            }
            throw DecodingError.dataCorruptedError(
                forKey: key,
                in: container,
                debugDescription: "Invalid all-day date"
            )
        }
        return try container.decodeIfPresent(Date.self, forKey: key)
    }

    private static func encodeDate(
        _ date: Date?,
        allDay: Bool,
        into container: inout KeyedEncodingContainer<CodingKeys>,
        key: CodingKeys
    ) throws {
        guard let date else {
            try container.encodeNil(forKey: key)
            return
        }
        if allDay {
            try container.encode(allDayFormatter.string(from: date), forKey: key)
        } else {
            try container.encode(date, forKey: key)
        }
    }

    init(_ item: TaskItem) {
        self.init(
            id: item.id,
            title: item.title,
            notes: item.notes,
            createdAt: item.createdAt,
            modifiedAt: item.modifiedAt,
            completedAt: item.completedAt,
            dueDate: item.dueDate,
            startDate: item.startDate,
            isAllDay: item.isAllDay,
            priority: item.priority,
            sortOrder: item.sortOrder,
            isPinned: item.isPinned,
            projectID: item.projectID,
            tags: item.tags,
            recurrence: item.recurrenceRule,
            reminderMinutesBefore: item.reminderMinutesBefore,
            seriesID: item.seriesID,
            occurrenceIndex: item.occurrenceIndex,
            parentID: item.parentID,
            wontDoAt: item.wontDoAt,
            deletedAt: item.deletedAt,
            endDate: item.endDate,
            sectionID: item.sectionID,
            kind: item.kind,
            reminderOffsets: item.reminderOffsets
        )
    }

    func makeModel() -> TaskItem {
        TaskItem(
            id: id,
            title: title,
            notes: notes,
            createdAt: createdAt,
            modifiedAt: modifiedAt,
            completedAt: completedAt,
            dueDate: dueDate,
            startDate: startDate,
            isAllDay: isAllDay,
            priority: priority,
            sortOrder: sortOrder,
            isPinned: isPinned,
            projectID: projectID,
            tags: tags,
            recurrence: recurrence,
            parentID: parentID,
            reminderMinutesBefore: reminderMinutesBefore,
            seriesID: seriesID,
            occurrenceIndex: occurrenceIndex,
            wontDoAt: wontDoAt,
            deletedAt: deletedAt,
            endDate: endDate,
            sectionID: sectionID,
            kind: kind,
            reminderOffsets: reminderOffsets
        )
    }

    func apply(to item: TaskItem) {
        item.apply(makeModel().snapshot)
    }

    /// Content comparison used by the dry run. `modifiedAt` is deliberately ignored:
    /// a record that only differs by a touch is still a duplicate, not a conflict.
    func matches(_ item: TaskItem) -> Bool {
        title == item.title && notes == item.notes && completedAt == item.completedAt
            && dueDate == item.dueDate && startDate == item.startDate
            && isAllDay == item.isAllDay && priority == item.priority
            && sortOrder == item.sortOrder && isPinned == item.isPinned
            && projectID == item.projectID && tags == item.tags
            && recurrence == item.recurrenceRule
            && reminderMinutesBefore == item.reminderMinutesBefore
            && seriesID == item.seriesID && occurrenceIndex == item.occurrenceIndex
            && parentID == item.parentID && wontDoAt == item.wontDoAt
            && deletedAt == item.deletedAt && endDate == item.endDate
            && sectionID == item.sectionID && kind == item.kind
            && reminderOffsets == item.reminderOffsets
            && createdAt == item.createdAt
    }
}

public struct BackupChecklistItem: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var title: String
    public var isCompleted: Bool
    public var sortOrder: Int
    public var taskID: UUID
    public var createdAt: Date

    public init(
        id: UUID,
        title: String,
        isCompleted: Bool,
        sortOrder: Int,
        taskID: UUID,
        createdAt: Date
    ) {
        self.id = id
        self.title = title
        self.isCompleted = isCompleted
        self.sortOrder = sortOrder
        self.taskID = taskID
        self.createdAt = createdAt
    }

    init(_ item: ChecklistItem) {
        self.init(
            id: item.id,
            title: item.title,
            isCompleted: item.isCompleted,
            sortOrder: item.sortOrder,
            taskID: item.taskID,
            createdAt: item.createdAt
        )
    }

    func makeModel() -> ChecklistItem {
        ChecklistItem(
            id: id,
            title: title,
            isCompleted: isCompleted,
            sortOrder: sortOrder,
            taskID: taskID,
            createdAt: createdAt
        )
    }

    func matches(_ item: ChecklistItem) -> Bool {
        title == item.title && isCompleted == item.isCompleted
            && sortOrder == item.sortOrder && taskID == item.taskID
            && createdAt == item.createdAt
    }
}

public struct BackupFilter: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    public var rule: FilterRule?
    public var colorHex: String
    public var icon: String
    public var sortOrder: Int
    public var createdAt: Date
    public var modifiedAt: Date
    public var deletedAt: Date?
    public var showOnlyWhenNonEmpty: Bool
    public var leadDays: Int

    public init(
        id: UUID,
        name: String,
        rule: FilterRule?,
        colorHex: String,
        icon: String,
        sortOrder: Int,
        createdAt: Date,
        modifiedAt: Date,
        deletedAt: Date?,
        showOnlyWhenNonEmpty: Bool,
        leadDays: Int
    ) {
        self.id = id
        self.name = name
        self.rule = rule
        self.colorHex = colorHex
        self.icon = icon
        self.sortOrder = sortOrder
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
        self.deletedAt = deletedAt
        self.showOnlyWhenNonEmpty = showOnlyWhenNonEmpty
        self.leadDays = leadDays
    }

    init(_ item: FilterItem) {
        self.init(
            id: item.id,
            name: item.name,
            rule: item.rule,
            colorHex: item.colorHex,
            icon: item.icon,
            sortOrder: item.sortOrder,
            createdAt: item.createdAt,
            modifiedAt: item.modifiedAt,
            deletedAt: item.deletedAt,
            showOnlyWhenNonEmpty: item.showOnlyWhenNonEmpty,
            leadDays: item.leadDays
        )
    }

    func makeModel() -> FilterItem {
        FilterItem(
            id: id,
            name: name,
            rule: rule ?? .condition(.init(field: .status, matcher: .equals(.number(0)))),
            colorHex: colorHex,
            icon: icon,
            sortOrder: sortOrder,
            showOnlyWhenNonEmpty: showOnlyWhenNonEmpty,
            leadDays: leadDays,
            createdAt: createdAt,
            modifiedAt: modifiedAt,
            deletedAt: deletedAt
        )
    }

    func apply(to item: FilterItem) {
        item.name = name
        item.rule = rule
        item.colorHex = colorHex
        item.icon = icon
        item.sortOrder = sortOrder
        item.createdAt = createdAt
        item.modifiedAt = modifiedAt
        item.deletedAt = deletedAt
        item.showOnlyWhenNonEmpty = showOnlyWhenNonEmpty
        item.leadDays = leadDays
    }

    func matches(_ item: FilterItem) -> Bool {
        name == item.name && rule == item.rule && colorHex == item.colorHex
            && icon == item.icon && sortOrder == item.sortOrder
            && deletedAt == item.deletedAt
            && showOnlyWhenNonEmpty == item.showOnlyWhenNonEmpty
            && leadDays == item.leadDays && createdAt == item.createdAt
    }
}

public struct BackupNote: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var title: String
    public var body: String
    public var projectID: UUID?
    public var tags: [String]
    public var isPinned: Bool
    public var sortOrder: Int
    public var createdAt: Date
    public var modifiedAt: Date
    public var deletedAt: Date?

    public init(
        id: UUID,
        title: String,
        body: String,
        projectID: UUID?,
        tags: [String],
        isPinned: Bool,
        sortOrder: Int,
        createdAt: Date,
        modifiedAt: Date,
        deletedAt: Date?
    ) {
        self.id = id
        self.title = title
        self.body = body
        self.projectID = projectID
        self.tags = tags
        self.isPinned = isPinned
        self.sortOrder = sortOrder
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
        self.deletedAt = deletedAt
    }

    init(_ item: NoteItem) {
        self.init(
            id: item.id,
            title: item.title,
            body: item.body,
            projectID: item.projectID,
            tags: item.tags,
            isPinned: item.isPinned,
            sortOrder: item.sortOrder,
            createdAt: item.createdAt,
            modifiedAt: item.modifiedAt,
            deletedAt: item.deletedAt
        )
    }

    func makeModel() -> NoteItem {
        NoteItem(
            id: id,
            title: title,
            body: body,
            projectID: projectID,
            tags: tags,
            isPinned: isPinned,
            sortOrder: sortOrder,
            createdAt: createdAt,
            modifiedAt: modifiedAt,
            deletedAt: deletedAt
        )
    }

    func apply(to item: NoteItem) {
        item.title = title
        item.body = body
        item.projectID = projectID
        item.tags = tags
        item.isPinned = isPinned
        item.sortOrder = sortOrder
        item.createdAt = createdAt
        item.modifiedAt = modifiedAt
        item.deletedAt = deletedAt
    }

    func matches(_ item: NoteItem) -> Bool {
        title == item.title && body == item.body && projectID == item.projectID
            && tags == item.tags && isPinned == item.isPinned && sortOrder == item.sortOrder
            && deletedAt == item.deletedAt && createdAt == item.createdAt
    }
}

public struct BackupTemplate: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    public var taskTitle: String
    public var taskNotes: String
    public var checklist: [String]
    public var tags: [String]
    public var priority: Int
    public var projectID: UUID?
    public var dueOffsetDays: Int?
    public var createdAt: Date
    public var modifiedAt: Date
    public var deletedAt: Date?

    public init(
        id: UUID,
        name: String,
        taskTitle: String,
        taskNotes: String,
        checklist: [String],
        tags: [String],
        priority: Int,
        projectID: UUID?,
        dueOffsetDays: Int?,
        createdAt: Date,
        modifiedAt: Date,
        deletedAt: Date?
    ) {
        self.id = id
        self.name = name
        self.taskTitle = taskTitle
        self.taskNotes = taskNotes
        self.checklist = checklist
        self.tags = tags
        self.priority = priority
        self.projectID = projectID
        self.dueOffsetDays = dueOffsetDays
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
        self.deletedAt = deletedAt
    }

    init(_ item: TemplateItem) {
        self.init(
            id: item.id,
            name: item.name,
            taskTitle: item.taskTitle,
            taskNotes: item.taskNotes,
            checklist: item.checklist,
            tags: item.tags,
            priority: item.priority,
            projectID: item.projectID,
            dueOffsetDays: item.dueOffsetDays,
            createdAt: item.createdAt,
            modifiedAt: item.modifiedAt,
            deletedAt: item.deletedAt
        )
    }

    func makeModel() -> TemplateItem {
        TemplateItem(
            id: id,
            name: name,
            taskTitle: taskTitle,
            taskNotes: taskNotes,
            checklist: checklist,
            tags: tags,
            priority: priority,
            projectID: projectID,
            dueOffsetDays: dueOffsetDays,
            createdAt: createdAt,
            modifiedAt: modifiedAt,
            deletedAt: deletedAt
        )
    }

    func apply(to item: TemplateItem) {
        item.name = name
        item.taskTitle = taskTitle
        item.taskNotes = taskNotes
        item.checklist = checklist
        item.tags = tags
        item.priority = priority
        item.projectID = projectID
        item.dueOffsetDays = dueOffsetDays
        item.createdAt = createdAt
        item.modifiedAt = modifiedAt
        item.deletedAt = deletedAt
    }

    func matches(_ item: TemplateItem) -> Bool {
        name == item.name && taskTitle == item.taskTitle && taskNotes == item.taskNotes
            && checklist == item.checklist && tags == item.tags && priority == item.priority
            && projectID == item.projectID && dueOffsetDays == item.dueOffsetDays
            && deletedAt == item.deletedAt && createdAt == item.createdAt
    }
}

public struct BackupHabit: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    public var emoji: String
    public var colorHex: String
    public var frequency: HabitFrequency
    public var daysOfWeek: [Int]
    public var interval: Int
    public var targetCount: Int
    public var startDate: Date
    public var reminderMinutes: Int?
    public var isArchived: Bool
    public var sortOrder: Int
    public var createdAt: Date
    public var modifiedAt: Date
    public var deletedAt: Date?

    public init(
        id: UUID,
        name: String,
        emoji: String,
        colorHex: String,
        frequency: HabitFrequency,
        daysOfWeek: [Int],
        interval: Int,
        targetCount: Int,
        startDate: Date,
        reminderMinutes: Int?,
        isArchived: Bool,
        sortOrder: Int,
        createdAt: Date,
        modifiedAt: Date,
        deletedAt: Date?
    ) {
        self.id = id
        self.name = name
        self.emoji = emoji
        self.colorHex = colorHex
        self.frequency = frequency
        self.daysOfWeek = daysOfWeek
        self.interval = interval
        self.targetCount = targetCount
        self.startDate = startDate
        self.reminderMinutes = reminderMinutes
        self.isArchived = isArchived
        self.sortOrder = sortOrder
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
        self.deletedAt = deletedAt
    }

    init(_ item: HabitItem) {
        self.init(
            id: item.id,
            name: item.name,
            emoji: item.emoji,
            colorHex: item.colorHex,
            frequency: item.frequency,
            daysOfWeek: item.daysOfWeek,
            interval: item.interval,
            targetCount: item.targetCount,
            startDate: item.startDate,
            reminderMinutes: item.reminderMinutes,
            isArchived: item.isArchived,
            sortOrder: item.sortOrder,
            createdAt: item.createdAt,
            modifiedAt: item.modifiedAt,
            deletedAt: item.deletedAt
        )
    }

    func makeModel() -> HabitItem {
        HabitItem(
            id: id,
            name: name,
            emoji: emoji,
            colorHex: colorHex,
            frequency: frequency,
            daysOfWeek: daysOfWeek,
            interval: interval,
            targetCount: targetCount,
            startDate: startDate,
            reminderMinutes: reminderMinutes,
            isArchived: isArchived,
            sortOrder: sortOrder,
            createdAt: createdAt,
            modifiedAt: modifiedAt,
            deletedAt: deletedAt
        )
    }

    func apply(to item: HabitItem) {
        item.name = name
        item.emoji = emoji
        item.colorHex = colorHex
        item.frequency = frequency
        item.daysOfWeek = daysOfWeek
        item.interval = interval
        item.targetCount = targetCount
        item.startDate = startDate
        item.reminderMinutes = reminderMinutes
        item.isArchived = isArchived
        item.sortOrder = sortOrder
        item.createdAt = createdAt
        item.modifiedAt = modifiedAt
        item.deletedAt = deletedAt
    }

    func matches(_ item: HabitItem) -> Bool {
        name == item.name && emoji == item.emoji && colorHex == item.colorHex
            && frequency == item.frequency && daysOfWeek == item.daysOfWeek
            && interval == item.interval && targetCount == item.targetCount
            && startDate == item.startDate && reminderMinutes == item.reminderMinutes
            && isArchived == item.isArchived && sortOrder == item.sortOrder
            && deletedAt == item.deletedAt && createdAt == item.createdAt
    }
}

public struct BackupHabitCheckin: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var habitID: UUID
    public var date: Date
    public var value: Double
    public var note: String
    public var kind: HabitCheckinKind
    public var createdAt: Date

    public init(
        id: UUID,
        habitID: UUID,
        date: Date,
        value: Double,
        note: String,
        kind: HabitCheckinKind,
        createdAt: Date
    ) {
        self.id = id
        self.habitID = habitID
        self.date = date
        self.value = value
        self.note = note
        self.kind = kind
        self.createdAt = createdAt
    }

    init(_ item: HabitCheckinItem) {
        self.init(
            id: item.id,
            habitID: item.habitID,
            date: item.date,
            value: item.value,
            note: item.note,
            kind: item.kind,
            createdAt: item.createdAt
        )
    }

    func makeModel() -> HabitCheckinItem {
        HabitCheckinItem(
            id: id,
            habitID: habitID,
            date: date,
            value: value,
            note: note,
            kind: kind,
            createdAt: createdAt
        )
    }

    func matches(_ item: HabitCheckinItem) -> Bool {
        habitID == item.habitID && date == item.date && value == item.value
            && note == item.note && kind == item.kind && createdAt == item.createdAt
    }
}

public struct BackupFocusSession: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var taskID: UUID?
    public var startedAt: Date
    public var endedAt: Date?
    public var duration: TimeInterval
    public var pausedDuration: TimeInterval
    public var type: FocusSessionType
    public var note: String
    public var createdAt: Date
    public var modifiedAt: Date
    public var deletedAt: Date?

    public init(
        id: UUID,
        taskID: UUID?,
        startedAt: Date,
        endedAt: Date?,
        duration: TimeInterval,
        pausedDuration: TimeInterval,
        type: FocusSessionType,
        note: String,
        createdAt: Date,
        modifiedAt: Date,
        deletedAt: Date?
    ) {
        self.id = id
        self.taskID = taskID
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.duration = duration
        self.pausedDuration = pausedDuration
        self.type = type
        self.note = note
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
        self.deletedAt = deletedAt
    }

    init(_ item: FocusSessionItem) {
        self.init(
            id: item.id,
            taskID: item.taskID,
            startedAt: item.startedAt,
            endedAt: item.endedAt,
            duration: item.duration,
            pausedDuration: item.pausedDuration,
            type: item.type,
            note: item.note,
            createdAt: item.createdAt,
            modifiedAt: item.modifiedAt,
            deletedAt: item.deletedAt
        )
    }

    func makeModel() -> FocusSessionItem {
        FocusSessionItem(
            id: id,
            taskID: taskID,
            startedAt: startedAt,
            endedAt: endedAt,
            duration: duration,
            pausedDuration: pausedDuration,
            type: type,
            note: note,
            createdAt: createdAt,
            modifiedAt: modifiedAt,
            deletedAt: deletedAt
        )
    }

    func apply(to item: FocusSessionItem) {
        item.taskID = taskID
        item.startedAt = startedAt
        item.endedAt = endedAt
        item.duration = duration
        item.pausedDuration = pausedDuration
        item.type = type
        item.note = note
        item.createdAt = createdAt
        item.modifiedAt = modifiedAt
        item.deletedAt = deletedAt
    }

    func matches(_ item: FocusSessionItem) -> Bool {
        taskID == item.taskID && startedAt == item.startedAt && endedAt == item.endedAt
            && duration == item.duration && pausedDuration == item.pausedDuration
            && type == item.type && note == item.note && deletedAt == item.deletedAt
            && createdAt == item.createdAt
    }
}

public struct BackupCountdown: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    public var targetDate: Date
    public var repeatYearly: Bool
    public var reminderOffsets: [Int]
    public var colorHex: String
    public var icon: String
    public var sortOrder: Int
    public var isPinned: Bool
    public var isArchived: Bool
    public var createdAt: Date
    public var modifiedAt: Date
    public var deletedAt: Date?

    public init(
        id: UUID,
        name: String,
        targetDate: Date,
        repeatYearly: Bool,
        reminderOffsets: [Int],
        colorHex: String,
        icon: String,
        sortOrder: Int,
        isPinned: Bool,
        isArchived: Bool,
        createdAt: Date,
        modifiedAt: Date,
        deletedAt: Date?
    ) {
        self.id = id
        self.name = name
        self.targetDate = targetDate
        self.repeatYearly = repeatYearly
        self.reminderOffsets = reminderOffsets
        self.colorHex = colorHex
        self.icon = icon
        self.sortOrder = sortOrder
        self.isPinned = isPinned
        self.isArchived = isArchived
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
        self.deletedAt = deletedAt
    }

    init(_ item: CountdownItem) {
        self.init(
            id: item.id,
            name: item.name,
            targetDate: item.targetDate,
            repeatYearly: item.repeatYearly,
            reminderOffsets: item.reminderOffsets,
            colorHex: item.colorHex,
            icon: item.icon,
            sortOrder: item.sortOrder,
            isPinned: item.isPinned,
            isArchived: item.isArchived,
            createdAt: item.createdAt,
            modifiedAt: item.modifiedAt,
            deletedAt: item.deletedAt
        )
    }

    func makeModel() -> CountdownItem {
        CountdownItem(
            id: id,
            name: name,
            targetDate: targetDate,
            repeatYearly: repeatYearly,
            reminderOffsets: reminderOffsets,
            colorHex: colorHex,
            icon: icon,
            sortOrder: sortOrder,
            isPinned: isPinned,
            isArchived: isArchived,
            createdAt: createdAt,
            modifiedAt: modifiedAt,
            deletedAt: deletedAt
        )
    }

    func apply(to item: CountdownItem) {
        item.name = name
        item.targetDate = targetDate
        item.repeatYearly = repeatYearly
        item.reminderOffsets = reminderOffsets
        item.colorHex = colorHex
        item.icon = icon
        item.sortOrder = sortOrder
        item.isPinned = isPinned
        item.isArchived = isArchived
        item.createdAt = createdAt
        item.modifiedAt = modifiedAt
        item.deletedAt = deletedAt
    }

    func matches(_ item: CountdownItem) -> Bool {
        name == item.name && targetDate == item.targetDate
            && repeatYearly == item.repeatYearly
            && reminderOffsets == item.reminderOffsets && colorHex == item.colorHex
            && icon == item.icon && sortOrder == item.sortOrder && isPinned == item.isPinned
            && isArchived == item.isArchived && deletedAt == item.deletedAt
            && createdAt == item.createdAt
    }
}

public struct BackupAttachment: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var taskID: UUID
    public var filename: String
    public var localPath: String
    public var fileSize: Int64
    public var fileType: String
    public var mimeType: String
    public var createdAt: Date
    public var modifiedAt: Date
    public var deletedAt: Date?

    public init(
        id: UUID,
        taskID: UUID,
        filename: String,
        localPath: String,
        fileSize: Int64,
        fileType: String,
        mimeType: String,
        createdAt: Date,
        modifiedAt: Date,
        deletedAt: Date?
    ) {
        self.id = id
        self.taskID = taskID
        self.filename = filename
        self.localPath = localPath
        self.fileSize = fileSize
        self.fileType = fileType
        self.mimeType = mimeType
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
        self.deletedAt = deletedAt
    }

    private enum CodingKeys: String, CodingKey {
        case id, taskID, filename, localPath, fileSize, fileType, mimeType
        case createdAt, modifiedAt, deletedAt
    }

    /// Round-1 backups predate `mimeType`; default it so those files still open.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        taskID = try container.decode(UUID.self, forKey: .taskID)
        filename = try container.decode(String.self, forKey: .filename)
        localPath = try container.decode(String.self, forKey: .localPath)
        fileSize = try container.decode(Int64.self, forKey: .fileSize)
        fileType = try container.decode(String.self, forKey: .fileType)
        mimeType = try container.decodeIfPresent(String.self, forKey: .mimeType)
            ?? "application/octet-stream"
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        modifiedAt = try container.decode(Date.self, forKey: .modifiedAt)
        deletedAt = try container.decodeIfPresent(Date.self, forKey: .deletedAt)
    }

    init(_ item: AttachmentItem) {
        self.init(
            id: item.id,
            taskID: item.taskID,
            filename: item.filename,
            localPath: item.localPath,
            fileSize: item.fileSize,
            fileType: item.fileType,
            mimeType: UTType(item.fileType)?.preferredMIMEType ?? "application/octet-stream",
            createdAt: item.createdAt,
            modifiedAt: item.modifiedAt,
            deletedAt: item.deletedAt
        )
    }

    func makeModel() -> AttachmentItem {
        AttachmentItem(
            id: id,
            taskID: taskID,
            filename: filename,
            localPath: localPath,
            fileSize: fileSize,
            fileType: fileType,
            createdAt: createdAt,
            modifiedAt: modifiedAt,
            deletedAt: deletedAt
        )
    }

    func apply(to item: AttachmentItem, preservingLocalPath: Bool) {
        item.taskID = taskID
        item.filename = filename
        item.fileSize = fileSize
        item.fileType = fileType
        item.createdAt = createdAt
        item.modifiedAt = modifiedAt
        item.deletedAt = deletedAt
        if !preservingLocalPath {
            item.localPath = localPath
        }
    }

    func matches(_ item: AttachmentItem) -> Bool {
        taskID == item.taskID && filename == item.filename && localPath == item.localPath
            && fileSize == item.fileSize && fileType == item.fileType
            && deletedAt == item.deletedAt && createdAt == item.createdAt
    }
}

public struct BackupRepeatException: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var seriesID: UUID
    public var taskID: UUID
    public var originalDate: Date
    public var kind: RepeatExceptionKind
    public var newDate: Date?
    public var createdAt: Date
    public var modifiedAt: Date

    public init(
        id: UUID,
        seriesID: UUID,
        taskID: UUID,
        originalDate: Date,
        kind: RepeatExceptionKind,
        newDate: Date?,
        createdAt: Date,
        modifiedAt: Date
    ) {
        self.id = id
        self.seriesID = seriesID
        self.taskID = taskID
        self.originalDate = originalDate
        self.kind = kind
        self.newDate = newDate
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
    }

    init(_ item: RepeatException) {
        self.init(
            id: item.id,
            seriesID: item.seriesID,
            taskID: item.taskID,
            originalDate: item.originalDate,
            kind: item.kind,
            newDate: item.newDate,
            createdAt: item.createdAt,
            modifiedAt: item.modifiedAt
        )
    }

    func makeModel() -> RepeatException {
        RepeatException(
            id: id,
            seriesID: seriesID,
            taskID: taskID,
            originalDate: originalDate,
            kind: kind,
            newDate: newDate,
            createdAt: createdAt,
            modifiedAt: modifiedAt
        )
    }

    func apply(to item: RepeatException) {
        item.seriesID = seriesID
        item.taskID = taskID
        item.originalDate = originalDate
        item.kind = kind
        item.newDate = newDate
        item.createdAt = createdAt
        item.modifiedAt = modifiedAt
    }

    func matches(_ item: RepeatException) -> Bool {
        seriesID == item.seriesID && taskID == item.taskID
            && originalDate == item.originalDate && kind == item.kind
            && newDate == item.newDate && createdAt == item.createdAt
    }
}

public struct BackupSticky: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var title: String
    public var body: String
    public var colorHex: String
    public var positionX: Double
    public var positionY: Double
    public var width: Double
    public var height: Double
    public var isCollapsed: Bool
    public var sortOrder: Int
    public var createdAt: Date
    public var modifiedAt: Date
    public var deletedAt: Date?

    public init(
        id: UUID,
        title: String,
        body: String,
        colorHex: String,
        positionX: Double,
        positionY: Double,
        width: Double,
        height: Double,
        isCollapsed: Bool,
        sortOrder: Int,
        createdAt: Date,
        modifiedAt: Date,
        deletedAt: Date?
    ) {
        self.id = id
        self.title = title
        self.body = body
        self.colorHex = colorHex
        self.positionX = positionX
        self.positionY = positionY
        self.width = width
        self.height = height
        self.isCollapsed = isCollapsed
        self.sortOrder = sortOrder
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
        self.deletedAt = deletedAt
    }

    init(_ item: StickyItem) {
        self.init(
            id: item.id,
            title: item.title,
            body: item.body,
            colorHex: item.colorHex,
            positionX: item.positionX,
            positionY: item.positionY,
            width: item.width,
            height: item.height,
            isCollapsed: item.isCollapsed,
            sortOrder: item.sortOrder,
            createdAt: item.createdAt,
            modifiedAt: item.modifiedAt,
            deletedAt: item.deletedAt
        )
    }

    func makeModel() -> StickyItem {
        StickyItem(
            id: id,
            title: title,
            body: body,
            colorHex: colorHex,
            positionX: positionX,
            positionY: positionY,
            width: width,
            height: height,
            isCollapsed: isCollapsed,
            sortOrder: sortOrder,
            createdAt: createdAt,
            modifiedAt: modifiedAt,
            deletedAt: deletedAt
        )
    }

    func apply(to item: StickyItem) {
        item.title = title
        item.body = body
        item.colorHex = colorHex
        item.positionX = positionX
        item.positionY = positionY
        item.width = width
        item.height = height
        item.isCollapsed = isCollapsed
        item.sortOrder = sortOrder
        item.createdAt = createdAt
        item.modifiedAt = modifiedAt
        item.deletedAt = deletedAt
    }

    func matches(_ item: StickyItem) -> Bool {
        title == item.title && body == item.body && colorHex == item.colorHex
            && positionX == item.positionX && positionY == item.positionY
            && width == item.width && height == item.height
            && isCollapsed == item.isCollapsed && sortOrder == item.sortOrder
            && deletedAt == item.deletedAt && createdAt == item.createdAt
    }
}

public struct BackupMatrixProfile: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    public var isDefault: Bool
    public var sortOrder: Int
    public var createdAt: Date
    public var modifiedAt: Date
    public var deletedAt: Date?

    public init(
        id: UUID,
        name: String,
        isDefault: Bool,
        sortOrder: Int,
        createdAt: Date,
        modifiedAt: Date,
        deletedAt: Date?
    ) {
        self.id = id
        self.name = name
        self.isDefault = isDefault
        self.sortOrder = sortOrder
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
        self.deletedAt = deletedAt
    }

    init(_ item: MatrixProfile) {
        self.init(
            id: item.id,
            name: item.name,
            isDefault: item.isDefault,
            sortOrder: item.sortOrder,
            createdAt: item.createdAt,
            modifiedAt: item.modifiedAt,
            deletedAt: item.deletedAt
        )
    }

    func makeModel() -> MatrixProfile {
        MatrixProfile(
            id: id,
            name: name,
            isDefault: isDefault,
            sortOrder: sortOrder,
            createdAt: createdAt,
            modifiedAt: modifiedAt,
            deletedAt: deletedAt
        )
    }

    func apply(to item: MatrixProfile) {
        item.name = name
        item.isDefault = isDefault
        item.sortOrder = sortOrder
        item.createdAt = createdAt
        item.modifiedAt = modifiedAt
        item.deletedAt = deletedAt
    }

    func matches(_ item: MatrixProfile) -> Bool {
        name == item.name && isDefault == item.isDefault && sortOrder == item.sortOrder
            && deletedAt == item.deletedAt && createdAt == item.createdAt
    }
}

public struct BackupMatrixQuadrant: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var profileID: UUID
    public var index: Int
    public var name: String
    public var colorHex: String
    public var sortOrder: Int
    public var createdAt: Date
    public var modifiedAt: Date

    public init(
        id: UUID,
        profileID: UUID,
        index: Int,
        name: String,
        colorHex: String,
        sortOrder: Int,
        createdAt: Date,
        modifiedAt: Date
    ) {
        self.id = id
        self.profileID = profileID
        self.index = index
        self.name = name
        self.colorHex = colorHex
        self.sortOrder = sortOrder
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
    }

    init(_ item: MatrixQuadrant) {
        self.init(
            id: item.id,
            profileID: item.profileID,
            index: item.index,
            name: item.name,
            colorHex: item.colorHex,
            sortOrder: item.sortOrder,
            createdAt: item.createdAt,
            modifiedAt: item.modifiedAt
        )
    }

    func makeModel() -> MatrixQuadrant {
        MatrixQuadrant(
            id: id,
            profileID: profileID,
            index: index,
            name: name,
            colorHex: colorHex,
            sortOrder: sortOrder,
            createdAt: createdAt,
            modifiedAt: modifiedAt
        )
    }

    func apply(to item: MatrixQuadrant) {
        item.profileID = profileID
        item.index = index
        item.name = name
        item.colorHex = colorHex
        item.sortOrder = sortOrder
        item.createdAt = createdAt
        item.modifiedAt = modifiedAt
    }

    func matches(_ item: MatrixQuadrant) -> Bool {
        profileID == item.profileID && index == item.index && name == item.name
            && colorHex == item.colorHex && sortOrder == item.sortOrder
            && createdAt == item.createdAt
    }
}

public struct BackupActivity: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var taskID: UUID?
    public var kind: ActivityKind
    public var field: String
    public var oldValue: String?
    public var newValue: String?
    public var createdAt: Date

    public init(
        id: UUID,
        taskID: UUID?,
        kind: ActivityKind,
        field: String,
        oldValue: String?,
        newValue: String?,
        createdAt: Date
    ) {
        self.id = id
        self.taskID = taskID
        self.kind = kind
        self.field = field
        self.oldValue = oldValue
        self.newValue = newValue
        self.createdAt = createdAt
    }

    init(_ item: ActivityItem) {
        self.init(
            id: item.id,
            taskID: item.taskID,
            kind: item.kind,
            field: item.field,
            oldValue: item.oldValue,
            newValue: item.newValue,
            createdAt: item.createdAt
        )
    }

    func makeModel() -> ActivityItem {
        ActivityItem(
            id: id,
            taskID: taskID,
            kind: kind,
            field: field,
            oldValue: oldValue,
            newValue: newValue,
            createdAt: createdAt
        )
    }

    func matches(_ item: ActivityItem) -> Bool {
        taskID == item.taskID && kind == item.kind && field == item.field
            && oldValue == item.oldValue && newValue == item.newValue
            && createdAt == item.createdAt
    }
}

// MARK: - Restore planning

/// How to reconcile a backup with the records already in the library.
public enum RestoreConflictStrategy: String, CaseIterable, Identifiable, Sendable {
    /// Delete the current library, then import everything from the backup.
    case replaceAll
    /// Add missing records and keep local records; tag lists are unioned.
    case merge
    /// Add only records whose stable ID does not already exist.
    case skipDuplicates

    public var id: String { rawValue }
}

/// A parse-only preview: nothing is written until the user confirms.
public struct BackupDryRun: Equatable, Sendable {
    public let totalRecords: Int
    public let newRecords: Int
    public let updatedRecords: Int
    public let skippedRecords: Int
    public let conflictingRecords: Int
    public let deletedRecords: Int
    public let localRecords: Int
    public let entityCounts: BackupCounts
    public let strategy: RestoreConflictStrategy

    public init(
        totalRecords: Int,
        newRecords: Int,
        updatedRecords: Int,
        skippedRecords: Int,
        conflictingRecords: Int,
        deletedRecords: Int,
        localRecords: Int,
        entityCounts: BackupCounts,
        strategy: RestoreConflictStrategy
    ) {
        self.totalRecords = totalRecords
        self.newRecords = newRecords
        self.updatedRecords = updatedRecords
        self.skippedRecords = skippedRecords
        self.conflictingRecords = conflictingRecords
        self.deletedRecords = deletedRecords
        self.localRecords = localRecords
        self.entityCounts = entityCounts
        self.strategy = strategy
    }
}

/// What a completed restore changed.
public struct RestoreResult: Equatable, Sendable {
    public let importedRecords: Int
    public let updatedRecords: Int
    public let skippedRecords: Int
    public let deletedLocalRecords: Int
    public let strategy: RestoreConflictStrategy
    /// The automatic safety copy written before the restore began.
    public let preRestoreSnapshotURL: URL?
    /// References that could not be resolved and were cleared (tasks fell back to
    /// Inbox; orphaned child rows were dropped).
    public let referenceWarnings: Int

    public init(
        importedRecords: Int,
        updatedRecords: Int,
        skippedRecords: Int,
        deletedLocalRecords: Int,
        strategy: RestoreConflictStrategy,
        preRestoreSnapshotURL: URL?,
        referenceWarnings: Int = 0
    ) {
        self.importedRecords = importedRecords
        self.updatedRecords = updatedRecords
        self.skippedRecords = skippedRecords
        self.deletedLocalRecords = deletedLocalRecords
        self.strategy = strategy
        self.preRestoreSnapshotURL = preRestoreSnapshotURL
        self.referenceWarnings = referenceWarnings
    }
}

/// Every way a backup can be rejected. Messages are bilingual and user-facing.
public enum BackupError: Error, LocalizedError, Equatable {
    case invalidJSON
    case unsupportedFormat(String)
    case unsupportedFormatVersion(Int)
    case unsupportedSchema(Int)
    case missingField(String)
    case corruptField(String)
    case checksumMismatch
    case countsMismatch
    case duplicateID(String)
    case preRestoreSnapshotFailed(String)
    case restoreFailed(String)

    public var errorDescription: String? {
        switch self {
        case .invalidJSON:
            VeyraL10n.text(
                "backup.error.invalidJSON",
                en: "The file is not valid JSON.",
                zh: "该文件不是有效的 JSON。"
            )
        case .unsupportedFormat(let format):
            String(
                format: VeyraL10n.text(
                    "backup.error.unsupportedFormat",
                    en: "This is not a Veyra backup file (format: %@).",
                    zh: "这不是 Veyra 备份文件（格式：%@）。"
                ),
                format
            )
        case .unsupportedFormatVersion(let version):
            String(
                format: VeyraL10n.text(
                    "backup.error.unsupportedFormatVersion",
                    en: "This backup uses an unsupported backup format (version %d).",
                    zh: "此备份使用了不支持的备份格式（版本 %d）。"
                ),
                version
            )
        case .unsupportedSchema(let version):
            String(
                format: VeyraL10n.text(
                    "backup.error.unsupportedSchema",
                    en: "This backup uses an unsupported data schema (version %d).",
                    zh: "此备份使用了不支持的数据结构版本（版本 %d）。"
                ),
                version
            )
        case .missingField(let field):
            String(
                format: VeyraL10n.text(
                    "backup.error.missingField",
                    en: "The backup is missing required data: %@",
                    zh: "备份缺少必需的数据：%@"
                ),
                field
            )
        case .corruptField(let field):
            String(
                format: VeyraL10n.text(
                    "backup.error.corruptField",
                    en: "Some backup data could not be read: %@",
                    zh: "部分备份数据无法读取：%@"
                ),
                field
            )
        case .checksumMismatch:
            VeyraL10n.text(
                "backup.error.checksumMismatch",
                en: "The backup’s checksum does not match its contents. The file may be damaged or modified.",
                zh: "备份校验和与内容不一致。文件可能已损坏或被修改。"
            )
        case .countsMismatch:
            VeyraL10n.text(
                "backup.error.countsMismatch",
                en: "The backup’s record counts do not match its contents.",
                zh: "备份中的记录数量与内容不一致。"
            )
        case .duplicateID(let entity):
            String(
                format: VeyraL10n.text(
                    "backup.error.duplicateID",
                    en: "The backup contains duplicate IDs in %@.",
                    zh: "备份中的 %@ 存在重复 ID。"
                ),
                entity
            )
        case .preRestoreSnapshotFailed(let message):
            String(
                format: VeyraL10n.text(
                    "backup.error.preRestoreSnapshotFailed",
                    en: "A safety copy of the current library could not be written, so nothing was restored: %@",
                    zh: "无法写入当前资料库的安全快照，因此未执行恢复：%@"
                ),
                message
            )
        case .restoreFailed(let message):
            String(
                format: VeyraL10n.text(
                    "backup.error.restoreFailed",
                    en: "The restore could not be completed: %@",
                    zh: "恢复未能完成：%@"
                ),
                message
            )
        }
    }
}

// MARK: - Service

/// Builds and restores versioned JSON backups.
///
/// Restore writes through a dedicated `ModelContext` and commits exactly once, so a
/// failure rolls back the whole operation and never leaves a half-imported library.
/// Before the transaction, the current library is written to a pre-restore snapshot
/// in `~/Library/Application Support/Veyra/Backups`.
@MainActor
public enum BackupService {
    public static let format = "veyra.backup"
    public static let currentFormatVersion = 1
    public static let currentSchemaVersion = VeyraSchema.version

    /// Test hook: when non-nil, pre-restore snapshots live here instead of the
    /// user's Application Support directory. Production code never sets it.
    public static var backupDirectoryOverride: URL?

    public static var backupsDirectory: URL {
        let base = backupDirectoryOverride
            ?? FileManager.default
                .urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
                .appendingPathComponent("Veyra", isDirectory: true)
            ?? FileManager.default.temporaryDirectory
                .appendingPathComponent("Veyra", isDirectory: true)
        return base.appendingPathComponent("Backups", isDirectory: true)
    }

    /// The `.veyra` document type. Declared in code because the app uses a generated
    /// Info.plist; the type is a JSON conformant dynamic UTType.
    public static let backupUTType: UTType =
        UTType(tag: "veyra", tagClass: .filenameExtension, conformingTo: .json) ?? .json

    public static var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String
        let trimmed = version?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? "0.1.0" : trimmed
    }

    // MARK: Build

    /// Reads every user-created entity from `container` into value-type records.
    public static func makeBackupData(from container: ModelContainer) throws -> BackupData {
        let context = ModelContext(container)
        context.autosaveEnabled = false

        let projects = try fetch(ProjectItem.self, in: context).sorted {
            ($0.sortOrder, $0.name) < ($1.sortOrder, $1.name)
        }
        let groups = try fetch(ProjectGroup.self, in: context).sorted {
            ($0.sortOrder, $0.name) < ($1.sortOrder, $1.name)
        }
        let sections = try fetch(SectionItem.self, in: context).sorted {
            ($0.projectID.uuidString, $0.sortOrder) < ($1.projectID.uuidString, $1.sortOrder)
        }
        let tags = try fetch(TagItem.self, in: context).sorted {
            ($0.createdAt, $0.name) < ($1.createdAt, $1.name)
        }
        let tasks = try fetch(TaskItem.self, in: context).sorted {
            ($0.createdAt, $0.id.uuidString) < ($1.createdAt, $1.id.uuidString)
        }
        let checklistItems = try fetch(ChecklistItem.self, in: context).sorted {
            ($0.taskID.uuidString, $0.sortOrder) < ($1.taskID.uuidString, $1.sortOrder)
        }
        let filters = try fetch(FilterItem.self, in: context).sorted {
            ($0.sortOrder, $0.createdAt) < ($1.sortOrder, $1.createdAt)
        }
        let notes = try fetch(NoteItem.self, in: context).sorted {
            ($0.createdAt, $0.id.uuidString) < ($1.createdAt, $1.id.uuidString)
        }
        let templates = try fetch(TemplateItem.self, in: context).sorted {
            ($0.createdAt, $0.name) < ($1.createdAt, $1.name)
        }
        let habits = try fetch(HabitItem.self, in: context).sorted {
            ($0.sortOrder, $0.name) < ($1.sortOrder, $1.name)
        }
        let habitCheckins = try fetch(HabitCheckinItem.self, in: context).sorted {
            ($0.habitID.uuidString, $0.date) < ($1.habitID.uuidString, $1.date)
        }
        let focusSessions = try fetch(FocusSessionItem.self, in: context).sorted {
            ($0.startedAt, $0.id.uuidString) < ($1.startedAt, $1.id.uuidString)
        }
        let countdowns = try fetch(CountdownItem.self, in: context).sorted {
            ($0.sortOrder, $0.targetDate) < ($1.sortOrder, $1.targetDate)
        }
        let attachments = try fetch(AttachmentItem.self, in: context).sorted {
            ($0.taskID.uuidString, $0.createdAt) < ($1.taskID.uuidString, $1.createdAt)
        }
        let repeatExceptions = try fetch(RepeatException.self, in: context).sorted {
            ($0.seriesID.uuidString, $0.originalDate) < ($1.seriesID.uuidString, $1.originalDate)
        }
        let stickies = try fetch(StickyItem.self, in: context).sorted {
            ($0.sortOrder, $0.id.uuidString) < ($1.sortOrder, $1.id.uuidString)
        }
        let matrixProfiles = try fetch(MatrixProfile.self, in: context).sorted {
            ($0.sortOrder, $0.createdAt) < ($1.sortOrder, $1.createdAt)
        }
        let matrixQuadrants = try fetch(MatrixQuadrant.self, in: context).sorted {
            ($0.profileID.uuidString, $0.index) < ($1.profileID.uuidString, $1.index)
        }
        let activities = try fetch(ActivityItem.self, in: context).sorted {
            ($0.createdAt, $0.id.uuidString) < ($1.createdAt, $1.id.uuidString)
        }

        let taskTags = try fetch(TaskTag.self, in: context).sorted {
            ($0.taskID.uuidString, $0.tagName) < ($1.taskID.uuidString, $1.tagName)
        }

        return BackupData(
            tasks: tasks.map(BackupTask.init),
            projects: projects.map(BackupProject.init),
            tags: tags.map(BackupTag.init),
            taskTags: taskTags.map(BackupTaskTag.init),
            checklistItems: checklistItems.map(BackupChecklistItem.init),
            projectGroups: groups.map(BackupGroup.init),
            sections: sections.map(BackupSection.init),
            filters: filters.map(BackupFilter.init),
            repeatExceptions: repeatExceptions.map(BackupRepeatException.init),
            notes: notes.map(BackupNote.init),
            templates: templates.map(BackupTemplate.init),
            attachments: attachments.map(BackupAttachment.init),
            habits: habits.map(BackupHabit.init),
            habitCheckins: habitCheckins.map(BackupHabitCheckin.init),
            focusSessions: focusSessions.map(BackupFocusSession.init),
            countdowns: countdowns.map(BackupCountdown.init),
            stickies: stickies.map(BackupSticky.init),
            matrixProfiles: matrixProfiles.map(BackupMatrixProfile.init),
            matrixQuadrants: matrixQuadrants.map(BackupMatrixQuadrant.init),
            activityItems: activities.map(BackupActivity.init)
        )
    }

    /// Builds a complete envelope, including the canonical-data checksum and counts.
    public static func makeEnvelope(
        _ data: BackupData,
        createdAt: Date = .now
    ) throws -> BackupEnvelope {
        BackupEnvelope(
            format: format,
            formatVersion: currentFormatVersion,
            schemaVersion: currentSchemaVersion,
            appVersion: appVersion,
            createdAt: createdAt,
            counts: BackupCounts(data: data),
            dataSHA256: try checksum(of: data),
            data: data
        )
    }

    /// Serializes a complete backup envelope as pretty-printed UTF-8 JSON.
    public static func encode(
        _ data: BackupData,
        createdAt: Date = .now
    ) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(try makeEnvelope(data, createdAt: createdAt))
    }

    /// Convenience: read + encode in one call.
    public static func makeBackup(
        from container: ModelContainer,
        createdAt: Date = .now
    ) throws -> Data {
        try encode(try makeBackupData(from: container), createdAt: createdAt)
    }

    public static func suggestedFileName(date: Date = .now) -> String {
        "Veyra-Backup-\(backupFileDateFormatter.string(from: date)).veyra"
    }

    /// Writes the automatic pre-restore safety copy and returns its URL.
    ///
    /// This happens *before* the restore transaction. If it fails, the restore is
    /// aborted and the current library is untouched.
    public static func writePreRestoreSnapshot(
        from container: ModelContainer,
        at date: Date = .now
    ) throws -> URL {
        let directory = backupsDirectory
        do {
            try FileManager.default.createDirectory(
                at: directory,
                withIntermediateDirectories: true
            )
            let data = try makeBackup(from: container, createdAt: date)
            let stamp = snapshotTimestampFormatter.string(from: date)
            var url = directory.appendingPathComponent("pre-restore-\(stamp).veyra")
            if FileManager.default.fileExists(atPath: url.path) {
                let suffix = UUID().uuidString.prefix(8)
                url = directory.appendingPathComponent("pre-restore-\(stamp)-\(suffix).veyra")
            }
            try data.write(to: url, options: .atomic)
            pruneSnapshots(in: directory)
            return url
        } catch {
            throw BackupError.preRestoreSnapshotFailed(error.localizedDescription)
        }
    }

    /// Keeps the newest `limit` snapshots and deletes anything older than `maxAge`.
    /// SPRINT_M16 §4.1.4: retain 3 copies or 30 days, whichever comes first.
    static func pruneSnapshots(
        in directory: URL = backupsDirectory,
        keeping limit: Int = 3,
        olderThan maxAge: TimeInterval = 30 * 24 * 60 * 60
    ) {
        let fileManager = FileManager.default
        guard let urls = try? fileManager.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.contentModificationDateKey]
        ) else { return }

        let snapshots = urls.filter {
            $0.lastPathComponent.hasPrefix("pre-restore-") && $0.pathExtension == "veyra"
        }
        let dated = snapshots.map { url -> (URL, Date) in
            let date = (try? url.resourceValues(forKeys: [.contentModificationDateKey])
                .contentModificationDate) ?? .distantPast
            return (url, date)
        }.sorted { $0.1 > $1.1 }

        let cutoff = Date().addingTimeInterval(-maxAge)
        for (index, entry) in dated.enumerated() {
            if index >= limit || entry.1 < cutoff {
                try? fileManager.removeItem(at: entry.0)
            }
        }
    }

    // MARK: Checksum

    /// SHA-256 over the canonical JSON encoding of `data` (sorted keys, no whitespace).
    public static func checksum(of data: BackupData) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let raw = try encoder.encode(data)
        return try checksum(ofJSONObject: try JSONSerialization.jsonObject(with: raw))
    }

    static func checksum(ofJSONObject object: Any) throws -> String {
        let canonical = try JSONSerialization.data(
            withJSONObject: object,
            options: [.sortedKeys, .withoutEscapingSlashes]
        )
        let digest = SHA256.hash(data: canonical)
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    // MARK: Decode

    /// Parses, authenticates and validates a backup file. Never writes to the store.
    public static func decodeBackup(from data: Data) throws -> BackupEnvelope {
        guard !data.isEmpty else { throw BackupError.missingField("data") }

        let root: Any
        do {
            root = try JSONSerialization.jsonObject(with: data)
        } catch {
            throw BackupError.invalidJSON
        }
        guard let dictionary = root as? [String: Any] else {
            throw BackupError.invalidJSON
        }
        guard let format = dictionary["format"] as? String else {
            throw BackupError.missingField("format")
        }
        guard format == self.format else {
            throw BackupError.unsupportedFormat(format)
        }
        guard let formatVersion = (dictionary["formatVersion"] as? NSNumber)?.intValue else {
            throw BackupError.missingField("formatVersion")
        }
        guard formatVersion >= 1, formatVersion <= currentFormatVersion else {
            throw BackupError.unsupportedFormatVersion(formatVersion)
        }
        guard let schemaVersion = (dictionary["schemaVersion"] as? NSNumber)?.intValue else {
            throw BackupError.missingField("schemaVersion")
        }
        guard schemaVersion == currentSchemaVersion else {
            throw BackupError.unsupportedSchema(schemaVersion)
        }
        guard let appVersion = dictionary["appVersion"] as? String,
              !appVersion.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw BackupError.missingField("appVersion")
        }
        guard let createdAt = dictionary["createdAt"] as? String else {
            throw BackupError.missingField("createdAt")
        }
        guard iso8601Formatter.date(from: createdAt) != nil else {
            throw BackupError.corruptField("createdAt")
        }
        guard dictionary["counts"] is [String: Any] else {
            throw BackupError.missingField("counts")
        }
        guard let storedChecksum = dictionary["dataSHA256"] as? String,
              storedChecksum.count == 64,
              storedChecksum.allSatisfy(\.isHexDigit) else {
            throw BackupError.corruptField("dataSHA256")
        }
        guard let dataDictionary = dictionary["data"] as? [String: Any] else {
            throw BackupError.missingField("data")
        }
        for requirement in BackupData.requiredKeys {
            let value = dataDictionary[requirement.key]
                ?? requirement.legacy.flatMap { dataDictionary[$0] }
            guard let value else {
                if requirement.optional { continue }
                throw BackupError.missingField("data.\(requirement.key)")
            }
            guard value is [Any] else {
                throw BackupError.corruptField("data.\(requirement.key)")
            }
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let envelope: BackupEnvelope
        do {
            envelope = try decoder.decode(BackupEnvelope.self, from: data)
        } catch {
            throw BackupError.corruptField(String(describing: error))
        }

        guard let actualChecksum = try? checksum(ofJSONObject: dataDictionary),
              actualChecksum.caseInsensitiveCompare(storedChecksum) == .orderedSame else {
            throw BackupError.checksumMismatch
        }
        guard envelope.counts == BackupCounts(data: envelope.data) else {
            throw BackupError.countsMismatch
        }
        try validateUniqueIDs(in: envelope.data)
        return envelope
    }

    private static func validateUniqueIDs(in data: BackupData) throws {
        func check<T>(_ records: [T], _ entity: String, id: (T) -> UUID) throws {
            var seen = Set<UUID>()
            for record in records where !seen.insert(id(record)).inserted {
                throw BackupError.duplicateID(entity)
            }
        }

        try check(data.tasks, "tasks", id: \.id)
        try check(data.projects, "projects", id: \.id)
        try check(data.tags, "tags", id: \.id)
        try check(data.taskTags, "taskTags", id: \.id)
        try check(data.checklistItems, "checklistItems", id: \.id)
        try check(data.projectGroups, "projectGroups", id: \.id)
        try check(data.sections, "sections", id: \.id)
        try check(data.filters, "filters", id: \.id)
        try check(data.repeatExceptions, "repeatExceptions", id: \.id)
        try check(data.notes, "notes", id: \.id)
        try check(data.templates, "templates", id: \.id)
        try check(data.attachments, "attachments", id: \.id)
        try check(data.habits, "habits", id: \.id)
        try check(data.habitCheckins, "habitCheckins", id: \.id)
        try check(data.focusSessions, "focusSessions", id: \.id)
        try check(data.countdowns, "countdowns", id: \.id)
        try check(data.stickies, "stickies", id: \.id)
        try check(data.matrixProfiles, "matrixProfiles", id: \.id)
        try check(data.matrixQuadrants, "matrixQuadrants", id: \.id)
        try check(data.activityItems, "activityItems", id: \.id)
    }

    // MARK: Dry run

    /// Counts what a restore would do, without touching the store.
    public static func dryRun(
        _ envelope: BackupEnvelope,
        into container: ModelContainer,
        strategy: RestoreConflictStrategy = .merge
    ) throws -> BackupDryRun {
        let context = ModelContext(container)
        context.autosaveEnabled = false
        let existing = try ExistingRecords(context: context)

        var total = 0
        var new = 0
        var updated = 0
        var skipped = 0
        var conflicts = 0
        var deleted = 0

        func tally<D, M>(
            _ records: [D],
            id: (D) -> UUID,
            existingRecords: [UUID: M],
            isNewer: (D, M) -> Bool,
            matches: (D, M) -> Bool
        ) {
            var backupIDs = Set<UUID>()
            for record in records {
                total += 1
                let recordID = id(record)
                backupIDs.insert(recordID)
                if strategy == .replaceAll {
                    new += 1
                    if let local = existingRecords[recordID], !matches(record, local) {
                        conflicts += 1
                    }
                } else if let local = existingRecords[recordID] {
                    if strategy == .merge, isNewer(record, local) {
                        updated += 1
                    } else {
                        skipped += 1
                    }
                    if !matches(record, local) { conflicts += 1 }
                } else {
                    new += 1
                }
            }
            if strategy == .replaceAll {
                deleted += Set(existingRecords.keys).subtracting(backupIDs).count
            }
        }

        func never<D, M>(_: D, _: M) -> Bool { false }

        tally(envelope.data.projects, id: \.id, existingRecords: existing.projects, isNewer: never) { $0.matches($1) }
        tally(envelope.data.projectGroups, id: \.id, existingRecords: existing.groups, isNewer: { $0.modifiedAt > $1.modifiedAt }) { $0.matches($1) }
        tally(envelope.data.sections, id: \.id, existingRecords: existing.sections, isNewer: { $0.modifiedAt > $1.modifiedAt }) { $0.matches($1) }
        tally(envelope.data.tags, id: \.id, existingRecords: existing.tags, isNewer: never) { $0.matches($1) }
        tally(envelope.data.tasks, id: \.id, existingRecords: existing.tasks, isNewer: { $0.modifiedAt > $1.modifiedAt }) { $0.matches($1) }
        tally(envelope.data.taskTags, id: \.id, existingRecords: existing.taskTags, isNewer: never) { $0.matches($1) }
        tally(envelope.data.checklistItems, id: \.id, existingRecords: existing.checklistItems, isNewer: never) { $0.matches($1) }
        tally(envelope.data.filters, id: \.id, existingRecords: existing.filters, isNewer: { $0.modifiedAt > $1.modifiedAt }) { $0.matches($1) }
        tally(envelope.data.notes, id: \.id, existingRecords: existing.notes, isNewer: { $0.modifiedAt > $1.modifiedAt }) { $0.matches($1) }
        tally(envelope.data.templates, id: \.id, existingRecords: existing.templates, isNewer: { $0.modifiedAt > $1.modifiedAt }) { $0.matches($1) }
        tally(envelope.data.habits, id: \.id, existingRecords: existing.habits, isNewer: { $0.modifiedAt > $1.modifiedAt }) { $0.matches($1) }
        tally(envelope.data.habitCheckins, id: \.id, existingRecords: existing.habitCheckins, isNewer: never) { $0.matches($1) }
        tally(envelope.data.focusSessions, id: \.id, existingRecords: existing.focusSessions, isNewer: { $0.modifiedAt > $1.modifiedAt }) { $0.matches($1) }
        tally(envelope.data.countdowns, id: \.id, existingRecords: existing.countdowns, isNewer: { $0.modifiedAt > $1.modifiedAt }) { $0.matches($1) }
        tally(envelope.data.attachments, id: \.id, existingRecords: existing.attachments, isNewer: { $0.modifiedAt > $1.modifiedAt }) { $0.matches($1) }
        tally(envelope.data.repeatExceptions, id: \.id, existingRecords: existing.repeatExceptions, isNewer: { $0.modifiedAt > $1.modifiedAt }) { $0.matches($1) }
        tally(envelope.data.stickies, id: \.id, existingRecords: existing.stickies, isNewer: { $0.modifiedAt > $1.modifiedAt }) { $0.matches($1) }
        tally(envelope.data.matrixProfiles, id: \.id, existingRecords: existing.matrixProfiles, isNewer: { $0.modifiedAt > $1.modifiedAt }) { $0.matches($1) }
        tally(envelope.data.matrixQuadrants, id: \.id, existingRecords: existing.matrixQuadrants, isNewer: { $0.modifiedAt > $1.modifiedAt }) { $0.matches($1) }
        tally(envelope.data.activityItems, id: \.id, existingRecords: existing.activities, isNewer: never) { $0.matches($1) }

        return BackupDryRun(
            totalRecords: total,
            newRecords: new,
            updatedRecords: updated,
            skippedRecords: skipped,
            conflictingRecords: conflicts,
            deletedRecords: deleted,
            localRecords: existing.recordCount,
            entityCounts: envelope.counts,
            strategy: strategy
        )
    }

    // MARK: Restore

    /// Applies a backup in one transaction. On any failure the context is rolled
    /// back and the store is left exactly as it was.
    static func restore(
        _ envelope: BackupEnvelope,
        strategy: RestoreConflictStrategy,
        into container: ModelContainer,
        preRestoreSnapshotURL: URL? = nil,
        beforeCommit: (() throws -> Void)? = nil
    ) throws -> RestoreResult {
        let context = ModelContext(container)
        context.autosaveEnabled = false

        do {
            let existing = try ExistingRecords(context: context)
            var deletedLocal = 0
            var imported = 0
            var updated = 0
            var skipped = 0

            if strategy == .replaceAll {
                deletedLocal = try deleteAll(existing, in: context)
            }

            var data = envelope.data
            let referenceWarnings = sanitizeReferences(
                &data,
                existing: existing,
                includeExisting: strategy != .replaceAll
            )

            func mergeOrInsert<M: PersistentModel>(
                _ recordID: UUID,
                existingRecords: [UUID: M],
                isNewer: (M) -> Bool,
                apply: (M) -> Void,
                make: () -> M
            ) {
                if strategy == .replaceAll || existingRecords[recordID] == nil {
                    context.insert(make())
                    imported += 1
                } else if let local = existingRecords[recordID] {
                    if strategy == .merge, isNewer(local) {
                        apply(local)
                        updated += 1
                    } else {
                        skipped += 1
                    }
                }
            }

            func neverNewer<M>(_: M) -> Bool { false }

            for record in data.projects {
                mergeOrInsert(
                    record.id,
                    existingRecords: existing.projects,
                    isNewer: neverNewer,
                    apply: { _ in },
                    make: record.makeModel
                )
            }
            for record in data.projectGroups {
                mergeOrInsert(
                    record.id,
                    existingRecords: existing.groups,
                    isNewer: { record.modifiedAt > $0.modifiedAt },
                    apply: { record.apply(to: $0) },
                    make: record.makeModel
                )
            }
            for record in data.sections {
                mergeOrInsert(
                    record.id,
                    existingRecords: existing.sections,
                    isNewer: { record.modifiedAt > $0.modifiedAt },
                    apply: { record.apply(to: $0) },
                    make: record.makeModel
                )
            }
            for record in data.tags {
                mergeOrInsert(
                    record.id,
                    existingRecords: existing.tags,
                    isNewer: neverNewer,
                    apply: { _ in },
                    make: record.makeModel
                )
            }
            for record in data.tasks {
                mergeOrInsert(
                    record.id,
                    existingRecords: existing.tasks,
                    isNewer: { record.modifiedAt > $0.modifiedAt },
                    apply: { record.apply(to: $0) },
                    make: record.makeModel
                )
            }
            for record in data.taskTags {
                mergeOrInsert(
                    record.id,
                    existingRecords: existing.taskTags,
                    isNewer: neverNewer,
                    apply: { _ in },
                    make: record.makeModel
                )
            }
            for record in data.checklistItems {
                mergeOrInsert(
                    record.id,
                    existingRecords: existing.checklistItems,
                    isNewer: neverNewer,
                    apply: { _ in },
                    make: record.makeModel
                )
            }
            for record in data.filters {
                mergeOrInsert(
                    record.id,
                    existingRecords: existing.filters,
                    isNewer: { record.modifiedAt > $0.modifiedAt },
                    apply: { record.apply(to: $0) },
                    make: record.makeModel
                )
            }
            for record in data.notes {
                mergeOrInsert(
                    record.id,
                    existingRecords: existing.notes,
                    isNewer: { record.modifiedAt > $0.modifiedAt },
                    apply: { record.apply(to: $0) },
                    make: record.makeModel
                )
            }
            for record in data.templates {
                mergeOrInsert(
                    record.id,
                    existingRecords: existing.templates,
                    isNewer: { record.modifiedAt > $0.modifiedAt },
                    apply: { record.apply(to: $0) },
                    make: record.makeModel
                )
            }
            for record in data.habits {
                mergeOrInsert(
                    record.id,
                    existingRecords: existing.habits,
                    isNewer: { record.modifiedAt > $0.modifiedAt },
                    apply: { record.apply(to: $0) },
                    make: record.makeModel
                )
            }
            for record in data.habitCheckins {
                mergeOrInsert(
                    record.id,
                    existingRecords: existing.habitCheckins,
                    isNewer: neverNewer,
                    apply: { _ in },
                    make: record.makeModel
                )
            }
            for record in data.focusSessions {
                mergeOrInsert(
                    record.id,
                    existingRecords: existing.focusSessions,
                    isNewer: { record.modifiedAt > $0.modifiedAt },
                    apply: { record.apply(to: $0) },
                    make: record.makeModel
                )
            }
            for record in data.countdowns {
                mergeOrInsert(
                    record.id,
                    existingRecords: existing.countdowns,
                    isNewer: { record.modifiedAt > $0.modifiedAt },
                    apply: { record.apply(to: $0) },
                    make: record.makeModel
                )
            }
            for record in data.attachments {
                mergeOrInsert(
                    record.id,
                    existingRecords: existing.attachments,
                    isNewer: { record.modifiedAt > $0.modifiedAt },
                    apply: { record.apply(to: $0, preservingLocalPath: true) },
                    make: record.makeModel
                )
            }
            for record in data.repeatExceptions {
                mergeOrInsert(
                    record.id,
                    existingRecords: existing.repeatExceptions,
                    isNewer: { record.modifiedAt > $0.modifiedAt },
                    apply: { record.apply(to: $0) },
                    make: record.makeModel
                )
            }
            for record in data.stickies {
                mergeOrInsert(
                    record.id,
                    existingRecords: existing.stickies,
                    isNewer: { record.modifiedAt > $0.modifiedAt },
                    apply: { record.apply(to: $0) },
                    make: record.makeModel
                )
            }
            for record in data.matrixProfiles {
                mergeOrInsert(
                    record.id,
                    existingRecords: existing.matrixProfiles,
                    isNewer: { record.modifiedAt > $0.modifiedAt },
                    apply: { record.apply(to: $0) },
                    make: record.makeModel
                )
            }
            for record in data.matrixQuadrants {
                mergeOrInsert(
                    record.id,
                    existingRecords: existing.matrixQuadrants,
                    isNewer: { record.modifiedAt > $0.modifiedAt },
                    apply: { record.apply(to: $0) },
                    make: record.makeModel
                )
            }
            for record in data.activityItems {
                mergeOrInsert(
                    record.id,
                    existingRecords: existing.activities,
                    isNewer: neverNewer,
                    apply: { _ in },
                    make: record.makeModel
                )
            }

            // Test hook for the atomicity guarantee: a throw here happens after every
            // insert but before the single save, so the rollback path is exercised.
            try beforeCommit?()

            try context.save()
            return RestoreResult(
                importedRecords: imported,
                updatedRecords: updated,
                skippedRecords: skipped,
                deletedLocalRecords: deletedLocal,
                strategy: strategy,
                preRestoreSnapshotURL: preRestoreSnapshotURL,
                referenceWarnings: referenceWarnings
            )
        } catch {
            context.rollback()
            if let backupError = error as? BackupError {
                throw backupError
            }
            throw BackupError.restoreFailed(error.localizedDescription)
        }
    }

    /// Clears references that cannot be resolved in the backup (plus, for merge, the
    /// current library). Rows whose required parent is missing are dropped; optional
    /// references become `nil` so a task falls back to Inbox.
    private static func sanitizeReferences(
        _ data: inout BackupData,
        existing: ExistingRecords,
        includeExisting: Bool
    ) -> Int {
        var warnings = 0

        var projectIDs = Set(data.projects.map(\.id))
        var sectionIDs = Set(data.sections.map(\.id))
        var taskIDs = Set(data.tasks.map(\.id))
        var habitIDs = Set(data.habits.map(\.id))
        var profileIDs = Set(data.matrixProfiles.map(\.id))
        var seriesIDs = Set(data.tasks.compactMap(\.seriesID))

        if includeExisting {
            projectIDs.formUnion(existing.projects.keys)
            sectionIDs.formUnion(existing.sections.keys)
            taskIDs.formUnion(existing.tasks.keys)
            habitIDs.formUnion(existing.habits.keys)
            profileIDs.formUnion(existing.matrixProfiles.keys)
            seriesIDs.formUnion(existing.tasks.values.compactMap(\.seriesID))
        }

        for index in data.tasks.indices {
            if let projectID = data.tasks[index].projectID, !projectIDs.contains(projectID) {
                data.tasks[index].projectID = nil
                warnings += 1
            }
            if let sectionID = data.tasks[index].sectionID, !sectionIDs.contains(sectionID) {
                data.tasks[index].sectionID = nil
                warnings += 1
            }
            if let parentID = data.tasks[index].parentID, !taskIDs.contains(parentID) {
                data.tasks[index].parentID = nil
                warnings += 1
            }
        }
        for index in data.notes.indices {
            if let projectID = data.notes[index].projectID, !projectIDs.contains(projectID) {
                data.notes[index].projectID = nil
                warnings += 1
            }
        }
        for index in data.templates.indices {
            if let projectID = data.templates[index].projectID, !projectIDs.contains(projectID) {
                data.templates[index].projectID = nil
                warnings += 1
            }
        }
        for index in data.focusSessions.indices {
            if let taskID = data.focusSessions[index].taskID, !taskIDs.contains(taskID) {
                data.focusSessions[index].taskID = nil
                warnings += 1
            }
        }
        for index in data.activityItems.indices {
            if let taskID = data.activityItems[index].taskID, !taskIDs.contains(taskID) {
                data.activityItems[index].taskID = nil
                warnings += 1
            }
        }

        func drop<T>(_ items: inout [T], where predicate: (T) -> Bool) {
            let before = items.count
            items.removeAll(where: predicate)
            warnings += before - items.count
        }

        drop(&data.checklistItems) { !taskIDs.contains($0.taskID) }
        drop(&data.taskTags) { !taskIDs.contains($0.taskID) }
        drop(&data.attachments) { !taskIDs.contains($0.taskID) }
        drop(&data.habitCheckins) { !habitIDs.contains($0.habitID) }
        drop(&data.repeatExceptions) { !taskIDs.contains($0.taskID) || !seriesIDs.contains($0.seriesID) }
        drop(&data.matrixQuadrants) { !profileIDs.contains($0.profileID) }

        return warnings
    }

    // MARK: Private helpers

    private static func fetch<T: PersistentModel>(
        _ type: T.Type,
        in context: ModelContext
    ) throws -> [T] {
        try context.fetch(FetchDescriptor<T>())
    }

    private static func deleteAll(
        _ existing: ExistingRecords,
        in context: ModelContext
    ) throws -> Int {
        var deleted = 0
        for item in existing.tasks.values { context.delete(item); deleted += 1 }
        for item in existing.checklistItems.values { context.delete(item); deleted += 1 }
        for item in existing.sections.values { context.delete(item); deleted += 1 }
        for item in existing.projects.values { context.delete(item); deleted += 1 }
        for item in existing.groups.values { context.delete(item); deleted += 1 }
        for item in existing.tags.values { context.delete(item); deleted += 1 }
        for item in existing.filters.values { context.delete(item); deleted += 1 }
        for item in existing.notes.values { context.delete(item); deleted += 1 }
        for item in existing.templates.values { context.delete(item); deleted += 1 }
        for item in existing.habits.values { context.delete(item); deleted += 1 }
        for item in existing.habitCheckins.values { context.delete(item); deleted += 1 }
        for item in existing.focusSessions.values { context.delete(item); deleted += 1 }
        for item in existing.countdowns.values { context.delete(item); deleted += 1 }
        for item in existing.attachments.values { context.delete(item); deleted += 1 }
        for item in existing.repeatExceptions.values { context.delete(item); deleted += 1 }
        for item in existing.stickies.values { context.delete(item); deleted += 1 }
        for item in existing.matrixQuadrants.values { context.delete(item); deleted += 1 }
        for item in existing.matrixProfiles.values { context.delete(item); deleted += 1 }
        for item in existing.activities.values { context.delete(item); deleted += 1 }
        for item in existing.taskTagRows { context.delete(item); deleted += 1 }
        return deleted
    }

    /// Every row currently in the store, indexed by stable ID.
    private struct ExistingRecords {
        var tasks: [UUID: TaskItem] = [:]
        var checklistItems: [UUID: ChecklistItem] = [:]
        var projects: [UUID: ProjectItem] = [:]
        var groups: [UUID: ProjectGroup] = [:]
        var sections: [UUID: SectionItem] = [:]
        var tags: [UUID: TagItem] = [:]
        var filters: [UUID: FilterItem] = [:]
        var notes: [UUID: NoteItem] = [:]
        var templates: [UUID: TemplateItem] = [:]
        var habits: [UUID: HabitItem] = [:]
        var habitCheckins: [UUID: HabitCheckinItem] = [:]
        var focusSessions: [UUID: FocusSessionItem] = [:]
        var countdowns: [UUID: CountdownItem] = [:]
        var attachments: [UUID: AttachmentItem] = [:]
        var repeatExceptions: [UUID: RepeatException] = [:]
        var stickies: [UUID: StickyItem] = [:]
        var matrixProfiles: [UUID: MatrixProfile] = [:]
        var matrixQuadrants: [UUID: MatrixQuadrant] = [:]
        var activities: [UUID: ActivityItem] = [:]
        var taskTags: [UUID: TaskTag] = [:]
        var taskTagRows: [TaskTag] = []

        var recordCount: Int {
            tasks.count + checklistItems.count + projects.count + groups.count
                + sections.count + tags.count + filters.count + notes.count
                + templates.count + habits.count + habitCheckins.count
                + focusSessions.count + countdowns.count + attachments.count
                + repeatExceptions.count + stickies.count + matrixProfiles.count
                + matrixQuadrants.count + activities.count
        }

        init(context: ModelContext) throws {
            tasks = index(try context.fetch(FetchDescriptor<TaskItem>())) { $0.id }
            checklistItems = index(try context.fetch(FetchDescriptor<ChecklistItem>())) { $0.id }
            projects = index(try context.fetch(FetchDescriptor<ProjectItem>())) { $0.id }
            groups = index(try context.fetch(FetchDescriptor<ProjectGroup>())) { $0.id }
            sections = index(try context.fetch(FetchDescriptor<SectionItem>())) { $0.id }
            tags = index(try context.fetch(FetchDescriptor<TagItem>())) { $0.id }
            filters = index(try context.fetch(FetchDescriptor<FilterItem>())) { $0.id }
            notes = index(try context.fetch(FetchDescriptor<NoteItem>())) { $0.id }
            templates = index(try context.fetch(FetchDescriptor<TemplateItem>())) { $0.id }
            habits = index(try context.fetch(FetchDescriptor<HabitItem>())) { $0.id }
            habitCheckins = index(try context.fetch(FetchDescriptor<HabitCheckinItem>())) { $0.id }
            focusSessions = index(try context.fetch(FetchDescriptor<FocusSessionItem>())) { $0.id }
            countdowns = index(try context.fetch(FetchDescriptor<CountdownItem>())) { $0.id }
            attachments = index(try context.fetch(FetchDescriptor<AttachmentItem>())) { $0.id }
            repeatExceptions = index(try context.fetch(FetchDescriptor<RepeatException>())) { $0.id }
            stickies = index(try context.fetch(FetchDescriptor<StickyItem>())) { $0.id }
            matrixProfiles = index(try context.fetch(FetchDescriptor<MatrixProfile>())) { $0.id }
            matrixQuadrants = index(try context.fetch(FetchDescriptor<MatrixQuadrant>())) { $0.id }
            activities = index(try context.fetch(FetchDescriptor<ActivityItem>())) { $0.id }
            taskTagRows = try context.fetch(FetchDescriptor<TaskTag>())
            taskTags = index(taskTagRows) { $0.id }
        }

        private func index<T>(_ items: [T], id: (T) -> UUID) -> [UUID: T] {
            Dictionary(items.map { (id($0), $0) }, uniquingKeysWith: { first, _ in first })
        }
    }

    // MARK: Formatters

    private static let backupFileDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone.current
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    private static let snapshotTimestampFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone.current
        formatter.dateFormat = "yyyy-MM-dd-HHmmss"
        return formatter
    }()

    private static let iso8601Formatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()
}
