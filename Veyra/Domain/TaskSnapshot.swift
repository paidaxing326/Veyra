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
        occurrenceIndex: Int = 0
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
    }
}
