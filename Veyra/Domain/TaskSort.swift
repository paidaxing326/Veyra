import Foundation

public enum TaskSortOption: String, CaseIterable, Codable, Sendable {
    case dueDate
    case priority
    case title
    case created
    case modified
    case sortOrder

    public var title: String {
        switch self {
        case .dueDate: "Due Date"
        case .priority: "Priority"
        case .title: "Title"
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

    public func compare(_ lhs: TaskSnapshot, _ rhs: TaskSnapshot) -> Bool {
        if lhs.isPinned != rhs.isPinned { return lhs.isPinned }
        if lhs.isCompleted != rhs.isCompleted { return !lhs.isCompleted }

        let result: Bool
        switch option {
        case .dueDate:
            switch (lhs.dueDate, rhs.dueDate) {
            case let (l?, r?): result = l < r
            case (nil, _?): result = false
            case (_?, nil): result = true
            case (nil, nil): result = lhs.createdAt < rhs.createdAt
            }
        case .priority:
            if lhs.priority != rhs.priority {
                result = lhs.priority > rhs.priority
            } else {
                result = lhs.createdAt < rhs.createdAt
            }
        case .title:
            result = lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending
        case .created:
            result = lhs.createdAt < rhs.createdAt
        case .modified:
            result = lhs.modifiedAt < rhs.modifiedAt
        case .sortOrder:
            if lhs.sortOrder != rhs.sortOrder {
                result = lhs.sortOrder < rhs.sortOrder
            } else {
                result = lhs.createdAt < rhs.createdAt
            }
        }

        return direction == .ascending ? result : !result
    }
}
