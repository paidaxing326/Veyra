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
                Divider()
                SidebarView(showingTrash: $showingTrash)
            }
            .navigationSplitViewColumnWidth(min: 278, ideal: 318, max: 398)
        } detail: {
            HStack(spacing: 0) {
                detailContent

                if showInspector, let task = model.selectedTask {
                    Divider()
                    TaskDetailView(task: task)
                        .id(task.id)
                        .frame(minWidth: 340, idealWidth: 400, maxWidth: 480)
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

                    if model.currentFilter.supportsShowCompleted {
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
        .onChange(of: model.showCompleted) { _, _ in
            model.pruneSelection()
        }
        .onChange(of: model.selection) { _, selection in
            showingTrash = false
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
        } else if case .summary = model.selection {
            SummaryView()
        } else if case .archivedProjects = model.selection {
            ArchivedProjectsView()
        } else if listMode == .board, case .project(let id) = model.selection {
            BoardView(projectID: id)
        } else {
            TaskListView()
        }
    }

    private var showInspector: Bool {
        !showingTrash && !model.showingCalendar
    }

    /// A board is a per-list view; it makes no sense for Today, a filter or a tag.
    private var showsViewModeToggle: Bool {
        guard !showingTrash, !model.showingCalendar else { return false }
        if case .project = model.selection { return true }
        return false
    }
}
