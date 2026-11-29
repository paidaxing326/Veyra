import SwiftUI
import AppKit

struct TaskListView: View {
    @EnvironmentObject private var model: AppModel

    /// Owned by `ContentView`; the `...` menu switches list / board / timeline.
    @Binding var listMode: TaskListMode
    @AppStorage(SettingsKeys.fontSize) private var fontSize = "standard"
    @AppStorage(SettingsKeys.accent) private var accent = "indigo"
    @AppStorage(SettingsKeys.timeFormat) private var timeFormat = "24"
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
    /// IMP-05/06 "Print Task List" options panel.
    @State private var showingPrintOptions = false
    /// IMP-11 "Share Task" panel. The row context menu cannot present a sheet itself
    /// (SwiftUI tears the menu down before the presentation lands), so it asks this
    /// view to open it instead.
    @State private var shareTarget: TaskItem?
    @State private var showingShareSheet = false
    /// The synthetic "Ungrouped" bucket has no `SectionItem` row to persist its
    /// collapse state on, so it lives in `UserDefaults` keyed by list.
    @State private var ungroupedCollapsed = false
    /// `分组` dimension (TickTick's sibling to `排序`).
    @AppStorage(ListDisplaySettings.groupingKey) private var groupingRaw = TaskGrouping.none.rawValue
    /// Same key as `ContentView`, so the header toggle and the keyboard command agree.
    @AppStorage("sidebar.listCollapsed") private var listCollapsed = false
    @State private var collapsedBuckets: Set<String> = []
    @State private var showingAddSection = false
    @State private var showingShareList = false
    @State private var showingActivity = false
    @State private var newSectionName = ""

    private var grouping: TaskGrouping { TaskGrouping(rawValue: groupingRaw) ?? .none }

    private var groupedBuckets: [TaskGroupBucket] {
        guard grouping != .none, !showsSectionGroups else { return [] }
        var names: [UUID: String] = [:]
        for project in model.projects { names[project.id] = project.name }
        return TaskGroupingEngine.buckets(
            for: displayedTasks.map(\.snapshot),
            by: grouping,
            projectNames: names
        )
    }

    private var isMultiSelecting: Bool { selectedIDs.count > 1 }

    var body: some View {
        VStack(spacing: 0) {
            columnHeader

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
        // TickTick's window title is empty; the list name lives in a header row at
        // the top of the list column, next to sort and `…`. Putting them in the window
        // toolbar made every surface look the same and hid the commands.
        .navigationTitle("")
        .navigationSubtitle(Text(isMultiSelecting ? batchSubtitle : ""))
        .sheet(isPresented: $showingAddSection) {
            addSectionSheet
        }
        .sheet(isPresented: $showingShareList) {
            ShareListSheet(projectID: currentProjectID)
                .environmentObject(model)
        }
        .sheet(isPresented: $showingActivity) {
            ListActivityView(projectID: currentProjectID)
                .environmentObject(model)
        }
        .sheet(isPresented: $showingPrintOptions) {
            TaskListPrintOptionSheet()
                .environmentObject(model)
        }
        .sheet(isPresented: $showingShareSheet) {
            // Fall back to the selection: the row menu hands over an explicit task, the
            // toolbar button relies on whatever is selected.
            if let task = shareTarget ?? model.selectedTask {
                TaskShareSheet(
                    task: task,
                    checklist: model.subtasks(of: task),
                    listName: model.listName(of: task)
                )
                .environmentObject(model)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .veyraShareRequested)) { note in
            guard let id = note.object as? UUID,
                  let task = model.tasks.first(where: { $0.id == id }) else { return }
            shareTarget = task
            showingShareSheet = true
        }
        .onChange(of: listFocused) { _, focused in
            // ⌘P follows the surface that has focus, not the selection: clicking back
            // into the list must take print scope away from the detail pane.
            if focused { PrintRouting.shared.scope = .list }
        }
        .onAppear {
            // ⌘P prints the list while the list is the surface being used.
            PrintRouting.shared.scope = .list
            reloadUngroupedCollapse()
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

    private var addSectionSheet: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("list.menu.addSection")
                .font(.system(size: 15, weight: .semibold))
            TextField("section.name.placeholder", text: $newSectionName)
                .textFieldStyle(.roundedBorder)
                .onSubmit(commitNewSection)
            HStack {
                Spacer()
                Button("action.cancel") { showingAddSection = false }
                    .keyboardShortcut(.cancelAction)
                Button("action.ok", action: commitNewSection)
                    .keyboardShortcut(.defaultAction)
                    .disabled(newSectionName.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(16)
        .frame(width: 340)
    }

    private func commitNewSection() {
        let name = newSectionName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, let projectID = currentProjectID else { return }
        _ = model.addSection(name: name, to: projectID, kind: .kanbanColumn)
        showingAddSection = false
    }

    // MARK: - List

    private var list: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 2) {
                    if showsSectionGroups {
                        ForEach(sectionGroups) { group in
                            TaskListSectionGroupView(
                                group: group,
                                indexByID: taskIndexByID,
                                isMultiSelected: { selectedIDs.contains($0) },
                                onToggle: { toggleSectionGroup(group) },
                                onRowClick: { task, index in handleRowClick(task, at: index) }
                            )
                        }
                    } else if grouping != .none {
                        ForEach(groupedBuckets) { bucket in
                            Button {
                                if collapsedBuckets.contains(bucket.id) {
                                    collapsedBuckets.remove(bucket.id)
                                } else {
                                    collapsedBuckets.insert(bucket.id)
                                }
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: collapsedBuckets.contains(bucket.id)
                                          ? "chevron.right" : "chevron.down")
                                        .font(.system(size: 9, weight: .semibold))
                                        .foregroundStyle(.tertiary)
                                    Text(bucket.title)
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundStyle(.secondary)
                                    Text(bucket.tasks.count, format: .number)
                                        .font(.system(size: 11).monospacedDigit())
                                        .foregroundStyle(.tertiary)
                                    Spacer(minLength: 0)
                                }
                                .padding(.horizontal, 12)
                                .frame(height: 26)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            if !collapsedBuckets.contains(bucket.id) {
                                ForEach(bucket.tasks) { snapshot in
                                    if let task = model.tasks.first(where: { $0.id == snapshot.id }),
                                       let index = displayedTasks.firstIndex(where: { $0.id == snapshot.id }) {
                                        TaskListRow(
                                            task: task,
                                            isMultiSelected: selectedIDs.contains(task.id),
                                            onClick: { handleRowClick(task, at: index) }
                                        )
                                        .padding(.horizontal, 10)
                                    }
                                }
                            }
                        }
                    } else {
                        ForEach(Array(displayedTasks.enumerated()), id: \.element.id) { index, task in
                            TaskListRow(
                                task: task,
                                isMultiSelected: selectedIDs.contains(task.id),
                                onClick: { handleRowClick(task, at: index) }
                            )
                            .padding(.horizontal, 10)
                        }
                    }

                    // A grouped list keeps its headers even when every group is empty,
                    // so the big empty-state illustration must not sit on top of them.
                    if showsSectionGroups && displayedTasks.isEmpty {
                        Text(String(localized: "task.empty.title"))
                            .font(VeyraFont.scaled(12))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 24)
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
                reloadUngroupedCollapse()
            }
            .onChange(of: displayedTasks.count) { _, _ in
                pruneMultiSelection()
            }
            .overlay {
                if displayedTasks.isEmpty && !showsSectionGroups && grouping == .none {
                    emptyState
                }
            }
        }
    }

    // MARK: - Sections

    /// Sections are a per-list concept: only a selected list can be grouped. Tags,
    /// smart lists and filters stay flat even when some list happens to have sections.
    private var currentProjectID: UUID? {
        if case .project(let id) = model.selection { return id }
        return nil
    }

    private var currentSections: [SectionItem] {
        guard let projectID = currentProjectID else { return [] }
        return model.sections(for: projectID)
    }

    /// Grouping is suppressed while searching so a match is never hidden inside a
    /// collapsed header, and only when the list actually has sections.
    private var showsSectionGroups: Bool {
        guard !isSearching, let projectID = currentProjectID else { return false }
        return !model.sections(for: projectID).isEmpty
    }

    private var sectionGroups: [TaskListSectionGroup] {
        TaskListSectioning.groups(
            for: displayedTasks,
            sections: currentSections,
            ungroupedCollapsed: ungroupedCollapsed
        )
    }

    /// Shift-click ranges are indexed on the flat display order, so the grouped
    /// renderer needs the same indices the flat renderer would have used.
    private var taskIndexByID: [UUID: Int] {
        Dictionary(
            displayedTasks.enumerated().map { ($1.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )
    }

    private func toggleSectionGroup(_ group: TaskListSectionGroup) {
        if let sectionID = group.sectionID,
           let section = currentSections.first(where: { $0.id == sectionID }) {
            section.isCollapsed.toggle()
            model.save()
            model.refresh()
        } else if let projectID = currentProjectID {
            let collapsed = !group.isCollapsed
            TaskListSectionCollapseStore.setUngroupedCollapsed(collapsed, projectID: projectID)
            ungroupedCollapsed = collapsed
        }
    }

    private func reloadUngroupedCollapse() {
        guard let projectID = currentProjectID else {
            ungroupedCollapsed = false
            return
        }
        ungroupedCollapsed = TaskListSectionCollapseStore.isUngroupedCollapsed(
            projectID: projectID
        )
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
            tags: context.tags,
            reminderOffsets: context.dueDate == nil
                ? []
                : SettingsStore.defaultReminderOffsets(isAllDay: context.isAllDay)
        )
    }

    // MARK: - Selection

    /// Modifier-aware click: plain = single select, ⌘ = toggle, ⇧ = range (REQ-VIEW-002).
    private func handleRowClick(_ task: TaskItem, at index: Int) {
        let flags = NSApp.currentEvent?.modifierFlags ?? []
        // Clicking a row is a list interaction, so ⌘P prints the list again even though
        // the detail pane is about to open for the row.
        PrintRouting.shared.scope = .list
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
                .font(VeyraFont.scaled(12, weight: .semibold).monospacedDigit())
                .foregroundStyle(VeyraTheme.accent)
            Text(VeyraL10n.text("task.batch.selected", en: "selected", zh: "项已选"))
                .font(VeyraFont.scaled(12))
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
                .font(VeyraFont.scaled(11, weight: .medium))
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
                .font(VeyraFont.scaled(11, weight: .medium))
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
                .font(VeyraFont.scaled(11, weight: .medium))
            }
            .buttonStyle(.bordered)
            .controlSize(.small)

            Button {
                clearSelection()
            } label: {
                Image(systemName: "xmark")
                    .font(VeyraFont.scaled(10, weight: .semibold))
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

    // MARK: - Column header

    /// `☰ 全部任务 · 9  ↕  …` — TickTick puts the list name, the count and the two
    /// command menus in the list column, not in the window toolbar.
    private var columnHeader: some View {
        HStack(spacing: 8) {
            // TickTick puts the sidebar toggle at the leading edge of the list name,
            // not in the window toolbar. It also collapses to the rail only.
            Button {
                withAnimation(.easeOut(duration: 0.18)) { listCollapsed.toggle() }
            } label: {
                Image(systemName: "sidebar.leading")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("sidebar.toggleList.help")
            .accessibilityLabel(Text("sidebar.toggleList"))
            .accessibilityIdentifier("list.toggleSidebar")

            Text(listTitle)
                .font(.system(size: 20, weight: .semibold))
                .lineLimit(1)
                .accessibilityAddTraits(.isHeader)

            if !isMultiSelecting {
                Text(taskCountSubtitle)
                    .font(VeyraFont.scaled(11))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            ListSortGroupMenu()

            ListCommandMenu(
                listMode: $listMode,
                projectID: currentProjectID,
                canUseBoard: currentProjectID != nil,
                onAddSection: {
                    newSectionName = ""
                    showingAddSection = true
                },
                onShareList: { showingShareList = true },
                onShowActivity: { showingActivity = true },
                onPrint: { showingPrintOptions = true }
            )
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 2)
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
                .font(VeyraFont.scaled(11))
                .foregroundStyle(.secondary)

            TextField("task.search.prompt", text: $model.searchText)
                .textFieldStyle(.plain)
                .font(VeyraFont.scaled(12))
                .focused($searchFocused)
                .frame(maxWidth: .infinity)
                .accessibilityLabel(Text("toolbar.search"))
                .accessibilityIdentifier("search.field")

            if !model.searchText.isEmpty {
                Button {
                    model.searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(VeyraFont.scaled(11))
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("action.cancel"))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: VeyraRadius.control, style: .continuous)
                .fill(Color.primary.opacity(0.05))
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
                .font(VeyraFont.scaled(14, weight: .medium))
                .foregroundStyle(focused ? VeyraTheme.accent : Color.secondary)
                .frame(width: 18)

            TextField("task.inlineAdd.placeholder", text: $title)
                .textFieldStyle(.plain)
                .font(VeyraFont.scaled(13))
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
                        .font(VeyraFont.scaled(11))
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("action.cancel"))
            }

            if !context.label.isEmpty {
                Text(context.label)
                    .font(VeyraFont.scaled(10))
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

    /// Only a selected list can be grouped, so this is empty on smart lists and tags
    /// and the "Move to Section" submenu simply does not appear.
    private var moveableSections: [SectionItem] {
        guard case .project(let id) = model.selection else { return [] }
        return TaskListSectionMove.targets(
            for: task,
            selection: model.selection,
            sections: model.sections(for: id)
        )
    }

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

        // TickTick's list view groups by section, so the row menu has to offer the
        // same move the board offers by drag (REQ-VIEW-003, UI/UX gate M1.4 §2.2).
        if !moveableSections.isEmpty {
            Menu {
                Button {
                    model.setSection(nil, for: task)
                } label: {
                    Label(
                        String(localized: "board.noSection"),
                        systemImage: task.sectionID == nil ? "checkmark" : "tray"
                    )
                }
                ForEach(moveableSections, id: \.id) { section in
                    Button {
                        model.setSection(section.id, for: task)
                    } label: {
                        Label(
                            section.name,
                            systemImage: task.sectionID == section.id
                                ? "checkmark"
                                : "rectangle.grid.1x2"
                        )
                    }
                }
            } label: {
                Label(
                    VeyraL10n.text("task.moveToSection", en: "Move to Section", zh: "移动到分组"),
                    systemImage: "rectangle.grid.1x2"
                )
            }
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

        // IMP-11: share straight from the row. The menu itself cannot present a sheet
        // (SwiftUI tears it down first), so it hands the task to the list view.
        Button {
            model.selectedTaskID = task.id
            NotificationCenter.default.post(name: .veyraShareRequested, object: task.id)
        } label: {
            Label(
                VeyraL10n.text("share.menu", en: "Share…", zh: "分享…"),
                systemImage: "square.and.arrow.up"
            )
        }
        .disabled(task.modelContext == nil || task.isTrashed)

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

    /// 隐藏详细: single-line density, TickTick's compact mode.
    @AppStorage("veyra.list.compact") private var compact = false
    @AppStorage("veyra.list.display.date") private var showDate = true
    @AppStorage("veyra.list.display.project") private var showProject = true
    @AppStorage("veyra.list.display.tags") private var showTags = true
    @AppStorage("veyra.list.display.priority") private var showPriority = true
    @AppStorage("veyra.list.display.noteIcon") private var showNoteIcon = true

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

    /// The second line is only worth its height when it says something.
    private var hasSecondaryMetadata: Bool {
        if showPriority, task.priority > 0 { return true }
        if showProject, task.projectID != nil, !isInsideOwnList { return true }
        if showTags, !task.tags.isEmpty { return true }
        return false
    }

    /// TickTick never repeats the list name on a row while you are inside that list —
    /// the column header already says it. Veyra used to render a `● 工作` chip on
    /// every row, which read as a second task.
    private var isInsideOwnList: Bool {
        guard case .project(let id) = model.selection else { return false }
        return id == task.projectID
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
                size: 18
            ) {
                if task.status == .wontDo {
                    model.setWontDo(false, for: task)
                } else {
                    model.toggleCompletion(task)
                }
            }
            .padding(.top, 1)

            // TickTick's row is title + trailing date on the first line; the
            // priority / list / tags chips only appear on a second line when there
            // is something to show. Veyra used to force the date onto line two,
            // which made every row taller and hid the date.
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(task.title)
                        .font(VeyraFont.scaled(13.5, weight: isTerminal ? .regular : (isMarked ? .semibold : .medium)))
                        .strikethrough(isTerminal)
                        .foregroundStyle(isTerminal ? Color.secondary : Color.primary)
                        .lineLimit(2)

                    if task.isPinned {
                        Image(systemName: "pin.fill")
                            .font(VeyraFont.scaled(9))
                            .foregroundStyle(VeyraTheme.accent)
                            .accessibilityLabel(Text("task.pinned"))
                    }

                    if task.recurrenceRule != nil {
                        Image(systemName: "repeat")
                            .font(VeyraFont.scaled(9, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .accessibilityLabel(Text("task.repeat"))
                    }

                    if showDate, let dueDate = task.dueDate {
                        Spacer(minLength: 8)
                        DueLabel(
                            dueDate: dueDate,
                            isAllDay: task.isAllDay,
                            isCompleted: isTerminal
                        )
                    }
                }

                if !compact && hasSecondaryMetadata {
                    HStack(spacing: 5) {
                        if showPriority, task.priority > 0 {
                            PriorityChip(priority: task.priority)
                        }

                        if showProject, !isInsideOwnList,
                           let project = model.projects.first(where: { $0.id == task.projectID }) {
                            ProjectChip(project: project)
                        }

                        if showTags {
                            ForEach(task.tags.prefix(2), id: \.self) { tag in
                                TagChip(tag: tag)
                            }

                            if task.tags.count > 2 {
                                Text("+\(task.tags.count - 2)")
                                    .font(VeyraFont.scaled(10, weight: .medium))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }

            // Without a trailing spacer an HStack centres its content, so rows with
            // no date drift to the middle of the column.
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, compact ? 4 : 6)
        .frame(minHeight: compact ? 30 : 38)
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
                    .font(VeyraFont.scaled(11, weight: .semibold))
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
            parts.append(VeyraDateFormatting.dateTime(dueDate))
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

/// TickTick prints the date as quiet grey text at the end of the row, not as a
/// tinted capsule. The colour still carries overdue / today / tomorrow.
private struct DueLabel: View {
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
            if isOverdue {
                Image(systemName: "exclamationmark.circle.fill")
                    .font(VeyraFont.scaled(9))
            }
            Text(label)
                .font(VeyraFont.scaled(11, weight: isOverdue || isToday ? .medium : .regular))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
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
                .font(VeyraFont.scaled(10, weight: .medium))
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
                .font(VeyraFont.scaled(10))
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
            .font(VeyraFont.scaled(10, weight: .medium))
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
        case .tag: String(localized: "sort.tag")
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
                .font(VeyraFont.scaled(12, weight: .medium))
                .foregroundStyle(.secondary)

            Text(VeyraL10n.text("trash.retention", en: "Tasks stay here until you delete them forever.", zh: "任务会保留在这里，直到你永久删除。"))
                .font(VeyraFont.scaled(11))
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
                .font(VeyraFont.scaled(11))
                .foregroundStyle(.secondary)
                .frame(width: 20, height: 20)
                .padding(.top, 1)

            VStack(alignment: .leading, spacing: 4) {
                Text(task.title)
                    .font(VeyraFont.scaled(13.5, weight: .medium))
                    .foregroundStyle(.secondary)
                    .strikethrough()
                    .lineLimit(2)

                if let deleted = task.deletedAt {
                    Text(
                        String(
                            format: String(localized: "trash.deletedOn.format"),
                            VeyraDateFormatting.dateTime(deleted)
                        )
                    )
                    .font(VeyraFont.scaled(11))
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
                    .font(VeyraFont.scaled(11, weight: .semibold))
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

// MARK: - List sections (UI/UX gate M1.4 §2.2)

/// One collapsible group in the list view.
///
/// TickTick treats the kanban column and the list section as the same object, so
/// `sectionID == nil` is the synthetic "Ungrouped" bucket rather than a fourth kind
/// of section.
struct TaskListSectionGroup: Identifiable {
    let id: String
    let sectionID: UUID?
    let title: String
    let isCollapsed: Bool
    let tasks: [TaskItem]

    var count: Int { tasks.count }
}

/// Pure grouping rules, kept out of the view so they can be unit tested.
@MainActor
enum TaskListSectioning {
    /// Partitions `tasks` (already in display order) into section order, then appends
    /// the "Ungrouped" bucket when at least one task has no section.
    ///
    /// Empty sections are kept: like an empty kanban column, they are part of the
    /// list's structure and the place a new task would land.
    static func groups(
        for tasks: [TaskItem],
        sections: [SectionItem],
        ungroupedCollapsed: Bool = false
    ) -> [TaskListSectionGroup] {
        var bySection: [UUID?: [TaskItem]] = [:]
        for task in tasks {
            bySection[task.sectionID, default: []].append(task)
        }

        var result: [TaskListSectionGroup] = []
        for section in sections {
            result.append(
                TaskListSectionGroup(
                    id: "section:\(section.id.uuidString)",
                    sectionID: section.id,
                    title: section.name,
                    isCollapsed: section.isCollapsed,
                    tasks: bySection[section.id] ?? []
                )
            )
        }

        if let ungrouped = bySection[nil], !ungrouped.isEmpty {
            result.append(
                TaskListSectionGroup(
                    id: "ungrouped",
                    sectionID: nil,
                    title: String(localized: "board.noSection"),
                    isCollapsed: ungroupedCollapsed,
                    tasks: ungrouped
                )
            )
        }

        return result
    }
}

/// The sections a task may be moved to.
///
/// Only the *selected* list's sections are offered, and only when the task belongs to
/// that list: a search can surface tasks from other lists, and offering them a section
/// from the selected list would write a cross-list reference.
@MainActor
enum TaskListSectionMove {
    static func targets(
        for task: TaskItem,
        selection: SidebarSelection,
        sections: [SectionItem]
    ) -> [SectionItem] {
        guard case .project(let projectID) = selection, task.projectID == projectID else {
            return []
        }
        return sections
    }
}

/// Persists the synthetic "Ungrouped" group's collapse state. Real sections keep
/// `isCollapsed` on `SectionItem`; the ungrouped bucket has no row of its own, so it
/// is keyed by list in `UserDefaults`.
enum TaskListSectionCollapseStore {
    private static func key(_ projectID: UUID) -> String {
        "taskList.ungroupedCollapsed.\(projectID.uuidString)"
    }

    static func isUngroupedCollapsed(
        projectID: UUID,
        defaults: UserDefaults = .standard
    ) -> Bool {
        defaults.bool(forKey: key(projectID))
    }

    static func setUngroupedCollapsed(
        _ collapsed: Bool,
        projectID: UUID,
        defaults: UserDefaults = .standard
    ) {
        if collapsed {
            defaults.set(true, forKey: key(projectID))
        } else {
            defaults.removeObject(forKey: key(projectID))
        }
    }
}

/// A section header plus its rows. The whole group is a drop target so a card can be
/// dragged onto the header as well as into the row area.
private struct TaskListSectionGroupView: View {
    @EnvironmentObject private var model: AppModel
    let group: TaskListSectionGroup
    let indexByID: [UUID: Int]
    let isMultiSelected: (UUID) -> Bool
    let onToggle: () -> Void
    let onRowClick: (TaskItem, Int) -> Void

    @State private var isDropTargeted = false
    @State private var isHeaderHovering = false

    var body: some View {
        VStack(spacing: 2) {
            header

            if !group.isCollapsed {
                ForEach(group.tasks, id: \.id) { task in
                    TaskListRow(
                        task: task,
                        isMultiSelected: isMultiSelected(task.id),
                        onClick: { onRowClick(task, indexByID[task.id] ?? 0) }
                    )
                    .padding(.horizontal, 10)
                    .draggable(BoardDragPayload.task(task.id))
                }
            }
        }
        .padding(.horizontal, 6)
        .background(
            RoundedRectangle(cornerRadius: VeyraRadius.control, style: .continuous)
                .fill(isDropTargeted ? VeyraTheme.accentSoft.opacity(0.55) : Color.clear)
        )
        .dropDestination(for: String.self) { items, _ in
            guard let raw = items.first else { return false }
            guard let taskID = BoardDragPayload.parse(raw).task,
                  let task = model.tasks.first(where: { $0.id == taskID }),
                  case .project(let projectID) = model.selection,
                  task.projectID == projectID
            else { return false }
            model.setSection(group.sectionID, for: task)
            return true
        } isTargeted: { targeted in
            isDropTargeted = targeted
        }
    }

    /// `⌄ 分组名 计数` — 12pt semibold, secondary, exactly like TickTick's list
    /// headers, and the whole strip is the click target.
    private var header: some View {
        Button(action: onToggle) {
            HStack(spacing: 6) {
                Image(systemName: group.isCollapsed ? "chevron.right" : "chevron.down")
                    .font(VeyraFont.scaled(9, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 12)

                Text(group.title)
                    .font(VeyraFont.scaled(12, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                Text("\(group.count)")
                    .font(VeyraFont.scaled(11, weight: .medium).monospacedDigit())
                    .foregroundStyle(.tertiary)

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: VeyraRadius.small, style: .continuous)
                    .fill(isHeaderHovering ? Color.primary.opacity(0.045) : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHeaderHovering = $0 }
        .animation(.easeOut(duration: 0.12), value: isHeaderHovering)
        .accessibilityLabel(Text(verbatim: "\(group.title), \(group.count)"))
        .accessibilityValue(
            Text(
                group.isCollapsed
                    ? String(localized: "section.collapsed")
                    : String(localized: "section.expanded")
            )
        )
        .accessibilityAddTraits(.isButton)
    }
}
