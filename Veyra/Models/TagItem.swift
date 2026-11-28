import Foundation
import SwiftData

/// A value-type copy of a tag, used to make tag deletion undoable.
public struct TagSnapshot: Equatable, Sendable {
    public let id: UUID
    public let name: String
    public let colorHex: String
    public let createdAt: Date

    public init(id: UUID, name: String, colorHex: String, createdAt: Date) {
        self.id = id
        self.name = name
        self.colorHex = colorHex
        self.createdAt = createdAt
    }
}

@Model
final class TagItem {
    @Attribute(.unique) var id: UUID
    var name: String
    var colorHex: String
    var createdAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        colorHex: String = "#0A84FF",
        createdAt: Date = .now
    ) {
        self.id = id
        self.name = name
        self.colorHex = colorHex
        self.createdAt = createdAt
    }

    var snapshot: TagSnapshot {
        TagSnapshot(id: id, name: name, colorHex: colorHex, createdAt: createdAt)
    }

    convenience init(snapshot: TagSnapshot) {
        self.init(
            id: snapshot.id,
            name: snapshot.name,
            colorHex: snapshot.colorHex,
            createdAt: snapshot.createdAt
        )
    }
}
