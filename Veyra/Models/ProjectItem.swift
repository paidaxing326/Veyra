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

    public init(
        id: UUID,
        name: String,
        colorHex: String,
        sortOrder: Int,
        createdAt: Date,
        isArchived: Bool
    ) {
        self.id = id
        self.name = name
        self.colorHex = colorHex
        self.sortOrder = sortOrder
        self.createdAt = createdAt
        self.isArchived = isArchived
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

    init(
        id: UUID = UUID(),
        name: String,
        colorHex: String = "#0A84FF",
        sortOrder: Int = 0,
        createdAt: Date = .now,
        isArchived: Bool = false
    ) {
        self.id = id
        self.name = name
        self.colorHex = colorHex
        self.sortOrder = sortOrder
        self.createdAt = createdAt
        self.isArchived = isArchived
    }

    var snapshot: ProjectSnapshot {
        ProjectSnapshot(
            id: id,
            name: name,
            colorHex: colorHex,
            sortOrder: sortOrder,
            createdAt: createdAt,
            isArchived: isArchived
        )
    }

    convenience init(snapshot: ProjectSnapshot) {
        self.init(
            id: snapshot.id,
            name: snapshot.name,
            colorHex: snapshot.colorHex,
            sortOrder: snapshot.sortOrder,
            createdAt: snapshot.createdAt,
            isArchived: snapshot.isArchived
        )
    }
}
