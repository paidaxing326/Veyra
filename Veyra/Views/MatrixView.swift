import SwiftUI
import SwiftData

/// Eisenhower matrix (MTX-01…MTX-11).
///
/// Layout mirrors TickTick's reading order: the x axis is urgency and the y axis is
/// importance, so the grid reads
///
/// ```
/// ┌──────────────────────┬──────────────────────┐
/// │ II  Not urgent       │ I  Urgent            │
/// │     & important      │    & important       │
/// ├──────────────────────┼──────────────────────┤
/// │ IV  Not urgent       │ III Urgent           │
/// │     & not important  │    & not important   │
/// └──────────────────────┴──────────────────────┘
/// ```
///
/// Tasks are *not* stored in the matrix: the matrix is a view over the task store.
/// Manual placements live in `MatrixAssignmentStore`; without one, a task is placed by
/// the urgency/importance heuristic in `AppModel.inferredMatrixQuadrant`.
struct MatrixView: View {
    @EnvironmentObject private var model: AppModel

    @State private var matrixSheet: MatrixSheet?
    @State private var deletingProfile: MatrixProfile?
    @State private var collapsedNoDate: Set<Int> = []
    @State private var collapsedCompleted: Set<Int> = Set(MatrixQuadrantIndex.all)
    @State private var targetedQuadrant: Int?

    private var profile: MatrixProfile { model.selectedMatrixProfile }

    var body: some View {
        Group {
            // A brand-new store has no matrix profile yet. Creating one from `body`
            // would mutate the model during a view update, so the first frame stays
            // empty and `onAppear` seeds the default profile.
            if model.matrixProfiles.isEmpty {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                VStack(spacing: 0) {
                    header
                    Divider()
                    matrixGrid
                    if !hiddenTasks.isEmpty {
                        Divider()
                        hiddenBar
                    }
                }
            }
        }
        .background(VeyraTheme.windowBackground)
        .navigationTitle("matrix.title")
        .onAppear { _ = model.ensureDefaultMatrixProfile() }
        .sheet(item: $matrixSheet) { sheet in
            switch sheet {
            case .addTask(let index):
                MatrixQuickAddSheet(
                    quadrantTitle: MatrixQuadrantIndex.localizedTitle(for: index)
                ) { title in
                    addTask(title, to: index)
                }
            case .createProfile:
                MatrixProfileSheet(mode: .create) { name in
                    model.addMatrixProfile(name: name)
                }
            case .renameProfile(let profile):
                MatrixProfileSheet(mode: .rename(profile)) { name in
                    model.renameMatrixProfile(profile, to: name)
                }
            }
        }
        .confirmationDialog(
            "matrix.deleteView.confirm",
            isPresented: Binding(
                get: { deletingProfile != nil },
                set: { if !$0 { deletingProfile = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("action.delete", role: .destructive) {
                if let profile = deletingProfile { model.deleteMatrixProfile(profile) }
                deletingProfile = nil
            }
            Button("action.cancel", role: .cancel) { deletingProfile = nil }
        } message: {
            Text("matrix.deleteView.message")
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("matrix.title")
                    .font(.system(size: 20, weight: .semibold))
                Text("matrix.subtitle")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 12)

            Picker("matrix.view", selection: profileSelection) {
                ForEach(model.matrixProfiles, id: \.id) { candidate in
                    Text(profileName(candidate)).tag(candidate.id as UUID?)
                }
            }
            .pickerStyle(.menu)
            .labelsHidden()
            .frame(width: 190)
            .accessibilityLabel(Text("matrix.view"))

            Button {
                model.showingNewTask = true
            } label: {
                Image(systemName: "plus")
            }
            .help("matrix.addTask")
            .accessibilityLabel(Text("matrix.addTask"))

            Menu {
                Button("matrix.newView") { matrixSheet = .createProfile }
                Button("matrix.renameView") { matrixSheet = .renameProfile(profile) }
                Divider()
                Button("matrix.deleteView", role: .destructive) {
                    deletingProfile = profile
                }
            } label: {
                Image(systemName: "ellipsis")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .frame(width: 28)
            .accessibilityLabel(Text("matrix.moreActions"))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var profileSelection: Binding<UUID?> {
        Binding(
            get: {
                let profiles = model.matrixProfiles
                if let id = model.selectedMatrixProfileID,
                   profiles.contains(where: { $0.id == id }) {
                    return id
                }
                return model.selectedMatrixProfile.id
            },
            set: { model.selectedMatrixProfileID = $0 }
        )
    }

    private func profileName(_ candidate: MatrixProfile) -> String {
        candidate.name.isEmpty
            ? String(localized: "matrix.defaultProfileName")
            : candidate.name
    }

    private var hiddenTasks: [TaskItem] {
        model.matrixHiddenTasks(profile: profile)
    }

    private var hiddenBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "eye.slash")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)

            Text("matrix.hidden.title")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)

            Text(hiddenTasks.count, format: .number)
                .font(.system(size: 11, weight: .medium).monospacedDigit())
                .foregroundStyle(.tertiary)

            Spacer(minLength: 8)

            Button("matrix.hidden.showAll") {
                for task in hiddenTasks {
                    model.showTaskInMatrix(task, profile: profile)
                }
            }
            .controlSize(.small)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(VeyraTheme.cardBackground.opacity(0.7))
    }

    // MARK: - Grid

    private var matrixGrid: some View {
        GeometryReader { proxy in
            let grouped = model.matrixTasksByQuadrant(profile: profile)
            let spacing: CGFloat = 10
            VStack(spacing: spacing) {
                HStack(spacing: spacing) {
                    quadrantView(index: MatrixQuadrantIndex.notUrgentImportant, tasks: grouped[MatrixQuadrantIndex.notUrgentImportant] ?? [])
                    quadrantView(index: MatrixQuadrantIndex.urgentImportant, tasks: grouped[MatrixQuadrantIndex.urgentImportant] ?? [])
                }
                HStack(spacing: spacing) {
                    quadrantView(index: MatrixQuadrantIndex.notUrgentNotImportant, tasks: grouped[MatrixQuadrantIndex.notUrgentNotImportant] ?? [])
                    quadrantView(index: MatrixQuadrantIndex.urgentNotImportant, tasks: grouped[MatrixQuadrantIndex.urgentNotImportant] ?? [])
                }
            }
            .padding(12)
        }
    }

    private func quadrantView(index: Int, tasks: [TaskItem]) -> some View {
        MatrixQuadrantView(
            index: index,
            profile: profile,
            tasks: tasks,
            isTargeted: targetedQuadrant == index,
            collapsedNoDate: collapsedNoDate.contains(index),
            collapsedCompleted: collapsedCompleted.contains(index),
            onToggleNoDate: { toggle(&collapsedNoDate, index) },
            onToggleCompleted: { toggle(&collapsedCompleted, index) },
            onAddTask: { matrixSheet = .addTask(index) },
            onDrop: { task in model.setMatrixQuadrant(index, for: task, profile: profile) },
            onTargeted: { targeted in
                targetedQuadrant = targeted ? index : (targetedQuadrant == index ? nil : targetedQuadrant)
            }
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// Creates a task and places it in the quadrant that opened the sheet. The ID diff
    /// is reliable because `addTask` refreshes synchronously before we look for it.
    private func addTask(_ title: String, to quadrant: Int) {
        let before = Set(model.tasks.map(\.id))
        model.addTask(title: title)
        guard let created = model.tasks.first(where: { !before.contains($0.id) }) else { return }
        model.setMatrixQuadrant(quadrant, for: created, profile: profile)
    }

    private func toggle(_ set: inout Set<Int>, _ index: Int) {
        if set.contains(index) {
            set.remove(index)
        } else {
            set.insert(index)
        }
    }
}

// MARK: - Sheets

private enum MatrixSheet: Identifiable {
    case addTask(Int)
    case createProfile
    case renameProfile(MatrixProfile)

    var id: String {
        switch self {
        case .addTask(let index): "add-\(index)"
        case .createProfile: "create"
        case .renameProfile(let profile): "rename-\(profile.id.uuidString)"
        }
    }
}

private struct MatrixProfileSheet: View {
    enum Mode {
        case create
        case rename(MatrixProfile)

        var titleKey: LocalizedStringKey {
            switch self {
            case .create: "matrix.newView"
            case .rename: "matrix.renameView"
            }
        }

        var initialName: String {
            switch self {
            case .create: ""
            case .rename(let profile): profile.name
            }
        }
    }

    let mode: Mode
    let onCommit: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @FocusState private var focused: Bool

    init(mode: Mode, onCommit: @escaping (String) -> Void) {
        self.mode = mode
        self.onCommit = onCommit
        _name = State(initialValue: mode.initialName)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(mode.titleKey)
                .font(.system(size: 18, weight: .semibold))

            TextField("matrix.profileName.placeholder", text: $name)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 14))
                .focused($focused)
                .onSubmit(commit)

            HStack {
                Spacer()
                Button("action.cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("action.ok", action: commit)
                    .buttonStyle(.borderedProminent)
                    .tint(VeyraTheme.accent)
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(24)
        .frame(width: 380)
        .onAppear { focused = true }
    }

    private func commit() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        onCommit(trimmed)
        dismiss()
    }
}

// MARK: - Quadrant

private struct MatrixQuadrantView: View {
    let index: Int
    let profile: MatrixProfile
    let tasks: [TaskItem]
    let isTargeted: Bool
    let collapsedNoDate: Bool
    let collapsedCompleted: Bool
    let onToggleNoDate: () -> Void
    let onToggleCompleted: () -> Void
    let onAddTask: () -> Void
    let onDrop: (TaskItem) -> Void
    let onTargeted: (Bool) -> Void

    @EnvironmentObject private var model: AppModel

    private var color: Color {
        VeyraTheme.projectColor(
            model.matrixQuadrant(index, for: profile)?.colorHex
                ?? MatrixQuadrantIndex.defaultColorHex(for: index)
        )
    }

    private var title: String {
        if let custom = model.matrixQuadrant(index, for: profile)?.name,
           !custom.isEmpty {
            return custom
        }
        return MatrixQuadrantIndex.localizedTitle(for: index)
    }

    private var openTasks: [TaskItem] { tasks.filter { !$0.isCompleted } }
    private var completedTasks: [TaskItem] { tasks.filter(\.isCompleted) }
    private var noDateTasks: [TaskItem] {
        openTasks.filter { $0.dueDate == nil && $0.startDate == nil }
    }
    private var datedTasks: [TaskItem] {
        openTasks.filter { !($0.dueDate == nil && $0.startDate == nil) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            quadrantHeader

            Divider()
                .overlay(VeyraTheme.separator)

            ScrollView {
                VStack(alignment: .leading, spacing: 4) {
                    if tasks.isEmpty {
                        emptyState
                    } else {
                        ForEach(datedTasks, id: \.id) { task in
                            MatrixTaskRow(task: task, profile: profile, quadrantIndex: index)
                        }

                        if !noDateTasks.isEmpty {
                            groupHeader(
                                title: String(localized: "matrix.group.noDate"),
                                count: noDateTasks.count,
                                isCollapsed: collapsedNoDate,
                                action: onToggleNoDate
                            )
                            if !collapsedNoDate {
                                ForEach(noDateTasks, id: \.id) { task in
                                    MatrixTaskRow(task: task, profile: profile, quadrantIndex: index)
                                }
                            }
                        }

                        if !completedTasks.isEmpty {
                            groupHeader(
                                title: String(localized: "matrix.group.completed"),
                                count: completedTasks.count,
                                isCollapsed: collapsedCompleted,
                                action: onToggleCompleted
                            )
                            if !collapsedCompleted {
                                ForEach(completedTasks, id: \.id) { task in
                                    MatrixTaskRow(task: task, profile: profile, quadrantIndex: index)
                                }
                            }
                        }
                    }
                }
                .padding(8)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: VeyraRadius.card, style: .continuous)
                .fill(VeyraTheme.cardBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: VeyraRadius.card, style: .continuous)
                        .fill(color.opacity(0.035))
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: VeyraRadius.card, style: .continuous)
                .strokeBorder(
                    isTargeted ? VeyraTheme.accent : VeyraTheme.separator,
                    lineWidth: isTargeted ? 2 : 1
                )
        )
        .dropDestination(for: String.self) { items, _ in
            guard let id = items.first.flatMap(UUID.init(uuidString:)),
                  let task = model.activeTasks.first(where: { $0.id == id }) else {
                return false
            }
            onDrop(task)
            return true
        } isTargeted: { targeted in
            onTargeted(targeted)
        }
        .animation(.easeOut(duration: 0.12), value: isTargeted)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(verbatim: "\(title), \(tasks.count)"))
    }

    private var quadrantHeader: some View {
        HStack(spacing: 8) {
            Text(MatrixQuadrantIndex.romanNumeral(for: index))
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(color)
                .frame(width: 20, height: 20)
                .background(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(color.opacity(0.12))
                )

            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.85)

            Spacer(minLength: 4)

            Text(tasks.count, format: .number)
                .font(.system(size: 11, weight: .medium).monospacedDigit())
                .foregroundStyle(.secondary)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(
                    Capsule().fill(Color.primary.opacity(0.05))
                )

            Button(action: onAddTask) {
                Image(systemName: "plus")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 20, height: 20)
            }
            .buttonStyle(.plain)
            .help("matrix.addTask")
            .accessibilityLabel(Text("matrix.addTask"))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
    }

    private func groupHeader(
        title: String,
        count: Int,
        isCollapsed: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: isCollapsed ? "chevron.right" : "chevron.down")
                    .font(.system(size: 8, weight: .semibold))
                    .foregroundStyle(.tertiary)
                Text(title)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)
                Text(count, format: .number)
                    .font(.system(size: 10, weight: .medium).monospacedDigit())
                    .foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 4)
        .padding(.vertical, 3)
        .accessibilityLabel(Text(verbatim: "\(title), \(count)"))
    }

    private var emptyState: some View {
        VStack(spacing: 6) {
            Image(systemName: "square.dashed")
                .font(.system(size: 16, weight: .regular))
                .foregroundStyle(.tertiary)
            Text("matrix.quadrant.empty")
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)
            Text("matrix.quadrant.empty.hint")
                .font(.system(size: 10))
                .foregroundStyle(.tertiary.opacity(0.8))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
    }
}

// MARK: - Task row

private struct MatrixTaskRow: View {
    let task: TaskItem
    let profile: MatrixProfile
    let quadrantIndex: Int

    @EnvironmentObject private var model: AppModel
    @State private var isHovering = false

    private var projectName: String? {
        guard let projectID = task.projectID else { return nil }
        return model.projects.first(where: { $0.id == projectID })?.name
    }

    var body: some View {
        HStack(spacing: 8) {
            CheckboxButton(isCompleted: task.isCompleted, size: 17) {
                TaskActions.complete([task], model: model)
            }

            Text(task.title)
                .font(.system(size: 12))
                .foregroundStyle(task.isCompleted ? Color.secondary : Color.primary)
                .strikethrough(task.isCompleted, color: .secondary)
                .lineLimit(1)

            Spacer(minLength: 4)

            if let projectName {
                Text(projectName)
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }

            if !task.notes.isEmpty {
                Image(systemName: "note.text")
                    .font(.system(size: 9))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: VeyraRadius.small, style: .continuous)
                .fill(isHovering ? Color.primary.opacity(0.045) : Color.clear)
        )
        .contentShape(Rectangle())
        .onHover { isHovering = $0 }
        .onTapGesture {
            model.selectedTaskID = task.id
        }
        .draggable(task.id.uuidString)
        .contextMenu {
            Menu("matrix.moveToQuadrant") {
                ForEach(MatrixQuadrantIndex.all, id: \.self) { candidate in
                    Button {
                        model.setMatrixQuadrant(candidate, for: task, profile: profile)
                    } label: {
                        HStack {
                            Text(MatrixQuadrantIndex.localizedTitle(for: candidate))
                            if candidate == quadrantIndex {
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                }
            }
            Button("matrix.removeFromMatrix") {
                model.removeTaskFromMatrix(task, profile: profile)
                if model.selectedTaskID == task.id { model.selectedTaskID = nil }
            }
            Divider()
            Button("matrix.openDetail") {
                model.selectedTaskID = task.id
            }
            Button(task.isCompleted ? "task.reopen" : "task.complete") {
                TaskActions.complete([task], model: model)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(task.title))
    }
}


// MARK: - Quadrant quick add

private struct MatrixQuickAddSheet: View {
    let quadrantTitle: String
    let onAdd: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 3) {
                Text("matrix.newTask.title")
                    .font(.system(size: 18, weight: .semibold))
                Text(quadrantTitle)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }

            TextField("matrix.newTask.placeholder", text: $title)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 14))
                .focused($focused)
                .onSubmit(commit)

            HStack {
                Spacer()
                Button("action.cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("action.addTask", action: commit)
                    .buttonStyle(.borderedProminent)
                    .tint(VeyraTheme.accent)
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(24)
        .frame(width: 380)
        .onAppear { focused = true }
    }

    private func commit() {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        onAdd(trimmed)
        dismiss()
    }
}
