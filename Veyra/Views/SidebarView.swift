import SwiftUI

struct SidebarView: View {
    @EnvironmentObject private var model: AppModel

    @State private var showingNewProject = false
    @State private var showingNewTag = false
    @State private var pendingProjectDeletion: ProjectItem?
    @State private var pendingTagDeletion: TagItem?
    @FocusState private var sidebarFocused: Bool

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 1) {
                sectionHeader(String(localized: "sidebar.smartLists"))

                sidebarButton(
                    .inbox,
                    title: String(localized: "sidebar.inbox"),
                    systemImage: "tray",
                    count: model.inboxCount
                )
                sidebarButton(
                    .today,
                    title: String(localized: "sidebar.today"),
                    systemImage: "sun.max",
                    tint: .orange,
                    count: model.todayCount
                )
                sidebarButton(
                    .upcoming,
                    title: String(localized: "sidebar.upcoming"),
                    systemImage: "calendar",
                    tint: .teal,
                    count: model.upcomingCount
                )
                sidebarButton(
                    .all,
                    title: String(localized: "sidebar.all"),
                    systemImage: "checklist",
                    tint: .blue,
                    count: model.allCount
                )
                sidebarButton(
                    .completed,
                    title: String(localized: "sidebar.completed"),
                    systemImage: "checkmark.circle",
                    tint: .green,
                    count: model.completedCount
                )

                sectionHeader(
                    String(localized: "sidebar.projects"),
                    addAction: { showingNewProject = true },
                    addHelp: "sidebar.addProject"
                )

                ForEach(model.projects, id: \.id) { project in
                    Button {
                        model.selection = .project(project.id)
                    } label: {
                        SidebarRow(
                            title: project.name,
                            projectColor: VeyraTheme.projectColor(project.colorHex),
                            count: model.projectCount(project.id),
                            isSelected: model.selection == .project(project.id)
                        )
                    }
                    .buttonStyle(.plain)
                    .focusable(false)
                    .contextMenu {
                        Button("sidebar.deleteProject", role: .destructive) {
                            pendingProjectDeletion = project
                        }
                    }
                }

                if model.projects.isEmpty {
                    emptyHint("sidebar.noProjects")
                }

                sectionHeader(
                    String(localized: "sidebar.tags"),
                    addAction: { showingNewTag = true },
                    addHelp: "sidebar.addTag"
                )

                ForEach(model.tags, id: \.id) { tag in
                    Button {
                        model.selection = .tag(tag.id)
                    } label: {
                        SidebarRow(
                            title: "#\(tag.name)",
                            systemImage: "tag",
                            tint: VeyraTheme.tagColor(tag.name),
                            count: model.tagCount(tag.name),
                            isSelected: model.selection == .tag(tag.id)
                        )
                    }
                    .buttonStyle(.plain)
                    .focusable(false)
                    .contextMenu {
                        Button("sidebar.deleteTag", role: .destructive) {
                            pendingTagDeletion = tag
                        }
                    }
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
            settingsFooter
        }
        .navigationTitle("app.name")
        .onChange(of: model.selection) { _, _ in
            model.pruneSelection()
        }
        .sheet(isPresented: $showingNewProject) {
            ItemSheet(
                title: "project.new.title",
                placeholder: "sidebar.projectNamePlaceholder",
                createTitle: "project.create",
                isPresented: $showingNewProject
            ) { name, color in
                model.addProject(name: name, colorHex: color)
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

    // MARK: - Building blocks

    private func sidebarButton(
        _ selection: SidebarSelection,
        title: String,
        systemImage: String,
        tint: Color = VeyraTheme.accent,
        count: Int? = nil
    ) -> some View {
        Button {
            model.selection = selection
        } label: {
            SidebarRow(
                title: title,
                systemImage: systemImage,
                tint: tint,
                count: count,
                isSelected: model.selection == selection
            )
        }
        .buttonStyle(.plain)
        .focusable(false)
        .accessibilityLabel(title)
        .accessibilityAddTraits(model.selection == selection ? [.isSelected] : [])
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

    private var settingsFooter: some View {
        HStack {
            SettingsLink {
                HStack(spacing: 7) {
                    Image(systemName: "gearshape")
                        .font(.system(size: 12, weight: .medium))
                    Text("settings.title")
                        .font(.system(size: 12))
                }
                .foregroundStyle(.secondary)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial)
    }

    // MARK: - Keyboard navigation

    private var selectionOrder: [SidebarSelection] {
        var items: [SidebarSelection] = [.inbox, .today, .upcoming, .all, .completed]
        items.append(contentsOf: model.projects.map { .project($0.id) })
        items.append(contentsOf: model.tags.map { .tag($0.id) })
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
