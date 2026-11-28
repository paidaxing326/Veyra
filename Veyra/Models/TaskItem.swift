import Foundation
import SwiftData

@Model
final class TaskItem {
    @Attribute(.unique) var id: UUID
    var title: String
    var notes: String
    var createdAt: Date
    var modifiedAt: Date
    var completedAt: Date?
    var dueDate: Date?
    var startDate: Date?
    var isAllDay: Bool
    var priority: Int
    var sortOrder: Int
    var isPinned: Bool
    var projectID: UUID?
    var tags: [String]
    var recurrenceJSON: Data?
    var repeatFrom: Int
    var parentID: UUID?
    /// Minutes before the due date when the *primary* local reminder should fire.
    /// `nil` = no reminder. Kept as the first entry of `reminderOffsets` for M1.2
    /// compatibility; new code should use `reminderOffsets`.
    var reminderMinutesBefore: Int?
    /// Identifier shared by every instance of a repeating series.
    var seriesID: UUID?
    /// Zero-based position of this task inside its repeating series.
    var occurrenceIndex: Int = 0

    // MARK: - Schema v2 additions (all additive, all defaulted for lightweight migration)

    /// When the task was moved to "Won't Do". Kept separate from `completedAt` so the
    /// two terminal states cannot be confused.
    var wontDoAt: Date?
    /// Non-nil while the task lives in the Trash. Excluded from every normal list.
    var deletedAt: Date?
    /// End of a time range (a task with `startDate` + `endDate` spans a duration).
    var endDate: Date?
    /// owning list section / kanban column.
    var sectionID: UUID?
    /// Raw storage for `kind` (`TaskKind`).
    var kindRaw: String = TaskKind.text.rawValue
    /// Minutes before the due date for every reminder of this task (sorted, unique).
    var reminderOffsets: [Int] = []

    init(
        id: UUID = UUID(),
        title: String,
        notes: String = "",
        createdAt: Date = .now,
        modifiedAt: Date = .now,
        completedAt: Date? = nil,
        dueDate: Date? = nil,
        startDate: Date? = nil,
        isAllDay: Bool = false,
        priority: Int = 0,
        sortOrder: Int = 0,
        isPinned: Bool = false,
        projectID: UUID? = nil,
        tags: [String] = [],
        recurrence: RecurrenceRule? = nil,
        parentID: UUID? = nil,
        reminderMinutesBefore: Int? = nil,
        seriesID: UUID? = nil,
        occurrenceIndex: Int = 0,
        wontDoAt: Date? = nil,
        deletedAt: Date? = nil,
        endDate: Date? = nil,
        sectionID: UUID? = nil,
        kind: TaskKind = .text,
        reminderOffsets: [Int] = []
    ) {
        self.id = id
        self.title = title
        self.notes = notes
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
        self.completedAt = completedAt
        self.dueDate = dueDate
        self.startDate = startDate
        self.isAllDay = isAllDay
        self.priority = priority
        self.sortOrder = sortOrder
        self.isPinned = isPinned
        self.projectID = projectID
        self.tags = tags
        self.recurrenceJSON = recurrence.flatMap { try? JSONEncoder().encode($0) }
        self.repeatFrom = recurrence?.repeatFrom.rawValue ?? 0
        self.parentID = parentID
        self.reminderMinutesBefore = reminderMinutesBefore
        self.seriesID = seriesID
        self.occurrenceIndex = occurrenceIndex
        self.wontDoAt = wontDoAt
        self.deletedAt = deletedAt
        self.endDate = endDate
        self.sectionID = sectionID
        self.kindRaw = kind.rawValue
        // Keep the two reminder representations consistent from the very first write.
        self.reminderOffsets = reminderOffsets.isEmpty
            ? (reminderMinutesBefore.map { [$0] } ?? [])
            : Array(Set(reminderOffsets)).sorted()
    }

    /// Rebuilds a task from a snapshot. Used by undo/redo to resurrect hard-deleted rows
    /// with their original identifier.
    convenience init(snapshot: TaskSnapshot) {
        self.init(
            id: snapshot.id,
            title: snapshot.title,
            notes: snapshot.notes,
            createdAt: snapshot.createdAt,
            modifiedAt: snapshot.modifiedAt,
            completedAt: snapshot.completedAt,
            dueDate: snapshot.dueDate,
            startDate: snapshot.startDate,
            isAllDay: snapshot.isAllDay,
            priority: snapshot.priority,
            sortOrder: snapshot.sortOrder,
            isPinned: snapshot.isPinned,
            projectID: snapshot.projectID,
            tags: snapshot.tags,
            recurrence: snapshot.recurrence,
            parentID: snapshot.parentID,
            reminderMinutesBefore: snapshot.reminderMinutesBefore,
            seriesID: snapshot.seriesID,
            occurrenceIndex: snapshot.occurrenceIndex,
            wontDoAt: snapshot.wontDoAt,
            deletedAt: snapshot.deletedAt,
            endDate: snapshot.endDate,
            sectionID: snapshot.sectionID,
            kind: snapshot.kind,
            reminderOffsets: snapshot.reminderOffsets
        )
    }

    // MARK: - Derived state

    var isCompleted: Bool { completedAt != nil }

    var isTrashed: Bool { deletedAt != nil }

    /// Raw value stored on disk; `status` is the typed view.
    var statusRaw: Int { status.rawValue }

    /// The task's terminal state, derived from `completedAt` / `wontDoAt` so it can
    /// never drift out of sync with the columns M1.2 already wrote.
    var status: TaskStatus {
        get {
            if completedAt != nil { return .completed }
            if wontDoAt != nil { return .wontDo }
            return .normal
        }
        set {
            switch newValue {
            case .completed:
                wontDoAt = nil
                if completedAt == nil { completedAt = .now }
            case .wontDo:
                completedAt = nil
                if wontDoAt == nil { wontDoAt = .now }
            case .normal:
                completedAt = nil
                wontDoAt = nil
            }
        }
    }

    var kind: TaskKind {
        get { TaskKind(rawValue: kindRaw) ?? .text }
        set { kindRaw = newValue.rawValue }
    }

    /// The reminder offsets that should actually be scheduled. Falls back to the legacy
    /// single-offset column so M1.2 records keep firing.
    var effectiveReminderOffsets: [Int] {
        if !reminderOffsets.isEmpty { return reminderOffsets }
        if let minutes = reminderMinutesBefore { return [minutes] }
        return []
    }

    var recurrenceRule: RecurrenceRule? {
        get {
            recurrenceJSON.flatMap { try? JSONDecoder().decode(RecurrenceRule.self, from: $0) }
        }
        set {
            recurrenceJSON = newValue.flatMap { try? JSONEncoder().encode($0) }
            repeatFrom = newValue?.repeatFrom.rawValue ?? 0
        }
    }

    var snapshot: TaskSnapshot {
        TaskSnapshot(
            id: id,
            title: title,
            notes: notes,
            dueDate: dueDate,
            startDate: startDate,
            isAllDay: isAllDay,
            priority: priority,
            isCompleted: isCompleted,
            completedAt: completedAt,
            createdAt: createdAt,
            modifiedAt: modifiedAt,
            projectID: projectID,
            tags: tags,
            sortOrder: sortOrder,
            isPinned: isPinned,
            recurrence: recurrenceRule,
            reminderMinutesBefore: reminderMinutesBefore,
            seriesID: seriesID,
            occurrenceIndex: occurrenceIndex,
            parentID: parentID,
            wontDoAt: wontDoAt,
            deletedAt: deletedAt,
            endDate: endDate,
            sectionID: sectionID,
            kind: kind,
            reminderOffsets: reminderOffsets
        )
    }

    /// Overwrites every persisted field from a snapshot. Used by undo/redo.
    func apply(_ snapshot: TaskSnapshot) {
        title = snapshot.title
        notes = snapshot.notes
        createdAt = snapshot.createdAt
        modifiedAt = snapshot.modifiedAt
        completedAt = snapshot.completedAt
        dueDate = snapshot.dueDate
        startDate = snapshot.startDate
        isAllDay = snapshot.isAllDay
        priority = snapshot.priority
        sortOrder = snapshot.sortOrder
        isPinned = snapshot.isPinned
        projectID = snapshot.projectID
        tags = snapshot.tags
        recurrenceRule = snapshot.recurrence
        reminderMinutesBefore = snapshot.reminderMinutesBefore
        seriesID = snapshot.seriesID
        occurrenceIndex = snapshot.occurrenceIndex
        parentID = snapshot.parentID
        wontDoAt = snapshot.wontDoAt
        deletedAt = snapshot.deletedAt
        endDate = snapshot.endDate
        sectionID = snapshot.sectionID
        kind = snapshot.kind
        reminderOffsets = snapshot.reminderOffsets
    }
}
