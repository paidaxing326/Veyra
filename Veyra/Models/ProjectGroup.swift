import Foundation
import SwiftData

/// A folder that groups lists in the sidebar (`ZTTPROJECTGROUP`).
///
/// A folder is purely an organizational container: tasks belong to `ProjectItem`,
/// never directly to a folder.
@Model
final class ProjectGroup {
    @Attribute(.unique) var id: UUID
    var name: String
    var sortOrder: Int
    var isCollapsed: Bool
    var createdAt: Date
    var modifiedAt: Date
    var deletedAt: Date?

    init(
        id: UUID = UUID(),
        name: String,
        sortOrder: Int = 0,
        isCollapsed: Bool = false,
        createdAt: Date = .now,
        modifiedAt: Date = .now,
        deletedAt: Date? = nil
    ) {
        self.id = id
        self.name = name
        self.sortOrder = sortOrder
        self.isCollapsed = isCollapsed
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
        self.deletedAt = deletedAt
    }

    var isTrashed: Bool { deletedAt != nil }
}
