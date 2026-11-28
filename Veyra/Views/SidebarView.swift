import SwiftUI

/// Presentation payload for the single filter sheet (create and edit share one
/// modifier so SwiftUI never has two sheets racing on the same view).
private enum FilterSheet: Identifiable {
    case create
    case edit(FilterItem)

    var id: String {
        switch self {
        case .create: "create"
        case .edit(let filter): "edit-\(filter.id.uuidString)"
        }
    }
}

struct SidebarView: View {
    @EnvironmentObject private var model: AppModel

    /// The Trash is a local mode rather than a `SidebarSelection` case: that enum is
    /// owned by Workstream A (`Veyra/Persistence/AppModel.swift`).
    @Binding var showingTrash: Bool

    @State private var showingNewProject = false
    @State private var showingNewFolder = false
    /// Set when "New List" was opened from a folder's context menu, so the created
    /// list lands inside that folder instead of at the top level.
    @State private var newListGroup: ProjectGroup?
    @State private var showingNewTag = false
    @State private var pendingProjectDeletion: ProjectItem?
    @State private var pendingGroupDissolve: ProjectGroup?
    @State private var renamingGroup: ProjectGroup?
    @State private var pendingTagDeletion: TagItem?
    @State private var pendingFilterDeletion: FilterItem?
    @State private var renamingProject: ProjectItem?
    @State private var renamingTag: TagItem?
    @State private var renamingFilter: FilterItem?
    @State private var recoloringProject: ProjectItem?
    @State private var filterSheet: FilterSheet?
    @FocusState private var sidebarFocused: Bool

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 1) {
                sectionHeader(String(localized: "sidebar.smartLists"))

                sidebarButton(
                    .all,
                    title: String(localized: "sidebar.all"),
                    systemImage: "checklist",
                    tint: .blue,
                    count: model.allCount
                )
                sidebarButton(
                    .today,
                    title: String(localized: "sidebar.today"),
                    systemImage: "sun.max",
                    tint: .orange,
                    count: model.todayCount
                )
                sidebarButton(
                    .tomorrow,
                    title: String(localized: "sidebar.tomorrow"),
                    systemImage: "arrow.right.circle",
                    tint: .teal,
                    count: model.tomorrowCount
                )
                sidebarButton(
                    .upcoming,
                    title: String(localized: "sidebar.upcoming"),
                    systemImage: "calendar",
                    tint: .teal,
                    count: model.upcomingCount
                )
                sidebarButton(
                    .inbox,
                    title: String(localized: "sidebar.inbox"),
                    systemImage: "tray",
                    count: model.inboxCount
                )
                sidebarButton(
                    .summary,
                    title: String(localized: "sidebar.summary"),
                    systemImage: "chart.bar.doc.horizontal",
                    tint: VeyraTheme.accent
                )
                // TickTick keeps notes inside the list tree (they are a list type),
                // so Notes is a sidebar row rather than a rail module (UI/UX gate
                // M1.4 §2.1). No count: the notes store is a separate observable and a
                // stale number would be worse than none.
                sidebarButton(
                    .notes,
                    title: String(localized: "sidebar.notes"),
                    systemImage: "note.text",
                    tint: .yellow
                )

                listsSectionHeader

                // Folders come first, then the lists that sit at the top level:
                // TickTick never mixes the two in one flat run of rows.
                ForEach(model.groups, id: \.id) { group in
                    folderRow(group)
                }

                ForEach(ungroupedLists, id: \.id) { project in
                    projectRow(project)
                }

                if model.groups.isEmpty && ungroupedLists.isEmpty {
                    emptyHint("sidebar.noProjects")
                }

                // Always visible: archiving has to be discoverable before the first
                // list is archived, and the empty state explains what the row is for.
                sidebarButton(
                    .archivedProjects,
                    title: String(localized: "sidebar.archivedLists"),
                    systemImage: "archivebox",
                    tint: .secondary,
                    count: model.archivedProjects.isEmpty ? nil : model.archivedProjects.count
                )

                sectionHeader(
                    String(localized: "sidebar.filters"),
                    addAction: { filterSheet = .create },
                    addHelp: "sidebar.addFilter"
                )

                ForEach(model.filters, id: \.id) { filter in
                    filterRow(filter)
                }

                if model.filters.isEmpty {
                    emptyHint("sidebar.noFilters")
                }

                sectionHeader(
                    String(localized: "sidebar.tags"),
                    addAction: { showingNewTag = true },
                    addHelp: "sidebar.addTag"
                )

                ForEach(model.tags, id: \.id) { tag in
                    tagRow(tag)
                }

                if model.tags.isEmpty {
                    emptyHint("sidebar.noTags")
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 8)
        }
        .background(.ultraThinMaterial)
        .focusable()
        .focusEffectDisabled()
        .focused($sidebarFocused)
        .onKeyPress(.downArrow) {
            moveSelection(1)
            return .handled
        }
        .onKeyPress(.upArrow) {
            moveSelection(-1)
            return .handled
        }
        .safeAreaInset(edge: .bottom) {
            terminalFooter
        }
        .navigationTitle("app.name")
        .onChange(of: model.selection) { _, _ in
            model.pruneSelection()
        }
        .onChange(of: model.selection) { _, selection in
            // Selecting a list that lives inside a collapsed folder (via keyboard
            // navigation or drag-and-drop) must reveal it, not hide the selection.
            guard case .project(let id) = selection else { return }
            guard let group = model.groups.first(where: { group in
                group.isCollapsed && model.projects(in: group).contains { $0.id == id }
            }) else { return }
            model.setGroupCollapsed(false, for: group)
        }
        .sheet(isPresented: $showingNewProject) {
            ItemSheet(
                title: "project.new.title",
                placeholder: "sidebar.projectNamePlaceholder",
                createTitle: "project.create",
                isPresented: $showingNewProject
            ) { name, color in
                let known = Set(model.projects.map(\.id))
                model.addProject(name: name, colorHex: color)
                // A list created from inside a folder is born inside that folder.
                if let group = newListGroup,
                   let created = model.projects.first(where: { !known.contains($0.id) }) {
                    model.moveProject(created, toGroup: group)
                }
                newListGroup = nil
            }
        }
        .sheet(isPresented: $showingNewTag) {
            ItemSheet(
                title: "tag.new.title",
                placeholder: "sidebar.tagNamePlaceholder",
                createTitle: "tag.create",
                isPresented: $showingNewTag
            ) { name, _ in
                model.addTag(name: name)
            }
        }
        .sheet(item: $renamingProject) { project in
            RenameSheet(
                title: VeyraL10n.text("sidebar.renameProject", en: "Rename List", zh: "重命名清单"),
                placeholder: "sidebar.projectNamePlaceholder",
                initial: project.name
            ) { name in
                rename(project, to: name)
            }
        }
        .sheet(isPresented: $showingNewFolder) {
            FolderNameSheet(
                title: String(localized: "sidebar.newFolder.title"),
                confirmTitle: String(localized: "sidebar.createFolder")
            ) { name in
                model.addProjectGroup(name: name)
            }
        }
        .sheet(item: $renamingGroup) { group in
            FolderNameSheet(
                title: String(localized: "sidebar.renameFolder.title"),
                confirmTitle: String(localized: "action.ok"),
                initial: group.name
            ) { name in
                model.renameProjectGroup(group, to: name)
            }
        }
        .confirmationDialog(
            "sidebar.dissolveFolder.confirm.title",
            isPresented: Binding(
                get: { pendingGroupDissolve != nil },
                set: { if !$0 { pendingGroupDissolve = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("sidebar.dissolveFolder", role: .destructive) {
                if let group = pendingGroupDissolve {
                    model.dissolveProjectGroup(group)
                }
                pendingGroupDissolve = nil
            }
            Button("action.cancel", role: .cancel) {
                pendingGroupDissolve = nil
            }
        } message: {
            Text("sidebar.dissolveFolder.confirm.message")
        }
        .sheet(item: $renamingTag) { tag in
            RenameSheet(
                title: VeyraL10n.text("sidebar.renameTag", en: "Rename Tag", zh: "重命名标签"),
                placeholder: "sidebar.tagNamePlaceholder",
                initial: tag.name
            ) { name in
                rename(tag, to: name)
            }
        }
        .sheet(item: $recoloringProject) { project in
            ColorPickerSheet(project: project) { hex in
                project.colorHex = hex
                model.save()
                model.refresh()
            }
        }
        .sheet(item: $filterSheet) { sheet in
            switch sheet {
            case .create:
                FilterEditorView { created in
                    selectFilter(created)
                }
            case .edit(let filter):
                filterEditor(for: filter)
            }
        }
        .sheet(item: $renamingFilter) { filter in
            RenameSheet(
                title: String(localized: "filter.rename.title"),
                placeholder: "filter.name.placeholder",
                initial: filter.name
            ) { name in
                // `updateFilter` silently rejects a duplicate name; surface it instead
                // of closing the sheet as if the rename had worked.
                let taken = model.filters.contains {
                    $0.id != filter.id
                        && $0.name.caseInsensitiveCompare(name) == .orderedSame
                }
                if taken {
                    model.errorMessage = String(localized: "filter.error.duplicateName")
                } else {
                    model.updateFilter(filter, name: name)
                }
            }
        }
        .confirmationDialog(
            "filter.delete.confirm.title",
            isPresented: Binding(
                get: { pendingFilterDeletion != nil },
                set: { if !$0 { pendingFilterDeletion = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("filter.delete", role: .destructive) {
                if let filter = pendingFilterDeletion {
                    if model.selection == .filter(filter.id) { model.selection = .all }
                    model.deleteFilter(filter)
                }
                pendingFilterDeletion = nil
            }
            Button("action.cancel", role: .cancel) {
                pendingFilterDeletion = nil
            }
        } message: {
            Text("filter.delete.confirm.message")
        }
        .confirmationDialog(
            "sidebar.deleteProject.confirm.title",
            isPresented: Binding(
                get: { pendingProjectDeletion != nil },
                set: { if !$0 { pendingProjectDeletion = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("sidebar.deleteProject", role: .destructive) {
                if let project = pendingProjectDeletion {
                    model.deleteProject(project)
                }
                pendingProjectDeletion = nil
            }
            Button("action.cancel", role: .cancel) {
                pendingProjectDeletion = nil
            }
        } message: {
            Text("sidebar.deleteProject.confirm.message")
        }
        .confirmationDialog(
            "sidebar.deleteTag.confirm.title",
            isPresented: Binding(
                get: { pendingTagDeletion != nil },
                set: { if !$0 { pendingTagDeletion = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("sidebar.deleteTag", role: .destructive) {
                if let tag = pendingTagDeletion {
                    model.deleteTag(tag)
                }
                pendingTagDeletion = nil
            }
            Button("action.cancel", role: .cancel) {
                pendingTagDeletion = nil
            }
        } message: {
            Text("sidebar.deleteTag.confirm.message")
        }
    }

    // MARK: - Rename

    private func rename(_ project: ProjectItem, to rawName: String) {
        let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != project.name else { return }
        project.name = trimmed
        model.save()
        model.refresh()
    }

    /// Tags are stored as strings on each task, so renaming rewrites every task too.
    private func rename(_ tag: TagItem, to rawName: String) {
        let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty, trimmed != tag.name else { return }

        for task in model.tasks {
            guard let index = task.tags.firstIndex(where: {
                $0.caseInsensitiveCompare(tag.name) == .orderedSame
            }) else { continue }
            task.tags[index] = trimmed
            task.modifiedAt = .now
        }
        tag.name = trimmed
        model.save()
        model.refresh()
    }

    // MARK: - Building blocks

    private func sidebarButton(
        _ selection: SidebarSelection,
        title: String,
        systemImage: String,
        tint: Color = VeyraTheme.accent,
        count: Int? = nil
    ) -> some View {
        Button {
            showingTrash = false
            model.showingCalendar = false
            model.selection = selection
        } label: {
            SidebarRow(
                title: title,
                systemImage: systemImage,
                tint: tint,
                count: count,
                isSelected: isSelected(selection)
            )
        }
        .buttonStyle(.plain)
        .focusable(false)
        .contextMenu {
            Button {
                model.showingNewTask = true
            } label: {
                Label("action.newTask", systemImage: "plus")
            }
        }
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected(selection) ? [.isSelected] : [])
    }

    private func isSelected(_ selection: SidebarSelection) -> Bool {
        model.selection == selection
    }

    // MARK: - Lists

    /// Lists at the top level of the sidebar (not inside a folder, not archived).
    private var ungroupedLists: [ProjectItem] {
        model.ungroupedProjects.filter { !$0.isArchived }
    }

    private func projectRow(_ project: ProjectItem, indented: Bool = false) -> some View {
        Button {
            showingTrash = false
            model.showingCalendar = false
            model.selection = .project(project.id)
        } label: {
            SidebarRow(
                title: project.name,
                projectColor: VeyraTheme.projectColor(project.colorHex),
                count: model.projectCount(project.id),
                isSelected: isSelected(.project(project.id))
            )
        }
        .buttonStyle(.plain)
        .focusable(false)
        .padding(.leading, indented ? 14 : 0)
        .draggable(project.id.uuidString)
        .contextMenu {
            Button {
                model.showingNewTask = true
            } label: {
                Label("action.newTask", systemImage: "plus")
            }

            Divider()

            Button {
                renamingProject = project
            } label: {
                Label(
                    VeyraL10n.text("sidebar.rename", en: "Rename…", zh: "重命名…"),
                    systemImage: "pencil"
                )
            }

            Button {
                recoloringProject = project
            } label: {
                Label(
                    VeyraL10n.text("sidebar.changeColor", en: "Change Color…", zh: "更改颜色…"),
                    systemImage: "paintpalette"
                )
            }

            Menu {
                Button("sidebar.folder.none") {
                    model.moveProject(project, toGroup: nil)
                }
                ForEach(model.groups, id: \.id) { group in
                    Button(group.name) {
                        model.moveProject(project, toGroup: group)
                    }
                }
            } label: {
                Label("sidebar.moveToFolder", systemImage: "folder")
            }

            Button {
                model.setArchived(true, for: project)
            } label: {
                Label("sidebar.archive", systemImage: "archivebox")
            }

            Divider()

            Button("sidebar.deleteProject", role: .destructive) {
                pendingProjectDeletion = project
            }
        }
    }

    // MARK: - Folders

    /// TickTick's list section header: the `+` offers both "New List" and
    /// "New Folder" instead of forcing a second button into the sidebar.
    private var listsSectionHeader: some View {
        HStack {
            SectionHeader(title: String(localized: "sidebar.projects"))
            Spacer()
            Menu {
                Button {
                    newListGroup = nil
                    showingNewProject = true
                } label: {
                    Label("sidebar.newList", systemImage: "list.bullet")
                }

                Button {
                    showingNewFolder = true
                } label: {
                    Label("sidebar.newFolder", systemImage: "folder")
                }
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 18, height: 18)
                    .contentShape(Rectangle())
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .accessibilityLabel(Text("sidebar.addListOrFolder"))
            .help(Text("sidebar.addListOrFolder"))
        }
        .padding(.horizontal, 10)
        .padding(.top, 10)
        .padding(.bottom, 2)
        .contextMenu {
            Button("sidebar.collapseAllFolders") { setAllFoldersCollapsed(true) }
            Button("sidebar.expandAllFolders") { setAllFoldersCollapsed(false) }
        }
        // Dropping a list on the section header moves it back to the top level.
        .dropDestination(for: String.self) { items, _ in
            moveDroppedList(items, to: nil)
        } isTargeted: { _ in }
    }

    private func setAllFoldersCollapsed(_ collapsed: Bool) {
        for group in model.groups {
            model.setGroupCollapsed(collapsed, for: group)
        }
    }

    private func folderRow(_ group: ProjectGroup) -> some View {
        let children = model.projects(in: group).filter { !$0.isArchived }
        let collapsed = group.isCollapsed

        return VStack(alignment: .leading, spacing: 0) {
            Button {
                model.setGroupCollapsed(!collapsed, for: group)
            } label: {
                FolderRow(
                    title: group.name,
                    count: children.count,
                    isCollapsed: collapsed
                )
            }
            .buttonStyle(.plain)
            .focusable(false)
            .accessibilityLabel(group.name)
            .accessibilityAddTraits(.isButton)
            .contextMenu {
                Button {
                    newListGroup = group
                    showingNewProject = true
                } label: {
                    Label("sidebar.newListInFolder", systemImage: "list.bullet")
                }

                Divider()

                Button {
                    renamingGroup = group
                } label: {
                    Label(
                        VeyraL10n.text("sidebar.renameFolder", en: "Rename…", zh: "重命名…"),
                        systemImage: "pencil"
                    )
                }

                Divider()

                Button("sidebar.dissolveFolder", role: .destructive) {
                    pendingGroupDissolve = group
                }
            }

            if !collapsed {
                if children.isEmpty {
                    Text("sidebar.folder.empty")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .padding(.horizontal, 30)
                        .padding(.vertical, 5)
                } else {
                    ForEach(children, id: \.id) { project in
                        projectRow(project, indented: true)
                    }
                }
            }
        }
        .padding(.leading, 0)
        .dropDestination(for: String.self) { items, _ in
            moveDroppedList(items, to: group)
        } isTargeted: { _ in }
    }

    /// Drag-and-drop landing zone shared by folders and the section header.
    /// Returns `false` for anything that is not a list so SwiftUI keeps looking for
    /// another destination instead of reporting a successful drop.
    private func moveDroppedList(_ items: [String], to group: ProjectGroup?) -> Bool {
        guard let raw = items.first,
              let id = UUID(uuidString: raw),
              let project = model.projects.first(where: { $0.id == id }) else { return false }
        model.moveProject(project, toGroup: group)
        return true
    }

    // MARK: - Tags

    private func tagRow(_ tag: TagItem) -> some View {
        Button {
            showingTrash = false
            model.showingCalendar = false
            model.selection = .tag(tag.id)
        } label: {
            SidebarRow(
                title: "#\(tag.name)",
                systemImage: "tag",
                tint: VeyraTheme.tagColor(tag.name),
                count: model.tagCount(tag.name),
                isSelected: isSelected(.tag(tag.id))
            )
        }
        .buttonStyle(.plain)
        .focusable(false)
        .contextMenu {
            Button {
                model.showingNewTask = true
            } label: {
                Label("action.newTask", systemImage: "plus")
            }

            Divider()

            Button {
                renamingTag = tag
            } label: {
                Label(
                    VeyraL10n.text("sidebar.rename", en: "Rename…", zh: "重命名…"),
                    systemImage: "pencil"
                )
            }

            Divider()

            Button("sidebar.deleteTag", role: .destructive) {
                pendingTagDeletion = tag
            }
        }
    }

    // MARK: - Saved filters

    private func filterRow(_ filter: FilterItem) -> some View {
        Button {
            showingTrash = false
            selectFilter(filter)
        } label: {
            SidebarRow(
                title: filter.name,
                systemImage: filter.icon.isEmpty
                    ? "line.3.horizontal.decrease.circle"
                    : filter.icon,
                tint: VeyraTheme.projectColor(filter.colorHex),
                count: model.filterCount(for: filter),
                isSelected: isSelected(.filter(filter.id))
            )
        }
        .buttonStyle(.plain)
        .focusable(false)
        .accessibilityLabel(filter.name)
        .accessibilityAddTraits(isSelected(.filter(filter.id)) ? [.isSelected] : [])
        .contextMenu {
            Button {
                model.showingNewTask = true
            } label: {
                Label("action.newTask", systemImage: "plus")
            }

            Divider()

            Button {
                filterSheet = .edit(filter)
            } label: {
                Label("filter.edit", systemImage: "slider.horizontal.3")
            }

            Button {
                renamingFilter = filter
            } label: {
                Label("sidebar.rename", systemImage: "pencil")
            }

            Divider()

            Button("filter.delete", role: .destructive) {
                pendingFilterDeletion = filter
            }
        }
    }

    private func selectFilter(_ filter: FilterItem) {
        model.showingCalendar = false
        model.selection = .filter(filter.id)
    }

    private func filterEditor(for filter: FilterItem) -> some View {
        // Capture the id up front: after `deleteFilter` runs, the model object is
        // invalidated and must not be read again.
        let filterID = filter.id
        return FilterEditorView(
            filter: filter,
            onSaved: { selectFilter($0) },
            onDeleted: {
                if model.selection == .filter(filterID) { model.selection = .all }
            }
        )
    }

    private func sectionHeader(
        _ title: String,
        addAction: (() -> Void)? = nil,
        addHelp: LocalizedStringKey = ""
    ) -> some View {
        HStack {
            SectionHeader(title: title)
            Spacer()
            if let addAction {
                Button(action: addAction) {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 18, height: 18)
                }
                .buttonStyle(.plain)
                .help(addHelp)
                .accessibilityLabel(Text(addHelp))
            }
        }
        .padding(.horizontal, 10)
        .padding(.top, 10)
        .padding(.bottom, 2)
    }

    private func emptyHint(_ key: LocalizedStringKey) -> some View {
        Text(key)
            .font(.caption)
            .foregroundStyle(.tertiary)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
    }

    /// TickTick keeps the terminal states (完成 / 已放弃 / 垃圾桶) in their own group
    /// at the bottom of the sidebar; the "Show Completed" switch sits underneath
    /// (DESIGN §4.1 footer).
    private var terminalFooter: some View {
        VStack(spacing: 1) {
            Divider()

            sidebarButton(
                .completed,
                title: String(localized: "sidebar.completed"),
                systemImage: "checkmark.circle",
                tint: .green,
                count: model.completedOnlyCount
            )

            sidebarButton(
                .wontDo,
                title: String(localized: "sidebar.wontDo"),
                systemImage: "nosign",
                tint: .secondary,
                count: model.wontDoCount
            )

            Button {
                showingTrash = true
            } label: {
                SidebarRow(
                    title: String(localized: "sidebar.trash"),
                    systemImage: "trash",
                    tint: .secondary,
                    count: model.trashCount,
                    isSelected: showingTrash
                )
            }
            .buttonStyle(.plain)
            .focusable(false)
            .accessibilityLabel(Text("sidebar.trash"))
            .accessibilityAddTraits(showingTrash ? [.isSelected] : [])

            Divider()

            Toggle(isOn: $model.showCompleted) {
                Text("toolbar.showCompleted")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            .toggleStyle(.checkbox)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(.ultraThinMaterial)
    }

    // MARK: - Keyboard navigation

    /// Follows the visual order top-to-bottom, including the terminal group.
    private var selectionOrder: [SidebarSelection] {
        var items: [SidebarSelection] = [.all, .today, .tomorrow, .upcoming, .inbox, .summary, .notes]
        // Follow the visual order: folder contents first, then top-level lists.
        for group in model.groups {
            items.append(
                contentsOf: model.projects(in: group)
                    .filter { !$0.isArchived }
                    .map { .project($0.id) }
            )
        }
        items.append(contentsOf: ungroupedLists.map { .project($0.id) })
        items.append(.archivedProjects)
        items.append(contentsOf: model.filters.map { .filter($0.id) })
        items.append(contentsOf: model.tags.map { .tag($0.id) })
        items.append(contentsOf: [.completed, .wontDo])
        return items
    }

    private func moveSelection(_ delta: Int) {
        let items = selectionOrder
        guard !items.isEmpty else { return }
        if let current = items.firstIndex(of: model.selection) {
            let next = min(max(current + delta, 0), items.count - 1)
            model.selection = items[next]
        } else {
            model.selection = items[delta > 0 ? 0 : items.count - 1]
        }
    }
}

// MARK: - Add project / tag sheet

private struct ItemSheet: View {
    let title: LocalizedStringKey
    let placeholder: LocalizedStringKey
    let createTitle: LocalizedStringKey
    @Binding var isPresented: Bool
    let onCreate: (String, String) -> Void

    @State private var name = ""
    @State private var color = VeyraTheme.projectPalette[0]
    @FocusState private var nameFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(title)
                .font(.system(size: 20, weight: .semibold))

            TextField(placeholder, text: $name)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 14))
                .focused($nameFocused)
                .onSubmit(create)
                .accessibilityLabel(placeholder)

            VStack(alignment: .leading, spacing: 8) {
                Text("color.choose")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                HStack(spacing: 9) {
                    ForEach(VeyraTheme.projectPalette, id: \.self) { hex in
                        Button {
                            color = hex
                        } label: {
                            Circle()
                                .fill(VeyraTheme.projectColor(hex))
                                .frame(width: 22, height: 22)
                                .overlay(
                                    Circle().strokeBorder(
                                        Color.white.opacity(0.9),
                                        lineWidth: color == hex ? 2 : 0
                                    )
                                )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text("color.choose"))
                        .accessibilityAddTraits(color == hex ? [.isSelected] : [])
                    }
                }
            }

            HStack {
                Spacer()
                Button("action.cancel") {
                    isPresented = false
                }
                .keyboardShortcut(.cancelAction)

                Button(createTitle, action: create)
                    .buttonStyle(.borderedProminent)
                    .tint(VeyraTheme.accent)
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(24)
        .frame(width: 360)
        .onAppear { nameFocused = true }
    }

    private func create() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        onCreate(trimmed, color)
        isPresented = false
    }
}

// MARK: - Rename sheet

private struct RenameSheet: View {
    let title: String
    let placeholder: LocalizedStringKey
    let initial: String
    let onCommit: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @FocusState private var focused: Bool

    init(
        title: String,
        placeholder: LocalizedStringKey,
        initial: String,
        onCommit: @escaping (String) -> Void
    ) {
        self.title = title
        self.placeholder = placeholder
        self.initial = initial
        self.onCommit = onCommit
        _name = State(initialValue: initial)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(title)
                .font(.system(size: 18, weight: .semibold))

            TextField(placeholder, text: $name)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 14))
                .focused($focused)
                .onSubmit(commit)
                .accessibilityLabel(placeholder)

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
        .frame(width: 360)
        .onAppear { focused = true }
    }

    private func commit() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        onCommit(trimmed)
        dismiss()
    }
}

// MARK: - Color sheet

private struct ColorPickerSheet: View {
    let project: ProjectItem
    let onPick: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var selection: String

    init(project: ProjectItem, onPick: @escaping (String) -> Void) {
        self.project = project
        self.onPick = onPick
        _selection = State(initialValue: project.colorHex)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(VeyraL10n.text("sidebar.changeColor", en: "Change Color", zh: "更改颜色"))
                .font(.system(size: 18, weight: .semibold))

            HStack(spacing: 9) {
                ForEach(VeyraTheme.projectPalette, id: \.self) { hex in
                    Button {
                        selection = hex
                    } label: {
                        Circle()
                            .fill(VeyraTheme.projectColor(hex))
                            .frame(width: 24, height: 24)
                            .overlay(
                                Circle().strokeBorder(
                                    Color.white.opacity(0.9),
                                    lineWidth: selection == hex ? 2 : 0
                                )
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("color.choose"))
                    .accessibilityAddTraits(selection == hex ? [.isSelected] : [])
                }
            }

            HStack {
                Spacer()
                Button("action.cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("action.ok") {
                    onPick(selection)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .tint(VeyraTheme.accent)
            }
        }
        .padding(24)
        .frame(width: 360)
    }
}

// MARK: - Folder row

/// A sidebar folder: disclosure triangle + folder icon + list count. Row metrics
/// match `SidebarRow` so folders and lists read as one tree.
private struct FolderRow: View {
    let title: String
    let count: Int
    let isCollapsed: Bool

    @State private var isHovering = false

    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: isCollapsed ? "chevron.right" : "chevron.down")
                .font(.system(size: 8.5, weight: .bold))
                .foregroundStyle(.tertiary)
                .frame(width: 10)

            Image(systemName: "folder.fill")
                .font(.system(size: 12))
                .foregroundStyle(VeyraTheme.accent.opacity(0.9))
                .frame(width: 19)

            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color.primary.opacity(0.9))
                .lineLimit(1)
                .minimumScaleFactor(0.85)

            Spacer(minLength: 4)

            Text(count, format: .number)
                .font(.system(size: 11, weight: .medium).monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: VeyraRadius.small, style: .continuous)
                .fill(isHovering ? Color.primary.opacity(0.05) : Color.clear)
        )
        .contentShape(Rectangle())
        .onHover { isHovering = $0 }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(title)
    }
}

// MARK: - Folder name sheet

/// Name-only sheet used by "New Folder" and "Rename Folder".
private struct FolderNameSheet: View {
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
                .font(.system(size: 20, weight: .semibold))

            TextField("sidebar.folderNamePlaceholder", text: $name)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 14))
                .focused($focused)
                .onSubmit(commit)
                .accessibilityLabel(Text("sidebar.folderNamePlaceholder"))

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
