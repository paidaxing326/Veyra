import Foundation

/// How a list groups its rows. TickTick exposes this as a first-class dimension next
/// to sorting (`分组` / `排序` are siblings), not as an ad-hoc "sections" feature.
enum TaskGrouping: String, CaseIterable, Identifiable, Codable, Sendable {
    case none
    case date
    case priority
    case project
    case tag

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .none: "group.none"
        case .date: "group.date"
        case .priority: "group.priority"
        case .project: "group.project"
        case .tag: "group.tag"
        }
    }
}

/// One rendered group: a header plus its tasks, already ordered.
struct TaskGroupBucket: Identifiable, Equatable {
    let id: String
    let title: String
    let tasks: [TaskSnapshot]
}

enum TaskGroupingEngine {
    /// Order of the date buckets, mirroring the matrix and TickTick's list.
    static let dateOrder = ["overdue", "today", "tomorrow", "next7", "later", "noDate", "completed"]

    static func buckets(
        for snapshots: [TaskSnapshot],
        by grouping: TaskGrouping,
        projectNames: [UUID: String],
        now: Date = .now,
        calendar: Calendar = .current
    ) -> [TaskGroupBucket] {
        guard grouping != .none, !snapshots.isEmpty else { return [] }

        switch grouping {
        case .none:
            return []

        case .date:
            var buckets: [String: [TaskSnapshot]] = [:]
            for task in snapshots {
                buckets[dateKey(for: task, now: now, calendar: calendar), default: []].append(task)
            }
            return dateOrder.compactMap { key in
                guard let tasks = buckets[key], !tasks.isEmpty else { return nil }
                return TaskGroupBucket(id: key, title: dateTitle(key), tasks: tasks)
            }

        case .priority:
            var buckets: [String: [TaskSnapshot]] = [:]
            for task in snapshots {
                let key = "p\(task.priority)"
                buckets[key, default: []].append(task)
            }
            return [3, 2, 1, 0].compactMap { value in
                guard let tasks = buckets["p\(value)"], !tasks.isEmpty else { return nil }
                return TaskGroupBucket(id: "p\(value)", title: priorityTitle(value), tasks: tasks)
            }

        case .project:
            var buckets: [UUID?: [TaskSnapshot]] = [:]
            for task in snapshots {
                buckets[task.projectID, default: []].append(task)
            }
            var result: [TaskGroupBucket] = []
            for id in buckets.keys.compactMap({ $0 }).sorted(by: {
                (projectNames[$0] ?? "").localizedStandardCompare(projectNames[$1] ?? "") == .orderedAscending
            }) {
                guard let tasks = buckets[id], !tasks.isEmpty else { continue }
                result.append(TaskGroupBucket(id: id.uuidString, title: projectNames[id] ?? "", tasks: tasks))
            }
            // Inbox last, like the sidebar.
            if let inbox = buckets[nil], !inbox.isEmpty {
                result.append(
                    TaskGroupBucket(id: "inbox", title: String(localized: "sidebar.inbox"), tasks: inbox)
                )
            }
            return result

        case .tag:
            var buckets: [String: [TaskSnapshot]] = [:]
            for task in snapshots {
                let key = task.tags.first ?? ""
                buckets[key, default: []].append(task)
            }
            let named = buckets.keys.filter { !$0.isEmpty }.sorted {
                $0.localizedStandardCompare($1) == .orderedAscending
            }
            var result = named.compactMap { name -> TaskGroupBucket? in
                guard let tasks = buckets[name], !tasks.isEmpty else { return nil }
                return TaskGroupBucket(id: name, title: name, tasks: tasks)
            }
            if let untagged = buckets[""], !untagged.isEmpty {
                result.append(
                    TaskGroupBucket(id: "untagged", title: String(localized: "group.untagged"), tasks: untagged)
                )
            }
            return result
        }
    }

    static func dateKey(for task: TaskSnapshot, now: Date, calendar: Calendar) -> String {
        if task.isCompleted { return "completed" }
        guard let date = task.dueDate ?? task.startDate else { return "noDate" }
        let today = calendar.startOfDay(for: now)
        let day = calendar.startOfDay(for: date)
        if day < today { return "overdue" }
        if day == today { return "today" }
        if let tomorrow = calendar.date(byAdding: .day, value: 1, to: today), day == tomorrow {
            return "tomorrow"
        }
        if let weekEnd = calendar.date(byAdding: .day, value: 7, to: today), day <= weekEnd {
            return "next7"
        }
        return "later"
    }

    static func dateTitle(_ key: String) -> String {
        switch key {
        case "overdue": String(localized: "matrix.group.overdue")
        case "today": String(localized: "matrix.group.today")
        case "tomorrow": String(localized: "matrix.group.tomorrow")
        case "next7": String(localized: "matrix.group.next7")
        case "later": String(localized: "matrix.group.later")
        case "noDate": String(localized: "matrix.group.noDate")
        case "completed": String(localized: "matrix.group.completed")
        default: key
        }
    }

    static func priorityTitle(_ value: Int) -> String {
        switch value {
        case 3: String(localized: "priority.high")
        case 2: String(localized: "priority.medium")
        case 1: String(localized: "priority.low")
        default: String(localized: "priority.none")
        }
    }
}
