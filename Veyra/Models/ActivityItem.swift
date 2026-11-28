import Foundation
import SwiftData

/// What kind of change an activity record describes.
public enum ActivityKind: String, Codable, CaseIterable, Sendable, Equatable {
    case created
    case updated
    case completed
    case reopened
    case deleted
    case restored
    case moved
    case wontDo
}

/// A field-level audit entry ("due date: 3 Jan → 5 Jan").
///
/// Activity records are write-once and capped per task so they never grow unbounded.
@Model
final class ActivityItem {
    @Attribute(.unique) var id: UUID
    var taskID: UUID?
    var kindRaw: String
    /// The field that changed, for `updated` entries. Empty for lifecycle events.
    var field: String
    var oldValue: String?
    var newValue: String?
    var createdAt: Date

    init(
        id: UUID = UUID(),
        taskID: UUID?,
        kind: ActivityKind,
        field: String = "",
        oldValue: String? = nil,
        newValue: String? = nil,
        createdAt: Date = .now
    ) {
        self.id = id
        self.taskID = taskID
        self.kindRaw = kind.rawValue
        self.field = field
        self.oldValue = oldValue
        self.newValue = newValue
        self.createdAt = createdAt
    }

    var kind: ActivityKind {
        get { ActivityKind(rawValue: kindRaw) ?? .updated }
        set { kindRaw = newValue.rawValue }
    }
}
