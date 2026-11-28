import Foundation
import SwiftData

/// Why a repeating occurrence deviates from its series rule.
public enum RepeatExceptionKind: String, Codable, CaseIterable, Sendable, Equatable {
    /// The occurrence is skipped entirely (RRULE EXDATE).
    case exdate
    /// The occurrence was edited in place: it keeps its series but carries overrides.
    case override
    /// The series is split at this occurrence; later occurrences follow a new rule.
    case split
}

/// A materialized exception to a repeating series (`ZTTREPEATINSTANCE` analogue).
///
/// This is the data behind "only this occurrence" / "this and following" edits and
/// "skip". Without it, editing one occurrence of a repeating task would silently
/// rewrite the whole series.
@Model
final class RepeatException {
    @Attribute(.unique) var id: UUID
    var seriesID: UUID
    var taskID: UUID
    /// The occurrence this exception replaces, as originally generated.
    var originalDate: Date
    var kindRaw: String
    /// The replacement date for `override` / `split`.
    var newDate: Date?
    var createdAt: Date
    var modifiedAt: Date

    init(
        id: UUID = UUID(),
        seriesID: UUID,
        taskID: UUID,
        originalDate: Date,
        kind: RepeatExceptionKind,
        newDate: Date? = nil,
        createdAt: Date = .now,
        modifiedAt: Date = .now
    ) {
        self.id = id
        self.seriesID = seriesID
        self.taskID = taskID
        self.originalDate = originalDate
        self.kindRaw = kind.rawValue
        self.newDate = newDate
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
    }

    var kind: RepeatExceptionKind {
        get { RepeatExceptionKind(rawValue: kindRaw) ?? .override }
        set { kindRaw = newValue.rawValue }
    }

    /// The SwiftData-free value the recurrence engine works with.
    var exception: RecurrenceException {
        RecurrenceException(kind: kind, originalDate: originalDate, newDate: newDate)
    }

    convenience init(
        seriesID: UUID,
        taskID: UUID,
        exception: RecurrenceException,
        createdAt: Date = .now
    ) {
        self.init(
            seriesID: seriesID,
            taskID: taskID,
            originalDate: exception.originalDate,
            kind: exception.kind,
            newDate: exception.newDate,
            createdAt: createdAt
        )
    }
}
