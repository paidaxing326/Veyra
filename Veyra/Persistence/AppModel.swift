import Foundation
import SwiftData
import UserNotifications

enum SidebarSelection: Hashable {
    case inbox
    case today
    case upcoming
    case all
    case completed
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
    @Published var showCompleted = false
    @Published var showingCalendar = false
    @Published var showingNewTask = false
    @Published var searchFocusRequest = 0
    @Published var taskPendingDeletion: TaskItem?
    @Published var notificationStatus: UNAuthorizationStatus = .notDetermined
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

    /// Drops a selection that no longer belongs to the visible list (PRD P0-09 AC7).
    func pruneSelection() {
        guard let id = selectedTaskID else { return }
        if !filteredTasks.contains(where: { $0.id == id }) {
            selectedTaskID = nil
        }
    }

    var currentFilter: TaskFilter {
        if !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return .search(searchText)
        }
        switch selection {
        case .inbox: return .inbox
        case .today: return .today
        case .upcoming: return .upcoming(7)
        case .all: return .all
        case .completed: return .completed
        case .project(let id): return .project(id)
        case .tag(let id):
            if let tag = tags.first(where: { $0.id == id }) {
                return .tag(tag.name)
            }
            return .all
        }
    }

    /// Completed tasks only appear in the Completed smart list, or when the user turns
    /// on "Show Completed" in a list where it is supported (All / search / project / tag).
    private var includesCompletedTasks: Bool {
        let filter = currentFilter
        if filter == .completed { return true }
        return showCompleted && filter.supportsShowCompleted
    }

    var filteredTasks: [TaskItem] {
        let filter = currentFilter
        let snapshots = tasks.map(\.snapshot)
        let matchingIDs = Set(
            snapshots
                .filter {
                    TaskFilterEngine.matches(
                        $0,
                        filter: filter,
                        includeCompleted: includesCompletedTasks
                    )
                }
                .map(\.id)
        )
        let matching = tasks.filter { matchingIDs.contains($0.id) }

        if filter == .completed {
            return matching.sorted { lhs, rhs in
                let left = lhs.completedAt ?? .distantPast
                let right = rhs.completedAt ?? .distantPast
                if left != right { return left > right }
                return lhs.createdAt > rhs.createdAt
            }
        }

        let sorted = matching.map(\.snapshot).sorted { sort.compare($0, $1) }
        let order = Dictionary(
            sorted.enumerated().map { ($1.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        return matching.sorted { (order[$0.id] ?? 0) < (order[$1.id] ?? 0) }
    }

    // MARK: - Sidebar counts

    var inboxCount: Int {
        tasks.filter { $0.projectID == nil && !$0.isCompleted }.count
    }

    var todayCount: Int {
        tasks.filter { task in
            guard !task.isCompleted else { return false }
            return TaskFilterEngine.matches(task.snapshot, filter: .today)
        }.count
    }

    var upcomingCount: Int {
        tasks.filter { task in
            guard !task.isCompleted else { return false }
            return TaskFilterEngine.matches(task.snapshot, filter: .upcoming(7))
        }.count
    }

    var allCount: Int {
        tasks.filter { !$0.isCompleted }.count
    }

    var completedCount: Int {
        tasks.filter(\.isCompleted).count
    }

    func projectCount(_ projectID: UUID) -> Int {
        tasks.filter { $0.projectID == projectID && !$0.isCompleted }.count
    }

    func tagCount(_ tagName: String) -> Int {
        tasks.filter { task in
            guard !task.isCompleted else { return false }
            return task.tags.contains { $0.caseInsensitiveCompare(tagName) == .orderedSame }
        }.count
    }

    // MARK: - Persistence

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
            sortBy: [SortDescriptor(\.createdAt), SortDescriptor(\.name)]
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
            errorMessage = String(
                format: String(localized: "error.save.format"),
                error.localizedDescription
            )
        }
    }

    func saveOnly() {
        do {
            try context.save()
        } catch {
            errorMessage = String(
                format: String(localized: "error.save.format"),
                error.localizedDescription
            )
        }
    }

    func touch(_ task: TaskItem) {
        guard !task.isDeleted else { return }
        task.modifiedAt = .now
        save()
        refresh()
    }

    // MARK: - Tasks

    func addTask(
        title: String,
        notes: String = "",
        dueDate: Date? = nil,
        startDate: Date? = nil,
        isAllDay: Bool = false,
        priority: Int = 0,
        projectID: UUID? = nil,
        tags: [String] = [],
        recurrence: RecurrenceRule? = nil,
        reminderMinutesBefore: Int? = nil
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
            recurrence: recurrence,
            reminderMinutesBefore: reminderMinutesBefore
        )
        if recurrence != nil {
            task.seriesID = task.id
            task.occurrenceIndex = 0
        }
        context.insert(task)
        save()
        refresh()
        selectedTaskID = task.id
        scheduleReminderIfNeeded(for: task)
    }

    func deleteTask(_ task: TaskItem) {
        ReminderService.shared.cancel(taskID: task.id, occurrenceIndex: task.occurrenceIndex)
        if selectedTaskID == task.id { selectedTaskID = nil }
        context.delete(task)
        save()
        refresh()
    }

    func toggleCompletion(_ task: TaskItem) {
        let now = Date.now

        if task.completedAt != nil {
            task.completedAt = nil
            task.modifiedAt = now
            save()
            refresh()
            pruneSelection()
            scheduleReminderIfNeeded(for: task)
            return
        }

        task.completedAt = now
        task.modifiedAt = now
        ReminderService.shared.cancel(taskID: task.id, occurrenceIndex: task.occurrenceIndex)

        var nextTask: TaskItem?
        if let rule = task.recurrenceRule {
            nextTask = scheduleNextOccurrence(for: task, rule: rule, completedAt: now)
        }

        save()
        refresh()
        pruneSelection()

        if let nextTask {
            scheduleReminderIfNeeded(for: nextTask)
        }
    }

    func toggleSelectedTask() {
        guard let task = selectedTask else { return }
        toggleCompletion(task)
    }

    func requestDelete(_ task: TaskItem) {
        taskPendingDeletion = task
    }

    func confirmDeletePendingTask() {
        guard let task = taskPendingDeletion else { return }
        taskPendingDeletion = nil
        deleteTask(task)
    }

    func deleteSelectedTask() {
        guard let task = selectedTask else { return }
        requestDelete(task)
    }

    /// Creates the next instance of a repeating task when its current instance is
    /// completed. The completed instance is kept as-is.
    @discardableResult
    private func scheduleNextOccurrence(
        for task: TaskItem,
        rule: RecurrenceRule,
        completedAt: Date
    ) -> TaskItem? {
        let engine = RecurrenceEngine(calendar: .current, timeZone: .current)
        let anchor = task.dueDate ?? completedAt

        // `originalDate` advances from the original due date. `completionDate` and
        // `calendarDefault` are measured from completion so expired occurrences are
        // skipped instead of being recreated in the past.
        let reference = rule.repeatFrom == .originalDate ? anchor : completedAt

        guard let nextDue = engine.nextOccurrence(
            after: reference,
            rule: rule,
            anchor: anchor,
            completion: completedAt
        ) else {
            // The series has ended (count reached or until passed).
            return nil
        }

        let nextTask = TaskItem(
            title: task.title,
            notes: task.notes,
            createdAt: completedAt,
            modifiedAt: completedAt,
            completedAt: nil,
            dueDate: nextDue,
            startDate: nil,
            isAllDay: task.isAllDay,
            priority: task.priority,
            sortOrder: task.sortOrder,
            isPinned: false,
            projectID: task.projectID,
            tags: task.tags,
            recurrence: rule,
            parentID: task.parentID,
            reminderMinutesBefore: task.reminderMinutesBefore,
            seriesID: task.seriesID ?? task.id,
            occurrenceIndex: task.occurrenceIndex + 1
        )
        context.insert(nextTask)

        // Carry the unfinished checklist over so a recurring task keeps its steps.
        let unfinished = checklistItems
            .filter { $0.taskID == task.id && !$0.isCompleted }
            .sorted { $0.sortOrder < $1.sortOrder }
        for (index, item) in unfinished.enumerated() {
            context.insert(
                ChecklistItem(
                    title: item.title,
                    isCompleted: false,
                    sortOrder: index,
                    taskID: nextTask.id
                )
            )
        }

        return nextTask
    }

    // MARK: - Editing helpers

    func setRecurrence(_ rule: RecurrenceRule?, for task: TaskItem) {
        task.recurrenceRule = rule
        if rule != nil {
            if task.seriesID == nil { task.seriesID = task.id }
            task.occurrenceIndex = max(task.occurrenceIndex, 0)
        } else {
            task.seriesID = nil
            task.occurrenceIndex = 0
        }
        touch(task)
    }

    func setReminder(_ minutes: Int?, for task: TaskItem) {
        task.reminderMinutesBefore = minutes
        task.modifiedAt = .now
        save()
        refresh()

        guard minutes != nil else {
            ReminderService.shared.cancel(taskID: task.id, occurrenceIndex: task.occurrenceIndex)
            return
        }

        Task { @MainActor in
            let granted = await requestNotificationPermission()
            if granted {
                await scheduleReminder(for: task)
            } else {
                errorMessage = String(localized: "error.notificationsDenied")
            }
        }
    }

    func setTags(_ rawTags: [String], for task: TaskItem) {
        var seen = Set<String>()
        let normalized = rawTags.compactMap { raw -> String? in
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return nil }
            let key = trimmed.lowercased()
            guard !seen.contains(key) else { return nil }
            seen.insert(key)
            return trimmed
        }
        task.tags = normalized
        ensureTagsExist(normalized)
        touch(task)
    }

    func addTag(_ raw: String, to task: TaskItem) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        guard !task.tags.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) else {
            return
        }
        task.tags.append(trimmed)
        ensureTagsExist([trimmed])
        touch(task)
    }

    func removeTag(_ tag: String, from task: TaskItem) {
        task.tags.removeAll { $0.caseInsensitiveCompare(tag) == .orderedSame }
        touch(task)
    }

    /// Keeps the `TagItem` index in sync with the strings stored on tasks.
    /// Does not save; callers save once after their own mutation.
    private func ensureTagsExist(_ names: [String]) {
        var existing = Set(tags.map { $0.name.lowercased() })
        for raw in names {
            let name = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard !name.isEmpty, existing.insert(name).inserted else { continue }
            context.insert(TagItem(name: name))
        }
    }

    // MARK: - Projects / tags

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
            task.modifiedAt = .now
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

    // MARK: - Checklist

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

    func deleteChecklistItem(_ item: ChecklistItem) {
        context.delete(item)
        save()
        refresh()
    }

    // MARK: - Reminders

    func requestNotificationPermission() async -> Bool {
        let granted = await ReminderService.shared.requestAuthorization()
        notificationStatus = await ReminderService.shared.authorizationStatus()
        return granted
    }

    func refreshNotificationStatus() async {
        notificationStatus = await ReminderService.shared.authorizationStatus()
    }

    func scheduleReminderIfNeeded(for task: TaskItem) {
        guard let minutes = task.reminderMinutesBefore,
              let dueDate = task.dueDate,
              !task.isCompleted else { return }
        let title = task.title
        let isAllDay = task.isAllDay
        let occurrenceIndex = task.occurrenceIndex
        let taskID = task.id
        Task { @MainActor in
            await ReminderService.shared.schedule(
                taskID: taskID,
                title: title,
                dueDate: dueDate,
                minutesBefore: minutes,
                isAllDay: isAllDay,
                occurrenceIndex: occurrenceIndex
            )
        }
    }

    private func scheduleReminder(for task: TaskItem) async {
        guard let minutes = task.reminderMinutesBefore,
              let dueDate = task.dueDate,
              !task.isCompleted else { return }
        await ReminderService.shared.schedule(
            taskID: task.id,
            title: task.title,
            dueDate: dueDate,
            minutesBefore: minutes,
            isAllDay: task.isAllDay,
            occurrenceIndex: task.occurrenceIndex
        )
    }

    /// Reconciles pending notifications with the current store. Called on launch.
    func syncReminders() async {
        await refreshNotificationStatus()
        guard notificationStatus == .authorized
                || notificationStatus == .provisional
                else {
            return
        }
        for task in tasks {
            await scheduleReminder(for: task)
        }
    }
}

extension TaskFilter {
    /// "Show Completed" is meaningful in these views (PRD P0-09 AC5).
    var supportsShowCompleted: Bool {
        switch self {
        case .all, .search, .project, .tag: true
        default: false
        }
    }
}
