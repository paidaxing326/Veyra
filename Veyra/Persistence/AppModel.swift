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
    @Published var filters: [FilterItem] = []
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
    /// Bumped whenever the undo stack changes so SwiftUI can re-render menu items.
    @Published private(set) var undoRevision = 0

    /// Domain-level undo/redo. 50 steps, cleared on launch.
    let undoStack = UndoStack(limit: 50)

    init(inMemory: Bool = false) {
        let schema = Schema(VeyraSchema.entities)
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

    // MARK: - Derived collections

    /// Every task not sitting in the Trash.
    var activeTasks: [TaskItem] {
        tasks.filter { !$0.isTrashed }
    }

    /// Tasks in the Trash, newest deletion first.
    var trashedTasks: [TaskItem] {
        tasks
            .filter(\.isTrashed)
            .sorted { ($0.deletedAt ?? .distantPast) > ($1.deletedAt ?? .distantPast) }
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
        let candidates = activeTasks
        let snapshots = candidates.map(\.snapshot)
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
        let matching = candidates.filter { matchingIDs.contains($0.id) }

        if filter == .completed {
            return matching.sorted { lhs, rhs in
                let left = lhs.completedAt ?? lhs.wontDoAt ?? .distantPast
                let right = rhs.completedAt ?? rhs.wontDoAt ?? .distantPast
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
        activeTasks.filter { $0.projectID == nil && !$0.isCompleted && $0.status != .wontDo }.count
    }

    var todayCount: Int {
        activeTasks.filter { task in
            guard !task.isCompleted, task.status != .wontDo else { return false }
            return TaskFilterEngine.matches(task.snapshot, filter: .today)
        }.count
    }

    var upcomingCount: Int {
        activeTasks.filter { task in
            guard !task.isCompleted, task.status != .wontDo else { return false }
            return TaskFilterEngine.matches(task.snapshot, filter: .upcoming(7))
        }.count
    }

    var allCount: Int {
        activeTasks.filter { !$0.isCompleted && $0.status != .wontDo }.count
    }

    var completedCount: Int {
        activeTasks.filter { $0.isCompleted || $0.status == .wontDo }.count
    }

    var trashCount: Int {
        trashedTasks.count
    }

    func projectCount(_ projectID: UUID) -> Int {
        activeTasks.filter { $0.projectID == projectID && !$0.isCompleted && $0.status != .wontDo }.count
    }

    func tagCount(_ tagName: String) -> Int {
        activeTasks.filter { task in
            guard !task.isCompleted, task.status != .wontDo else { return false }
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
        let filterDescriptor = FetchDescriptor<FilterItem>(
            sortBy: [SortDescriptor(\.sortOrder), SortDescriptor(\.createdAt)]
        )

        tasks = (try? context.fetch(taskDescriptor)) ?? []
        projects = (try? context.fetch(projectDescriptor)) ?? []
        tags = (try? context.fetch(tagDescriptor)) ?? []
        checklistItems = (try? context.fetch(checklistDescriptor)) ?? []
        filters = (try? context.fetch(filterDescriptor)) ?? []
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
        save()
    }

    func touch(_ task: TaskItem) {
        guard !task.isDeleted else { return }
        task.modifiedAt = .now
        save()
        refresh()
    }

    // MARK: - Undo / Redo

    var canUndo: Bool { undoStack.canUndo }
    var canRedo: Bool { undoStack.canRedo }
    var nextUndoName: String? { undoStack.nextUndoName }
    var nextRedoName: String? { undoStack.nextRedoName }

    func undo() {
        guard undoStack.undo() else { return }
        undoRevision += 1
    }

    func redo() {
        guard undoStack.redo() else { return }
        undoRevision += 1
    }

    /// Re-applies a batch of snapshots in one save. `nil` means "the row must not exist".
    private func applySnapshots(_ changes: [(id: UUID, snapshot: TaskSnapshot?)]) {
        for change in changes {
            if let snapshot = change.snapshot {
                if let existing = tasks.first(where: { $0.id == change.id }), !existing.isDeleted {
                    existing.apply(snapshot)
                } else {
                    context.insert(TaskItem(snapshot: snapshot))
                }
            } else if let existing = tasks.first(where: { $0.id == change.id }), !existing.isDeleted {
                context.delete(existing)
            }
        }
        save()
        refresh()
    }

    private func registerTaskChange(
        _ name: String,
        before: TaskSnapshot?,
        after: TaskSnapshot?,
        taskID: UUID
    ) {
        undoStack.register(
            UndoableChange(
                name: name,
                undo: { [weak self] in self?.applySnapshots([(id: taskID, snapshot: before)]) },
                redo: { [weak self] in self?.applySnapshots([(id: taskID, snapshot: after)]) }
            )
        )
        undoRevision += 1
    }

    /// Registers a single change covering many tasks (bulk move / complete / delete).
    private func registerBulkChange(
        _ name: String,
        changes: [(id: UUID, before: TaskSnapshot?, after: TaskSnapshot?)]
    ) {
        undoStack.register(
            UndoableChange(
                name: name,
                undo: { [weak self] in
                    self?.applySnapshots(changes.map { ($0.id, $0.before) })
                },
                redo: { [weak self] in
                    self?.applySnapshots(changes.map { ($0.id, $0.after) })
                }
            )
        )
        undoRevision += 1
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
        reminderMinutesBefore: Int? = nil,
        sectionID: UUID? = nil,
        kind: TaskKind = .text,
        reminderOffsets: [Int] = []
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
            reminderMinutesBefore: reminderMinutesBefore,
            sectionID: sectionID,
            kind: kind,
            reminderOffsets: reminderOffsets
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
        registerTaskChange("Add task", before: nil, after: task.snapshot, taskID: task.id)
    }

    /// Legacy hard delete, kept for existing call sites and tests. Prefer
    /// `softDeleteTask` for user-driven deletion so the task can be restored.
    func deleteTask(_ task: TaskItem) {
        let before = task.snapshot
        ReminderService.shared.cancel(taskID: task.id, occurrenceIndex: task.occurrenceIndex)
        if selectedTaskID == task.id { selectedTaskID = nil }
        context.delete(task)
        save()
        refresh()
        registerTaskChange("Delete task", before: before, after: nil, taskID: before.id)
    }

    /// Moves a task to the Trash. Restorable, and reversible with Undo.
    func softDeleteTask(_ task: TaskItem) {
        guard !task.isTrashed else { return }
        let before = task.snapshot
        task.deletedAt = .now
        task.modifiedAt = .now
        ReminderService.shared.cancel(taskID: task.id, occurrenceIndex: task.occurrenceIndex)
        if selectedTaskID == task.id { selectedTaskID = nil }
        save()
        refresh()
        registerTaskChange("Delete task", before: before, after: task.snapshot, taskID: task.id)
    }

    /// Takes a task out of the Trash.
    func restoreTask(_ task: TaskItem) {
        guard task.isTrashed else { return }
        let before = task.snapshot
        task.deletedAt = nil
        task.modifiedAt = .now
        save()
        refresh()
        registerTaskChange("Restore task", before: before, after: task.snapshot, taskID: task.id)
        scheduleReminderIfNeeded(for: task)
    }

    /// Irreversible. Deliberately not registered on the undo stack
    /// (`REQ-TASK-013`: permanent deletion cannot be undone).
    func permanentlyDeleteTask(_ task: TaskItem) {
        guard task.isTrashed else { return }
        if selectedTaskID == task.id { selectedTaskID = nil }
        let taskID = task.id
        context.delete(task)
        save()
        refresh()
        Task { @MainActor in await ReminderService.shared.cancelAll(taskID: taskID) }
    }

    /// Irreversible: removes every trashed task.
    func emptyTrash() {
        let trashed = trashedTasks
        guard !trashed.isEmpty else { return }
        let identifiers = trashed.map(\.id)
        for task in trashed {
            context.delete(task)
        }
        save()
        refresh()
        Task { @MainActor in
            for id in identifiers {
                await ReminderService.shared.cancelAll(taskID: id)
            }
        }
    }

    func toggleCompletion(_ task: TaskItem) {
        let before = task.snapshot
        let now = Date.now

        if task.completedAt != nil {
            task.completedAt = nil
            task.modifiedAt = now
            save()
            refresh()
            pruneSelection()
            scheduleReminderIfNeeded(for: task)
            registerTaskChange("Reopen task", before: before, after: task.snapshot, taskID: task.id)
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

        // Undo restores the completed task *and* removes the occurrence that
        // completion generated; redo re-applies both halves.
        let after = task.snapshot
        let nextChange: (id: UUID, snapshot: TaskSnapshot?)? = nextTask.map { ($0.id, $0.snapshot) }
        undoStack.register(
            UndoableChange(
                name: "Complete task",
                undo: { [weak self] in
                    var changes: [(id: UUID, snapshot: TaskSnapshot?)] = [(id: before.id, snapshot: before)]
                    if let nextChange { changes.append((id: nextChange.id, snapshot: nil)) }
                    self?.applySnapshots(changes)
                },
                redo: { [weak self] in
                    var changes: [(id: UUID, snapshot: TaskSnapshot?)] = [(id: after.id, snapshot: after)]
                    if let nextChange { changes.append(nextChange) }
                    self?.applySnapshots(changes)
                }
            )
        )
        undoRevision += 1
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
            occurrenceIndex: task.occurrenceIndex + 1,
            sectionID: task.sectionID,
            kind: task.kind,
            reminderOffsets: task.reminderOffsets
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

    /// Runs any field mutation as a single undoable change.
    func updateTask(
        _ task: TaskItem,
        name: String = "Edit task",
        _ mutation: (TaskItem) -> Void
    ) {
        let before = task.snapshot
        mutation(task)
        task.modifiedAt = .now
        save()
        refresh()
        registerTaskChange(name, before: before, after: task.snapshot, taskID: task.id)
    }

    /// Moves a task to another list (or to the Inbox when `nil`).
    func moveTask(_ task: TaskItem, toProjectID: UUID?) {
        guard task.projectID != toProjectID else { return }
        let before = task.snapshot
        task.projectID = toProjectID
        task.modifiedAt = .now
        save()
        refresh()
        registerTaskChange("Move task", before: before, after: task.snapshot, taskID: task.id)
    }

    /// Assigns a task to a list section / kanban column.
    func setSection(_ sectionID: UUID?, for task: TaskItem) {
        guard task.sectionID != sectionID else { return }
        let before = task.snapshot
        task.sectionID = sectionID
        task.modifiedAt = .now
        save()
        refresh()
        registerTaskChange("Move task", before: before, after: task.snapshot, taskID: task.id)
    }

    /// Marks a task as "Won't Do" — a terminal state distinct from completion.
    func setWontDo(_ wontDo: Bool, for task: TaskItem) {
        let before = task.snapshot
        task.status = wontDo ? .wontDo : .normal
        task.modifiedAt = .now
        save()
        refresh()
        pruneSelection()
        registerTaskChange(wontDo ? "Won't Do" : "Reopen task", before: before, after: task.snapshot, taskID: task.id)
    }

    func setRecurrence(_ rule: RecurrenceRule?, for task: TaskItem) {
        let before = task.snapshot
        task.recurrenceRule = rule
        if rule != nil {
            if task.seriesID == nil { task.seriesID = task.id }
            task.occurrenceIndex = max(task.occurrenceIndex, 0)
        } else {
            task.seriesID = nil
            task.occurrenceIndex = 0
        }
        task.modifiedAt = .now
        save()
        refresh()
        registerTaskChange("Edit repeat", before: before, after: task.snapshot, taskID: task.id)
    }

    func setReminder(_ minutes: Int?, for task: TaskItem) {
        let before = task.snapshot
        task.reminderMinutesBefore = minutes
        task.reminderOffsets = minutes.map { [$0] } ?? []
        task.modifiedAt = .now
        save()
        refresh()
        registerTaskChange("Edit reminder", before: before, after: task.snapshot, taskID: task.id)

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

    /// Replaces every reminder of a task with the given offsets (minutes before due).
    /// Negative values are dropped, duplicates collapse, the result is sorted.
    func setReminderOffsets(_ offsets: [Int], for task: TaskItem) {
        let before = task.snapshot
        let normalized = Array(Set(offsets.filter { $0 >= 0 })).sorted()
        task.reminderOffsets = normalized
        task.reminderMinutesBefore = normalized.first
        task.modifiedAt = .now
        save()
        refresh()
        registerTaskChange("Edit reminders", before: before, after: task.snapshot, taskID: task.id)

        guard !normalized.isEmpty else {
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
        let before = task.snapshot
        task.tags = normalized
        ensureTagsExist(normalized)
        task.modifiedAt = .now
        save()
        refresh()
        registerTaskChange("Edit tags", before: before, after: task.snapshot, taskID: task.id)
    }

    func addTag(_ raw: String, to task: TaskItem) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        guard !task.tags.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) else {
            return
        }
        let before = task.snapshot
        task.tags.append(trimmed)
        ensureTagsExist([trimmed])
        task.modifiedAt = .now
        save()
        refresh()
        registerTaskChange("Edit tags", before: before, after: task.snapshot, taskID: task.id)
    }

    func removeTag(_ tag: String, from task: TaskItem) {
        let before = task.snapshot
        task.tags.removeAll { $0.caseInsensitiveCompare(tag) == .orderedSame }
        task.modifiedAt = .now
        save()
        refresh()
        registerTaskChange("Edit tags", before: before, after: task.snapshot, taskID: task.id)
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

    // MARK: - Bulk operations

    /// Completes or reopens every task as one undoable change.
    func bulkSetCompleted(_ items: [TaskItem], completed: Bool) {
        let targets = items.filter { $0.isCompleted != completed }
        guard !targets.isEmpty else { return }
        var changes: [(id: UUID, before: TaskSnapshot?, after: TaskSnapshot?)] = []

        for task in targets {
            let before = task.snapshot
            if completed {
                task.completedAt = .now
                task.wontDoAt = nil
                ReminderService.shared.cancel(taskID: task.id, occurrenceIndex: task.occurrenceIndex)
                if let rule = task.recurrenceRule,
                   let next = scheduleNextOccurrence(for: task, rule: rule, completedAt: .now) {
                    // The generated occurrence is part of the same undoable change:
                    // undo removes it, redo brings it back.
                    changes.append((id: next.id, before: nil, after: next.snapshot))
                }
            } else {
                // "Reopen" means "make it a normal task again", so a Won't Do entry
                // must not stay abandoned.
                task.completedAt = nil
                task.wontDoAt = nil
            }
            task.modifiedAt = .now
            changes.append((id: task.id, before: before, after: task.snapshot))
        }

        save()
        refresh()
        pruneSelection()
        registerBulkChange(completed ? "Complete tasks" : "Reopen tasks", changes: changes)
    }

    /// Moves every task to the same list as one undoable change.
    func bulkMove(_ items: [TaskItem], toProjectID: UUID?) {
        let targets = items.filter { $0.projectID != toProjectID }
        guard !targets.isEmpty else { return }
        var changes: [(id: UUID, before: TaskSnapshot?, after: TaskSnapshot?)] = []

        for task in targets {
            let before = task.snapshot
            task.projectID = toProjectID
            task.modifiedAt = .now
            changes.append((id: task.id, before: before, after: task.snapshot))
        }

        save()
        refresh()
        registerBulkChange("Move tasks", changes: changes)
    }

    /// Moves every task to the Trash as one undoable change.
    func bulkSoftDelete(_ items: [TaskItem]) {
        let targets = items.filter { !$0.isTrashed }
        guard !targets.isEmpty else { return }
        var changes: [(id: UUID, before: TaskSnapshot?, after: TaskSnapshot?)] = []

        for task in targets {
            let before = task.snapshot
            task.deletedAt = .now
            task.modifiedAt = .now
            ReminderService.shared.cancel(taskID: task.id, occurrenceIndex: task.occurrenceIndex)
            if selectedTaskID == task.id { selectedTaskID = nil }
            changes.append((id: task.id, before: before, after: task.snapshot))
        }

        save()
        refresh()
        registerBulkChange("Delete tasks", changes: changes)
    }

    // MARK: - Smart lists

    /// Creates a saved filter. Returns `nil` when the name is blank or already used.
    @discardableResult
    func addFilter(
        name: String,
        rule: FilterRule,
        colorHex: String = "#5B5BD6",
        icon: String = "line.3.horizontal.decrease.circle",
        showOnlyWhenNonEmpty: Bool = false,
        leadDays: Int = 0
    ) -> FilterItem? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        guard !filters.contains(where: { $0.name.caseInsensitiveCompare(trimmed) == .orderedSame }) else {
            return nil
        }
        guard FilterCompiler.validate(rule).isEmpty else { return nil }

        let filter = FilterItem(
            name: trimmed,
            rule: rule,
            colorHex: colorHex,
            icon: icon,
            sortOrder: filters.count,
            showOnlyWhenNonEmpty: showOnlyWhenNonEmpty,
            leadDays: leadDays
        )
        context.insert(filter)
        save()
        refresh()
        return filter
    }

    func updateFilter(_ filter: FilterItem, name: String? = nil, rule: FilterRule? = nil) {
        if let name {
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return }
            filter.name = trimmed
        }
        if let rule {
            guard FilterCompiler.validate(rule).isEmpty else { return }
            filter.rule = rule
        }
        filter.modifiedAt = .now
        save()
        refresh()
    }

    func deleteFilter(_ filter: FilterItem) {
        context.delete(filter)
        save()
        refresh()
    }

    func filterRule(for filter: FilterItem) -> FilterRule? {
        filter.rule
    }

    /// Tasks matching a rule. Deleted tasks never match.
    func tasks(matching rule: FilterRule) -> [TaskItem] {
        guard FilterCompiler.validate(rule).isEmpty,
              let predicate = try? FilterCompiler.compile(rule) else { return [] }
        return activeTasks.filter { predicate($0.snapshot) }
    }

    /// Matching count for the "preview before saving" affordance.
    func count(matching rule: FilterRule) -> Int {
        tasks(matching: rule).count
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
        // A list owns its sections; they disappear with it.
        for section in sections(for: project.id) {
            context.delete(section)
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

    // MARK: - Folders / sections

    func addProjectGroup(name: String) -> ProjectGroup? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let group = ProjectGroup(name: trimmed, sortOrder: groups.count)
        context.insert(group)
        save()
        refresh()
        return group
    }

    var groups: [ProjectGroup] {
        let descriptor = FetchDescriptor<ProjectGroup>(
            sortBy: [SortDescriptor(\.sortOrder), SortDescriptor(\.name)]
        )
        return (try? context.fetch(descriptor)) ?? []
    }

    /// Adds a section (or kanban column) to a list.
    @discardableResult
    func addSection(name: String, to projectID: UUID, kind: SectionKind = .listSection) -> SectionItem? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let section = SectionItem(
            name: trimmed,
            projectID: projectID,
            kind: kind,
            sortOrder: sections(for: projectID).count
        )
        context.insert(section)
        save()
        refresh()
        return section
    }

    func sections(for projectID: UUID) -> [SectionItem] {
        var descriptor = FetchDescriptor<SectionItem>(
            sortBy: [SortDescriptor(\.sortOrder), SortDescriptor(\.createdAt)]
        )
        descriptor.predicate = #Predicate { $0.projectID == projectID }
        return (try? context.fetch(descriptor)) ?? []
    }

    func deleteSection(_ section: SectionItem) {
        for task in tasks where task.sectionID == section.id {
            task.sectionID = nil
            task.modifiedAt = .now
        }
        context.delete(section)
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
        let offsets = task.effectiveReminderOffsets
        guard !offsets.isEmpty,
              let dueDate = task.dueDate,
              !task.isCompleted,
              !task.isTrashed else { return }
        let title = task.title
        let isAllDay = task.isAllDay
        let occurrenceIndex = task.occurrenceIndex
        let taskID = task.id
        Task { @MainActor in
            await ReminderService.shared.schedule(
                taskID: taskID,
                title: title,
                dueDate: dueDate,
                offsets: offsets,
                isAllDay: isAllDay,
                occurrenceIndex: occurrenceIndex
            )
        }
    }

    private func scheduleReminder(for task: TaskItem) async {
        let offsets = task.effectiveReminderOffsets
        guard !offsets.isEmpty,
              let dueDate = task.dueDate,
              !task.isCompleted,
              !task.isTrashed else { return }
        await ReminderService.shared.schedule(
            taskID: task.id,
            title: task.title,
            dueDate: dueDate,
            offsets: offsets,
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
        for task in activeTasks {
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
