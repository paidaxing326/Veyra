import SwiftUI

// MARK: - View mode

/// List vs kanban for a selected list (UI/UX gate M1.3-B §2.2).
enum TaskListMode: String, CaseIterable, Identifiable, Sendable {
    case list
    case board
    /// TickTick's third view: a date-ordered vertical timeline.
    case timeline

    var id: String { rawValue }

    var localizedTitle: String {
        switch self {
        case .list: String(localized: "viewMode.list")
        case .board: String(localized: "viewMode.board")
        case .timeline: String(localized: "viewMode.timeline")
        }
    }

    var systemImage: String {
        switch self {
        case .list: "list.bullet"
        case .board: "rectangle.split.3x1"
        case .timeline: "chart.bar.doc.horizontal"
        }
    }
}

// MARK: - Drag payload

/// Board drag payloads are namespaced so a column header and a task card can share
/// one drop destination without being mistaken for each other.
enum BoardDragPayload {
    private static let taskPrefix = "task:"
    private static let columnPrefix = "column:"

    struct Parsed: Equatable {
        let task: UUID?
        let column: UUID?
    }

    static func task(_ id: UUID) -> String { taskPrefix + id.uuidString }

    static func column(_ id: UUID) -> String { columnPrefix + id.uuidString }

    static func parse(_ raw: String) -> Parsed {
        if raw.hasPrefix(taskPrefix) {
            let id = UUID(uuidString: String(raw.dropFirst(taskPrefix.count)))
            return Parsed(task: id, column: nil)
        }
        if raw.hasPrefix(columnPrefix) {
            let id = UUID(uuidString: String(raw.dropFirst(columnPrefix.count)))
            return Parsed(task: nil, column: id)
        }
        return Parsed(task: nil, column: nil)
    }
}

// MARK: - Column actions

/// Board mutations that the view only *triggers*. Keeping the ordering rules here
/// makes them unit-testable without a SwiftUI hierarchy.
@MainActor
enum BoardColumnActions {
    /// Moves `section` to `index` among the list's columns and rewrites `sortOrder`
    /// so the new order survives a relaunch.
    static func reorder(_ section: SectionItem, toIndex index: Int, in projectID: UUID, model: AppModel) {
        var ordered = model.sections(for: projectID)
        guard !ordered.isEmpty,
              let from = ordered.firstIndex(where: { $0.id == section.id }) else { return }

        let target = max(0, min(index, ordered.count - 1))
        guard from != target else { return }

        ordered.remove(at: from)
        ordered.insert(section, at: target)

        for (position, item) in ordered.enumerated() {
            item.sortOrder = position
            item.modifiedAt = .now
        }
        model.save()
        model.refresh()
    }

    /// Moves a card into a column (or back to "No Section" when `nil`).
    static func move(_ task: TaskItem, toSection sectionID: UUID?, model: AppModel) {
        model.setSection(sectionID, for: task)
    }
}

// MARK: - Board

/// Kanban view for a single list: one column per `SectionItem`, cards that can be
/// dragged between columns (REQ-VIEW-003).
struct BoardView: View {
    @AppStorage(SettingsKeys.fontSize) private var fontSize = "standard"
    @AppStorage(SettingsKeys.accent) private var accent = "indigo"
    @EnvironmentObject private var model: AppModel
    let projectID: UUID
    /// Owned by `ContentView`; the header's `…` menu switches list / board / timeline.
    @Binding var listMode: TaskListMode

    @State private var renaming: SectionItem?
    @State private var pendingDeletion: SectionItem?
    @State private var addingColumn = false
    @State private var showingShareList = false
    @State private var showingActivity = false
    @State private var showingPrintOptions = false

    private var project: ProjectItem? {
        model.projects.first { $0.id == projectID }
    }

    private var projectName: String {
        project?.name ?? String(localized: "sidebar.projects")
    }

    private var projectTasks: [TaskItem] {
        // Always scope to this board's list, and always include completed tasks:
        // TickTick folds them into a trailing `已完成 N` group per column, which the
        // global "hide completed" filter would otherwise delete from the board.
        model.activeTasks.filter { $0.projectID == projectID }
    }

    private var columns: [BoardColumn] {
        BoardColumnBuilder.columns(
            tasks: projectTasks,
            sections: model.sections(for: projectID),
            projectName: projectName,
            noSectionTitle: String(localized: "board.noSection")
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            // TickTick's board keeps the same column header as the list view:
            // `☰ name ↕ …`. Without it the board opened straight onto the cards.
            ListColumnHeader(title: projectName, subtitle: subtitle) {
                ListSortGroupMenu()
                ListCommandMenu(
                    listMode: $listMode,
                    projectID: projectID,
                    canUseBoard: true,
                    onAddSection: { addingColumn = true },
                    onShareList: { showingShareList = true },
                    onShowActivity: { showingActivity = true },
                    onPrint: { showingPrintOptions = true }
                )
            }

            Group {
                if columns.isEmpty {
                    EmptyStateView(
                        title: String(localized: "board.empty.title"),
                        subtitle: String(localized: "board.empty.subtitle"),
                        systemImage: "rectangle.split.3x1",
                        actionTitle: String(localized: "board.addColumn")
                    ) {
                        addingColumn = true
                    }
                } else {
                    board
                }
            }
        }
        .navigationTitle("")
        // TickTick opens a floating card over the board instead of an inspector
        // column; the surface is full-bleed (SY-9).
        .floatingTaskDetail(floatingDetailTask)
        // The selection that opened the inspector in list view must not follow the
        // user into the board and pin a card over the canvas.
        .onAppear { model.selectedTaskID = nil }
        .sheet(isPresented: $addingColumn) {
            ColumnNameSheet(
                title: String(localized: "board.newColumn.title"),
                confirmTitle: String(localized: "board.createColumn")
            ) { name in
                model.addSection(name: name, to: projectID, kind: .kanbanColumn)
            }
        }
        .sheet(isPresented: $showingShareList) {
            ShareListSheet(projectID: projectID).environmentObject(model)
        }
        .sheet(isPresented: $showingActivity) {
            ListActivityView(projectID: projectID).environmentObject(model)
        }
        .sheet(isPresented: $showingPrintOptions) {
            TaskListPrintOptionSheet().environmentObject(model)
        }
        .sheet(item: $renaming) { section in
            ColumnNameSheet(
                title: String(localized: "board.renameColumn"),
                confirmTitle: String(localized: "action.ok"),
                initial: section.name
            ) { name in
                section.name = name
                section.modifiedAt = .now
                model.save()
                model.refresh()
            }
        }
        .confirmationDialog(
            "board.deleteColumn.confirm.title",
            isPresented: Binding(
                get: { pendingDeletion != nil },
                set: { if !$0 { pendingDeletion = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("board.deleteColumn", role: .destructive) {
                if let section = pendingDeletion {
                    model.deleteSection(section)
                }
                pendingDeletion = nil
            }
            Button("action.cancel", role: .cancel) {
                pendingDeletion = nil
            }
        } message: {
            Text("board.deleteColumn.confirm.message")
        }
    }

    private var subtitle: String {
        String(format: String(localized: "board.subtitle.format"), projectTasks.count)
    }

    /// The task the floating detail card should show, or `nil` when nothing is
    /// selected or the selection belongs to another list.
    private var floatingDetailTask: TaskItem? {
        guard let id = model.selectedTaskID else { return nil }
        return projectTasks.first { $0.id == id }
    }

    // MARK: - Board

    private var board: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 12) {
                ForEach(columns) { column in
                    BoardColumnView(
                        column: column,
                        projectID: projectID,
                        sectionIndex: sectionIndex(of: column),
                        onAddTask: { addTask(to: column) },
                        onRename: {
                            if let id = column.sectionID,
                               let section = model.sections(for: projectID).first(where: { $0.id == id }) {
                                renaming = section
                            }
                        },
                        onDelete: {
                            if let id = column.sectionID,
                               let section = model.sections(for: projectID).first(where: { $0.id == id }) {
                                pendingDeletion = section
                            }
                        },
                        onMove: { task, target in
                            model.setSection(target, for: task)
                        }
                    )
                }

                addColumnCard
            }
            .padding(16)
            // Pin to the top: a ScrollView centres content that is shorter than the
            // viewport, which floated a one-row board into the middle of the window.
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .background(VeyraTheme.windowBackground)
    }

    /// TickTick renders this as a plain blue `+ 添加分组` at the end of the column
    /// header row, not as a dashed drop card.
    private var addColumnCard: some View {
        Button {
            addingColumn = true
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "plus")
                    .font(.system(size: 12, weight: .semibold))
                Text("board.addColumn")
                    .font(VeyraFont.scaled(12, weight: .medium))
            }
            .foregroundStyle(VeyraTheme.accent)
            .frame(height: 28)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.top, 8)
        .accessibilityLabel(Text("board.addColumn"))
    }

    /// Index of a board column among the list's sections. The "No Section" column is
    /// a synthetic bucket, so dropping a column onto it means "move to the front".
    private func sectionIndex(of column: BoardColumn) -> Int {
        guard let id = column.sectionID else { return 0 }
        return model.sections(for: projectID).firstIndex { $0.id == id } ?? 0
    }

    private func addTask(to column: BoardColumn) {
        model.addTask(
            title: String(localized: "board.newTask.title"),
            projectID: projectID,
            sectionID: column.sectionID
        )
    }
}

// MARK: - Column model

struct BoardColumn: Identifiable, Equatable {
    let id: String
    let title: String
    let sectionID: UUID?
    let tasks: [TaskItem]
}

// MARK: - Column

private struct BoardColumnView: View {
    @EnvironmentObject private var model: AppModel
    let column: BoardColumn
    let projectID: UUID
    let sectionIndex: Int
    let onAddTask: () -> Void
    let onRename: () -> Void
    let onDelete: () -> Void
    let onMove: (TaskItem, UUID?) -> Void

    @State private var isTargeted = false
    /// TickTick folds a column's completed tasks into a `⌄ 已完成 N` group at the
    /// bottom of the column. Verified from the accessibility tree: a row whose value
    /// is `已完成 17` and whose only secondary action is `Collapse`.
    @State private var showCompleted = false
    /// `查看更多` — TickTick paginates long columns instead of dumping every card.
    @State private var showAll = false

    private static let pageSize = 20

    private var openTasks: [TaskItem] { BoardColumnBuilder.partition(column.tasks).open }
    private var completedTasks: [TaskItem] { BoardColumnBuilder.partition(column.tasks).completed }
    private var visibleOpenTasks: [TaskItem] {
        showAll ? openTasks : Array(openTasks.prefix(Self.pageSize))
    }
    private var hasMore: Bool { openTasks.count > Self.pageSize && !showAll }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            header

            // No inner scroll: TickTick's columns are only as tall as their cards,
            // so the canvas scrolls instead of stretching every column.
            VStack(spacing: 8) {
                ForEach(visibleOpenTasks, id: \.id) { task in
                    BoardCard(task: task, onMove: onMove)
                }

                if hasMore {
                    Button {
                        withAnimation(.easeOut(duration: 0.18)) { showAll = true }
                    } label: {
                        Text("board.showMore")
                            .font(VeyraFont.scaled(11, weight: .medium))
                            .foregroundStyle(VeyraTheme.accent)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("board.showMore"))
                }

                if !completedTasks.isEmpty {
                    completedGroup
                }

                if column.tasks.isEmpty {
                    Text("board.column.empty")
                        .font(VeyraFont.scaled(11))
                        .foregroundStyle(.tertiary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 18)
                }
            }
        }
        .padding(10)
        .frame(width: 300, alignment: .topLeading)
        .frame(minHeight: 96, alignment: .top)
        .background(
            RoundedRectangle(cornerRadius: VeyraRadius.card, style: .continuous)
                .fill(isTargeted ? VeyraTheme.accentSoft.opacity(0.75) : Color.primary.opacity(0.035))
        )
        .overlay(
            RoundedRectangle(cornerRadius: VeyraRadius.card, style: .continuous)
                .strokeBorder(
                    isTargeted ? VeyraTheme.accent.opacity(0.55) : Color.primary.opacity(0.06),
                    lineWidth: 1
                )
        )
        .dropDestination(for: String.self) { items, _ in
            guard let raw = items.first else { return false }
            let payload = BoardDragPayload.parse(raw)

            // Dropping a column header reorders columns; dropping a card moves the
            // task. One destination keeps the hit-testing unambiguous.
            if let columnID = payload.column {
                guard let section = model.sections(for: projectID)
                    .first(where: { $0.id == columnID }) else { return false }
                BoardColumnActions.reorder(section, toIndex: sectionIndex, in: projectID, model: model)
                return true
            }

            guard let taskID = payload.task,
                  let task = model.tasks.first(where: { $0.id == taskID }) else { return false }
            onMove(task, column.sectionID)
            return true
        } isTargeted: { targeted in
            isTargeted = targeted
        }
    }

    /// Moves this column one slot left (`-1`) or right (`+1`).
    private func moveColumn(by delta: Int) {
        guard let id = column.sectionID,
              let section = model.sections(for: projectID).first(where: { $0.id == id })
        else { return }
        BoardColumnActions.reorder(
            section,
            toIndex: sectionIndex + delta,
            in: projectID,
            model: model
        )
    }

    /// `⌄ 已完成 17` — collapsed by default, click to expand.
    private var completedGroup: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(.easeOut(duration: 0.18)) { showCompleted.toggle() }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .semibold))
                        .rotationEffect(.degrees(showCompleted ? 90 : 0))
                    Text("board.completedGroup")
                        .font(VeyraFont.scaled(11, weight: .medium))
                    Text(completedTasks.count, format: .number)
                        .font(VeyraFont.scaled(11, weight: .medium).monospacedDigit())
                        .foregroundStyle(.tertiary)
                    Spacer(minLength: 0)
                }
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("board.completedGroup"))
            .accessibilityValue(Text("\(completedTasks.count)"))

            if showCompleted {
                ForEach(completedTasks, id: \.id) { task in
                    BoardCard(task: task, onMove: onMove)
                }
            }
        }
        .padding(.top, 4)
    }

    private var header: some View {
        HStack(spacing: 6) {
            Text(column.title)
                .font(VeyraFont.scaled(12, weight: .semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .contentShape(Rectangle())
                .onTapGesture(count: 2) { onRename() }

            Text(column.tasks.count, format: .number)
                .font(VeyraFont.scaled(11, weight: .medium).monospacedDigit())
                .foregroundStyle(.tertiary)

            Spacer(minLength: 2)

            Button(action: onAddTask) {
                Image(systemName: "plus")
                    .font(VeyraFont.scaled(10, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 18, height: 18)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("action.newTask"))

            Menu {
                Button(action: onAddTask) {
                    Label("action.newTask", systemImage: "plus")
                }

                Divider()

                Button(action: onRename) {
                    Label("board.renameColumn", systemImage: "pencil")
                }

                // Keyboard-only users get the same reordering the drag handle gives
                // everyone else (TickTick exposes "move left/right" in this menu).
                Button("board.column.moveLeft") { moveColumn(by: -1) }
                    .disabled(sectionIndex <= 0)

                Button("board.column.moveRight") { moveColumn(by: 1) }
                    .disabled(sectionIndex >= model.sections(for: projectID).count - 1)

                Divider()

                Button(role: .destructive, action: onDelete) {
                    Label("board.deleteColumn", systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(VeyraFont.scaled(10, weight: .semibold))
                    .foregroundStyle(.tertiary)
                    .frame(width: 18, height: 18)
                    .contentShape(Rectangle())
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .accessibilityLabel(Text("board.columnMenu"))
        }
        // The whole header is the column's drag handle (TickTick reorders columns by
        // dragging the header, not the cards inside it). The synthetic "No Section"
        // bucket has no stable identity, so it is not draggable.
        .modifier(ColumnDragSource(payload: column.sectionID.map(BoardDragPayload.column)))
        .help(Text("board.column.drag.help"))
    }
}

// MARK: - Card

private struct BoardCard: View {
    @EnvironmentObject private var model: AppModel
    let task: TaskItem
    let onMove: (TaskItem, UUID?) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 8) {
                BoardCheckbox(task: task) {
                    if task.status == .wontDo {
                        model.setWontDo(false, for: task)
                    } else {
                        model.toggleCompletion(task)
                    }
                }

                Text(task.title)
                    .font(VeyraFont.scaled(13, weight: task.isCompleted ? .regular : .medium))
                    .strikethrough(task.isCompleted || task.status == .wontDo)
                    .foregroundStyle(
                        (task.isCompleted || task.status == .wontDo)
                            ? Color.secondary
                            : Color.primary
                    )
                    .lineLimit(3)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if task.dueDate != nil || task.priority > 0 || !task.tags.isEmpty {
                HStack(spacing: 5) {
                    if let due = task.dueDate {
                        BoardDueLabel(dueDate: due, isAllDay: task.isAllDay)
                    }

                    ForEach(task.tags.prefix(2), id: \.self) { tag in
                        BoardTagChip(tag: tag)
                    }

                    if task.tags.count > 2 {
                        Text("+\(task.tags.count - 2)")
                            .font(VeyraFont.scaled(9, weight: .medium))
                            .foregroundStyle(.tertiary)
                    }

                    Spacer(minLength: 0)
                }
            }
        }
        .padding(12)
        // TickTick cards are flat white with a hairline border — no shadow, no tint.
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(VeyraTheme.cardBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.09), lineWidth: 1)
        )
        .draggable(BoardDragPayload.task(task.id))
        .contextMenu {
            Button {
                if task.status == .wontDo {
                    model.setWontDo(false, for: task)
                } else {
                    model.toggleCompletion(task)
                }
            } label: {
                Label(
                    task.status == .wontDo
                        ? String(localized: "task.wontDo.reopen")
                        : String(localized: "task.row.complete"),
                    systemImage: "checkmark.circle"
                )
            }

            Divider()

            Menu {
                Button("board.moveTo.noSection") { onMove(task, nil) }
                if let projectID = task.projectID {
                    ForEach(model.sections(for: projectID), id: \.id) { section in
                        Button(section.name) { onMove(task, section.id) }
                    }
                }
            } label: {
                Label("board.moveTo", systemImage: "arrow.right.square")
            }

            Divider()

            Button(role: .destructive) {
                model.requestDelete(task)
            } label: {
                Label("action.delete", systemImage: "trash")
            }
        }
    }
}

// MARK: - Card metadata

private struct BoardDueLabel: View {
    let dueDate: Date
    let isAllDay: Bool

    private var isOverdue: Bool {
        dueDate < Calendar.current.startOfDay(for: .now)
    }

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: isOverdue ? "exclamationmark.circle.fill" : "clock")
                .font(VeyraFont.scaled(8))
            Text(dueDate.formatted(.dateTime.month(.abbreviated).day()))
                .font(VeyraFont.scaled(10, weight: .medium))
        }
        .foregroundStyle(isOverdue ? VeyraTheme.priorityHigh : Color.secondary)
    }
}

private struct BoardTagChip: View {
    let tag: String

    var body: some View {
        Text("#\(tag)")
            .font(VeyraFont.scaled(9, weight: .medium))
            .lineLimit(1)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(Capsule().fill(VeyraTheme.tagColor(tag).opacity(0.12)))
            .foregroundStyle(VeyraTheme.tagColor(tag))
    }
}

// MARK: - Column name sheet

private struct ColumnNameSheet: View {
    let title: String
    let confirmTitle: String
    var initial = ""
    let onCommit: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @FocusState private var focused: Bool

    init(
        title: String,
        confirmTitle: String,
        initial: String = "",
        onCommit: @escaping (String) -> Void
    ) {
        self.title = title
        self.confirmTitle = confirmTitle
        self.initial = initial
        self.onCommit = onCommit
        _name = State(initialValue: initial)
    }

    private var trimmed: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(title)
                .font(VeyraFont.scaled(18, weight: .semibold))

            TextField("board.newColumn.placeholder", text: $name)
                .textFieldStyle(.roundedBorder)
                .font(VeyraFont.scaled(14))
                .focused($focused)
                .onSubmit(commit)
                .accessibilityLabel(Text("board.newColumn.placeholder"))

            HStack {
                Spacer()
                Button("action.cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(confirmTitle, action: commit)
                    .buttonStyle(.borderedProminent)
                    .tint(VeyraTheme.accent)
                    .disabled(trimmed.isEmpty)
            }
        }
        .padding(24)
        .frame(width: 360)
        .onAppear { focused = true }
    }

    private func commit() {
        guard !trimmed.isEmpty else { return }
        onCommit(trimmed)
        dismiss()
    }
}

// MARK: - Conditional drag source

/// Applies `.draggable` only when there is a payload. `View.draggable` cannot be
/// conditionally composed inline, and the board's synthetic "No Section" column must
/// not start a column drag.
private struct ColumnDragSource: ViewModifier {
    let payload: String?

    func body(content: Content) -> some View {
        if let payload {
            content.draggable(payload)
        } else {
            content
        }
    }
}

// MARK: - Column building

/// Pure column layout for the board, so the "which columns exist" rule can be
/// asserted without hosting a view.
enum BoardColumnBuilder {
    /// A list with no sections is a single column named after the list — that is what
    /// TickTick shows. Only a list that *has* sections needs an "ungrouped" bucket for
    /// the tasks that never got one. Veyra used to label the first column 未分组 even
    /// for a one-column board, which read as a bug.
    static func columns(
        tasks: [TaskItem],
        sections: [SectionItem],
        projectName: String,
        noSectionTitle: String
    ) -> [BoardColumn] {
        var result: [BoardColumn] = []
        let unsectioned = tasks.filter { $0.sectionID == nil }

        if sections.isEmpty {
            if !unsectioned.isEmpty {
                result.append(
                    BoardColumn(id: "unsectioned", title: projectName, sectionID: nil, tasks: unsectioned)
                )
            }
            return result
        }

        if !unsectioned.isEmpty {
            result.append(
                BoardColumn(id: "unsectioned", title: noSectionTitle, sectionID: nil, tasks: unsectioned)
            )
        }

        for section in sections {
            result.append(
                BoardColumn(
                    id: section.id.uuidString,
                    title: section.name,
                    sectionID: section.id,
                    tasks: tasks.filter { $0.sectionID == section.id }
                )
            )
        }

        return result
    }

    /// TickTick renders a column's open cards first and folds the completed ones into
    /// a trailing `⌄ 已完成 N` group.
    static func partition(_ tasks: [TaskItem]) -> (open: [TaskItem], completed: [TaskItem]) {
        (tasks.filter { !$0.isCompleted }, tasks.filter(\.isCompleted))
    }

    /// Long columns paginate: TickTick shows `查看更多` instead of every card.
    static func visiblePage(_ tasks: [TaskItem], expanded: Bool, pageSize: Int = 20) -> [TaskItem] {
        expanded ? tasks : Array(tasks.prefix(pageSize))
    }
}

// MARK: - Board checkbox

/// TickTick's kanban cards use a rounded **square** checkbox whose border carries the
/// priority colour (red / orange / blue / grey). The list view keeps a circle.
private struct BoardCheckbox: View {
    let task: TaskItem
    let action: () -> Void

    private var isDone: Bool { task.isCompleted }
    private var isWontDo: Bool { task.status == .wontDo }

    private var tint: Color {
        if isDone { return VeyraTheme.accent }
        if isWontDo { return Color.secondary.opacity(0.5) }
        return VeyraTheme.priorityColor(task.priority)
    }

    var body: some View {
        Button(action: action) {
            ZStack {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(isDone ? VeyraTheme.accent : Color.clear)
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .strokeBorder(tint, lineWidth: isDone ? 0 : 1.5)
                if isDone {
                    Image(systemName: "checkmark")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.white)
                } else if isWontDo {
                    Image(systemName: "nosign")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 18, height: 18)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(isDone ? "task.row.incomplete" : "task.row.complete"))
    }
}
