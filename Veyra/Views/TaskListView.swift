import SwiftUI

struct TaskListView: View {
    @EnvironmentObject private var model: AppModel
    @FocusState private var searchFocused: Bool
    @FocusState private var listFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            searchField
                .padding(.horizontal, 12)
                .padding(.top, 8)
                .padding(.bottom, 6)

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(model.filteredTasks, id: \.id) { task in
                            Button {
                                model.selectedTaskID = task.id
                            } label: {
                                TaskRowView(task: task)
                            }
                            .buttonStyle(.plain)
                            .focusable(false)
                            .id(task.id)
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
                    model.toggleSelectedTask()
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
                }
                .overlay {
                    if model.filteredTasks.isEmpty {
                        emptyState
                    }
                }
            }
        }
        .navigationTitle(listTitle)
        .navigationSubtitle(Text(taskCountSubtitle))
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
    }

    private func focusSearch() {
        guard model.searchFocusRequest > 0 else { return }
        DispatchQueue.main.async {
            searchFocused = true
            model.searchFocusRequest = 0
        }
    }

    private var taskCountSubtitle: String {
        let count = model.filteredTasks.count
        if count == 1 {
            return String(localized: "task.list.subtitle.one")
        }
        return String(format: String(localized: "task.list.subtitle.format"), count)
    }

    private func moveSelection(_ delta: Int) {
        let tasks = model.filteredTasks
        guard !tasks.isEmpty else { return }
        if let id = model.selectedTaskID,
           let index = tasks.firstIndex(where: { $0.id == id }) {
            let next = min(max(index + delta, 0), tasks.count - 1)
            model.selectedTaskID = tasks[next].id
        } else {
            model.selectedTaskID = tasks[delta > 0 ? 0 : tasks.count - 1].id
        }
    }

    private var listTitle: String {
        switch model.currentFilter {
        case .project(let id):
            model.projects.first(where: { $0.id == id })?.name
                ?? String(localized: "sidebar.projects")
        case .tag(let name):
            "#\(name)"
        default:
            model.currentFilter.localizedTitle
        }
    }

    private var isSearching: Bool {
        if case .search = model.currentFilter { return true }
        return false
    }

    @ViewBuilder
    private var emptyState: some View {
        if model.currentFilter == .completed {
            EmptyStateView(
                title: String(localized: "task.empty.completed.title"),
                subtitle: String(localized: "task.empty.completed.subtitle"),
                systemImage: "checkmark.circle"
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

// MARK: - Task row

struct TaskRowView: View {
    @EnvironmentObject private var model: AppModel
    let task: TaskItem

    @State private var isHovering = false

    private var isSelected: Bool {
        model.selectedTaskID == task.id
    }

    private var rowBackground: Color {
        if isSelected { return VeyraTheme.sidebarSelection }
        if isHovering { return Color.primary.opacity(0.05) }
        return .clear
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            CheckboxButton(isCompleted: task.isCompleted, size: 20) {
                model.toggleCompletion(task)
            }
            .padding(.top, 1)

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Text(task.title)
                        .font(.system(size: 13.5, weight: task.isCompleted ? .regular : .medium))
                        .strikethrough(task.isCompleted)
                        .foregroundStyle(task.isCompleted ? Color.secondary : Color.primary)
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
                        DueChip(dueDate: dueDate, isAllDay: task.isAllDay, isCompleted: task.isCompleted)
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
            RoundedRectangle(cornerRadius: VeyraRadius.control, style: .continuous)
                .fill(rowBackground)
        )
        .contentShape(Rectangle())
        .onHover { isHovering = $0 }
        .animation(.easeOut(duration: 0.14), value: isHovering)
        .focusEffectDisabled()
        .accessibilityElement(children: .contain)
        .accessibilityLabel(accessibilityText)
        .accessibilityIdentifier("task.row.\(task.id.uuidString)")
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
