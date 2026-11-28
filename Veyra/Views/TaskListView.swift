import SwiftUI
import AppKit

struct TaskListView: View {
    @EnvironmentObject private var model: AppModel
    @FocusState private var searchFocused: Bool
    @FocusState private var listFocused: Bool

    /// "Won't Do" has its own archive (UI/UX gate M1.3-B §2.7), so the Completed list
    /// must not repeat abandoned rows.
    private var displayedTasks: [TaskItem] {
        if model.currentFilter == .completed {
            return model.filteredTasks.filter { $0.status != .wontDo }
        }
        return model.filteredTasks
    }

    /// Multi-selection lives in the view layer for M1.3-A: `AppModel` only owns the
    /// single `selectedTaskID` that drives the inspector (REQ-VIEW-002 AC3).
    @State private var selectedIDs: Set<UUID> = []
    @State private var anchorIndex: Int?
    @State private var pendingBatchDeletion = false

    private var isMultiSelecting: Bool { selectedIDs.count > 1 }

    var body: some View {
        VStack(spacing: 0) {
            if isMultiSelecting {
                batchBar
                    .padding(.horizontal, 12)
                    .padding(.top, 8)
                    .padding(.bottom, 6)
            } else {
                searchField
                    .padding(.horizontal, 12)
                    .padding(.top, 8)
                    .padding(.bottom, 6)
            }

            if showsInlineAdd {
                InlineAddTaskRow(context: InlineAddContext.resolve(in: model)) { title in
                    createInlineTask(title)
                }
                .id(model.selection)
                .padding(.horizontal, 12)
                .padding(.bottom, 6)
            }

            list
        }
        .navigationTitle(listTitle)
        .navigationSubtitle(Text(isMultiSelecting ? batchSubtitle : taskCountSubtitle))
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                sortMenu
            }
        }
        .onAppear {
            if model.searchFocusRequest > 0 {
                focusSearch()
            }
        }
        .onChange(of: model.searchFocusRequest) { _, _ in
            focusSearch()
        }
        .confirmationDialog(
            VeyraL10n.text("task.batch.delete.confirm.title", en: "Move selected tasks to Trash?", zh: "将所选任务移入垃圾桶？"),
            isPresented: $pendingBatchDeletion,
            titleVisibility: .visible
        ) {
            Button("action.delete", role: .destructive) {
                batchDelete()
            }
            Button("action.cancel", role: .cancel) {
                pendingBatchDeletion = false
            }
        } message: {
            Text(
                String(
                    format: String(localized: "task.batch.delete.confirm.message"),
                    selectedIDs.count
                )
            )
        }
    }

    // MARK: - List

    private var list: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(Array(displayedTasks.enumerated()), id: \.element.id) { index, task in
                        TaskListRow(
                            task: task,
                            isMultiSelected: selectedIDs.contains(task.id),
                            onClick: { handleRowClick(task, at: index) }
                        )
                        .padding(.horizontal, 10)
                    }
                }
                .padding(.vertical, 8)
            }
            .background(VeyraTheme.windowBackground)
            .focusable()
            .focusEffectDisabled()
            .focused($listFocused)
            .onKeyPress(.downArrow) {
                moveSelection(1)
                return .handled
            }
            .onKeyPress(.upArrow) {
                moveSelection(-1)
                return .handled
            }
            .onKeyPress(.space) {
                toggleSelectionCompletion()
                return .handled
            }
            .onKeyPress("a") {
                // `onKeyPress(_:modifiers:)` is unavailable on macOS 14, so the
                // modifier is read from the current event (already imported via AppKit).
                guard NSApp.currentEvent?.modifierFlags.contains(.command) == true else {
                    return .ignored
                }
                selectAll()
                return .handled
            }
            .onKeyPress(.escape) {
                guard !selectedIDs.isEmpty else { return .ignored }
                clearSelection()
                return .handled
            }
            .onChange(of: model.selectedTaskID) { _, id in
                guard let id else { return }
                withAnimation(.easeOut(duration: 0.15)) {
                    proxy.scrollTo(id, anchor: .center)
                }
            }
            .onChange(of: model.searchText) { _, _ in
                model.pruneSelection()
                clearSelection()
            }
            .onChange(of: model.selection) { _, _ in
                clearSelection()
            }
            .onChange(of: displayedTasks.count) { _, _ in
                pruneMultiSelection()
            }
            .overlay {
                if displayedTasks.isEmpty {
                    emptyState
                }
            }
        }
    }

    // MARK: - Inline add

    /// The inline row is a capture affordance for list surfaces only. Completed and
    /// Won't Do are archives; Board is rendered by `BoardView`, not `TaskListView`.
    private var showsInlineAdd: Bool {
        guard !isMultiSelecting, !isSearching else { return false }
        return InlineAddContext.isAvailable(for: model.selection)
    }

    private func createInlineTask(_ rawTitle: String) {
        let trimmed = rawTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let context = InlineAddContext.resolve(in: model)
        model.addTask(
            title: trimmed,
            dueDate: context.dueDate,
            isAllDay: context.isAllDay,
            projectID: context.projectID,
            tags: context.tags
        )
    }

    // MARK: - Selection

    /// Modifier-aware click: plain = single select, ⌘ = toggle, ⇧ = range (REQ-VIEW-002).
    private func handleRowClick(_ task: TaskItem, at index: Int) {
        let flags = NSApp.currentEvent?.modifierFlags ?? []
        model.selectedTaskID = task.id

        if flags.contains(.shift), let anchor = anchorIndex {
            let lower = min(anchor, index)
            let upper = max(anchor, index)
            let ids = displayedTasks[lower...upper].map(\.id)
            selectedIDs = Set(ids)
            return
        }

        if flags.contains(.command) {
            if selectedIDs.contains(task.id) {
                selectedIDs.remove(task.id)
            } else {
                selectedIDs.insert(task.id)
            }
            if selectedIDs.count == 1, let only = selectedIDs.first {
                model.selectedTaskID = only
            }
            anchorIndex = index
            return
        }

        anchorIndex = index
        if !selectedIDs.isEmpty { selectedIDs = [] }
    }

    private func selectAll() {
        let tasks = displayedTasks
        guard !tasks.isEmpty else { return }
        selectedIDs = Set(tasks.map(\.id))
        if let first = tasks.first {
            model.selectedTaskID = first.id
            anchorIndex = 0
        }
    }

    private func clearSelection() {
        selectedIDs = []
        anchorIndex = nil
    }

    /// Tasks can disappear (batch complete, delete); drop ids that are no longer listed.
    private func pruneMultiSelection() {
        let visible = Set(displayedTasks.map(\.id))
        let stale = selectedIDs.subtracting(visible)
        guard !stale.isEmpty else { return }
        selectedIDs = selectedIDs.intersection(visible)
    }

    private var selectedTasks: [TaskItem] {
        displayedTasks.filter { selectedIDs.contains($0.id) }
    }

    private func toggleSelectionCompletion() {
        if isMultiSelecting {
            TaskActions.complete(selectedTasks, model: model)
        } else {
            model.toggleSelectedTask()
        }
    }

    /// REQ-TASK-008 AC-1: the batch bar sends tasks to the Trash, never hard-deletes.
    private func batchDelete() {
        let tasks = selectedTasks
        pendingBatchDeletion = false
        TaskActions.delete(tasks, model: model)
        clearSelection()
    }

    private var batchSubtitle: String {
        String(
            format: String(localized: "task.batch.selected.format"),
            selectedIDs.count
        )
    }

    private var batchBar: some View {
        HStack(spacing: 10) {
            Text(verbatim: "\(selectedIDs.count)")
                .font(.system(size: 12, weight: .semibold).monospacedDigit())
                .foregroundStyle(VeyraTheme.accent)
            Text(VeyraL10n.text("task.batch.selected", en: "selected", zh: "项已选"))
                .font(.system(size: 12))
                .foregroundStyle(.secondary)

            Spacer()

            Button {
                TaskActions.complete(selectedTasks, model: model)
                clearSelection()
            } label: {
                Label(
                    VeyraL10n.text("task.batch.complete", en: "Complete", zh: "完成"),
                    systemImage: "checkmark.circle"
                )
                .font(.system(size: 11, weight: .medium))
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .disabled(selectedTasks.allSatisfy(\.isCompleted))

            Menu {
                Button("detail.project.inbox") {
                    TaskActions.move(selectedTasks, toProject: nil, model: model)
                    clearSelection()
                }
                ForEach(model.projects, id: \.id) { project in
                    Button(project.name) {
                        TaskActions.move(selectedTasks, toProject: project.id, model: model)
                        clearSelection()
                    }
                }
            } label: {
                Label(
                    VeyraL10n.text("task.batch.move", en: "Move", zh: "移动"),
                    systemImage: "folder"
                )
                .font(.system(size: 11, weight: .medium))
            }
            .menuStyle(.borderedButton)
            .controlSize(.small)
            .fixedSize()

            Button(role: .destructive) {
                pendingBatchDeletion = true
            } label: {
                Label(
                    VeyraL10n.text("action.delete", en: "Delete", zh: "删除"),
                    systemImage: "trash"
                )
                .font(.system(size: 11, weight: .medium))
            }
            .buttonStyle(.bordered)
            .controlSize(.small)

            Button {
                clearSelection()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .semibold))
                    .frame(width: 20, height: 20)
            }
            .buttonStyle(.plain)
            .help(VeyraL10n.text("task.batch.clear", en: "Clear selection", zh: "取消选择"))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: VeyraRadius.control, style: .continuous)
                .fill(VeyraTheme.accentSoft)
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(batchSubtitle))
    }

    // MARK: - Search & chrome

    private func focusSearch() {
        guard model.searchFocusRequest > 0 else { return }
        DispatchQueue.main.async {
            searchFocused = true
            model.searchFocusRequest = 0
        }
    }

    private var taskCountSubtitle: String {
        let count = displayedTasks.count
        if count == 1 {
            return String(localized: "task.list.subtitle.one")
        }
        return String(format: String(localized: "task.list.subtitle.format"), count)
    }

    private func moveSelection(_ delta: Int) {
        let tasks = displayedTasks
        guard !tasks.isEmpty else { return }
        if let id = model.selectedTaskID,
           let index = tasks.firstIndex(where: { $0.id == id }) {
            let next = min(max(index + delta, 0), tasks.count - 1)
            model.selectedTaskID = tasks[next].id
        } else {
            model.selectedTaskID = tasks[delta > 0 ? 0 : tasks.count - 1].id
        }
        // Arrow keys always collapse a range selection onto the new single selection.
        if !selectedIDs.isEmpty { selectedIDs = [] }
    }

    private var listTitle: String {
        if case .savedFilter(let id) = model.currentFilter,
           let filter = model.filters.first(where: { $0.id == id }) {
            return filter.name
        }

        switch model.currentFilter {
        case .project(let id):
            return model.projects.first(where: { $0.id == id })?.name
                ?? String(localized: "sidebar.projects")
        case .tag(let name):
            return "#\(name)"
        default:
            return model.currentFilter.localizedTitle
        }
    }

    private var isSearching: Bool {
        if case .search = model.currentFilter { return true }
        return false
    }

    @ViewBuilder
    private var emptyState: some View {
        if case .savedFilter = model.currentFilter {
            EmptyStateView(
                title: String(localized: "filter.empty.title"),
                subtitle: String(localized: "filter.empty.subtitle"),
                systemImage: "line.3.horizontal.decrease.circle"
            )
        } else if model.currentFilter == .completed {
            EmptyStateView(
                title: String(localized: "task.empty.completed.title"),
                subtitle: String(localized: "task.empty.completed.subtitle"),
                systemImage: "checkmark.circle"
            )
        } else if model.currentFilter == .wontDo {
            EmptyStateView(
                title: String(localized: "task.empty.wontDo.title"),
                subtitle: String(localized: "task.empty.wontDo.subtitle"),
                systemImage: "nosign"
            )
        } else if model.currentFilter == .tomorrow {
            EmptyStateView(
                title: String(localized: "task.empty.tomorrow.title"),
                subtitle: String(localized: "task.empty.tomorrow.subtitle"),
                systemImage: "arrow.right.circle"
            )
        } else if isSearching {
            EmptyStateView(
                title: String(localized: "task.empty.search.title"),
                subtitle: String(localized: "task.empty.search.subtitle"),
                systemImage: "magnifyingglass"
            )
        } else {
            EmptyStateView(
                title: String(localized: "task.empty.title"),
                subtitle: String(localized: "task.empty.subtitle"),
                systemImage: "checklist",
                actionTitle: String(localized: "action.newTask")
            ) {
                model.showingNewTask = true
            }
        }
    }

    private var searchField: some View {
        HStack(spacing: 7) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)

            TextField("task.search.prompt", text: $model.searchText)
                .textFieldStyle(.plain)
                .font(.system(size: 12))
                .focused($searchFocused)
                .frame(maxWidth: .infinity)
                .accessibilityLabel(Text("toolbar.search"))
                .accessibilityIdentifier("search.field")

            if !model.searchText.isEmpty {
                Button {
                    model.searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("action.cancel"))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .frame(maxWidth: 360, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: VeyraRadius.control, style: .continuous)
                .fill(Color.primary.opacity(0.06))
        )
    }

    private var sortMenu: some View {
        Menu {
            Picker("toolbar.sortBy", selection: $model.sort.option) {
                ForEach(TaskSortOption.allCases, id: \.self) { option in
                    Text(option.localizedTitle).tag(option)
                }
            }

            Picker("toolbar.direction", selection: $model.sort.direction) {
                Text("toolbar.ascending").tag(TaskSortDirection.ascending)
                Text("toolbar.descending").tag(TaskSortDirection.descending)
            }
        } label: {
            Label("toolbar.sort", systemImage: "arrow.up.arrow.down")
        }
        .help("toolbar.sort.help")
        .accessibilityLabel(Text("toolbar.sort"))
    }

}

// MARK: - Inline add context

/// The list the inline "Add task" row creates into. It mirrors the sidebar selection
/// so typing in Today lands in Today, typing in a list lands in that list, and typing
/// in a tag applies the tag.
struct InlineAddContext: Equatable {
    var projectID: UUID?
    var tags: [String] = []
    var dueDate: Date?
    var isAllDay = false
    var label: String = ""

    /// Archives and standalone modules do not get an inline capture row.
    static func isAvailable(for selection: SidebarSelection) -> Bool {
        switch selection {
        case .completed, .wontDo, .archivedProjects, .summary, .matrix, .habit, .focus, .countdown:
            return false
        default:
            return true
        }
    }

    @MainActor
    static func resolve(in model: AppModel, calendar: Calendar = .current) -> InlineAddContext {
        func nineOClock(daysFromToday: Int) -> Date? {
            let start = calendar.startOfDay(for: .now)
            let day = calendar.date(byAdding: .day, value: daysFromToday, to: start) ?? start
            return calendar.date(bySettingHour: 9, minute: 0, second: 0, of: day)
        }

        let inboxLabel = String(localized: "sidebar.inbox")

        switch model.selection {
        case .project(let id):
            let name = model.projects.first(where: { $0.id == id })?.name ?? ""
            return InlineAddContext(projectID: id, label: name)

        case .tag(let id):
            let name = model.tags.first(where: { $0.id == id })?.name ?? ""
            return InlineAddContext(
                tags: name.isEmpty ? [] : [name],
                label: name.isEmpty ? "" : "#\(name)"
            )

        case .today:
            return InlineAddContext(
                dueDate: nineOClock(daysFromToday: 0),
                label: String(localized: "sidebar.today")
            )

        case .tomorrow:
            return InlineAddContext(
                dueDate: nineOClock(daysFromToday: 1),
                label: String(localized: "sidebar.tomorrow")
            )

        case .upcoming:
            // "Upcoming" starts tomorrow, so a task created here is due tomorrow.
            return InlineAddContext(
                dueDate: nineOClock(daysFromToday: 1),
                label: String(localized: "sidebar.upcoming")
            )

        case .filter:
            // A saved filter cannot be inverted into a task; the row is honest that
            // the task lands in the Inbox.
            return InlineAddContext(label: inboxLabel)

        default:
            return InlineAddContext(label: inboxLabel)
        }
    }
}

// MARK: - Inline add row

/// Permanent capture row above the list (TickTick parity). Enter creates the task in
/// the current context and keeps focus so several tasks can be added in a row.
private struct InlineAddTaskRow: View {
    let context: InlineAddContext
    let onCreate: (String) -> Void

    @State private var title = ""
    @State private var isHovering = false
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "plus.circle")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(focused ? VeyraTheme.accent : Color.secondary)
                .frame(width: 18)

            TextField("task.inlineAdd.placeholder", text: $title)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .layoutPriority(1)
                .focused($focused)
                .onSubmit(submit)
                .accessibilityLabel(Text("task.inlineAdd.placeholder"))
                .accessibilityIdentifier("task.inlineAdd")

            if !title.isEmpty {
                Button {
                    title = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("action.cancel"))
            }

            if !context.label.isEmpty {
                Text(context.label)
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
                    .padding(.leading, 2)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: VeyraRadius.control, style: .continuous)
                .fill(Color.primary.opacity(focused ? 0.055 : (isHovering ? 0.04 : 0.02)))
        )
        .overlay(
            RoundedRectangle(cornerRadius: VeyraRadius.control, style: .continuous)
                .strokeBorder(
                    focused ? VeyraTheme.accent.opacity(0.55) : Color.clear,
                    lineWidth: 1.5
                )
        )
        .onHover { isHovering = $0 }
        .onExitCommand { title = "" }
        .animation(.easeOut(duration: 0.12), value: focused)
        .animation(.easeOut(duration: 0.12), value: isHovering)
    }

    private func submit() {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        onCreate(trimmed)
        title = ""
        focused = true
    }
}

// MARK: - List row wrapper

/// Keeps `TaskListView.body` small enough for the type checker and gives every row
/// the same click / context-menu wiring.
private struct TaskListRow: View {
    let task: TaskItem
    let isMultiSelected: Bool
    let onClick: () -> Void

    var body: some View {
        Button(action: onClick) {
            TaskRowView(task: task, isMultiSelected: isMultiSelected)
        }
        .buttonStyle(.plain)
        .focusable(false)
        .contextMenu {
            TaskRowMenu(task: task)
        }
        .id(task.id)
    }
}

/// Right-click menu for a task row: the keyboard-reachable equivalent of the hover
/// action bar (REQ-VIEW-006 AC2).
private struct TaskRowMenu: View {
    @EnvironmentObject private var model: AppModel
    let task: TaskItem

    var body: some View {
        if task.status == .wontDo {
            // REQ-TASK-007 AC-2: a Won't Do task is reopened, never "completed".
            Button {
                model.setWontDo(false, for: task)
            } label: {
                Label("task.wontDo.reopen", systemImage: "arrow.uturn.backward.circle")
            }
        } else {
            Button {
                model.toggleCompletion(task)
            } label: {
                Label(
                    task.isCompleted
                        ? VeyraL10n.text("task.row.incomplete", en: "Reopen", zh: "重新打开")
                        : VeyraL10n.text("task.row.complete", en: "Complete", zh: "完成"),
                    systemImage: task.isCompleted ? "arrow.uturn.backward.circle" : "checkmark.circle"
                )
            }

            if !task.isCompleted {
                Button {
                    model.setWontDo(true, for: task)
                } label: {
                    Label("task.wontDo", systemImage: "nosign")
                }
            }
        }

        Divider()

        Button {
            TaskActions.setDue(task, to: .now, model: model)
        } label: {
            Label(String(localized: "task.due.today"), systemImage: "sun.max")
        }

        Button {
            TaskActions.setDue(
                task,
                to: Calendar.current.date(byAdding: .day, value: 1, to: .now),
                model: model
            )
        } label: {
            Label(String(localized: "task.due.tomorrow"), systemImage: "arrow.right.circle")
        }

        Menu {
            Button("detail.project.inbox") {
                TaskActions.move(task, toProject: nil, model: model)
            }
            ForEach(model.projects, id: \.id) { project in
                Button(project.name) {
                    TaskActions.move(task, toProject: project.id, model: model)
                }
            }
        } label: {
            Label(
                VeyraL10n.text("task.moveTo", en: "Move to", zh: "移动到"),
                systemImage: "folder"
            )
        }

        Divider()

        Button {
            TaskActions.duplicate(task, model: model)
        } label: {
            Label(
                VeyraL10n.text("task.duplicate", en: "Duplicate", zh: "复制任务"),
                systemImage: "plus.square.on.square"
            )
        }

        Button {
            TaskActions.togglePin(task, model: model)
        } label: {
            Label(
                task.isPinned
                    ? VeyraL10n.text("task.unpin", en: "Unpin", zh: "取消置顶")
                    : VeyraL10n.text("detail.pin", en: "Pin", zh: "置顶"),
                systemImage: task.isPinned ? "pin.slash" : "pin"
            )
        }

        Divider()

        Button(role: .destructive) {
            model.requestDelete(task)
        } label: {
            Label(String(localized: "action.delete"), systemImage: "trash")
        }
    }
}

// MARK: - Task row

struct TaskRowView: View {
    @EnvironmentObject private var model: AppModel
    let task: TaskItem
    var isMultiSelected = false

    @State private var isHovering = false

    private var isSelected: Bool {
        model.selectedTaskID == task.id
    }

    private var isMarked: Bool {
        isSelected || isMultiSelected
    }

    /// Completed and Won't Do are both terminal states and share the muted row
    /// treatment (REQ-TASK-007 UI/UX); only the glyph differs.
    private var isTerminal: Bool {
        task.isCompleted || task.status == .wontDo
    }

    private var rowBackground: Color {
        if isSelected { return VeyraTheme.sidebarSelection }
        if isMultiSelected { return VeyraTheme.accentSoft.opacity(0.65) }
        if isHovering { return Color.primary.opacity(0.05) }
        return .clear
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            CheckboxButton(
                isCompleted: task.isCompleted,
                isWontDo: task.status == .wontDo,
                size: 20
            ) {
                if task.status == .wontDo {
                    model.setWontDo(false, for: task)
                } else {
                    model.toggleCompletion(task)
                }
            }
            .padding(.top, 1)

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Text(task.title)
                        .font(.system(size: 13.5, weight: isTerminal ? .regular : (isMarked ? .semibold : .medium)))
                        .strikethrough(isTerminal)
                        .foregroundStyle(isTerminal ? Color.secondary : Color.primary)
                        .lineLimit(2)

                    if task.isPinned {
                        Image(systemName: "pin.fill")
                            .font(.system(size: 9))
                            .foregroundStyle(VeyraTheme.accent)
                            .accessibilityLabel(Text("task.pinned"))
                    }

                    if task.recurrenceRule != nil {
                        Image(systemName: "repeat")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .accessibilityLabel(Text("task.repeat"))
                    }
                }

                HStack(spacing: 5) {
                    if let dueDate = task.dueDate {
                        DueChip(dueDate: dueDate, isAllDay: task.isAllDay, isCompleted: isTerminal)
                    }

                    if task.priority > 0 {
                        PriorityChip(priority: task.priority)
                    }

                    if let project = model.projects.first(where: { $0.id == task.projectID }) {
                        ProjectChip(project: project)
                    }

                    ForEach(task.tags.prefix(1), id: \.self) { tag in
                        TagChip(tag: tag)
                    }

                    if task.tags.count > 1 {
                        Text("+\(task.tags.count - 1)")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(minHeight: 52)
        .background(
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: VeyraRadius.control, style: .continuous)
                    .fill(rowBackground)

                // 2pt accent bar on selected rows (DESIGN §12.5 D-28).
                RoundedRectangle(cornerRadius: 1)
                    .fill(VeyraTheme.accent)
                    .frame(width: 2)
                    .padding(.vertical, 6)
                    .padding(.leading, 1)
                    .opacity(isMarked ? 1 : 0)
            }
        )
        .overlay(alignment: .trailing) {
            if isHovering {
                quickActionBar
                    .padding(.trailing, 6)
                    .transition(.opacity)
            }
        }
        .contentShape(Rectangle())
        .onHover { isHovering = $0 }
        .animation(.easeOut(duration: 0.14), value: isHovering)
        .animation(.easeOut(duration: 0.14), value: isMarked)
        .focusEffectDisabled()
        .accessibilityElement(children: .contain)
        .accessibilityLabel(accessibilityText)
        .accessibilityAddTraits(isMarked ? [.isSelected] : [])
        .accessibilityIdentifier("task.row.\(task.id.uuidString)")
    }

    // MARK: Quick actions (hover)

    private var quickActionBar: some View {
        HoverActionBar {
            if task.status == .wontDo {
                RowActionButton(
                    systemImage: "arrow.uturn.backward.circle",
                    label: "task.wontDo.reopen"
                ) {
                    model.setWontDo(false, for: task)
                }
            } else {
                RowActionButton(
                    systemImage: task.isCompleted ? "arrow.uturn.backward.circle" : "checkmark.circle",
                    label: task.isCompleted ? "task.row.incomplete" : "task.row.complete"
                ) {
                    model.toggleCompletion(task)
                }

                if !task.isCompleted {
                    RowActionButton(systemImage: "nosign", label: "task.wontDo") {
                        model.setWontDo(true, for: task)
                    }
                }
            }

            RowActionButton(systemImage: "sun.max", label: "task.due.today") {
                TaskActions.setDue(task, to: .now, model: model)
            }

            RowActionButton(systemImage: "arrow.right.circle", label: "task.due.tomorrow") {
                TaskActions.setDue(
                    task,
                    to: Calendar.current.date(byAdding: .day, value: 1, to: .now),
                    model: model
                )
            }

            Menu {
                Button("detail.project.inbox") {
                    TaskActions.move(task, toProject: nil, model: model)
                }
                ForEach(model.projects, id: \.id) { project in
                    Button(project.name) {
                        TaskActions.move(task, toProject: project.id, model: model)
                    }
                }
            } label: {
                Image(systemName: "folder")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 20, height: 20)
                    .contentShape(Rectangle())
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help(VeyraL10n.text("task.moveTo", en: "Move to another list", zh: "移动到其他清单"))
            .accessibilityLabel(Text(VeyraL10n.text("task.moveTo", en: "Move to another list", zh: "移动到其他清单")))

            RowActionButton(systemImage: "trash", isDestructive: true, label: "action.delete") {
                model.requestDelete(task)
            }
        }
    }

    private var accessibilityText: String {
        var parts = [task.title]
        if let dueDate = task.dueDate {
            parts.append(dueDate.formatted(date: .abbreviated, time: .shortened))
        }
        if task.priority > 0 {
            parts.append(VeyraTheme.priorityTitle(task.priority))
        }
        if let project = model.projects.first(where: { $0.id == task.projectID }) {
            parts.append(project.name)
        }
        if !task.tags.isEmpty {
            parts.append(task.tags.joined(separator: ", "))
        }
        return parts.joined(separator: ", ")
    }
}

// MARK: - Metadata chips

private struct DueChip: View {
    let dueDate: Date
    let isAllDay: Bool
    let isCompleted: Bool

    private var isToday: Bool { Calendar.current.isDateInToday(dueDate) }
    private var isTomorrow: Bool { Calendar.current.isDateInTomorrow(dueDate) }
    private var isOverdue: Bool {
        !isCompleted && !isToday && dueDate < Calendar.current.startOfDay(for: .now)
    }

    private var tint: Color {
        if isCompleted { return .secondary }
        if isOverdue { return VeyraTheme.priorityHigh }
        if isToday { return VeyraTheme.accent }
        if isTomorrow { return .teal }
        return .secondary
    }

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: isOverdue ? "exclamationmark.circle.fill" : "clock")
                .font(.system(size: 9))
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(Capsule().fill(tint.opacity(0.12)))
        .foregroundStyle(tint)
    }

    private var label: String {
        if isToday { return String(localized: "task.due.today") }
        if isTomorrow { return String(localized: "task.due.tomorrow") }
        if isOverdue { return String(localized: "task.due.overdue") }
        return dueDate.formatted(.dateTime.month(.abbreviated).day())
    }
}

private struct PriorityChip: View {
    let priority: Int

    var body: some View {
        let color = VeyraTheme.priorityColor(priority)
        HStack(spacing: 3) {
            Circle()
                .fill(color)
                .frame(width: 5, height: 5)
            Text(VeyraTheme.priorityTitle(priority))
                .font(.system(size: 10, weight: .medium))
                .lineLimit(1)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .background(Capsule().fill(color.opacity(0.11)))
        .foregroundStyle(color)
    }
}

private struct ProjectChip: View {
    let project: ProjectItem

    var body: some View {
        let color = VeyraTheme.projectColor(project.colorHex)
        HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 6, height: 6)
            Text(project.name)
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .background(Capsule().fill(Color.primary.opacity(0.05)))
    }
}

private struct TagChip: View {
    let tag: String

    var body: some View {
        let color = VeyraTheme.tagColor(tag)
        Text("#\(tag)")
            .font(.system(size: 10, weight: .medium))
            .lineLimit(1)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(Capsule().fill(color.opacity(0.11)))
            .foregroundStyle(color)
    }
}

// MARK: - Localized titles

extension TaskFilter {
    var localizedTitle: String {
        switch self {
        case .inbox: String(localized: "sidebar.inbox")
        case .today: String(localized: "sidebar.today")
        case .upcoming(let days):
            String(format: String(localized: "sidebar.upcoming.format"), days)
        case .all: String(localized: "sidebar.all")
        case .completed: String(localized: "sidebar.completed")
        case .project: String(localized: "sidebar.projects")
        case .tag(let tag): "#\(tag)"
        case .priority(let priority): VeyraTheme.priorityTitle(priority)
        case .search(let query):
            String(format: String(localized: "search.title.format"), query)
        case .savedFilter:
            // The list title resolves the actual `FilterItem` name (see `listTitle`).
            String(localized: "sidebar.filters")
        case .tomorrow:
            VeyraL10n.text("sidebar.tomorrow", en: "Tomorrow", zh: "明天")
        case .wontDo:
            VeyraL10n.text("sidebar.wontDo", en: "Won't Do", zh: "已放弃")
        }
    }
}

extension TaskSortOption {
    var localizedTitle: String {
        switch self {
        case .dueDate: String(localized: "sort.dueDate")
        case .priority: String(localized: "sort.priority")
        case .title: String(localized: "sort.title")
        case .created: String(localized: "sort.created")
        case .modified: String(localized: "sort.modified")
        case .sortOrder: String(localized: "sort.manual")
        }
    }
}


// MARK: - Trash

/// REQ-TASK-008: a restorable Trash instead of hard deletes.
struct TrashView: View {
    @EnvironmentObject private var model: AppModel

    @State private var pendingEmptyTrash = false
    @State private var pendingPermanentDeletion: TaskItem?

    private var tasks: [TaskItem] { model.trashedTasks }

    var body: some View {
        VStack(spacing: 0) {
            trashBar
                .padding(.horizontal, 12)
                .padding(.top, 8)
                .padding(.bottom, 6)

            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(tasks, id: \.id) { task in
                        TrashRow(task: task) {
                            pendingPermanentDeletion = task
                        }
                        .padding(.horizontal, 10)
                    }
                }
                .padding(.vertical, 8)
            }
            .background(VeyraTheme.windowBackground)
            .overlay {
                if tasks.isEmpty {
                    EmptyStateView(
                        title: String(localized: "trash.empty.title"),
                        subtitle: String(localized: "trash.empty.subtitle"),
                        systemImage: "trash"
                    )
                }
            }
        }
        .navigationTitle("sidebar.trash")
        .navigationSubtitle(Text(subtitle))
        .confirmationDialog(
            "trash.empty.confirm.title",
            isPresented: $pendingEmptyTrash,
            titleVisibility: .visible
        ) {
            Button("trash.empty", role: .destructive) {
                model.emptyTrash()
            }
            Button("action.cancel", role: .cancel) {
                pendingEmptyTrash = false
            }
        } message: {
            Text("trash.empty.confirm.message")
        }
        .confirmationDialog(
            "trash.deleteForever.confirm.title",
            isPresented: Binding(
                get: { pendingPermanentDeletion != nil },
                set: { if !$0 { pendingPermanentDeletion = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("trash.deleteForever", role: .destructive) {
                if let task = pendingPermanentDeletion {
                    model.permanentlyDeleteTask(task)
                }
                pendingPermanentDeletion = nil
            }
            Button("action.cancel", role: .cancel) {
                pendingPermanentDeletion = nil
            }
        } message: {
            Text("trash.deleteForever.confirm.message")
        }
    }

    private var subtitle: String {
        let count = tasks.count
        if count == 1 {
            return String(localized: "trash.subtitle.one")
        }
        return String(format: String(localized: "trash.subtitle.format"), count)
    }

    private var trashBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "trash")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)

            Text(VeyraL10n.text("trash.retention", en: "Tasks stay here until you delete them forever.", zh: "任务会保留在这里，直到你永久删除。"))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .lineLimit(1)

            Spacer()

            Button("trash.empty", role: .destructive) {
                pendingEmptyTrash = true
            }
            .controlSize(.small)
            .disabled(tasks.isEmpty)
        }
    }
}

private struct TrashRow: View {
    @EnvironmentObject private var model: AppModel
    let task: TaskItem
    let onDeleteForever: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "trash")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .frame(width: 20, height: 20)
                .padding(.top, 1)

            VStack(alignment: .leading, spacing: 4) {
                Text(task.title)
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(.secondary)
                    .strikethrough()
                    .lineLimit(2)

                if let deleted = task.deletedAt {
                    Text(
                        String(
                            format: String(localized: "trash.deletedOn.format"),
                            deleted.formatted(date: .abbreviated, time: .shortened)
                        )
                    )
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
                }
            }

            Spacer(minLength: 8)

            Button("trash.restore") {
                model.restoreTask(task)
            }
            .controlSize(.small)
            .buttonStyle(.bordered)

            Button(role: .destructive) {
                onDeleteForever()
            } label: {
                Image(systemName: "xmark.bin")
                    .font(.system(size: 11, weight: .semibold))
                    .frame(width: 22, height: 22)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .help("trash.deleteForever")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: VeyraRadius.control, style: .continuous)
                .fill(Color.primary.opacity(0.035))
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel(task.title)
    }
}
