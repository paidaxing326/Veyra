import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var model: AppModel

    /// Trash is a detail mode, not a `SidebarSelection` case (that enum belongs to
    /// Workstream A). Selecting any list clears it.
    @State private var showingTrash = false

    /// List vs kanban for the selected list (UI/UX gate M1.3-B §2.2). List stays the
    /// default; the toggle only appears where a board makes sense.
    @State private var listMode: TaskListMode = .list

    /// The list the board is currently rendering, so switching lists resets to List.
    @State private var boardProjectID: UUID?

    var body: some View {
        NavigationSplitView {
            HStack(spacing: 0) {
                SidebarRailView(showingTrash: $showingTrash)
                    // Raise the rail above the sidebar so its hover tooltip can extend
                    // past the 58pt column without being covered by the sidebar.
                    .zIndex(10)
                Divider()
                SidebarView(showingTrash: $showingTrash)
            }
            .navigationSplitViewColumnWidth(min: 278, ideal: 318, max: 398)
        } detail: {
            HStack(spacing: 0) {
                detailContent

                // TickTick keeps a fourth column reserved for the inspector, even when
                // nothing is selected. The divider stays visible so the layout reads as
                // rail / sidebar / list / detail instead of collapsing to three panes.
                if showInspector {
                    Divider()
                    if let task = model.selectedTask {
                        TaskDetailView(task: task)
                            .id(task.id)
                            .frame(minWidth: 340, idealWidth: 400, maxWidth: 480)
                    } else {
                        DetailPlaceholderView()
                            .frame(minWidth: 340, idealWidth: 400, maxWidth: 480)
                    }
                }
            }
            .toolbar {
                ToolbarItemGroup(placement: .primaryAction) {
                    if showsViewModeToggle {
                        Picker("toolbar.viewMode", selection: $listMode) {
                            ForEach(TaskListMode.allCases) { mode in
                                Label(mode.localizedTitle, systemImage: mode.systemImage)
                                    .tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 140)
                        .accessibilityLabel(Text("toolbar.viewMode"))
                    }

                    if !isModuleSurface && model.currentFilter.supportsShowCompleted {
                        Button {
                            model.showCompleted.toggle()
                        } label: {
                            if model.showCompleted {
                                Label("toolbar.hideCompleted", systemImage: "checkmark.circle.fill")
                            } else {
                                Label("toolbar.showCompleted", systemImage: "checkmark.circle")
                            }
                        }
                        .help("toolbar.showCompleted.help")
                    }

                    if !isModuleSurface {
                        Button {
                            model.showingCalendar.toggle()
                        } label: {
                            if model.showingCalendar {
                                Label("toolbar.list", systemImage: "list.bullet")
                            } else {
                                Label("toolbar.calendar", systemImage: "calendar")
                            }
                        }
                        .help("toolbar.calendar.help")
                    }

                    if !isContentModule {
                        Button {
                            model.showingNewTask = true
                        } label: {
                            Label("action.newTask", systemImage: "plus")
                        }
                        .help("action.newTask.help")
                        .accessibilityIdentifier("toolbar.newTask")
                    }
                }
            }
        }
        .onChange(of: model.showCompleted) { _, _ in
            model.pruneSelection()
        }
        .onChange(of: model.selection) { _, selection in
            showingTrash = false
            if isModule(selection) { model.selectedTaskID = nil }
            // A board belongs to one list; navigating elsewhere returns to the list.
            if case .project(let id) = selection {
                if id != boardProjectID { listMode = .list }
                boardProjectID = id
            } else {
                listMode = .list
                boardProjectID = nil
            }
        }
        .onChange(of: model.showingCalendar) { _, showing in
            if showing { showingTrash = false }
        }
        .frame(minWidth: 980, minHeight: 620)
        .sheet(isPresented: $model.showingNewTask) {
            QuickAddView()
                .environmentObject(model)
        }
        .alert(
            "error.general",
            isPresented: Binding(
                get: { model.errorMessage != nil },
                set: { if !$0 { model.errorMessage = nil } }
            )
        ) {
            Button("action.ok", role: .cancel) { model.errorMessage = nil }
        } message: {
            Text(model.errorMessage ?? "")
        }
        .confirmationDialog(
            "trash.confirm.title",
            isPresented: Binding(
                get: { model.taskPendingDeletion != nil },
                set: { if !$0 { model.taskPendingDeletion = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("action.moveToTrash", role: .destructive) {
                if let task = model.taskPendingDeletion {
                    model.softDeleteTask(task)
                }
                model.taskPendingDeletion = nil
            }
            Button("action.cancel", role: .cancel) {
                model.taskPendingDeletion = nil
            }
        } message: {
            Text("trash.confirm.message")
        }
    }

    // MARK: - Detail routing

    @ViewBuilder
    private var detailContent: some View {
        if showingTrash {
            TrashView()
        } else if model.showingCalendar {
            CalendarView()
        } else {
            switch model.selection {
            case .summary:
                SummaryView()
            case .matrix:
                MatrixView()
            case .habit:
                HabitView()
            case .focus:
                FocusView()
            case .countdown:
                CountdownView()
            case .archivedProjects:
                ArchivedProjectsView()
            case .notes:
                NotesView()
            case .templates:
                TemplatesView()
            case .project(let id) where listMode == .board:
                BoardView(projectID: id)
            default:
                TaskListView()
            }
        }
    }

    /// Standalone module surfaces (matrix, summary, habit, focus, countdown) never
    /// show the task inspector: they are full-width views, not list+detail layouts.
    private var isModuleSurface: Bool {
        if showingTrash || model.showingCalendar { return false }
        switch model.selection {
        case .matrix, .summary, .habit, .focus, .countdown, .notes, .templates:
            return true
        default:
            return false
        }
    }

    /// Notes and Templates are document surfaces: they own their primary action
    /// ("New Note" / "New Template"), so the global "New Task" button must not
    /// sit next to it.
    private var isContentModule: Bool {
        switch model.selection {
        case .notes, .templates: return true
        default: return false
        }
    }

    private var showInspector: Bool {
        if showingTrash || model.showingCalendar { return false }
        // The matrix keeps the list+detail split: selecting a card opens its detail
        // pane, exactly like a task list. Summary / habit / focus / countdown are
        // full-width surfaces and never show the inspector.
        if model.selection == .matrix { return true }
        return !isModuleSurface
    }

    /// A board is a per-list view; it makes no sense for Today, a filter or a tag.
    private var showsViewModeToggle: Bool {
        guard !showingTrash, !model.showingCalendar, !isModuleSurface else { return false }
        if case .project = model.selection { return true }
        return false
    }
}

// MARK: - Module helpers

private func isModule(_ selection: SidebarSelection) -> Bool {
    switch selection {
    case .matrix, .summary, .habit, .focus, .countdown, .notes, .templates:
        return true
    default:
        return false
    }
}


/// The empty fourth column. TickTick leaves this pane blank while nothing is
/// selected; the divider is what preserves the four-pane composition.
private struct DetailPlaceholderView: View {
    var body: some View {
        VeyraTheme.windowBackground
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
