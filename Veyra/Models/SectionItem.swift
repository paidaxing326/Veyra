import Foundation
import SwiftData

/// Whether a `SectionItem` behaves as a list section or a kanban column.
public enum SectionKind: String, Codable, CaseIterable, Sendable, Equatable {
    case listSection
    case kanbanColumn

    var title: String {
        switch self {
        case .listSection: "Section"
        case .kanbanColumn: "Column"
        }
    }
}

/// A section inside a list, or a column on a kanban board (`ZTTCOLUMN`).
///
/// TickTick uses one entity for both; Veyra keeps the same shape so a list can be
/// switched to kanban without moving data.
@Model
final class SectionItem {
    @Attribute(.unique) var id: UUID
    var name: String
    var projectID: UUID
    var kindRaw: String
    var sortOrder: Int
    var isCollapsed: Bool
    var createdAt: Date
    var modifiedAt: Date
    var deletedAt: Date?

    init(
        id: UUID = UUID(),
        name: String,
        projectID: UUID,
        kind: SectionKind = .listSection,
        sortOrder: Int = 0,
        isCollapsed: Bool = false,
        createdAt: Date = .now,
        modifiedAt: Date = .now,
        deletedAt: Date? = nil
    ) {
        self.id = id
        self.name = name
        self.projectID = projectID
        self.kindRaw = kind.rawValue
        self.sortOrder = sortOrder
        self.isCollapsed = isCollapsed
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
        self.deletedAt = deletedAt
    }

    var kind: SectionKind {
        get { SectionKind(rawValue: kindRaw) ?? .listSection }
        set { kindRaw = newValue.rawValue }
    }

    var isTrashed: Bool { deletedAt != nil }
}
