import Foundation

public enum TaskSortOption: String, CaseIterable, Codable, Sendable {
    case dueDate
    case priority
    case title
    /// TickTick sorts by the first tag name; untagged tasks go last.
    case tag
    case created
    case modified
    case sortOrder

    public var title: String {
        switch self {
        case .dueDate: "Due Date"
        case .priority: "Priority"
        case .title: "Title"
        case .tag: "Tag"
        case .created: "Created"
        case .modified: "Modified"
        case .sortOrder: "Manual"
        }
    }
}

public enum TaskSortDirection: String, Codable, Sendable {
    case ascending
    case descending
}

public struct TaskSort: Equatable, Sendable {
    public var option: TaskSortOption
    public var direction: TaskSortDirection

    public init(option: TaskSortOption = .dueDate, direction: TaskSortDirection = .ascending) {
        self.option = option
        self.direction = direction
    }

    /// Strict weak ordering: returns `true` only when `lhs` must come before `rhs`.
    ///
    /// Pinned and incomplete buckets are absolute (they never flip with direction).
    /// Equal primary keys fall back to `createdAt`; if that is equal too, the tasks
    /// are equivalent and both `compare(a, b)` and `compare(b, a)` return `false`.
    public func compare(_ lhs: TaskSnapshot, _ rhs: TaskSnapshot) -> Bool {
        if lhs.isPinned != rhs.isPinned { return lhs.isPinned }
        if lhs.isCompleted != rhs.isCompleted { return !lhs.isCompleted }

        switch option {
        case .dueDate:
            switch (lhs.dueDate, rhs.dueDate) {
            case (nil, nil):
                return tieBreak(lhs, rhs)
            case (nil, _?):
                // "No due date" is a bucket, not a sortable value: it stays last
                // regardless of the sort direction.
                return false
            case (_?, nil):
                return true
            case let (l?, r?):
                if l != r { return direction == .ascending ? l < r : l > r }
                return tieBreak(lhs, rhs)
            }

        case .priority:
            if lhs.priority != rhs.priority {
                let highFirst = lhs.priority > rhs.priority
                return direction == .ascending ? highFirst : !highFirst
            }
            return tieBreak(lhs, rhs)

        case .title:
            let comparison = lhs.title.localizedStandardCompare(rhs.title)
            if comparison != .orderedSame {
                let ascending = comparison == .orderedAscending
                return direction == .ascending ? ascending : !ascending
            }
            // Equal titles are equivalent; a title sort must not reorder by date.
            return false

        case .tag:
            let l = lhs.tags.first ?? ""
            let r = rhs.tags.first ?? ""
            if l.isEmpty != r.isEmpty { return !l.isEmpty }
            let comparison = l.localizedStandardCompare(r)
            if comparison != .orderedSame {
                let ascending = comparison == .orderedAscending
                return direction == .ascending ? ascending : !ascending
            }
            return false

        case .created:
            if lhs.createdAt != rhs.createdAt {
                let older = lhs.createdAt < rhs.createdAt
                return direction == .ascending ? older : !older
            }
            return false

        case .modified:
            if lhs.modifiedAt != rhs.modifiedAt {
                let earlier = lhs.modifiedAt < rhs.modifiedAt
                return direction == .ascending ? earlier : !earlier
            }
            return tieBreak(lhs, rhs)

        case .sortOrder:
            if lhs.sortOrder != rhs.sortOrder {
                let smaller = lhs.sortOrder < rhs.sortOrder
                return direction == .ascending ? smaller : !smaller
            }
            return tieBreak(lhs, rhs)
        }
    }

    /// Deterministic tie-break that follows the requested direction.
    private func tieBreak(_ lhs: TaskSnapshot, _ rhs: TaskSnapshot) -> Bool {
        if lhs.createdAt != rhs.createdAt {
            let older = lhs.createdAt < rhs.createdAt
            return direction == .ascending ? older : !older
        }
        return false
    }
}
