import SwiftUI

// MARK: - Localization

private enum EditorL10n {
    static var newTitle: String {
        VeyraL10n.text("template.editor.new", en: "New Template", zh: "新建模板")
    }
    static var editTitle: String {
        VeyraL10n.text("template.editor.edit", en: "Edit Template", zh: "编辑模板")
    }
    static var nameLabel: String {
        VeyraL10n.text("template.editor.name", en: "Template name", zh: "模板名称")
    }
    static var namePlaceholder: String {
        VeyraL10n.text("template.editor.name.placeholder", en: "e.g. Weekly report", zh: "例如：周报")
    }
    static var titleLabel: String {
        VeyraL10n.text("template.editor.taskTitle", en: "Task title", zh: "任务标题")
    }
    static var titlePlaceholder: String {
        VeyraL10n.text("template.editor.taskTitle.placeholder", en: "What is the task?", zh: "这个任务是什么？")
    }
    static var notesLabel: String {
        VeyraL10n.text("template.editor.notes", en: "Notes", zh: "备注")
    }
    static var checklistLabel: String {
        VeyraL10n.text("template.editor.checklist", en: "Checklist", zh: "检查项")
    }
    static var addChecklistItem: String {
        VeyraL10n.text("template.editor.checklist.add", en: "Add item", zh: "添加检查项")
    }
    static var checklistPlaceholder: String {
        VeyraL10n.text("template.editor.checklist.placeholder", en: "Checklist item", zh: "检查项")
    }
    static var copyTitle: String {
        VeyraL10n.text("template.editor.copy", en: "Include", zh: "包含内容")
    }
    static var removeChecklistItem: String {
        VeyraL10n.text("template.editor.checklist.remove", en: "Remove item", zh: "删除检查项")
    }
    static var priorityLabel: String {
        VeyraL10n.text("template.editor.priority", en: "Priority", zh: "优先级")
    }
    static var projectLabel: String {
        VeyraL10n.text("template.editor.project", en: "List", zh: "清单")
    }
    static var dueLabel: String {
        VeyraL10n.text("template.editor.due", en: "Due date", zh: "截止日期")
    }
    static var tagsLabel: String {
        VeyraL10n.text("template.editor.tags", en: "Tags", zh: "标签")
    }
    static var tagsPlaceholder: String {
        VeyraL10n.text(
            "template.editor.tags.placeholder",
            en: "Comma separated",
            zh: "逗号分隔"
        )
    }
    static var save: String {
        VeyraL10n.text("template.editor.save", en: "Save", zh: "保存")
    }
    static var saveChanges: String {
        VeyraL10n.text("template.editor.saveChanges", en: "Save Changes", zh: "保存更改")
    }
    static var delete: String {
        VeyraL10n.text("template.editor.delete", en: "Delete", zh: "删除")
    }
    static var deleteConfirm: String {
        VeyraL10n.text(
            "template.editor.delete.confirm",
            en: "Move this template to the Trash?",
            zh: "把这个模板移到垃圾桶？"
        )
    }
    static var noDueDate: String {
        VeyraL10n.text("template.editor.noDue", en: "No due date", zh: "无截止日期")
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
                    "template.editor.dueIn.format",
                    en: "Due in %d days",
                    zh: "%d 天后到期"
                ),
                days
            )
        }
    }
    static var dueToggle: String {
        VeyraL10n.text("template.editor.dueToggle", en: "Set a due date", zh: "设置截止日期")
    }
    static var errorNameRequired: String {
        VeyraL10n.text("template.error.nameRequired", en: "Give the template a name.", zh: "请给模板起个名字。")
    }
    static var errorTitleRequired: String {
        VeyraL10n.text(
            "template.error.titleRequired",
            en: "A template needs a task title.",
            zh: "模板需要一个任务标题。"
        )
    }
    static var errorDuplicateName: String {
        VeyraL10n.text(
            "template.error.duplicateName",
            en: "A template with this name already exists.",
            zh: "已经存在同名模板。"
        )
    }
}

// MARK: - Editor

/// Create / edit a task template (REQ-TPL-001, UX_FLOWS §19).
///
/// Same sheet chrome as the filter editor: fixed frame, custom header, destructive
/// action bottom-left, `⌘S` to save and `Esc` to cancel.
struct TemplateEditorView: View {
    @AppStorage(SettingsKeys.shortcutRevision) private var shortcutRevision = 0
    @ObservedObject var store: ContentStore
    @ObservedObject var model: AppModel
    @Environment(\.dismiss) private var dismiss

    /// `nil` while creating.
    private let template: TemplateItem?

    @State private var name: String
    @State private var taskTitle: String
    @State private var notes: String
    @State private var checklist: [String]
    @State private var tagsRaw: String
    @State private var priority: Int
    @State private var projectID: UUID?
    @State private var hasDueOffset: Bool
    @State private var dueOffsetDays: Int
    @State private var confirmDelete = false
    @FocusState private var nameFocused: Bool

    init(store: ContentStore, model: AppModel, template: TemplateItem?) {
        _store = ObservedObject(wrappedValue: store)
        _model = ObservedObject(wrappedValue: model)
        self.template = template
        _name = State(initialValue: template?.name ?? "")
        _taskTitle = State(initialValue: template?.taskTitle ?? "")
        _notes = State(initialValue: template?.taskNotes ?? "")
        _checklist = State(initialValue: template?.checklist ?? [])
        _tagsRaw = State(initialValue: template?.tags.joined(separator: ", ") ?? "")
        _priority = State(initialValue: template?.priority ?? 0)
        _projectID = State(initialValue: template?.projectID)
        _hasDueOffset = State(initialValue: template?.dueOffsetDays != nil)
        _dueOffsetDays = State(initialValue: template?.dueOffsetDays ?? 7)
    }

    private var isNameTaken: Bool {
        store.isTemplateNameTaken(name, excluding: template)
    }

    private var nameMessage: String? {
        if isNameTaken { return EditorL10n.errorDuplicateName }
        if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return EditorL10n.errorNameRequired
        }
        return nil
    }

    private var titleMessage: String? {
        taskTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? EditorL10n.errorTitleRequired
            : nil
    }

    private var canSave: Bool {
        nameMessage == nil && titleMessage == nil
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            form
            Divider()
            footer
        }
        .frame(width: 640, height: 560)
        .background(VeyraTheme.windowBackground)
        .onAppear { nameFocused = true }
        .confirmationDialog(EditorL10n.delete, isPresented: $confirmDelete, titleVisibility: .visible) {
            Button(EditorL10n.delete, role: .destructive) {
                if let template {
                    store.deleteTemplate(template)
                }
                dismiss()
            }
            Button(String(localized: "action.cancel"), role: .cancel) {}
        } message: {
            Text(EditorL10n.deleteConfirm)
        }
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(template == nil ? EditorL10n.newTitle : EditorL10n.editTitle)
                    .font(.system(size: 18, weight: .semibold))

                Spacer()

                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("action.cancel"))
            }

            field(EditorL10n.nameLabel) {
                TextField(EditorL10n.namePlaceholder, text: $name)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 14, weight: .medium))
                    .focused($nameFocused)
                    .onSubmit(save)
                    .accessibilityLabel(Text(EditorL10n.nameLabel))
                    .accessibilityIdentifier("template.editor.name")
            }

            if let nameMessage {
                Text(nameMessage)
                    .font(.system(size: 11))
                    .foregroundStyle(VeyraTheme.priorityHigh)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 18)
        .padding(.bottom, 12)
    }

    // MARK: Form

    private var form: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                field(EditorL10n.titleLabel) {
                    TextField(EditorL10n.titlePlaceholder, text: $taskTitle)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 13))
                        .accessibilityLabel(Text(EditorL10n.titleLabel))
                        .accessibilityIdentifier("template.editor.taskTitle")
                }

                if let titleMessage {
                    Text(titleMessage)
                        .font(.system(size: 11))
                        .foregroundStyle(VeyraTheme.priorityHigh)
                }

                HStack(alignment: .top, spacing: 14) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(EditorL10n.notesLabel)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)
                        TextEditor(text: $notes)
                            .font(.system(size: 12.5))
                            .lineSpacing(3)
                            .scrollContentBackground(.hidden)
                            .padding(6)
                            .frame(height: 132)
                            .background(
                                RoundedRectangle(cornerRadius: VeyraRadius.control, style: .continuous)
                                    .fill(Color.primary.opacity(0.035))
                            )
                            .accessibilityLabel(Text(EditorL10n.notesLabel))
                    }
                    .frame(maxWidth: .infinity)

                    checklistPane
                        .frame(width: 240)
                }

                Divider()

                HStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(EditorL10n.priorityLabel)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)
                        Picker("", selection: $priority) {
                            Text(String(localized: "priority.none")).tag(0)
                            Text(String(localized: "priority.low")).tag(1)
                            Text(String(localized: "priority.medium")).tag(2)
                            Text(String(localized: "priority.high")).tag(3)
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .frame(width: 220)
                        .accessibilityLabel(Text(EditorL10n.priorityLabel))
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(EditorL10n.projectLabel)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)
                        projectPicker
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(EditorL10n.dueLabel)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)

                    HStack(spacing: 10) {
                        Toggle(EditorL10n.dueToggle, isOn: $hasDueOffset)
                            .toggleStyle(.checkbox)
                            .accessibilityLabel(Text(EditorL10n.dueToggle))

                        if hasDueOffset {
                            Stepper(
                                value: $dueOffsetDays,
                                in: 0...365
                            ) {
                                Text(verbatim: EditorL10n.dueIn(days: dueOffsetDays))
                                    .font(.system(size: 12))
                            }
                            .frame(width: 180)
                        } else {
                            Text(verbatim: EditorL10n.noDueDate)
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                field(EditorL10n.tagsLabel) {
                    TextField(EditorL10n.tagsPlaceholder, text: $tagsRaw)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 13))
                        .accessibilityLabel(Text(EditorL10n.tagsLabel))
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
        }
    }

    private var checklistPane: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(EditorL10n.checklistLabel)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)

            VStack(spacing: 4) {
                ForEach(Array(checklist.enumerated()), id: \.offset) { offset, _ in
                    HStack(spacing: 6) {
                        Image(systemName: "circle")
                            .font(.system(size: 9))
                            .foregroundStyle(.tertiary)

                        TextField(EditorL10n.checklistPlaceholder, text: bindingForChecklist(at: offset))
                            .textFieldStyle(.plain)
                            .font(.system(size: 12))
                            .onSubmit(addChecklistItem)

                        Spacer(minLength: 0)

                        Button {
                            checklist.remove(at: offset)
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 8, weight: .bold))
                                .foregroundStyle(.tertiary)
                                .frame(width: 14, height: 14)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(EditorL10n.removeChecklistItem))
                    }
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: 132, alignment: .top)
            .background(
                RoundedRectangle(cornerRadius: VeyraRadius.control, style: .continuous)
                    .fill(Color.primary.opacity(0.035))
            )

            Button(action: addChecklistItem) {
                Label(EditorL10n.addChecklistItem, systemImage: "plus")
                    .font(.system(size: 11))
            }
            .buttonStyle(.plain)
            .foregroundStyle(VeyraTheme.accent)
        }
    }

    private var projectPicker: some View {
        Menu {
            Button {
                projectID = nil
            } label: {
                Label(ContentL10n.noteInbox, systemImage: "tray")
            }

            ForEach(model.projects) { project in
                Button {
                    projectID = project.id
                } label: {
                    Label(project.name, systemImage: "circle.fill")
                }
            }
        } label: {
            HStack(spacing: 6) {
                Circle()
                    .fill(projectColor)
                    .frame(width: 7, height: 7)

                Text(projectName)
                    .font(.system(size: 12))
                    .lineLimit(1)

                Image(systemName: "chevron.down")
                    .font(.system(size: 8, weight: .semibold))
            }
            .foregroundStyle(.secondary)
            .frame(maxWidth: 180, alignment: .leading)
            .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .accessibilityLabel(Text(EditorL10n.projectLabel))
    }

    // MARK: Footer

    private var footer: some View {
        HStack {
            if template != nil {
                Button(role: .destructive) {
                    confirmDelete = true
                } label: {
                    Label(EditorL10n.delete, systemImage: "trash")
                        .font(.system(size: 12))
                }
                .buttonStyle(.plain)
                .foregroundStyle(VeyraTheme.priorityHigh)
            }

            Spacer()

            Button(String(localized: "action.cancel")) {
                dismiss()
            }
            .keyboardShortcut(.cancelAction)

            Button(template == nil ? EditorL10n.save : EditorL10n.saveChanges, action: save)
                .buttonStyle(.borderedProminent)
                .tint(VeyraTheme.accent)
                .disabled(!canSave)
                .veyraShortcut("edit.save", default: "cmd+s", revision: shortcutRevision)
                .accessibilityIdentifier("template.editor.save")
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
    }

    // MARK: Helpers

    private func field<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
            content()
        }
    }

    private func bindingForChecklist(at index: Int) -> Binding<String> {
        Binding(
            get: { checklist.indices.contains(index) ? checklist[index] : "" },
            set: { if checklist.indices.contains(index) { checklist[index] = $0 } }
        )
    }

    private func addChecklistItem() {
        checklist.append("")
    }

    private var projectName: String {
        guard let projectID,
              let project = model.projects.first(where: { $0.id == projectID }) else {
            return ContentL10n.noteInbox
        }
        return project.name
    }

    private var projectColor: Color {
        guard let projectID,
              let project = model.projects.first(where: { $0.id == projectID }) else {
            return .secondary
        }
        return VeyraTheme.projectColor(project.colorHex)
    }

    private var parsedTags: [String] {
        tagsRaw
            .components(separatedBy: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    private func save() {
        let cleanChecklist = checklist.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

        if let template {
            guard store.updateTemplate(
                template,
                name: name,
                taskTitle: taskTitle,
                taskNotes: notes,
                checklist: cleanChecklist,
                tags: parsedTags,
                priority: priority,
                projectID: projectID,
                dueOffsetDays: hasDueOffset ? dueOffsetDays : nil
            ) else { return }
        } else {
            guard store.addTemplate(
                name: name,
                taskTitle: taskTitle,
                taskNotes: notes,
                checklist: cleanChecklist,
                tags: parsedTags,
                priority: priority,
                projectID: projectID,
                dueOffsetDays: hasDueOffset ? dueOffsetDays : nil
            ) != nil else { return }
        }

        dismiss()
    }
}

// MARK: - Save current task as template

/// Lets the user save a task they are looking at as a template, choosing what to copy
/// (UX_FLOWS §19.2 step 1).
struct SaveTaskAsTemplateSheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    let task: TaskItem

    @State private var name: String
    @State private var includeNotes = true
    @State private var includeTags = true
    @State private var includeChecklist = true
    @State private var includePriority = true
    @State private var includeProject = true
    @State private var errorMessage: String?
    @FocusState private var nameFocused: Bool

    init(task: TaskItem) {
        self.task = task
        _name = State(initialValue: task.title)
    }

    private var options: TemplateContentOptions {
        var options: TemplateContentOptions = []
        if includeNotes { options.insert(.notes) }
        if includeTags { options.insert(.tags) }
        if includeChecklist { options.insert(.checklist) }
        if includePriority { options.insert(.priority) }
        if includeProject { options.insert(.project) }
        return options
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(ContentL10n.saveAsTemplate)
                        .font(.system(size: 17, weight: .semibold))

                    Spacer()

                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 15))
                            .foregroundStyle(.tertiary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("action.cancel"))
                }

                Text(task.title)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                TextField(EditorL10n.nameLabel, text: $name)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 13, weight: .medium))
                    .focused($nameFocused)
                    .accessibilityLabel(Text(EditorL10n.nameLabel))
            }
            .padding(.horizontal, 18)
            .padding(.top, 16)
            .padding(.bottom, 12)

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                Text(EditorL10n.copyTitle)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)

                Toggle(EditorL10n.notesLabel, isOn: $includeNotes)
                Toggle(EditorL10n.tagsLabel, isOn: $includeTags)
                Toggle(EditorL10n.checklistLabel, isOn: $includeChecklist)
                Toggle(EditorL10n.priorityLabel, isOn: $includePriority)
                Toggle(EditorL10n.projectLabel, isOn: $includeProject)
            }
            .toggleStyle(.checkbox)
            .font(.system(size: 12))
            .padding(.horizontal, 18)
            .padding(.vertical, 14)

            if let errorMessage {
                Text(errorMessage)
                    .font(.system(size: 11))
                    .foregroundStyle(VeyraTheme.priorityHigh)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 18)
            }

            Divider()

            HStack {
                Spacer()

                Button(String(localized: "action.cancel")) {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Button(EditorL10n.save, action: save)
                    .buttonStyle(.borderedProminent)
                    .tint(VeyraTheme.accent)
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
        }
        .frame(width: 420)
        .background(VeyraTheme.windowBackground)
        .onAppear { nameFocused = true }
    }

    private func save() {
        let created = model.saveAsTemplate(from: task, name: name, include: options)
        if created == nil {
            errorMessage = model.contentStore.errorMessage
        } else {
            dismiss()
        }
    }
}
