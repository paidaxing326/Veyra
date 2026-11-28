import Foundation

/// TickTick-compatible task status values (`ZTTTASK.ZSTATUS`).
///
/// `normal` and `completed` map onto the existing `completedAt` column so M1.2 data
/// migrates without a rewrite. `wontDo` is a *separate terminal state*: it is excluded
/// from normal lists but remains visible in the Completed view and in reports.
public enum TaskStatus: Int, Codable, CaseIterable, Sendable, Equatable {
    /// The user explicitly gave up on this task ("Won't Do").
    case wontDo = -1
    /// Open / in progress.
    case normal = 0
    /// Finished.
    case completed = 2

    /// Terminal states never appear in day-to-day task lists.
    public var isTerminal: Bool { self != .normal }

    public var title: String {
        switch self {
        case .wontDo: "Won't Do"
        case .normal: "Normal"
        case .completed: "Completed"
        }
    }
}

/// The editorial shape of a task (`ZTTTASK.ZKIND`).
///
/// A `note` task is a long-form document, a `checklist` task is a lightweight
/// to-do list, and `text` is the default single-line task.
public enum TaskKind: String, Codable, CaseIterable, Sendable, Equatable {
    case text
    case note
    case checklist

    public var title: String {
        switch self {
        case .text: "Task"
        case .note: "Note"
        case .checklist: "Checklist"
        }
    }
}
