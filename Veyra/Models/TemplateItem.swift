import Foundation
import SwiftData

/// A reusable task blueprint.
///
/// Creating a task from a template copies the title, notes, checklist, tags and
/// priority. Attachments are intentionally not copied (they are per-task files).
@Model
final class TemplateItem {
    @Attribute(.unique) var id: UUID
    var name: String
    var taskTitle: String
    var taskNotes: String
    /// JSON array of checklist item titles, in order.
    var checklistJSON: Data?
    var tags: [String]
    var priority: Int
    var projectID: UUID?
    /// Days from "today" to set as the due date when the template is applied.
    /// `nil` leaves the created task without a due date.
    var dueOffsetDays: Int?
    var createdAt: Date
    var modifiedAt: Date
    var deletedAt: Date?

    init(
        id: UUID = UUID(),
        name: String,
        taskTitle: String,
        taskNotes: String = "",
        checklist: [String] = [],
        tags: [String] = [],
        priority: Int = 0,
        projectID: UUID? = nil,
        dueOffsetDays: Int? = nil,
        createdAt: Date = .now,
        modifiedAt: Date = .now,
        deletedAt: Date? = nil
    ) {
        self.id = id
        self.name = name
        self.taskTitle = taskTitle
        self.taskNotes = taskNotes
        self.checklistJSON = checklist.isEmpty
            ? nil
            : try? JSONEncoder().encode(checklist)
        self.tags = tags
        self.priority = priority
        self.projectID = projectID
        self.dueOffsetDays = dueOffsetDays
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
        self.deletedAt = deletedAt
    }

    var checklist: [String] {
        get {
            guard let data = checklistJSON else { return [] }
            return (try? JSONDecoder().decode([String].self, from: data)) ?? []
        }
        set {
            checklistJSON = newValue.isEmpty ? nil : try? JSONEncoder().encode(newValue)
        }
    }

    var isTrashed: Bool { deletedAt != nil }
}
