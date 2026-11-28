import Foundation
import SwiftData

/// A value-type copy of a list, used to make list deletion undoable.
public struct ProjectSnapshot: Equatable, Sendable {
    public let id: UUID
    public let name: String
    public let colorHex: String
    public let sortOrder: Int
    public let createdAt: Date
    public let isArchived: Bool
    /// The folder the list sits in, or `nil` when it is a top-level list.
    public let groupID: UUID?

    public init(
        id: UUID,
        name: String,
        colorHex: String,
        sortOrder: Int,
        createdAt: Date,
        isArchived: Bool,
        groupID: UUID? = nil
    ) {
        self.id = id
        self.name = name
        self.colorHex = colorHex
        self.sortOrder = sortOrder
        self.createdAt = createdAt
        self.isArchived = isArchived
        self.groupID = groupID
    }
}

@Model
final class ProjectItem {
    @Attribute(.unique) var id: UUID
    var name: String
    var colorHex: String
    var sortOrder: Int
    var createdAt: Date
    var isArchived: Bool
    /// The folder (`ProjectGroup`) this list belongs to. `nil` = top level.
    ///
    /// Optional so a store created before folders existed migrates without a rewrite;
    /// every existing list simply lands at the top level.
    var groupID: UUID?

    init(
        id: UUID = UUID(),
        name: String,
        colorHex: String = "#0A84FF",
        sortOrder: Int = 0,
        createdAt: Date = .now,
        isArchived: Bool = false,
        groupID: UUID? = nil
    ) {
        self.id = id
        self.name = name
        self.colorHex = colorHex
        self.sortOrder = sortOrder
        self.createdAt = createdAt
        self.isArchived = isArchived
        self.groupID = groupID
    }

    var snapshot: ProjectSnapshot {
        ProjectSnapshot(
            id: id,
            name: name,
            colorHex: colorHex,
            sortOrder: sortOrder,
            createdAt: createdAt,
            isArchived: isArchived,
            groupID: groupID
        )
    }

    convenience init(snapshot: ProjectSnapshot) {
        self.init(
            id: snapshot.id,
            name: snapshot.name,
            colorHex: snapshot.colorHex,
            sortOrder: snapshot.sortOrder,
            createdAt: snapshot.createdAt,
            isArchived: snapshot.isArchived,
            groupID: snapshot.groupID
        )
    }
}
