import Foundation

public enum TaskFilter: Equatable, Sendable {
    case inbox
    case today
    case upcoming(Int)
    case all
    case completed
    case project(UUID)
    case tag(String)
    case priority(Int)
    case search(String)
    /// A saved smart list. The rule itself lives in the store, so only `AppModel`
    /// can evaluate this case (see `AppModel.filteredTasks`).
    case savedFilter(UUID)

    public var title: String {
        switch self {
        case .inbox: "Inbox"
        case .today: "Today"
        case .upcoming(let days): "Next \(days) Days"
        case .all: "All Tasks"
        case .completed: "Completed"
        case .project: "Project"
        case .tag(let tag): "#\(tag)"
        case .priority(let priority): priorityTitle(priority)
        case .search(let query): "Search: \(query)"
        case .savedFilter: "Smart List"
        }
    }

    private func priorityTitle(_ priority: Int) -> String {
        switch priority {
        case 3: "High Priority"
        case 2: "Medium Priority"
        case 1: "Low Priority"
        default: "No Priority"
        }
    }
}

public enum TaskFilterEngine {
    /// Returns whether `task` belongs to `filter`.
    ///
    /// Completed tasks are excluded by default. Pass `includeCompleted: true` to keep
    /// them (used by the "Show Completed" toggle and by the Completed smart list).
    public static func matches(
        _ task: TaskSnapshot,
        filter: TaskFilter,
        now: Date = .now,
        calendar: Calendar = .current,
        includeCompleted: Bool = false
    ) -> Bool {
        // Trashed tasks are invisible everywhere except the Trash itself, which has
        // a dedicated accessor on `AppModel` rather than a `TaskFilter` case.
        if task.isTrashed { return false }

        if filter == .completed {
            // The Completed view is the archive of every terminal state.
            return task.isCompleted || task.status == .wontDo
        }
        if task.isCompleted && !includeCompleted { return false }
        // "Won't Do" is a terminal state: it only shows up in the Completed view.
        if task.status == .wontDo && !includeCompleted { return false }

        switch filter {
        case .inbox:
            return task.projectID == nil
        case .today:
            let endOfToday = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now
            if let due = task.dueDate, due < endOfToday { return true }
            if let start = task.startDate, start < endOfToday { return true }
            return false
        case .upcoming(let days):
            guard let start = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)),
                  let end = calendar.date(byAdding: .day, value: days, to: start) else { return false }
            if let due = task.dueDate, due >= start && due < end { return true }
            if let startDate = task.startDate, startDate >= start && startDate < end { return true }
            return false
        case .all:
            return true
        case .completed:
            return task.isCompleted
        case .project(let id):
            return task.projectID == id
        case .tag(let tag):
            return task.tags.contains { $0.caseInsensitiveCompare(tag) == .orderedSame }
        case .priority(let priority):
            return task.priority == priority
        case .search(let query):
            let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return true }
            return task.title.localizedCaseInsensitiveContains(trimmed)
                || task.notes.localizedCaseInsensitiveContains(trimmed)
                || task.tags.contains { $0.localizedCaseInsensitiveContains(trimmed) }
        case .savedFilter:
            // A saved filter's rule lives in `FilterItem`, not in this enum, so the
            // pure matcher has nothing to evaluate. `AppModel.filteredTasks` resolves
            // the id against the store before matching; calling this case directly
            // matches nothing rather than guessing.
            return false
        }
    }
}
