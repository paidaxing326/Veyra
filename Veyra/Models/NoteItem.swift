import Foundation
import SwiftData

/// A long-form note attached to a list (`ZTTTASK` with `kind = NOTE`).
///
/// Notes share the task pipeline (capture, organise, search) but render as an
/// editor rather than a checkbox row.
@Model
final class NoteItem {
    @Attribute(.unique) var id: UUID
    var title: String
    var body: String
    var projectID: UUID?
    var tags: [String]
    var isPinned: Bool
    var sortOrder: Int
    var createdAt: Date
    var modifiedAt: Date
    var deletedAt: Date?

    init(
        id: UUID = UUID(),
        title: String,
        body: String = "",
        projectID: UUID? = nil,
        tags: [String] = [],
        isPinned: Bool = false,
        sortOrder: Int = 0,
        createdAt: Date = .now,
        modifiedAt: Date = .now,
        deletedAt: Date? = nil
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

    var isTrashed: Bool { deletedAt != nil }
}
