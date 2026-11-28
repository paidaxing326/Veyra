import Foundation

/// A value-type projection of a task used by domain logic and tests.
public struct TaskSnapshot: Identifiable, Equatable, Sendable {
    public let id: UUID
    public var title: String
    public var notes: String
    public var dueDate: Date?
    public var startDate: Date?
    public var isAllDay: Bool
    public var priority: Int
    public var isCompleted: Bool
    public var completedAt: Date?
    public var createdAt: Date
    public var modifiedAt: Date
    public var projectID: UUID?
    public var tags: [String]
    public var sortOrder: Int
    public var isPinned: Bool
    public var recurrence: RecurrenceRule?
    public var reminderMinutesBefore: Int?
    public var seriesID: UUID?
    public var occurrenceIndex: Int
    public var parentID: UUID?

    // Schema v2
    public var wontDoAt: Date?
    public var deletedAt: Date?
    public var endDate: Date?
    public var sectionID: UUID?
    public var kind: TaskKind
    public var reminderOffsets: [Int]

    public init(
        id: UUID = UUID(),
        title: String,
        notes: String = "",
        dueDate: Date? = nil,
        startDate: Date? = nil,
        isAllDay: Bool = false,
        priority: Int = 0,
        isCompleted: Bool = false,
        completedAt: Date? = nil,
        createdAt: Date = .now,
        modifiedAt: Date = .now,
        projectID: UUID? = nil,
        tags: [String] = [],
        sortOrder: Int = 0,
        isPinned: Bool = false,
        recurrence: RecurrenceRule? = nil,
        reminderMinutesBefore: Int? = nil,
        seriesID: UUID? = nil,
        occurrenceIndex: Int = 0,
        parentID: UUID? = nil,
        wontDoAt: Date? = nil,
        deletedAt: Date? = nil,
        endDate: Date? = nil,
        sectionID: UUID? = nil,
        kind: TaskKind = .text,
        reminderOffsets: [Int] = []
    ) {
        self.id = id
        self.title = title
        self.notes = notes
        self.dueDate = dueDate
        self.startDate = startDate
        self.isAllDay = isAllDay
        self.priority = priority
        self.isCompleted = isCompleted
        self.completedAt = completedAt
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
        self.projectID = projectID
        self.tags = tags
        self.sortOrder = sortOrder
        self.isPinned = isPinned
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

    /// Mirrors `TaskItem.status`: `completedAt` wins over `wontDoAt`.
    public var status: TaskStatus {
        if completedAt != nil { return .completed }
        if wontDoAt != nil { return .wontDo }
        return .normal
    }

    /// `true` while the task sits in the Trash.
    public var isTrashed: Bool { deletedAt != nil }

    public var isRecurring: Bool { recurrence != nil }

    /// Content equality that ignores `modifiedAt`.
    ///
    /// Every write bumps `modifiedAt`, so it must never be the only reason a change is
    /// treated as user-visible — otherwise saving a task would flood the undo stack.
    public func hasSameContent(as other: TaskSnapshot) -> Bool {
        var lhs = self
        lhs.modifiedAt = other.modifiedAt
        return lhs == other
    }

    /// Offsets that should be scheduled, falling back to the legacy single-offset field.
    public var effectiveReminderOffsets: [Int] {
        if !reminderOffsets.isEmpty { return reminderOffsets }
        if let minutes = reminderMinutesBefore { return [minutes] }
        return []
    }
}
