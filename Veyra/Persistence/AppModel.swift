import Foundation
import SwiftData
import UserNotifications

enum SidebarSelection: Hashable {
    case inbox
    case today
    /// Due or starting tomorrow.
    case tomorrow
    case upcoming
    case all
    case completed
    /// The Won't Do archive, kept separate from Completed (REQ-TASK-007).
    case wontDo
    /// Archived lists. `currentFilter` falls back to `.all`; the shell swaps in a
    /// dedicated view for this selection.
    case archivedProjects
    /// The daily summary. Same fallback as `archivedProjects`.
    case summary
    /// Eisenhower matrix module. Tasks stay in their lists; the matrix is a view.
    case matrix
    /// Habit tracker module (Workstream F).
    case habit
    /// Focus / Pomodoro module (Workstream F).
    case focus
    /// Countdown module (Workstream F).
    case countdown
    /// Notes module (Workstream I). Full-width surface; `currentFilter` falls back
    /// to `.all` and the shell swaps in `NotesView`.
    case notes
    /// Template library (Workstream I). Same fallback as `notes`.
    case templates
    case project(UUID)
    case tag(UUID)
    /// A saved smart list (`FilterItem`).
    case filter(UUID)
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
    /// Every repeat exception in the store, newest last. Small enough to keep in
    /// memory so views can mark "this occurrence is an exception" without a fetch.
    @Published var repeatExceptions: [RepeatException] = []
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

    /// Snapshots of every task as of the previous refresh. A mutation made *outside*
    /// `AppModel` (a SwiftUI binding, `TaskActions`, any direct `@Model` write followed
    /// by `save()`/`touch()`) is detected by diffing the next refresh against these,
    /// which is what makes the UI paths undoable without the views knowing about it.
    private var baselines: [UUID: TaskSnapshot] = [:]
    private var hasLoadedBaselines = false
    /// Set while `AppModel` performs a write that must not produce an undo entry:
    /// undo/redo application, permanent deletion, and composite entity deletions that
    /// register their own single entry.
    private var suppressAutoUndo = false
    /// Completions inside one run-loop turn are folded into a single undo command, so
    /// "complete 5 tasks from the batch bar" is one ⌘Z while two separate clicks stay
    /// two commands. Armed by a completion, disarmed on the next turn.
    private var completionCoalescingArmed = false
    /// Bumped every time a task's reminders must disappear. A scheduling `Task` that
    /// is still in flight captures the value, re-checks it after `UNUserNotificationCenter`
    /// returns, and cleans up if the task was abandoned/trashed/completed meanwhile.
    ///
    /// This closes the "create a task, immediately mark it Won't Do" race: the
    /// cancellation can run before the asynchronous `add(request)` lands.
    private var reminderEpochs: [UUID: Int] = [:]

    /// How long a task stays in the Trash before it is purged automatically.
    /// TickTick's default is 30 days; the requirement keeps the same figure.
    static let trashRetention: TimeInterval = 30 * 24 * 60 * 60

    /// - Parameters:
    ///   - inMemory: use an ephemeral store (tests, previews).
    ///   - storeURL: explicit store location. `nil` uses the app's default store.
    ///   - autoPurgeTrash: run the 30-day Trash sweep during launch.
    init(
        inMemory: Bool = false,
        storeURL: URL? = nil,
        autoPurgeTrash: Bool = true
    ) {
        let schema = Schema(VeyraSchema.entities)
        let configuration: ModelConfiguration
        if let storeURL {
            // Explicit location wins: used by migration tests and by any future
            // "open a different library" affordance.
            configuration = ModelConfiguration("Veyra", schema: schema, url: storeURL)
        } else {
            configuration = ModelConfiguration(
                "Veyra",
                schema: schema,
                isStoredInMemoryOnly: inMemory
            )
        }

        do {
            container = try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            fatalError("Failed to create ModelContainer: \(error)")
        }

        context = ModelContext(container)
        context.autosaveEnabled = false
        refresh()

        // Backfill the tag join table for stores created before it existed, then
        // sweep expired Trash. Both run before the first frame is drawn, so neither
        // can block the UI; neither produces an undo entry.
        reconcileTaskTagJoins()
        if autoPurgeTrash {
            purgeTrash(olderThan: Self.trashRetention)
        }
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
        case .tomorrow: return .tomorrow
        case .upcoming: return .upcoming(7)
        case .all: return .all
        case .completed: return .completed
        case .wontDo: return .wontDo
        case .archivedProjects: return .all
        case .summary: return .all
        case .matrix: return .all
        case .habit: return .all
        case .focus: return .all
        case .countdown: return .all
        case .notes: return .all
        case .templates: return .all
        case .project(let id): return .project(id)
        case .tag(let id):
            if let tag = tags.first(where: { $0.id == id }) {
                return .tag(tag.name)
            }
            return .all
        case .filter(let id):
            // A deleted smart list degrades to "All Tasks" instead of an empty screen.
            guard filters.contains(where: { $0.id == id }) else { return .all }
            return .savedFilter(id)
        }
    }

    /// Completed tasks only appear in the Completed smart list, or when the user turns
    /// on "Show Completed" in a list where it is supported (All / search / project / tag).
    private var includesCompletedTasks: Bool {
        let filter = currentFilter
        // Both archives are all about terminal states, so they must opt in even when
        // "Show Completed" is off.
        if filter == .completed || filter == .wontDo { return true }
        return showCompleted && filter.supportsShowCompleted
    }

    var filteredTasks: [TaskItem] {
        let filter = currentFilter

        // Saved smart lists are evaluated from the rule stored on the `FilterItem`;
        // `TaskFilterEngine` cannot see the store, so this case never reaches it.
        if case .savedFilter(let id) = filter {
            guard let item = filters.first(where: { $0.id == id }),
                  let rule = item.rule else { return [] }
            let includeCompleted = includesCompletedTasks
            let matching = tasks(matching: rule).filter {
                includeCompleted || (!$0.isCompleted && $0.status != .wontDo)
            }
            return applySort(matching)
        }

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

        if filter == .wontDo {
            // Newest abandonment first, mirroring the Completed archive.
            return matching.sorted { lhs, rhs in
                let left = lhs.wontDoAt ?? .distantPast
                let right = rhs.wontDoAt ?? .distantPast
                if left != right { return left > right }
                return lhs.createdAt > rhs.createdAt
            }
        }

        return applySort(matching)
    }

    /// Applies the current `sort` to an already-matched list, preserving order for
    /// snapshots that compare equal.
    private func applySort(_ matching: [TaskItem]) -> [TaskItem] {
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

    /// Abandoned tasks only. Separate from `completedCount` so the sidebar can show
    /// "Completed" and "Won't Do" as two rows without double counting.
    var wontDoCount: Int {
        activeTasks.filter { $0.status == .wontDo }.count
    }

    var tomorrowCount: Int {
        activeTasks.filter { task in
            guard !task.isCompleted, task.status != .wontDo else { return false }
            return TaskFilterEngine.matches(task.snapshot, filter: .tomorrow)
        }.count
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
        let exceptionDescriptor = FetchDescriptor<RepeatException>(
            sortBy: [SortDescriptor(\.originalDate), SortDescriptor(\.createdAt)]
        )

        tasks = (try? context.fetch(taskDescriptor)) ?? []
        projects = (try? context.fetch(projectDescriptor)) ?? []
        tags = (try? context.fetch(tagDescriptor)) ?? []
        checklistItems = (try? context.fetch(checklistDescriptor)) ?? []
        filters = (try? context.fetch(filterDescriptor)) ?? []
        repeatExceptions = (try? context.fetch(exceptionDescriptor)) ?? []

        registerForeignChangesIfNeeded()
        rebuildBaselines()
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

    /// Saves without touching the undo stack. Used for per-keystroke writes (the note
    /// editor) where one undo entry per character would be useless; the edit is picked
    /// up by the next refresh instead.
    func saveOnly() {
        save()
    }

    func touch(_ task: TaskItem) {
        guard !task.isDeleted else { return }
        task.modifiedAt = .now
        save()
        refresh()
    }

    // MARK: - Automatic undo detection

    /// Runs `body` with the automatic change detector disabled.
    private func withAutoUndoSuppressed<T>(_ body: () throws -> T) rethrows -> T {
        let previous = suppressAutoUndo
        suppressAutoUndo = true
        defer { suppressAutoUndo = previous }
        return try body()
    }

    /// Diff the freshly-fetched tasks against the previous baseline and, when something
    /// changed outside `AppModel`, register exactly one undo entry for the whole write.
    private func registerForeignChangesIfNeeded() {
        guard !suppressAutoUndo, hasLoadedBaselines else { return }

        var changes: [(id: UUID, before: TaskSnapshot?, after: TaskSnapshot?)] = []
        var seen = Set<UUID>()

        for task in tasks where !task.isDeleted {
            seen.insert(task.id)
            let after = task.snapshot
            guard let before = baselines[task.id] else {
                changes.append((id: task.id, before: nil, after: after))
                continue
            }
            if !before.hasSameContent(as: after) {
                changes.append((id: task.id, before: before, after: after))
            }
        }

        // Rows that vanished since the last baseline were hard-deleted.
        for (id, before) in baselines where !seen.contains(id) {
            changes.append((id: id, before: before, after: nil))
        }

        guard !changes.isEmpty else { return }

        let category = categorize(changes)
        let coalescible = category == .complete
        let coalesce = coalescible && completionCoalescingArmed

        undoStack.register(
            UndoableChange(
                name: name(for: category),
                undo: { [weak self] in
                    self?.applySnapshots(changes.map { ($0.id, $0.before) })
                },
                redo: { [weak self] in
                    self?.applySnapshots(changes.map { ($0.id, $0.after) })
                },
                isCoalescible: coalescible
            ),
            coalescing: coalesce
        )
        undoRevision += 1

        if coalescible {
            completionCoalescingArmed = true
            Task { @MainActor [weak self] in self?.completionCoalescingArmed = false }
        }
    }

    private func rebuildBaselines() {
        var next: [UUID: TaskSnapshot] = [:]
        next.reserveCapacity(tasks.count)
        for task in tasks where !task.isDeleted {
            next[task.id] = task.snapshot
        }
        baselines = next
        hasLoadedBaselines = true
    }

    private enum ChangeCategory {
        case create, delete, softDelete, restore, complete, reopen, move, edit
    }

    private func categorize(
        _ changes: [(id: UUID, before: TaskSnapshot?, after: TaskSnapshot?)]
    ) -> ChangeCategory {
        let total = changes.count
        let creates = changes.filter { $0.before == nil }.count
        let hardDeletes = changes.filter { $0.after == nil }.count

        if hardDeletes == total { return .delete }
        if creates == total { return .create }

        let softDeletes = changes.filter { $0.before?.deletedAt == nil && $0.after?.deletedAt != nil }.count
        let restores = changes.filter { $0.before?.deletedAt != nil && $0.after?.deletedAt == nil }.count
        if softDeletes == total { return .softDelete }
        if restores == total { return .restore }

        let completions = changes.filter { $0.before?.completedAt == nil && $0.after?.completedAt != nil }.count
        let reopens = changes.filter { $0.before?.completedAt != nil && $0.after?.completedAt == nil }.count
        // Completing a repeating task also inserts the next occurrence, so "all
        // completions plus some creates" is still one completion command.
        if completions > 0, completions + creates == total { return .complete }
        if reopens > 0, reopens + creates == total { return .reopen }

        let moves = changes.filter { $0.before?.projectID != $0.after?.projectID }.count
        if moves == total { return .move }

        return .edit
    }

    private func name(for category: ChangeCategory) -> String {
        switch category {
        case .create: "Add task"
        case .delete, .softDelete: "Delete task"
        case .restore: "Restore task"
        case .complete: "Complete task"
        case .reopen: "Reopen task"
        case .move: "Move task"
        case .edit: "Edit task"
        }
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
        withAutoUndoSuppressed {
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
        // Undo can restore a snapshot whose tags differ from the join rows.
        reconcileTaskTagJoins()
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
        insertTaskTagRows(for: task)
        save()
        refresh()
        selectedTaskID = task.id
        scheduleReminderIfNeeded(for: task)
    }

    /// Hard delete. Kept for internal/permanent use and for the M1.2 lifecycle tests.
    /// User-facing deletion goes through `softDeleteTask` so it can be undone and
    /// restored from the Trash.
    func deleteTask(_ task: TaskItem) {
        cancelReminders(for: task)
        if selectedTaskID == task.id { selectedTaskID = nil }
        deleteTaskTagRows(taskID: task.id)
        context.delete(task)
        save()
        refresh()
    }

    /// Moves a task to the Trash. Restorable, and reversible with Undo.
    func softDeleteTask(_ task: TaskItem) {
        guard !task.isTrashed else { return }
        task.deletedAt = .now
        task.modifiedAt = .now
        cancelReminders(for: task)
        if selectedTaskID == task.id { selectedTaskID = nil }
        save()
        refresh()
    }

    /// Takes a task out of the Trash.
    func restoreTask(_ task: TaskItem) {
        guard task.isTrashed else { return }
        task.deletedAt = nil
        task.modifiedAt = .now
        save()
        refresh()
        scheduleReminderIfNeeded(for: task)
    }

    /// Irreversible. Deliberately not registered on the undo stack
    /// (`REQ-TASK-013`: permanent deletion cannot be undone).
    func permanentlyDeleteTask(_ task: TaskItem) {
        guard task.isTrashed else { return }
        if selectedTaskID == task.id { selectedTaskID = nil }
        let taskID = task.id
        cancelReminders(for: task)
        withAutoUndoSuppressed {
            deleteTaskTagRows(taskID: taskID)
            context.delete(task)
            save()
            refresh()
        }
    }

    /// Irreversible: removes every trashed task.
    func emptyTrash() {
        let trashed = trashedTasks
        guard !trashed.isEmpty else { return }
        withAutoUndoSuppressed {
            for task in trashed {
                cancelReminders(for: task)
                deleteTaskTagRows(taskID: task.id)
                context.delete(task)
            }
            save()
            refresh()
        }
    }

    /// Permanently deletes every task that has sat in the Trash longer than
    /// `retention` (30 days by default). Returns how many rows were purged.
    ///
    /// Runs during launch, before the first frame is drawn, so the Trash never grows
    /// without bound and the sweep cannot stall the UI. Also reusable for a manual
    /// "clean now" action.
    @discardableResult
    func purgeTrash(
        olderThan retention: TimeInterval = AppModel.trashRetention,
        now: Date = .now
    ) -> Int {
        let cutoff = now.addingTimeInterval(-retention)
        let expired = trashedTasks.filter { ($0.deletedAt ?? now) < cutoff }
        guard !expired.isEmpty else { return 0 }

        withAutoUndoSuppressed {
            for task in expired {
                cancelReminders(for: task)
                deleteTaskTagRows(taskID: task.id)
                context.delete(task)
            }
            save()
            refresh()
        }
        return expired.count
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
        cancelReminders(for: task)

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

    /// The user-facing delete path (row menu, detail menu). REQ-TASK-008: a delete is
    /// a move to the Trash, never a hard delete.
    func confirmDeletePendingTask() {
        guard let task = taskPendingDeletion else { return }
        taskPendingDeletion = nil
        softDeleteTask(task)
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
        let exceptions = task.seriesID.map { repeatExceptions(for: $0) } ?? []

        // An occurrence that was moved by an override still advances from its
        // *original* date, so the series stays on its own grid.
        let anchor: Date
        if let override = exceptions.first(where: { $0.taskID == task.id && $0.kind == .override }) {
            anchor = override.originalDate
        } else {
            anchor = task.dueDate ?? completedAt
        }

        // `originalDate` advances from the original due date. `completionDate` and
        // `calendarDefault` are measured from completion so expired occurrences are
        // skipped instead of being recreated in the past.
        let reference = rule.repeatFrom == .originalDate ? anchor : completedAt

        guard let nextDue = engine.nextOccurrence(
            after: reference,
            rule: rule,
            anchor: anchor,
            completion: completedAt,
            exceptions: exceptions.map(\.exception)
        ) else {
            // The series has ended (count reached, until passed, or split).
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
        insertTaskTagRows(for: nextTask)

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
        mutation(task)
        task.modifiedAt = .now
        save()
        refresh()
    }

    /// Moves a task to another list (or to the Inbox when `nil`).
    func moveTask(_ task: TaskItem, toProjectID: UUID?) {
        guard task.projectID != toProjectID else { return }
        task.projectID = toProjectID
        task.modifiedAt = .now
        save()
        refresh()
    }

    /// Assigns a task to a list section / kanban column.
    func setSection(_ sectionID: UUID?, for task: TaskItem) {
        guard task.sectionID != sectionID else { return }
        task.sectionID = sectionID
        task.modifiedAt = .now
        save()
        refresh()
    }

    /// Marks a task as "Won't Do" — a terminal state distinct from completion.
    /// A Won't Do task must never fire a reminder (REQ-TASK-007).
    func setWontDo(_ wontDo: Bool, for task: TaskItem) {
        task.status = wontDo ? .wontDo : .normal
        task.modifiedAt = .now
        save()
        refresh()
        pruneSelection()

        if wontDo {
            // Cancels the current occurrence and sweeps every other occurrence index
            // this task may have been scheduled under; also bumps the epoch so an
            // in-flight scheduling Task cannot bring the reminder back (REQ-TASK-007).
            cancelReminders(for: task)
        } else {
            // Reopening restores the reminders the task had before it was abandoned.
            scheduleReminderIfNeeded(for: task)
        }
    }

    func setRecurrence(_ rule: RecurrenceRule?, for task: TaskItem) {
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
    }

    func setReminder(_ minutes: Int?, for task: TaskItem) {
        task.reminderMinutesBefore = minutes
        task.reminderOffsets = minutes.map { [$0] } ?? []
        task.modifiedAt = .now
        save()
        refresh()

        guard minutes != nil else {
            cancelReminders(for: task)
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
        let normalized = Array(Set(offsets.filter { $0 >= 0 })).sorted()
        task.reminderOffsets = normalized
        task.reminderMinutesBefore = normalized.first
        task.modifiedAt = .now
        save()
        refresh()

        guard !normalized.isEmpty else {
            cancelReminders(for: task)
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
        syncTaskTagJoin(for: task)
        task.modifiedAt = .now
        save()
        refresh()
    }

    func addTag(_ raw: String, to task: TaskItem) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        guard !task.tags.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) else {
            return
        }
        task.tags.append(trimmed)
        ensureTagsExist([trimmed])
        syncTaskTagJoin(for: task)
        task.modifiedAt = .now
        save()
        refresh()
    }

    func removeTag(_ tag: String, from task: TaskItem) {
        task.tags.removeAll { $0.caseInsensitiveCompare(tag) == .orderedSame }
        syncTaskTagJoin(for: task)
        task.modifiedAt = .now
        save()
        refresh()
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

    // MARK: - TaskTag join

    /// Every tag name indexed for a task. Mirrors `task.tags` by construction; read
    /// `task.tags` for display and use this only for query-side work.
    func tagNames(for taskID: UUID) -> [String] {
        taskTagRows(taskID: taskID).map(\.tagName)
    }

    /// All `(taskID, tagName)` pairs in the store, for export and diagnostics.
    var taskTagPairs: [(taskID: UUID, tagName: String)] {
        let rows = (try? context.fetch(FetchDescriptor<TaskTag>())) ?? []
        return rows.map { ($0.taskID, $0.tagName) }
    }

    private func taskTagRows(taskID: UUID) -> [TaskTag] {
        var descriptor = FetchDescriptor<TaskTag>(sortBy: [SortDescriptor(\.createdAt)])
        descriptor.predicate = #Predicate<TaskTag> { $0.taskID == taskID }
        return (try? context.fetch(descriptor)) ?? []
    }

    /// Indexes a freshly created task's tags. Does not save; callers save once.
    /// Duplicate spellings of the same tag collapse so the `(taskID, tagName)` pair
    /// really is unique.
    private func insertTaskTagRows(for task: TaskItem) {
        let taskID = task.id
        var seen = Set<String>()
        for raw in task.tags {
            let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty, seen.insert(name.lowercased()).inserted else { continue }
            context.insert(TaskTag(taskID: taskID, tagName: name))
        }
    }

    /// Makes one task's join rows agree with `task.tags`. Idempotent: a task whose
    /// tags did not change writes nothing.
    private func syncTaskTagJoin(for task: TaskItem) {
        guard !task.isDeleted else { return }
        syncTaskTagJoin(for: task, existing: taskTagRows(taskID: task.id))
    }

    /// Same, with the rows supplied by the caller so a whole-store reconcile can share
    /// one fetch instead of issuing one query per task.
    private func syncTaskTagJoin(for task: TaskItem, existing rows: [TaskTag]) {
        let taskID = task.id
        let desired = task.tags
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        var present = Set<String>()
        for row in rows {
            guard let match = desired.first(where: {
                $0.caseInsensitiveCompare(row.tagName) == .orderedSame
            }) else {
                context.delete(row)
                continue
            }
            // The row mirrors the task's spelling, so a rename ("Urgent" → "URGENT")
            // does not leave a stale label in the index.
            if row.tagName != match { row.tagName = match }
            present.insert(row.tagName.lowercased())
        }
        for name in desired where !present.contains(name.lowercased()) {
            context.insert(TaskTag(taskID: taskID, tagName: name))
            present.insert(name.lowercased())
        }
    }

    /// Drops every join row of one task. Hard-deletion paths only — a soft-deleted
    /// task keeps its rows so restoring it also restores its tags.
    private func deleteTaskTagRows(taskID: UUID) {
        for row in taskTagRows(taskID: taskID) {
            context.delete(row)
        }
    }

    /// Drops every join row of one tag, across every task that carried it.
    private func deleteTaskTagRows(tagName: String) {
        let rows = (try? context.fetch(FetchDescriptor<TaskTag>())) ?? []
        for row in rows where row.tagName.caseInsensitiveCompare(tagName) == .orderedSame {
            context.delete(row)
        }
    }

    /// Rebuilds the whole join table from `TaskItem.tags` and removes orphans.
    ///
    /// Runs once per launch so a store written before the join table existed is
    /// backfilled, and again after undo/redo (which restores `tags` from snapshots).
    /// One fetch for all rows, one pass over the tasks: no per-task queries.
    func reconcileTaskTagJoins() {
        let allRows = (try? context.fetch(FetchDescriptor<TaskTag>())) ?? []
        var rowsByTask: [UUID: [TaskTag]] = [:]
        for row in allRows {
            rowsByTask[row.taskID, default: []].append(row)
        }

        var liveTaskIDs = Set<UUID>()
        for task in tasks where !task.isDeleted {
            liveTaskIDs.insert(task.id)
            syncTaskTagJoin(for: task, existing: rowsByTask[task.id] ?? [])
        }

        // Rows pointing at a task that no longer exists.
        for row in allRows where !liveTaskIDs.contains(row.taskID) {
            context.delete(row)
        }

        save()
    }

    // MARK: - Repeat exceptions

    /// Every exception recorded for a series, oldest first.
    func repeatExceptions(for seriesID: UUID) -> [RepeatException] {
        repeatExceptions.filter { $0.seriesID == seriesID }
    }

    @discardableResult
    func addRepeatException(
        seriesID: UUID,
        taskID: UUID,
        originalDate: Date,
        kind: RepeatExceptionKind,
        newDate: Date? = nil
    ) -> RepeatException {
        let exception = insertRepeatException(
            seriesID: seriesID,
            taskID: taskID,
            originalDate: originalDate,
            kind: kind,
            newDate: newDate
        )
        save()
        refresh()
        return exception
    }

    /// Inserts without saving so composite operations can batch their writes.
    private func insertRepeatException(
        seriesID: UUID,
        taskID: UUID,
        originalDate: Date,
        kind: RepeatExceptionKind,
        newDate: Date? = nil
    ) -> RepeatException {
        let exception = RepeatException(
            seriesID: seriesID,
            taskID: taskID,
            originalDate: originalDate,
            kind: kind,
            newDate: newDate
        )
        context.insert(exception)
        return exception
    }

    func updateRepeatException(
        _ exception: RepeatException,
        kind: RepeatExceptionKind,
        newDate: Date?
    ) {
        guard !exception.isDeleted else { return }
        exception.kind = kind
        exception.newDate = newDate
        exception.modifiedAt = .now
        save()
        refresh()
    }

    func deleteRepeatException(_ exception: RepeatException) {
        guard !exception.isDeleted else { return }
        context.delete(exception)
        save()
        refresh()
    }

    /// Moves `startDate` by the same number of *calendar days* the due date moved, so
    /// the start keeps its wall-clock time instead of drifting by the raw interval
    /// (which would turn 09:00 into 08:00 around a DST transition or a time change).
    private func shiftStartDate(of task: TaskItem, from original: Date, to newDate: Date) {
        guard let start = task.startDate else { return }
        let calendar = Calendar.current
        let days = calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: original),
            to: calendar.startOfDay(for: newDate)
        ).day ?? 0
        guard days != 0,
              let shifted = calendar.date(byAdding: .day, value: days, to: start) else { return }
        task.startDate = shifted
    }

    /// "Skip this occurrence" (REQ-REC-006).
    ///
    /// The current instance advances to the next valid occurrence and the skipped
    /// date is recorded as an `exdate`, so the series keeps its own grid and future
    /// completions never recreate the skipped occurrence.
    ///
    /// Returns `false` when the task is not part of a repeating series, or when the
    /// skipped occurrence was the last one (nothing to advance to).
    @discardableResult
    func skipOccurrence(of task: TaskItem) -> Bool {
        guard !task.isTrashed,
              let rule = task.recurrenceRule,
              let seriesID = task.seriesID,
              let original = task.dueDate else { return false }

        let engine = RecurrenceEngine(calendar: .current, timeZone: .current)
        let existing = repeatExceptions(for: seriesID).map(\.exception)
        guard let next = engine.nextOccurrence(
            after: original,
            rule: rule,
            anchor: original,
            exceptions: existing + [.exdate(original)]
        ) else { return false }

        _ = insertRepeatException(
            seriesID: seriesID,
            taskID: task.id,
            originalDate: original,
            kind: .exdate
        )

        // The old occurrence's notifications are keyed by the old occurrence index;
        // cancel them before the index moves or they would outlive the occurrence.
        cancelReminders(for: task)

        task.dueDate = next
        shiftStartDate(of: task, from: original, to: next)
        task.occurrenceIndex += 1
        task.modifiedAt = .now
        save()
        refresh()
        scheduleReminderIfNeeded(for: task)
        return true
    }

    /// "Only this occurrence" (REQ-REC-005): the instance moves, the series does not.
    /// The override keeps the original date so the next completion still advances from
    /// where the series expected this occurrence to be.
    @discardableResult
    func overrideOccurrence(of task: TaskItem, to newDate: Date) -> RepeatException? {
        guard !task.isTrashed,
              let seriesID = task.seriesID,
              let original = task.dueDate else { return nil }

        let exception = insertRepeatException(
            seriesID: seriesID,
            taskID: task.id,
            originalDate: original,
            kind: .override,
            newDate: newDate
        )

        task.dueDate = newDate
        shiftStartDate(of: task, from: original, to: newDate)
        task.modifiedAt = .now
        save()
        refresh()
        scheduleReminderIfNeeded(for: task)
        return exception
    }

    /// "This and following" (REQ-REC-005): the occurrence at `task.dueDate` becomes
    /// the first occurrence of a new series, and the old series ends there.
    /// The remaining `count` carries over; `until` is untouched.
    ///
    /// Returns the new series identifier, or `nil` when the task is not repeating or
    /// the series has no occurrences left after the split.
    @discardableResult
    func splitSeries(at task: TaskItem) -> UUID? {
        guard !task.isTrashed,
              let rule = task.recurrenceRule,
              let oldSeriesID = task.seriesID else { return nil }

        _ = insertRepeatException(
            seriesID: oldSeriesID,
            taskID: task.id,
            originalDate: task.dueDate ?? .now,
            kind: .split
        )

        var nextRule = rule
        if let count = rule.count {
            let remaining = count - task.occurrenceIndex
            guard remaining > 0 else {
                // Nothing follows the split: the series simply ends here.
                task.recurrenceRule = nil
                task.seriesID = nil
                task.occurrenceIndex = 0
                task.modifiedAt = .now
                save()
                refresh()
                return nil
            }
            nextRule.count = remaining
        }

        let newSeriesID = UUID()
        task.recurrenceRule = nextRule
        task.seriesID = newSeriesID
        task.occurrenceIndex = 0
        task.modifiedAt = .now
        save()
        refresh()
        return newSeriesID
    }

    // MARK: - Bulk operations

    /// Completes or reopens every task as one undoable change.
    func bulkSetCompleted(_ items: [TaskItem], completed: Bool) {
        let targets = items.filter { $0.isCompleted != completed }
        guard !targets.isEmpty else { return }

        for task in targets {
            if completed {
                task.completedAt = .now
                task.wontDoAt = nil
                cancelReminders(for: task)
                if let rule = task.recurrenceRule {
                    _ = scheduleNextOccurrence(for: task, rule: rule, completedAt: .now)
                }
            } else {
                // "Reopen" means "make it a normal task again", so a Won't Do entry
                // must not stay abandoned.
                task.completedAt = nil
                task.wontDoAt = nil
            }
            task.modifiedAt = .now
        }

        save()
        refresh()
        pruneSelection()
    }

    /// Moves every task to the same list as one undoable change.
    func bulkMove(_ items: [TaskItem], toProjectID: UUID?) {
        let targets = items.filter { $0.projectID != toProjectID }
        guard !targets.isEmpty else { return }

        for task in targets {
            task.projectID = toProjectID
            task.modifiedAt = .now
        }

        save()
        refresh()
    }

    /// Moves every task to the Trash as one undoable change.
    func bulkSoftDelete(_ items: [TaskItem]) {
        let targets = items.filter { !$0.isTrashed }
        guard !targets.isEmpty else { return }

        for task in targets {
            task.deletedAt = .now
            task.modifiedAt = .now
            cancelReminders(for: task)
            if selectedTaskID == task.id { selectedTaskID = nil }
        }

        save()
        refresh()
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
        guard !isFilterNameTaken(trimmed, excluding: nil) else { return nil }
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
            // REQ-FLT-002: filter names are unique. A rename that would collide with
            // another filter (case-insensitively) is rejected outright.
            guard !isFilterNameTaken(trimmed, excluding: filter.id) else { return }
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

    private func isFilterNameTaken(_ name: String, excluding id: UUID?) -> Bool {
        filters.contains {
            $0.id != id && $0.name.caseInsensitiveCompare(name) == .orderedSame
        }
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

    /// Deletes a list. Its tasks go to the Trash **with their `projectID` intact**, so
    /// restoring them puts them back in the list (and the list itself can be restored
    /// by undo). REQ-TASK-008 / REQ-DAT-002.
    func deleteProject(_ project: ProjectItem) {
        guard !project.isDeleted else { return }
        let projectSnapshot = project.snapshot
        let sectionSnapshots = sections(for: project.id).map(\.snapshot)
        let affected = tasks.filter { $0.projectID == project.id }
        let taskChanges: [(id: UUID, before: TaskSnapshot?)] = affected.map { ($0.id, $0.snapshot) }

        withAutoUndoSuppressed {
            for task in affected {
                task.deletedAt = .now
                task.modifiedAt = .now
                cancelReminders(for: task)
                if selectedTaskID == task.id { selectedTaskID = nil }
            }
            for section in sections(for: project.id) {
                context.delete(section)
            }
            context.delete(project)
            save()
            refresh()
        }

        undoStack.register(
            UndoableChange(
                name: "Delete list",
                undo: { [weak self] in
                    guard let self else { return }
                    self.applySnapshots(taskChanges.map { ($0.id, $0.before) })
                    self.restore(projectSnapshot, sections: sectionSnapshots)
                },
                redo: { [weak self] in
                    guard let self else { return }
                    self.withAutoUndoSuppressed {
                        for task in self.tasks where task.projectID == projectSnapshot.id {
                            task.deletedAt = .now
                            task.modifiedAt = .now
                        }
                        for section in self.sections(for: projectSnapshot.id) {
                            self.context.delete(section)
                        }
                        if let project = self.projects.first(where: { $0.id == projectSnapshot.id }) {
                            self.context.delete(project)
                        }
                        self.save()
                        self.refresh()
                    }
                }
            )
        )
        undoRevision += 1
    }

    private func restore(_ snapshot: ProjectSnapshot, sections: [SectionSnapshot]) {
        withAutoUndoSuppressed {
            context.insert(ProjectItem(snapshot: snapshot))
            for section in sections {
                context.insert(SectionItem(snapshot: section))
            }
            save()
            refresh()
        }
    }

    func deleteTag(_ tag: TagItem) {
        guard !tag.isDeleted else { return }
        let tagSnapshot = tag.snapshot
        let affected = tasks.filter {
            $0.tags.contains { $0.caseInsensitiveCompare(tag.name) == .orderedSame }
        }
        let taskChanges: [(id: UUID, before: TaskSnapshot?)] = affected.map { ($0.id, $0.snapshot) }

        withAutoUndoSuppressed {
            for task in affected {
                task.tags.removeAll { $0.caseInsensitiveCompare(tag.name) == .orderedSame }
                syncTaskTagJoin(for: task)
                task.modifiedAt = .now
            }
            deleteTaskTagRows(tagName: tag.name)
            context.delete(tag)
            save()
            refresh()
        }

        undoStack.register(
            UndoableChange(
                name: "Delete tag",
                undo: { [weak self] in
                    guard let self else { return }
                    self.applySnapshots(taskChanges.map { ($0.id, $0.before) })
                    self.withAutoUndoSuppressed {
                        self.context.insert(TagItem(snapshot: tagSnapshot))
                        self.save()
                        self.refresh()
                    }
                },
                redo: { [weak self] in
                    guard let self else { return }
                    self.withAutoUndoSuppressed {
                        for task in self.tasks {
                            task.tags.removeAll {
                                $0.caseInsensitiveCompare(tagSnapshot.name) == .orderedSame
                            }
                            self.syncTaskTagJoin(for: task)
                        }
                        self.deleteTaskTagRows(tagName: tagSnapshot.name)
                        if let tag = self.tags.first(where: { $0.id == tagSnapshot.id }) {
                            self.context.delete(tag)
                        }
                        self.save()
                        self.refresh()
                    }
                }
            )
        )
        undoRevision += 1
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

    /// Lists that sit at the top level of the sidebar.
    var ungroupedProjects: [ProjectItem] {
        projects.filter { $0.groupID == nil }
    }

    /// Lists that belong to a folder.
    func projects(in group: ProjectGroup) -> [ProjectItem] {
        projects.filter { $0.groupID == group.id }
    }

    /// Lists that belong to `groupID`; `nil` means "top level".
    func projects(inGroup groupID: UUID?) -> [ProjectItem] {
        projects.filter { $0.groupID == groupID }
    }

    /// Moves a list into a folder, or out of every folder when `group` is `nil`.
    /// Moving to the folder the list already sits in is a no-op.
    func moveProject(_ project: ProjectItem, toGroup group: ProjectGroup?) {
        let destination = group?.id
        guard project.groupID != destination else { return }

        let previousGroupID = project.groupID
        let projectID = project.id
        project.groupID = destination
        save()
        refresh()

        undoStack.register(
            UndoableChange(
                name: "Move list",
                undo: { [weak self] in
                    guard let self,
                          let project = self.projects.first(where: { $0.id == projectID }) else { return }
                    self.withAutoUndoSuppressed {
                        project.groupID = previousGroupID
                        self.save()
                        self.refresh()
                    }
                },
                redo: { [weak self] in
                    guard let self,
                          let project = self.projects.first(where: { $0.id == projectID }) else { return }
                    self.withAutoUndoSuppressed {
                        project.groupID = destination
                        self.save()
                        self.refresh()
                    }
                }
            )
        )
        undoRevision += 1
    }

    /// Renames a folder. An empty or unchanged name is a no-op.
    func renameProjectGroup(_ group: ProjectGroup, to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != group.name else { return }
        group.name = trimmed
        group.modifiedAt = .now
        save()
        refresh()
    }

    /// Collapses or expands a folder in the sidebar. The flag is persisted so the
    /// tree looks the same after a relaunch, exactly like TickTick's disclosure
    /// triangles.
    func setGroupCollapsed(_ collapsed: Bool, for group: ProjectGroup) {
        guard group.isCollapsed != collapsed else { return }
        group.isCollapsed = collapsed
        group.modifiedAt = .now
        save()
        refresh()
    }

    /// Dissolves a folder. The lists inside are never deleted: they move back to the
    /// top level of the sidebar, which is the non-destructive branch of TickTick's
    /// "dissolve group" action.
    func dissolveProjectGroup(_ group: ProjectGroup) {
        let groupID = group.id
        let orphaned = projects.filter { $0.groupID == groupID }
        for project in orphaned {
            project.groupID = nil
        }
        context.delete(group)
        save()
        refresh()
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
        guard !section.isDeleted else { return }
        let sectionSnapshot = section.snapshot
        let affected = tasks.filter { $0.sectionID == section.id }
        let taskChanges: [(id: UUID, before: TaskSnapshot?)] = affected.map { ($0.id, $0.snapshot) }

        withAutoUndoSuppressed {
            for task in affected {
                task.sectionID = nil
                task.modifiedAt = .now
            }
            context.delete(section)
            save()
            refresh()
        }

        undoStack.register(
            UndoableChange(
                name: "Delete section",
                undo: { [weak self] in
                    guard let self else { return }
                    self.applySnapshots(taskChanges.map { ($0.id, $0.before) })
                    self.withAutoUndoSuppressed {
                        self.context.insert(SectionItem(snapshot: sectionSnapshot))
                        self.save()
                        self.refresh()
                    }
                },
                redo: { [weak self] in
                    guard let self else { return }
                    self.withAutoUndoSuppressed {
                        for task in self.tasks where task.sectionID == sectionSnapshot.id {
                            task.sectionID = nil
                        }
                        if let section = self.sections(for: sectionSnapshot.projectID)
                            .first(where: { $0.id == sectionSnapshot.id }) {
                            self.context.delete(section)
                        }
                        self.save()
                        self.refresh()
                    }
                }
            )
        )
        undoRevision += 1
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

    /// REQ-TASK-007: the single gate that decides whether a task may hold reminders.
    ///
    /// Completed, Won't Do and trashed tasks must never fire. Every scheduling path
    /// (`scheduleReminderIfNeeded`, `scheduleReminder`, `syncReminders`) goes through
    /// this predicate so the rule cannot drift between them.
    func canScheduleReminders(for task: TaskItem) -> Bool {
        !task.isCompleted && !task.isTrashed && task.status != .wontDo
    }

    func scheduleReminderIfNeeded(for task: TaskItem) {
        guard canScheduleReminders(for: task),
              !task.effectiveReminderOffsets.isEmpty,
              task.dueDate != nil else { return }

        let taskID = task.id
        let epoch = reminderEpochs[taskID, default: 0]

        // The work happens on a later main-actor turn, so the task may have been
        // abandoned, completed, trashed or rescheduled in between. Everything is
        // re-read here rather than captured above, and the epoch is checked again
        // after scheduling in case a cancellation ran while the request was in flight.
        Task { @MainActor in
            guard epoch == self.reminderEpochs[taskID, default: 0],
                  self.canScheduleReminders(for: task) else { return }
            let offsets = task.effectiveReminderOffsets
            guard !offsets.isEmpty, let dueDate = task.dueDate else { return }

            await ReminderService.shared.schedule(
                taskID: taskID,
                title: task.title,
                dueDate: dueDate,
                offsets: offsets,
                isAllDay: task.isAllDay,
                occurrenceIndex: task.occurrenceIndex
            )

            if epoch != self.reminderEpochs[taskID, default: 0] {
                await ReminderService.shared.cancelAll(taskID: taskID)
            }
        }
    }

    /// Marks a task's reminders as cancelled so an in-flight scheduling `Task` cannot
    /// resurrect them, then removes every pending request for the task.
    private func cancelReminders(for task: TaskItem) {
        reminderEpochs[task.id, default: 0] += 1
        ReminderService.shared.cancel(taskID: task.id, occurrenceIndex: task.occurrenceIndex)
        let taskID = task.id
        Task { @MainActor in await ReminderService.shared.cancelAll(taskID: taskID) }
    }

    private func scheduleReminder(for task: TaskItem) async {
        let offsets = task.effectiveReminderOffsets
        guard canScheduleReminders(for: task),
              !offsets.isEmpty,
              let dueDate = task.dueDate else { return }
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
    /// Won't Do and trashed tasks are skipped: neither may fire a reminder.
    func syncReminders() async {
        await refreshNotificationStatus()
        guard notificationStatus == .authorized
                || notificationStatus == .provisional
        else {
            return
        }
        // `activeTasks` already drops the Trash; the gate also drops Won't Do and
        // completed tasks, so a launch can never resurrect an abandoned reminder.
        for task in activeTasks where canScheduleReminders(for: task) {
            await scheduleReminder(for: task)
        }
    }
}

extension TaskFilter {
    /// "Show Completed" is meaningful in these views (PRD P0-09 AC5).
    var supportsShowCompleted: Bool {
        switch self {
        case .all, .search, .project, .tag, .savedFilter: true
        default: false
        }
    }
}
