import Foundation
import SwiftData

enum SidebarSelection: Hashable {
    case inbox
    case today
    case upcoming
    case all
    case project(UUID)
    case tag(UUID)
}

@MainActor
final class AppModel: ObservableObject {
    let container: ModelContainer
    private let context: ModelContext

    @Published var tasks: [TaskItem] = []
    @Published var projects: [ProjectItem] = []
    @Published var tags: [TagItem] = []
    @Published var checklistItems: [ChecklistItem] = []
    @Published var selectedTaskID: UUID?
    @Published var selection: SidebarSelection = .inbox
    @Published var searchText: String = ""
    @Published var sort: TaskSort = TaskSort()
    @Published var showingCalendar = false
    @Published var showingNewTask = false
    @Published var errorMessage: String?

    init(inMemory: Bool = false) {
        let schema = Schema([
            TaskItem.self,
            ProjectItem.self,
            TagItem.self,
            ChecklistItem.self
        ])
        let configuration = ModelConfiguration(
            "Veyra",
            schema: schema,
            isStoredInMemoryOnly: inMemory
        )

        do {
            container = try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            fatalError("Failed to create ModelContainer: \(error)")
        }

        context = ModelContext(container)
        context.autosaveEnabled = false
        refresh()
    }

    var selectedTask: TaskItem? {
        guard let id = selectedTaskID else { return nil }
        return tasks.first { $0.id == id }
    }

    var filteredTasks: [TaskItem] {
        let filter = currentFilter
        let snapshots = tasks.map(\.snapshot)
        let matchingIDs = Set(
            snapshots
                .filter { TaskFilterEngine.matches($0, filter: filter) }
                .map(\.id)
        )
        let matching = tasks.filter { matchingIDs.contains($0.id) }
        let sorted = matching.map(\.snapshot).sorted { sort.compare($0, $1) }
        let order = Dictionary(uniqueKeysWithValues: sorted.enumerated().map { ($1.id, $0) })
        return matching.sorted { (order[$0.id] ?? 0) < (order[$1.id] ?? 0) }
    }

    var currentFilter: TaskFilter {
        if !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return .search(searchText)
        }
        switch selection {
        case .inbox: return TaskFilter.inbox
        case .today: return TaskFilter.today
        case .upcoming: return TaskFilter.upcoming(7)
        case .all: return TaskFilter.all
        case .project(let id): return TaskFilter.project(id)
        case .tag(let id):
            if let tag = tags.first(where: { $0.id == id }) {
                return TaskFilter.tag(tag.name)
            }
            return TaskFilter.all
        }
    }

    func refresh() {
        let taskDescriptor = FetchDescriptor<TaskItem>(
            sortBy: [
                SortDescriptor(\.sortOrder),
                SortDescriptor(\.createdAt, order: .reverse)
            ]
        )
        let projectDescriptor = FetchDescriptor<ProjectItem>(
            sortBy: [SortDescriptor(\.sortOrder), SortDescriptor(\.name)]
        )
        let tagDescriptor = FetchDescriptor<TagItem>(
            sortBy: [SortDescriptor(\.name)]
        )
        let checklistDescriptor = FetchDescriptor<ChecklistItem>(
            sortBy: [SortDescriptor(\.sortOrder), SortDescriptor(\.createdAt)]
        )

        tasks = (try? context.fetch(taskDescriptor)) ?? []
        projects = (try? context.fetch(projectDescriptor)) ?? []
        tags = (try? context.fetch(tagDescriptor)) ?? []
        checklistItems = (try? context.fetch(checklistDescriptor)) ?? []
    }

    func save() {
        do {
            try context.save()
        } catch {
            errorMessage = "Could not save changes: \(error.localizedDescription)"
        }
    }

    func saveOnly() {
        do {
            try context.save()
        } catch {
            errorMessage = "Could not save changes: \(error.localizedDescription)"
        }
    }

    func touch(_ task: TaskItem) {
        task.modifiedAt = .now
        save()
        refresh()
    }

    func addTask(
        title: String,
        notes: String = "",
        dueDate: Date? = nil,
        startDate: Date? = nil,
        isAllDay: Bool = false,
        priority: Int = 0,
        projectID: UUID? = nil,
        tags: [String] = [],
        recurrence: RecurrenceRule? = nil
    ) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let task = TaskItem(
            title: trimmed,
            notes: notes,
            dueDate: dueDate,
            startDate: startDate,
            isAllDay: isAllDay,
            priority: priority,
            projectID: projectID,
            tags: tags,
            recurrence: recurrence
        )
        context.insert(task)
        save()
        refresh()
        selectedTaskID = task.id
    }

    func deleteTask(_ task: TaskItem) {
        if selectedTaskID == task.id { selectedTaskID = nil }
        context.delete(task)
        save()
        refresh()
    }

    func toggleCompletion(_ task: TaskItem) {
        if task.completedAt == nil {
            task.completedAt = .now
            task.modifiedAt = .now
        } else {
            task.completedAt = nil
            task.modifiedAt = .now
        }
        save()
        refresh()
    }

    func addProject(name: String, colorHex: String = "#0A84FF") {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let project = ProjectItem(name: trimmed, colorHex: colorHex)
        context.insert(project)
        save()
        refresh()
    }

    func addTag(name: String, colorHex: String = "#0A84FF") {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty else { return }
        guard !tags.contains(where: { $0.name.caseInsensitiveCompare(trimmed) == .orderedSame }) else { return }
        let tag = TagItem(name: trimmed, colorHex: colorHex)
        context.insert(tag)
        save()
        refresh()
    }


    func deleteProject(_ project: ProjectItem) {
        for task in tasks where task.projectID == project.id {
            task.projectID = nil
        }
        context.delete(project)
        save()
        refresh()
    }

    func deleteTag(_ tag: TagItem) {
        for task in tasks {
            task.tags.removeAll { $0.caseInsensitiveCompare(tag.name) == .orderedSame }
        }
        context.delete(tag)
        save()
        refresh()
    }

    func addChecklistItem(to task: TaskItem, title: String) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let item = ChecklistItem(
            title: trimmed,
            sortOrder: checklistItems.filter { $0.taskID == task.id }.count,
            taskID: task.id
        )
        context.insert(item)
        task.modifiedAt = .now
        save()
        refresh()
    }

    func toggleChecklistItem(_ item: ChecklistItem) {
        item.isCompleted.toggle()
        save()
        refresh()
    }
}
