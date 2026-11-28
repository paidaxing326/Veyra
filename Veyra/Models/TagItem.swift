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

/// The many-to-many link between a task and a tag.
///
/// `TaskItem.tags` remains the authoritative, user-visible list: it is what the UI
/// renders and what export writes. The join table is the queryable index that turns
/// "every task with tag X" into an indexed fetch instead of a scan, and it is what
/// keeps tag deletion consistent across every task that referenced it.
///
/// SwiftData on macOS 14 has no composite-`#Unique` macro, so the
/// `(taskID, tagName)` pair is enforced by `AppModel`'s sync layer rather than by the
/// store. `id` is unique so a row can be addressed individually.
@Model
final class TaskTag {
    @Attribute(.unique) var id: UUID
    var taskID: UUID
    /// Stored exactly as it appears on the task, so `task.tags` keeps the user's
    /// spelling (the `TagItem` index is the one that lowercases).
    var tagName: String
    var createdAt: Date

    init(
        id: UUID = UUID(),
        taskID: UUID,
        tagName: String,
        createdAt: Date = .now
    ) {
        self.id = id
        self.taskID = taskID
        self.tagName = tagName
        self.createdAt = createdAt
    }
}
