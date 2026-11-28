import Foundation
import SwiftData

@Model
final class TaskItem {
    @Attribute(.unique) var id: UUID
    var title: String
    var notes: String
    var createdAt: Date
    var modifiedAt: Date
    var completedAt: Date?
    var dueDate: Date?
    var startDate: Date?
    var isAllDay: Bool
    var priority: Int
    var sortOrder: Int
    var isPinned: Bool
    var projectID: UUID?
    var tags: [String]
    var recurrenceJSON: Data?
    var repeatFrom: Int
    var parentID: UUID?

    init(
        id: UUID = UUID(),
        title: String,
        notes: String = "",
        createdAt: Date = .now,
        modifiedAt: Date = .now,
        completedAt: Date? = nil,
        dueDate: Date? = nil,
        startDate: Date? = nil,
        isAllDay: Bool = false,
        priority: Int = 0,
        sortOrder: Int = 0,
        isPinned: Bool = false,
        projectID: UUID? = nil,
        tags: [String] = [],
        recurrence: RecurrenceRule? = nil,
        parentID: UUID? = nil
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
        self.recurrenceJSON = recurrence.flatMap { try? JSONEncoder().encode($0) }
        self.repeatFrom = recurrence?.repeatFrom.rawValue ?? 0
        self.parentID = parentID
    }

    var isCompleted: Bool { completedAt != nil }

    var recurrenceRule: RecurrenceRule? {
        get {
            recurrenceJSON.flatMap { try? JSONDecoder().decode(RecurrenceRule.self, from: $0) }
        }
        set {
            recurrenceJSON = newValue.flatMap { try? JSONEncoder().encode($0) }
            repeatFrom = newValue?.repeatFrom.rawValue ?? 0
        }
    }

    var snapshot: TaskSnapshot {
        TaskSnapshot(
            id: id,
            title: title,
            notes: notes,
            dueDate: dueDate,
            startDate: startDate,
            isAllDay: isAllDay,
            priority: priority,
            isCompleted: isCompleted,
            completedAt: completedAt,
            createdAt: createdAt,
            modifiedAt: modifiedAt,
            projectID: projectID,
            tags: tags,
            sortOrder: sortOrder,
            isPinned: isPinned,
            recurrence: recurrenceRule
        )
    }
}
