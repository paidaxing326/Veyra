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
    @State private var collapsedBuckets: [Int: Set<MatrixDateBucket>] = [:]
    @State private var collapsedCompleted: Set<Int> = []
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
        .toolbar { matrixToolbar }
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

    /// TickTick keeps exactly one title (the window title) and puts the profile
    /// switcher plus the add/overflow actions in the toolbar. The old in-content
    /// header duplicated the title and pushed the quadrants down.
    @ToolbarContentBuilder
    private var matrixToolbar: some ToolbarContent {
        ToolbarItem(placement: .principal) {
            Picker("matrix.view", selection: profileSelection) {
                ForEach(model.matrixProfiles, id: \.id) { candidate in
                    Text(profileName(candidate)).tag(candidate.id as UUID?)
                }
            }
            .pickerStyle(.menu)
            .labelsHidden()
            .frame(minWidth: 120, maxWidth: 200)
            .accessibilityLabel(Text("matrix.view"))
        }

        ToolbarItemGroup(placement: .primaryAction) {
            Button {
                model.showingNewTask = true
            } label: {
                Label("matrix.addTask", systemImage: "plus")
            }
            .help("matrix.addTask")

            Menu {
                Button("matrix.newView") { matrixSheet = .createProfile }
                Button("matrix.renameView") { matrixSheet = .renameProfile(profile) }
                Divider()
                Button("matrix.deleteView", role: .destructive) {
                    deletingProfile = profile
                }
            } label: {
                Label("matrix.moreActions", systemImage: "ellipsis")
            }
            .menuStyle(.borderlessButton)
            .accessibilityLabel(Text("matrix.moreActions"))
        }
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
            let spacing: CGFloat = 8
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
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
        }
    }

    private func quadrantView(index: Int, tasks: [TaskItem]) -> some View {
        MatrixQuadrantView(
            index: index,
            profile: profile,
            tasks: tasks,
            isTargeted: targetedQuadrant == index,
            collapsedBuckets: collapsedBuckets[index] ?? [],
            collapsedCompleted: collapsedCompleted.contains(index),
            onToggleBucket: { bucket in toggle(bucket, in: index) },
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

    private func toggle(_ bucket: MatrixDateBucket, in index: Int) {
        var current = collapsedBuckets[index] ?? []
        if current.contains(bucket) { current.remove(bucket) } else { current.insert(bucket) }
        collapsedBuckets[index] = current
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

/// Quadrant geometry, aligned with TickTick's matrix panel (audit MX-M1/M5).
enum MatrixMetrics {
    static let quadrantRadius: CGFloat = 10
    static let headerHeight: CGFloat = 45
    static let rowHeight: CGFloat = 40
    static let titleSize: CGFloat = 13
    static let metaSize: CGFloat = 11
    static let groupHeaderHeight: CGFloat = 26
    static let cardTint: Double = 0.03
}

// MARK: - Date buckets

/// TickTick breaks each quadrant into date buckets instead of dumping every dated
/// task in one undifferentiated pile. Order matters: it is the reading order.
enum MatrixDateBucket: Int, CaseIterable, Hashable, Sendable {
    case overdue
    case today
    case tomorrow
    case next7
    case later
    case noDate

    var titleKey: String {
        switch self {
        case .overdue: "matrix.group.overdue"
        case .today: "matrix.group.today"
        case .tomorrow: "matrix.group.tomorrow"
        case .next7: "matrix.group.next7"
        case .later: "matrix.group.later"
        case .noDate: "matrix.group.noDate"
        }
    }
}

enum MatrixDateGrouping {
    /// `dueDate` wins; a task with only a start date falls into the bucket of its
    /// start date so it does not disappear into "no date".
    static func effectiveDate(_ task: TaskItem) -> Date? {
        task.dueDate ?? task.startDate
    }

    static func bucket(
        for date: Date?,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> MatrixDateBucket {
        guard let date else { return .noDate }
        let today = calendar.startOfDay(for: now)
        let day = calendar.startOfDay(for: date)
        if day < today { return .overdue }
        if day == today { return .today }
        guard let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) else {
            return .later
        }
        if day == tomorrow { return .tomorrow }
        guard let weekEnd = calendar.date(byAdding: .day, value: 7, to: today) else {
            return .later
        }
        if day <= weekEnd { return .next7 }
        return .later
    }

    /// Open tasks only, bucketed and ordered. Empty buckets are dropped.
    static func groups(
        _ tasks: [TaskItem],
        now: Date = .now,
        calendar: Calendar = .current
    ) -> [(bucket: MatrixDateBucket, tasks: [TaskItem])] {
        let open = tasks.filter { !$0.isCompleted }
        var byBucket: [MatrixDateBucket: [TaskItem]] = [:]
        for task in open {
            let bucket = bucket(for: effectiveDate(task), now: now, calendar: calendar)
            byBucket[bucket, default: []].append(task)
        }
        return MatrixDateBucket.allCases.compactMap { bucket in
            guard let items = byBucket[bucket], !items.isEmpty else { return nil }
            return (bucket, items)
        }
    }
}

private struct MatrixQuadrantView: View {
    let index: Int
    let profile: MatrixProfile
    let tasks: [TaskItem]
    let isTargeted: Bool
    let collapsedBuckets: Set<MatrixDateBucket>
    let collapsedCompleted: Bool
    let onToggleBucket: (MatrixDateBucket) -> Void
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

    private var completedTasks: [TaskItem] { tasks.filter(\.isCompleted) }
    private var dateGroups: [(bucket: MatrixDateBucket, tasks: [TaskItem])] {
        MatrixDateGrouping.groups(tasks)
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
                        ForEach(dateGroups, id: \.bucket) { group in
                            groupHeader(
                                title: String(localized: String.LocalizationValue(group.bucket.titleKey)),
                                count: group.tasks.count,
                                isCollapsed: collapsedBuckets.contains(group.bucket),
                                action: { onToggleBucket(group.bucket) }
                            )
                            if !collapsedBuckets.contains(group.bucket) {
                                ForEach(group.tasks, id: \.id) { task in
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
            // Flat tinted tile, matching TickTick's quadrant panels instead of a
            // raised card: no white surface, no shadow, one hairline border.
            RoundedRectangle(cornerRadius: MatrixMetrics.quadrantRadius, style: .continuous)
                .fill(color.opacity(0.03))
        )
        .overlay(
            RoundedRectangle(cornerRadius: MatrixMetrics.quadrantRadius, style: .continuous)
                .strokeBorder(
                    isTargeted ? VeyraTheme.accent : VeyraTheme.separator.opacity(0.5),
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
        .padding(.horizontal, 12)
        .frame(height: MatrixMetrics.headerHeight)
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
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                Text(count, format: .number)
                    .font(.system(size: 11, weight: .medium).monospacedDigit())
                    .foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 6)
        .frame(height: MatrixMetrics.groupHeaderHeight)
        .accessibilityLabel(Text(verbatim: "\(title), \(count)"))
    }

    private var emptyState: some View {
        Text("matrix.quadrant.empty")
            .font(.system(size: 11))
            .foregroundStyle(.tertiary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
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

    /// TickTick shows "今天 / 明天 / MM/dd" on the row, not a full date.
    private func dueLabel(for date: Date) -> String {
        let calendar = Calendar.current
        if task.isCompleted, let completedAt = task.completedAt {
            return completedAt.formatted(.dateTime.month(.twoDigits).day(.twoDigits))
        }
        if calendar.isDateInToday(date) { return String(localized: "matrix.due.today") }
        if calendar.isDateInTomorrow(date) { return String(localized: "matrix.due.tomorrow") }
        if calendar.isDateInYesterday(date) { return String(localized: "matrix.due.yesterday") }
        return date.formatted(.dateTime.month(.twoDigits).day(.twoDigits))
    }

    var body: some View {
        HStack(spacing: 8) {
            CheckboxButton(isCompleted: task.isCompleted, size: 17) {
                TaskActions.complete([task], model: model)
            }

            Text(task.title)
                .font(.system(size: MatrixMetrics.titleSize))
                .foregroundStyle(task.isCompleted ? Color.secondary : Color.primary)
                .strikethrough(task.isCompleted, color: .secondary)
                .lineLimit(1)

            if !task.notes.isEmpty {
                Image(systemName: "note.text")
                    .font(.system(size: 9))
                    .foregroundStyle(.tertiary)
            }

            Spacer(minLength: 4)

            if let projectName {
                Text(projectName)
                    .font(.system(size: MatrixMetrics.metaSize))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
                    .frame(maxWidth: 80, alignment: .trailing)
            }

            if let due = MatrixDateGrouping.effectiveDate(task) {
                Text(dueLabel(for: due))
                    .font(.system(size: MatrixMetrics.metaSize))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 8)
        .frame(height: MatrixMetrics.rowHeight)
        .background(
            Rectangle()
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
