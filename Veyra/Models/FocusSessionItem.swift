import Foundation
import SwiftData

/// What a focus session was used for.
public enum FocusSessionType: String, Codable, CaseIterable, Sendable, Equatable {
    case focus
    case shortBreak
    case longBreak
}

/// One recorded focus session (pomodoro / stopwatch).
@Model
final class FocusSessionItem {
    @Attribute(.unique) var id: UUID
    var taskID: UUID?
    var startedAt: Date
    var endedAt: Date?
    /// Effective focus time in seconds, excluding pauses.
    var duration: TimeInterval
    var pausedDuration: TimeInterval
    var typeRaw: String
    var note: String
    var createdAt: Date
    var modifiedAt: Date
    var deletedAt: Date?

    init(
        id: UUID = UUID(),
        taskID: UUID? = nil,
        startedAt: Date,
        endedAt: Date? = nil,
        duration: TimeInterval = 0,
        pausedDuration: TimeInterval = 0,
        type: FocusSessionType = .focus,
        note: String = "",
        createdAt: Date = .now,
        modifiedAt: Date = .now,
        deletedAt: Date? = nil
    ) {
        self.id = id
        self.taskID = taskID
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.duration = duration
        self.pausedDuration = pausedDuration
        self.typeRaw = type.rawValue
        self.note = note
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
        self.deletedAt = deletedAt
    }

    var type: FocusSessionType {
        get { FocusSessionType(rawValue: typeRaw) ?? .focus }
        set { typeRaw = newValue.rawValue }
    }

    var isRunning: Bool { endedAt == nil }

    var isTrashed: Bool { deletedAt != nil }
}
