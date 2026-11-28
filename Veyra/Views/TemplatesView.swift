import SwiftUI

// MARK: - Localization

enum TemplateL10n {
    static var title: String {
        VeyraL10n.text("templates.title", en: "Templates", zh: "模板")
    }
    static var subtitle: String {
        VeyraL10n.text(
            "templates.subtitle",
            en: "Turn a task you repeat into a one-click starting point.",
            zh: "把重复做的任务变成一键起点。"
        )
    }
    static var newTemplate: String {
        VeyraL10n.text("templates.new", en: "New Template", zh: "新建模板")
    }
    static var apply: String {
        VeyraL10n.text("template.apply", en: "Apply", zh: "应用")
    }
    static var edit: String {
        VeyraL10n.text("template.edit", en: "Edit…", zh: "编辑…")
    }
    static var duplicate: String {
        VeyraL10n.text("template.duplicate", en: "Duplicate", zh: "复制")
    }
    static var delete: String {
        VeyraL10n.text("template.delete", en: "Move to Trash", zh: "移到垃圾桶")
    }
    static var restore: String {
        VeyraL10n.text("template.restore", en: "Restore", zh: "恢复")
    }
    static var deleteForever: String {
        VeyraL10n.text("template.deleteForever", en: "Delete Permanently", zh: "永久删除")
    }
    static var moreActions: String {
        VeyraL10n.text("template.moreActions", en: "More actions", zh: "更多操作")
    }
    static var showTrash: String {
        VeyraL10n.text("templates.showTrash", en: "Show Trash", zh: "显示垃圾桶")
    }
    static var showTemplates: String {
        VeyraL10n.text("templates.showTemplates", en: "Show Templates", zh: "显示模板")
    }
    static var saveCurrentTask: String {
        VeyraL10n.text(
            "templates.saveCurrentTask",
            en: "Save Current Task as Template…",
            zh: "把当前任务存为模板…"
        )
    }
    static var saveCurrentTaskHelp: String {
        VeyraL10n.text(
            "templates.saveCurrentTask.help",
            en: "Turn the task selected in the list into a template.",
            zh: "把列表里选中的任务变成模板。"
        )
    }
    static var emptyTitle: String {
        VeyraL10n.text("templates.empty.title", en: "No templates yet", zh: "还没有模板")
    }
    static var emptySubtitle: String {
        VeyraL10n.text(
            "templates.empty.subtitle",
            en: "Save a task you repeat, then create it again with one click.",
            zh: "把重复做的任务存下来，下次一键创建。"
        )
    }
    static var trashEmptyTitle: String {
        VeyraL10n.text("templates.trash.empty.title", en: "Trash is empty", zh: "垃圾桶是空的")
    }
    static var trashEmptySubtitle: String {
        VeyraL10n.text(
            "templates.trash.empty.subtitle",
            en: "Templates you delete stay here for 30 days.",
            zh: "删除的模板会在这里保留 30 天。"
        )
    }
    static var deleteConfirm: String {
        VeyraL10n.text(
            "template.delete.confirm",
            en: "Move this template to the Trash? Tasks created from it are not affected.",
            zh: "把这个模板移到垃圾桶？用它创建的任务不受影响。"
        )
    }
    static var deleteForeverConfirm: String {
        VeyraL10n.text(
            "template.deleteForever.confirm",
            en: "Delete this template permanently? This can't be undone.",
            zh: "永久删除这个模板？此操作无法撤销。"
        )
    }
    static var checklistLabel: String {
        VeyraL10n.text("template.checklist.label", en: "Checklist", zh: "检查项")
    }
    static func dueIn(days: Int) -> String {
        switch days {
        case 0:
            VeyraL10n.text("template.due.today", en: "Due today", zh: "今天到期")
        case 1:
            VeyraL10n.text("template.due.tomorrow", en: "Due tomorrow", zh: "明天到期")
        default:
            String(
                format: VeyraL10n.text(
                    "template.dueIn.format",
                    en: "Due in %d days",
                    zh: "%d 天后到期"
                ),
                days
            )
        }
    }
    static var noDueDate: String {
        VeyraL10n.text("template.noDueDate", en: "No due date", zh: "无截止日期")
    }
    static var createdIn: String {
        VeyraL10n.text(
            "template.created.format",
            en: "Created “%@” in %@",
            zh: "已在%2$@创建「%1$@」"
        )
    }
    static var showTask: String {
        VeyraL10n.text("template.showTask", en: "Show", zh: "查看")
    }
    static var dismiss: String {
        VeyraL10n.text("template.dismiss", en: "Dismiss", zh: "关闭")
    }
}

// MARK: - Templates screen

/// Entry point used by `ContentView` once Workstream K wires `.templates`.
struct TemplatesView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        TemplatesListView(store: model.contentStore, model: model)
    }
}

private struct TemplateEditorTarget: Identifiable {
    let id = UUID()
    let template: TemplateItem?
}

private struct TemplatesListView: View {
    @ObservedObject var store: ContentStore
    @ObservedObject var model: AppModel

    @State private var showsTrash = false
    @State private var editorTarget: TemplateEditorTarget?
    @State private var deleteTarget: TemplateItem?
    @State private var deleteForeverTarget: TemplateItem?
    @State private var saveSheetTask: TaskItem?
    @State private var lastApplied: TaskItem?
    @State private var showError = false

    private var visibleTemplates: [TemplateItem] {
        showsTrash ? store.trashedTemplates : store.activeTemplates
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header

                if let lastApplied {
                    appliedBanner(lastApplied)
                }

                if visibleTemplates.isEmpty {
                    emptyState
                } else {
                    LazyVStack(spacing: 8) {
                        ForEach(visibleTemplates) { template in
                            TemplateCard(
                                template: template,
                                isTrashed: showsTrash,
                                projectName: projectName(for: template),
                                onApply: { apply(template) },
                                onEdit: { editorTarget = TemplateEditorTarget(template: template) },
                                onDuplicate: { _ = store.duplicateTemplate(template) },
                                onDelete: { deleteTarget = template },
                                onRestore: { store.restoreTemplate(template) },
                                onDeleteForever: { deleteForeverTarget = template }
                            )
                        }
                    }
                }
            }
            .padding(20)
        }
        .background(VeyraTheme.windowBackground)
        .navigationTitle(Text(TemplateL10n.title))
        .sheet(item: $editorTarget) { target in
            TemplateEditorView(store: store, model: model, template: target.template)
        }
        .sheet(item: $saveSheetTask) { task in
            SaveTaskAsTemplateSheet(task: task)
                .environmentObject(model)
        }
        .confirmationDialog(
            TemplateL10n.delete,
            isPresented: Binding(
                get: { deleteTarget != nil },
                set: { if !$0 { deleteTarget = nil } }
            ),
            titleVisibility: .visible,
            presenting: deleteTarget
        ) { template in
            Button(role: .destructive) {
                store.deleteTemplate(template)
            } label: {
                Text(TemplateL10n.delete)
            }
            Button(role: .cancel) {
                deleteTarget = nil
            } label: {
                Text(String(localized: "action.cancel"))
            }
        } message: { _ in
            Text(TemplateL10n.deleteConfirm)
        }
        .confirmationDialog(
            TemplateL10n.deleteForever,
            isPresented: Binding(
                get: { deleteForeverTarget != nil },
                set: { if !$0 { deleteForeverTarget = nil } }
            ),
            titleVisibility: .visible,
            presenting: deleteForeverTarget
        ) { template in
            Button(role: .destructive) {
                store.permanentlyDeleteTemplate(template)
            } label: {
                Text(TemplateL10n.deleteForever)
            }
            Button(role: .cancel) {
                deleteForeverTarget = nil
            } label: {
                Text(String(localized: "action.cancel"))
            }
        } message: { _ in
            Text(TemplateL10n.deleteForeverConfirm)
        }
        .alert(
            String(localized: "error.general"),
            isPresented: $showError,
            actions: {
                Button(String(localized: "action.ok")) { store.errorMessage = nil }
            },
            message: {
                Text(store.errorMessage ?? "")
            }
        )
        .onChange(of: store.errorMessage) { _, newValue in
            showError = newValue != nil
        }
    }

    // MARK: Header

    private var header: some View {
        ModulePageHeader(
            title: TemplateL10n.title,
            subtitle: showsTrash ? nil : TemplateL10n.subtitle
        ) {
            HStack(spacing: 8) {
                Menu {
                    Button {
                        showsTrash.toggle()
                    } label: {
                        Label(
                            showsTrash ? TemplateL10n.showTemplates : TemplateL10n.showTrash,
                            systemImage: showsTrash ? "square.grid.2x2" : "trash"
                        )
                    }

                    Divider()

                    Button {
                        saveSheetTask = model.selectedTask
                    } label: {
                        Label(TemplateL10n.saveCurrentTask, systemImage: "square.and.arrow.down")
                    }
                    .disabled(model.selectedTask == nil)
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .foregroundStyle(.secondary)
                }
                .menuStyle(.borderlessButton)
                .frame(width: 26)
                .accessibilityLabel(Text(TemplateL10n.moreActions))

                // When there is nothing in the list the empty state carries the primary
                // call to action, so the header does not repeat it.
                if !showsTrash && !store.activeTemplates.isEmpty {
                    Button {
                        editorTarget = TemplateEditorTarget(template: nil)
                    } label: {
                        Label(TemplateL10n.newTemplate, systemImage: "plus")
                    }
                    .buttonStyle(.borderedProminent)
                    .accessibilityLabel(Text(TemplateL10n.newTemplate))
                }
            }
        }
    }

    private func appliedBanner(_ task: TaskItem) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 12))
                .foregroundStyle(.green)

            Text(String(
                format: TemplateL10n.createdIn,
                task.title,
                destinationName(for: task.projectID)
            ))
            .font(.system(size: 12))
            .lineLimit(1)

            Spacer(minLength: 8)

            Button(TemplateL10n.showTask) {
                model.showingCalendar = false
                model.selection = task.projectID.map { SidebarSelection.project($0) } ?? .inbox
                model.selectedTaskID = task.id
                lastApplied = nil
            }
            .controlSize(.small)

            Button {
                lastApplied = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 16, height: 16)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(TemplateL10n.dismiss))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: VeyraRadius.small, style: .continuous)
                .fill(VeyraTheme.accentSoft)
        )
    }

    private var emptyState: some View {
        EmptyStateView(
            title: showsTrash ? TemplateL10n.trashEmptyTitle : TemplateL10n.emptyTitle,
            subtitle: showsTrash ? TemplateL10n.trashEmptySubtitle : TemplateL10n.emptySubtitle,
            systemImage: showsTrash ? "trash" : "doc.badge.plus",
            actionTitle: showsTrash ? nil : TemplateL10n.newTemplate,
            action: showsTrash ? nil : { editorTarget = TemplateEditorTarget(template: nil) }
        )
        .frame(maxWidth: .infinity, minHeight: 360)
    }

    // MARK: Actions

    private func apply(_ template: TemplateItem) {
        guard let task = model.applyTemplate(template) else { return }
        lastApplied = task
    }

    private func projectName(for template: TemplateItem) -> String? {
        guard let projectID = template.projectID else { return nil }
        return model.projects.first { $0.id == projectID }?.name
    }

    private func destinationName(for projectID: UUID?) -> String {
        guard let projectID,
              let project = model.projects.first(where: { $0.id == projectID }) else {
            return ContentL10n.noteInbox
        }
        return project.name
    }
}

// MARK: - Card

private struct TemplateCard: View {
    let template: TemplateItem
    let isTrashed: Bool
    let projectName: String?
    let onApply: () -> Void
    let onEdit: () -> Void
    let onDuplicate: () -> Void
    let onDelete: () -> Void
    let onRestore: () -> Void
    let onDeleteForever: () -> Void

    @State private var isHovering = false

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                Text(template.name)
                    .font(.system(size: 14, weight: .semibold))
                    .lineLimit(1)

                Text(template.taskTitle)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)

                metaRow
            }

            Spacer(minLength: 12)

            if isTrashed {
                Button(TemplateL10n.restore, action: onRestore)
                    .controlSize(.small)
                Button(role: .destructive) {
                    onDeleteForever()
                } label: {
                    Image(systemName: "trash")
                        .frame(width: 18, height: 18)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help(Text(TemplateL10n.deleteForever))
                .accessibilityLabel(Text(TemplateL10n.deleteForever))
            } else {
                Button(TemplateL10n.apply, action: onApply)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .tint(VeyraTheme.accent)

                Menu {
                    Button(action: onEdit) {
                        Label(TemplateL10n.edit, systemImage: "pencil")
                    }
                    Button(action: onDuplicate) {
                        Label(TemplateL10n.duplicate, systemImage: "plus.square.on.square")
                    }
                    Divider()
                    Button(role: .destructive, action: onDelete) {
                        Label(TemplateL10n.delete, systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                        .frame(width: 22, height: 22)
                        .contentShape(Rectangle())
                }
                .menuStyle(.borderlessButton)
                .accessibilityLabel(Text(TemplateL10n.moreActions))
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: VeyraRadius.card, style: .continuous)
                .fill(VeyraTheme.cardBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: VeyraRadius.card, style: .continuous)
                .strokeBorder(
                    isHovering ? VeyraTheme.accent.opacity(0.35) : VeyraTheme.separator,
                    lineWidth: 1
                )
        )
        .onHover { isHovering = $0 }
        .contextMenu {
            if isTrashed {
                Button(action: onRestore) {
                    Label(TemplateL10n.restore, systemImage: "arrow.uturn.backward")
                }
                Button(role: .destructive, action: onDeleteForever) {
                    Label(TemplateL10n.deleteForever, systemImage: "trash")
                }
            } else {
                Button(action: onApply) {
                    Label(TemplateL10n.apply, systemImage: "plus")
                }
                Button(action: onEdit) {
                    Label(TemplateL10n.edit, systemImage: "pencil")
                }
                Button(action: onDuplicate) {
                    Label(TemplateL10n.duplicate, systemImage: "plus.square.on.square")
                }
                Divider()
                Button(role: .destructive, action: onDelete) {
                    Label(TemplateL10n.delete, systemImage: "trash")
                }
            }
        }
    }

    private var metaRow: some View {
        HStack(spacing: 8) {
            if !template.checklist.isEmpty {
                // A bare count stays correct in every language; the checklist icon
                // supplies the noun.
                Label {
                    Text(template.checklist.count, format: .number)
                } icon: {
                    Image(systemName: "checklist")
                }
                .accessibilityLabel(Text(TemplateL10n.checklistLabel))
            }

            ForEach(template.tags.prefix(3), id: \.self) { tag in
                TagPill(title: tag, color: VeyraTheme.tagColor(tag))
            }

            if template.priority > 0 {
                PriorityIndicator(priority: template.priority, style: .badge)
            }

            if let days = template.dueOffsetDays {
                Label {
                    Text(verbatim: TemplateL10n.dueIn(days: days))
                } icon: {
                    Image(systemName: "calendar")
                }
            } else {
                Label {
                    Text(verbatim: TemplateL10n.noDueDate)
                } icon: {
                    Image(systemName: "calendar")
                }
            }

            if let projectName {
                Label {
                    Text(verbatim: projectName)
                } icon: {
                    Image(systemName: "folder")
                }
            }
        }
        .font(.system(size: 10.5))
        .foregroundStyle(.secondary)
        .lineLimit(1)
    }
}
