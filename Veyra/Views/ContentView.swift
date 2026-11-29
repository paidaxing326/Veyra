import SwiftUI

/// Column metrics for the navigation sidebar.
///
/// TickTick keeps the 58pt module rail on screen when the list column is collapsed,
/// so collapsing shrinks the column to the rail width instead of hiding it.
struct SidebarColumnMetrics: Equatable {
    let min: CGFloat
    let ideal: CGFloat
    let max: CGFloat

    static let expanded = SidebarColumnMetrics(min: 278, ideal: 318, max: 398)
    static let collapsed = SidebarColumnMetrics(
        min: SidebarRailView.width,
        ideal: SidebarRailView.width,
        max: SidebarRailView.width
    )
}

struct ContentView: View {
    @EnvironmentObject private var model: AppModel

    /// Trash is a detail mode, not a `SidebarSelection` case (that enum belongs to
    /// Workstream A). Selecting any list clears it.
    @State private var showingTrash = false

    /// Hovered rail item, used to draw the tooltip above both the rail and sidebar.
    @State private var railHover: RailHover?

    /// TickTick keeps the module rail on screen when the list column is collapsed, so
    /// the sidebar toggle only folds the list tree — the rail is a separate column.
    @AppStorage("sidebar.listCollapsed") private var listCollapsed = false

    /// List vs kanban for the selected list (UI/UX gate M1.3-B §2.2). List stays the
    /// default; the toggle only appears where a board makes sense.
    @State private var listMode: TaskListMode = .list

    /// The list the board is currently rendering, so switching lists resets to List.
    @State private var boardProjectID: UUID?

    /// ⌘⇧P command palette (REQ-UX-001).
    @State private var showingCommandPalette = false

    var body: some View {
        NavigationSplitView {
            HStack(spacing: 0) {
                SidebarRailView(showingTrash: $showingTrash)
                if !listCollapsed {
                    Divider()
                    SidebarView(showingTrash: $showingTrash)
                }
            }
            .navigationSplitViewColumnWidth(
                min: sidebarMetrics.min,
                ideal: sidebarMetrics.ideal,
                max: sidebarMetrics.max
            )
            .toolbar {
                ToolbarItem(placement: .navigation) {
                    Button {
                        withAnimation(.easeOut(duration: 0.18)) { listCollapsed.toggle() }
                    } label: {
                        Label("sidebar.toggleList", systemImage: "sidebar.leading")
                    }
                    .help("sidebar.toggleList.help")
                    .accessibilityLabel(Text("sidebar.toggleList"))
                }
            }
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
        .coordinateSpace(name: "content")
        .onPreferenceChange(RailHoverKey.self) { railHover = $0 }
        .overlay(alignment: .topLeading) {
            // The tooltip lives on the split view, not inside the sidebar column:
            // when the column is collapsed to the 58pt rail it clips its content,
            // which would cut the tooltip down to a sliver.
            GeometryReader { proxy in
                if let hover = railHover {
                    // The overlay is inset by the titlebar safe area while the named
                    // coordinate space is not, so convert the anchor into local space.
                    let origin = proxy.frame(in: .named("content")).origin
                    Color.clear
                        .frame(width: 0, height: 0)
                        .overlay(alignment: .leading) {
                            RailTooltip(label: LocalizedStringKey("rail.\(hover.id)"))
                        }
                        .position(
                            x: hover.frame.minX + 42 - origin.x,
                            y: hover.frame.midY - origin.y
                        )
                }
            }
        }
        .toolbar(removing: .sidebarToggle)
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
        .commandPalette(isPresented: $showingCommandPalette, context: .live(model: model))
        .onReceive(NotificationCenter.default.publisher(for: .veyraCommandPaletteHostAction)) { note in
            handlePaletteHostAction(note.object as? CommandPaletteHostAction)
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

    // MARK: - Command palette bridge

    /// Commands that need window-level state are forwarded from the palette as
    /// notifications so the palette never owns navigation state itself.
    private func handlePaletteHostAction(_ action: CommandPaletteHostAction?) {
        guard let action else { return }
        switch action {
        case .openTrash:
            showingTrash = true
        case .toggleSidebar:
            listCollapsed.toggle()
        case .setViewMode(let mode):
            listMode = mode
        case .setCalendarMode:
            model.showingCalendar = true
        case .showMiniWindow:
            MiniWindowController.shared.show(model: model) {
                AppWindowPresenter.showMainWindow()
            }
        case .toggleCommandPalette:
            showingCommandPalette.toggle()
        case .toggleMainWindow:
            AppWindowPresenter.toggleMainWindow()
        case .quickAdd:
            model.showingNewTask = true
        default:
            break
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

    private var sidebarMetrics: SidebarColumnMetrics {
        listCollapsed ? .collapsed : .expanded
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

/// A small module-name tooltip drawn in the sidebar container layer, above both the
/// rail and the sidebar list. The rail itself is only 58pt wide, so a local overlay
/// would be covered by the sidebar.
private struct RailTooltip: View {
    let label: LocalizedStringKey

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Text(label)
            .font(.system(size: 11, weight: .medium))
            // TickTick uses an inverted tooltip: near-black capsule with white text in
            // light mode, and the mirror image in dark mode.
            .foregroundStyle(colorScheme == .dark ? Color.black.opacity(0.86) : Color.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                Capsule().fill(
                    colorScheme == .dark
                        ? Color.white.opacity(0.92)
                        : Color.black.opacity(0.82)
                )
            )
            .shadow(color: .black.opacity(0.18), radius: 6, y: 2)
            .fixedSize()
            .allowsHitTesting(false)
            .transition(.opacity)
    }
}
