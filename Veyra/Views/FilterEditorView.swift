import SwiftUI

/// Smart-list builder (REQ-FLT-002 / UX_FLOWS §15).
///
/// Left pane: name + AND/OR + condition rows. Right pane: live preview of what the
/// rule currently matches. `Save` writes a `FilterItem`; `Cancel` (or Esc) discards.
struct FilterEditorView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @AppStorage(SettingsKeys.shortcutRevision) private var shortcutRevision = 0

    /// `nil` while creating.
    private let filter: FilterItem?
    private let onSaved: (FilterItem) -> Void
    /// Called *before* the `FilterItem` is deleted, so the caller can compare ids
    /// without touching an invalidated SwiftData object.
    private let onDeleted: () -> Void

    @State private var state: FilterEditorState
    /// Rows switched from the tag menu to free-text entry.
    @State private var manualTagRows: Set<UUID> = []
    /// Debounced copy of `state.rule` so the preview does not re-run the predicate on
    /// every keystroke of the name field (UX_FLOWS §15.4).
    @State private var previewRule: FilterRule?
    @State private var confirmDelete = false
    @FocusState private var nameFocused: Bool

    init(
        filter: FilterItem? = nil,
        onSaved: @escaping (FilterItem) -> Void = { _ in },
        onDeleted: @escaping () -> Void = {}
    ) {
        self.filter = filter
        self.onSaved = onSaved
        self.onDeleted = onDeleted
        _state = State(
            initialValue: filter.map { FilterEditorState(filter: $0, editingMode: .advanced) } ?? FilterEditorState()
        )
    }

    // MARK: - Body

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            HStack(spacing: 0) {
                conditionPane
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                Divider()
                previewPane
                    .frame(width: 240)
                    .frame(maxHeight: .infinity)
            }
            Divider()
            footer
        }
        .frame(width: 780, height: 540)
        .background(VeyraTheme.windowBackground)
        .onAppear {
            previewRule = state.rule
            nameFocused = true
        }
        .task(id: state.rule) {
            guard state.rule != previewRule else { return }
            try? await Task.sleep(for: .milliseconds(200))
            guard !Task.isCancelled else { return }
            previewRule = state.rule
        }
        .confirmationDialog(
            "filter.delete.confirm.title",
            isPresented: $confirmDelete,
            titleVisibility: .visible
        ) {
            Button("filter.delete", role: .destructive) {
                if let filter {
                    onDeleted()
                    model.deleteFilter(filter)
                }
                dismiss()
            }
            Button("action.cancel", role: .cancel) {
                confirmDelete = false
            }
        } message: {
            Text("filter.delete.confirm.message")
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(
                    filter == nil
                        ? String(localized: "filter.new.title")
                        : String(localized: "filter.edit.title")
                )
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

            VStack(alignment: .leading, spacing: 4) {
                TextField("filter.name.placeholder", text: $state.name)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 14, weight: .medium))
                    .focused($nameFocused)
                    .onSubmit(save)
                    .accessibilityLabel(Text("filter.name"))
                    .accessibilityIdentifier("filter.name")

                if let message = nameMessage {
                    Text(message)
                        .font(.system(size: 11))
                        .foregroundStyle(VeyraTheme.priorityHigh)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 18)
        .padding(.bottom, 14)
    }

    private var nameMessage: String? {
        if isNameTaken {
            return String(localized: "filter.error.duplicateName")
        }
        if state.trimmedName.isEmpty {
            return String(localized: "filter.error.nameRequired")
        }
        return nil
    }

    // MARK: - Conditions

    private var conditionPane: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("filter.conditions")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)

                Spacer()

                FilterNotToggle(isOn: $state.rootNegated)

                Picker("filter.match", selection: $state.matchAll) {
                    Text("filter.match.all").tag(true)
                    Text("filter.match.any").tag(false)
                }
                .pickerStyle(.segmented)
                .frame(width: 148)
                .accessibilityLabel(Text("filter.match"))
            }

            if state.lockedRule != nil {
                lockedNotice
            } else {
                // A corrupt rule keeps the editor usable: the warning explains what
                // happened, and the rows below let the user rebuild and repair it.
                if state.ruleWasUnreadable {
                    unreadableNotice
                }

                ScrollView {
                    VStack(spacing: 6) {
                        if state.rows.isEmpty, state.groups.isEmpty {
                            Text("filter.noConditions")
                                .font(.system(size: 12))
                                .foregroundStyle(.tertiary)
                                .frame(maxWidth: .infinity, alignment: .center)
                                .padding(.vertical, 26)
                        }

                        ForEach($state.rows) { $row in
                            FilterConditionRowView(
                                row: $row,
                                projects: model.projects,
                                tags: model.tags,
                                isManualTag: manualTagRows.contains(row.id),
                                onSwitchToManualTag: { manualTagRows.insert(row.id) },
                                onRemove: { state.removeRow(id: row.id) }
                            )
                        }

                        ForEach($state.groups) { $group in
                            FilterGroupEditorView(
                                group: $group,
                                depth: 2,
                                projects: model.projects,
                                tags: model.tags,
                                manualTagRows: $manualTagRows,
                                onRemove: { state.removeGroup(id: group.id) }
                            )
                        }

                        HStack(spacing: 14) {
                            Button { state.addRow() } label: {
                                Label("filter.addCondition", systemImage: "plus")
                                    .font(.system(size: 11, weight: .medium))
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(VeyraTheme.accent)
                            .accessibilityIdentifier("filter.addCondition")

                            Button { state.addGroup() } label: {
                                Label(
                                    VeyraL10n.text("filter.addGroup", en: "Add Group", zh: "添加条件组"),
                                    systemImage: "square.stack.3d.up"
                                )
                                .font(.system(size: 11, weight: .medium))
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(VeyraTheme.accent)
                            .disabled(!state.canAddGroup())
                            .help(
                                Text(
                                    VeyraL10n.text(
                                        "filter.addGroup.help",
                                        en: "Nest conditions inside a group (up to 3 levels).",
                                        zh: "在条件组内嵌套条件（最多 3 层）。"
                                    )
                                )
                            )
                            .accessibilityIdentifier("filter.addGroup")
                        }
                        .padding(.horizontal, 4)
                    }
                    .padding(.vertical, 2)
                    .animation(.easeOut(duration: 0.15), value: state.rows.count)
                }

                validationMessage
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
    }

    private var lockedNotice: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(
                String(localized: "filter.locked.title"),
                systemImage: "lock"
            )
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(.secondary)

            Text(
                VeyraL10n.text(
                    "filter.locked.tooDeep",
                    en: "This filter nests more than 3 levels, which the editor can't display. You can still rename or delete it.",
                    zh: "这个过滤器的嵌套超过 3 层，编辑器无法显示。你仍可以重命名或删除它。"
                )
            )
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: VeyraRadius.control, style: .continuous)
                .fill(Color.primary.opacity(0.04))
        )
    }

    private var unreadableNotice: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(
                String(localized: "filter.unreadable.title"),
                systemImage: "exclamationmark.triangle"
            )
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(VeyraTheme.priorityMedium)

            Text("filter.unreadable.message")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: VeyraRadius.control, style: .continuous)
                .fill(VeyraTheme.priorityMedium.opacity(0.10))
        )
    }

    @ViewBuilder
    private var validationMessage: some View {
        if state.incompleteRowCount > 0 {
            Label(
                String(
                    format: String(localized: "filter.error.incomplete.format"),
                    state.incompleteRowCount
                ),
                systemImage: "exclamationmark.circle"
            )
            .font(.system(size: 11))
            .foregroundStyle(VeyraTheme.priorityMedium)
        } else if state.emptyGroupCount > 0 {
            Label(
                VeyraL10n.text(
                    "filter.error.emptyGroup",
                    en: "A group needs at least one condition.",
                    zh: "条件组至少需要一个条件。"
                ),
                systemImage: "exclamationmark.circle"
            )
            .font(.system(size: 11))
            .foregroundStyle(VeyraTheme.priorityHigh)
        } else if let error = state.validationErrors.first {
            Label(error.localizedMessage, systemImage: "exclamationmark.circle")
                .font(.system(size: 11))
                .foregroundStyle(VeyraTheme.priorityHigh)
        }
    }

    // MARK: - Preview

    private var previewPane: some View {
        let rule = previewRule
        let tasks = rule.map { model.previewTasks(matching: $0) } ?? []
        let count = rule.map { model.previewCount(matching: $0) } ?? 0

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("filter.preview")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(count, format: .number)
                    .font(.system(size: 15, weight: .semibold).monospacedDigit())
                    .foregroundStyle(VeyraTheme.accent)
                Text("filter.preview.tasks")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }

            if rule == nil {
                Text(
                    state.rows.isEmpty && state.groups.isEmpty
                        ? String(localized: "filter.preview.noConditions")
                        : String(localized: "filter.preview.incomplete")
                )
                .font(.system(size: 12))
                .foregroundStyle(.tertiary)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .padding(.top, 12)
            } else if count == 0 {
                Text("filter.preview.empty")
                    .font(.system(size: 12))
                    .foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .padding(.top, 12)
            } else {
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(tasks.prefix(20)) { task in
                            FilterPreviewRow(task: task)
                        }

                        if tasks.count > 20 {
                            Text(
                                String(
                                    format: String(localized: "filter.preview.more.format"),
                                    tasks.count - 20
                                )
                            )
                            .font(.system(size: 10))
                            .foregroundStyle(.tertiary)
                            .padding(.top, 6)
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .background(Color.primary.opacity(0.025))
    }

    // MARK: - Footer

    private var footer: some View {
        HStack {
            if filter != nil {
                Button(role: .destructive) {
                    confirmDelete = true
                } label: {
                    Label("filter.delete", systemImage: "trash")
                        .font(.system(size: 12))
                }
                .buttonStyle(.plain)
                .foregroundStyle(VeyraTheme.priorityHigh)
                .accessibilityIdentifier("filter.delete")
            }

            Spacer()

            Button("action.cancel") {
                dismiss()
            }
            .keyboardShortcut(.cancelAction)

            Button(saveTitle, action: save)
                .buttonStyle(.borderedProminent)
                .tint(VeyraTheme.accent)
                .disabled(!state.canSave || isNameTaken)
                .veyraShortcut("edit.save", default: "cmd+s", revision: shortcutRevision)
                .accessibilityIdentifier("filter.save")
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
    }

    private var saveTitle: String {
        filter == nil
            ? String(localized: "filter.save")
            : String(localized: "filter.saveChanges")
    }

    // MARK: - Actions

    private var isNameTaken: Bool {
        let trimmed = state.trimmedName
        guard !trimmed.isEmpty else { return false }
        return model.filters.contains {
            $0.id != state.editingID
                && $0.name.caseInsensitiveCompare(trimmed) == .orderedSame
        }
    }

    private func save() {
        guard state.canSave, !isNameTaken, let rule = state.rule else { return }
        let trimmed = state.trimmedName

        if let filter {
            model.updateFilter(filter, name: trimmed, rule: rule)
            onSaved(filter)
        } else if let created = model.addFilter(name: trimmed, rule: rule) {
            onSaved(created)
        }

        dismiss()
    }
}

// MARK: - Condition row

private struct FilterConditionRowView: View {
    @Binding var row: FilterConditionRow
    let projects: [ProjectItem]
    let tags: [TagItem]
    let isManualTag: Bool
    let onSwitchToManualTag: () -> Void
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: 6) {
            FilterNotToggle(isOn: $row.negated)

            fieldPicker
            operatorPicker
            valueControl
                .frame(maxWidth: .infinity)
            removeButton
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: VeyraRadius.control, style: .continuous)
                .fill(Color.primary.opacity(0.035))
        )
    }

    private var fieldPicker: some View {
        Picker("filter.field", selection: $row.field) {
            ForEach(FilterField.allCases, id: \.self) { field in
                Text(field.localizedTitle).tag(field)
            }
        }
        .pickerStyle(.menu)
        .frame(width: 130)
        .accessibilityLabel(Text("filter.field"))
        .onChange(of: row.field) { _, _ in
            row.fieldDidChange()
        }
    }

    private var operatorPicker: some View {
        Picker("filter.operator", selection: $row.op) {
            ForEach(FilterOperator.operators(for: row.field), id: \.self) { op in
                Text(op.localizedTitle).tag(op)
            }
        }
        .pickerStyle(.menu)
        .frame(width: 118)
        .accessibilityLabel(Text("filter.operator"))
    }

    private var removeButton: some View {
        Button(action: onRemove) {
            Image(systemName: "minus.circle")
                .font(.system(size: 12))
                .foregroundStyle(.tertiary)
                .frame(width: 20, height: 20)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(Text("filter.removeCondition"))
        .accessibilityLabel(Text("filter.removeCondition"))
    }

    @ViewBuilder
    private var valueControl: some View {
        switch row.valueKind {
        case .none:
            Text("filter.value.noValueNeeded")
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)
        case .text:
            TextField("filter.value.text", text: $row.text)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 12))
        case .tag:
            tagControl
        case .number:
            if row.field == .status {
                statusPicker
            } else {
                priorityPicker
            }
        case .flag:
            Picker("filter.value", selection: $row.flag) {
                Text("filter.value.yes").tag(true)
                Text("filter.value.no").tag(false)
            }
            .pickerStyle(.menu)
            .accessibilityLabel(Text("filter.value"))
        case .date:
            DatePicker(
                "filter.value",
                selection: $row.date,
                displayedComponents: [.date, .hourAndMinute]
            )
            .datePickerStyle(.compact)
            .labelsHidden()
            .accessibilityLabel(Text("filter.value.date"))
        case .project:
            Picker("filter.value", selection: $row.projectID) {
                Text("filter.value.chooseList").tag(UUID?.none)
                ForEach(projects, id: \.id) { project in
                    Text(project.name).tag(UUID?.some(project.id))
                }
            }
            .pickerStyle(.menu)
            .accessibilityLabel(Text("filter.value.list"))
        case .days:
            HStack(spacing: 6) {
                TextField("filter.value.days", value: $row.days, format: .number)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 12))
                    .frame(width: 54)
                Text("filter.value.daysUnit")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var statusPicker: some View {
        Picker("filter.value", selection: $row.number) {
            Text("filter.status.normal").tag(TaskStatus.normal.rawValue)
            Text("filter.status.completed").tag(TaskStatus.completed.rawValue)
            Text("filter.status.wontDo").tag(TaskStatus.wontDo.rawValue)
        }
        .pickerStyle(.menu)
        .accessibilityLabel(Text("filter.value.status"))
    }

    private var priorityPicker: some View {
        Picker("filter.value", selection: $row.number) {
            ForEach([0, 1, 2, 3], id: \.self) { value in
                Text(VeyraTheme.priorityTitle(value)).tag(value)
            }
        }
        .pickerStyle(.menu)
        .accessibilityLabel(Text("filter.value.priority"))
    }

    @ViewBuilder
    private var tagControl: some View {
        if tags.isEmpty || isManualTag {
            TextField("filter.value.tag", text: $row.tag)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 12))
        } else {
            HStack(spacing: 4) {
                Picker("filter.value", selection: $row.tag) {
                    Text("filter.value.chooseTag").tag("")
                    ForEach(tags, id: \.id) { tag in
                        Text(tag.name).tag(tag.name)
                    }
                }
                .pickerStyle(.menu)

                Button(action: onSwitchToManualTag) {
                    Image(systemName: "pencil")
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                        .frame(width: 20, height: 20)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(Text("filter.value.otherTag"))
                .accessibilityLabel(Text("filter.value.otherTag"))
            }
        }
    }
}

// MARK: - NOT toggle

/// Compact `NOT` switch shown on condition rows and on groups.
///
/// Negation is a first-class part of the builder (REQ-FLT-002 AC-2), so it stays
/// visible at all times instead of hiding behind the operator menu.
private struct FilterNotToggle: View {
    @Binding var isOn: Bool

    private var label: String {
        VeyraL10n.text("filter.not", en: "NOT", zh: "非")
    }

    private var help: String {
        VeyraL10n.text(
            "filter.not.help",
            en: "Negate this condition or group",
            zh: "否定这个条件或条件组"
        )
    }

    var body: some View {
        Button {
            isOn.toggle()
        } label: {
            Text(label)
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(isOn ? Color.white : Color.secondary)
                .padding(.horizontal, 4)
                .padding(.vertical, 2)
                .background(
                    Capsule().fill(isOn ? VeyraTheme.accent : Color.primary.opacity(0.07))
                )
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help(Text(help))
        .accessibilityLabel(Text(help))
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

// MARK: - Group editor

/// One nested condition group: its own NOT + AND/OR switch, rows, child groups.
private struct FilterGroupEditorView: View {
    @Binding var group: FilterEditorGroup
    /// Nesting level of this group (root children are `2`).
    let depth: Int
    let projects: [ProjectItem]
    let tags: [TagItem]
    @Binding var manualTagRows: Set<UUID>
    /// Removes this group from its parent.
    let onRemove: () -> Void

    private var canAddNestedGroup: Bool {
        depth < FilterEditorState.maxGroupDepth
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            header

            ForEach($group.rows) { $row in
                FilterConditionRowView(
                    row: $row,
                    projects: projects,
                    tags: tags,
                    isManualTag: manualTagRows.contains(row.id),
                    onSwitchToManualTag: { manualTagRows.insert(row.id) },
                    onRemove: { removeRow(row) }
                )
            }

            if !group.groups.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach($group.groups) { $nested in
                        FilterGroupEditorView(
                            group: $nested,
                            depth: depth + 1,
                            projects: projects,
                            tags: tags,
                            manualTagRows: $manualTagRows,
                            onRemove: { group.groups.removeAll { $0.id == nested.id } }
                        )
                    }
                }
                .padding(.leading, 12)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.primary.opacity(0.03))
        )
        .overlay(alignment: .leading) {
            Rectangle()
                .fill(group.negated ? VeyraTheme.priorityHigh.opacity(0.55) : VeyraTheme.accent.opacity(0.30))
                .padding(.vertical, 6)
                .frame(width: 2)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(
            Text(
                VeyraL10n.text(
                    "filter.group.accessibility",
                    en: "Condition group",
                    zh: "条件组"
                )
            )
        )
    }

    private var header: some View {
        HStack(spacing: 8) {
            FilterNotToggle(isOn: $group.negated)

            Picker("filter.match", selection: $group.matchAll) {
                Text("filter.match.all").tag(true)
                Text("filter.match.any").tag(false)
            }
            .pickerStyle(.segmented)
            .frame(width: 118)
            .accessibilityLabel(Text("filter.match"))

            Spacer(minLength: 0)

            Button { group.addRow() } label: {
                Image(systemName: "plus")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(VeyraTheme.accent)
                    .frame(width: 20, height: 20)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(Text("filter.addCondition"))
            .accessibilityLabel(Text("filter.addCondition"))

            if canAddNestedGroup {
                Button { group.groups.append(.init()) } label: {
                    Image(systemName: "square.stack.3d.up")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(VeyraTheme.accent)
                        .frame(width: 20, height: 20)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(Text(VeyraL10n.text("filter.addGroup", en: "Add Group", zh: "添加条件组")))
                .accessibilityLabel(
                    Text(VeyraL10n.text("filter.addGroup", en: "Add Group", zh: "添加条件组"))
                )
            }

            Button(action: onRemove) {
                Image(systemName: "minus.circle")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
                    .frame(width: 20, height: 20)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(Text(VeyraL10n.text("filter.removeGroup", en: "Remove Group", zh: "删除条件组")))
            .accessibilityLabel(
                Text(VeyraL10n.text("filter.removeGroup", en: "Remove Group", zh: "删除条件组"))
            )
        }
    }

    /// Removes a row and, when the group becomes empty, removes the group itself so
    /// the document never keeps an empty group blocking Save.
    private func removeRow(_ row: FilterConditionRow) {
        group.rows.removeAll { $0.id == row.id }
        if group.rows.isEmpty, group.groups.isEmpty {
            onRemove()
        }
    }
}

// MARK: - Preview row

private struct FilterPreviewRow: View {
    let task: TaskItem

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 10))
                .foregroundStyle(task.isCompleted ? Color.green : Color.secondary.opacity(0.5))

            VStack(alignment: .leading, spacing: 1) {
                Text(task.title)
                    .font(.system(size: 12))
                    .lineLimit(1)
                    .foregroundStyle(task.isCompleted ? Color.secondary : Color.primary)

                if let due = task.dueDate {
                    Text(due.formatted(date: .abbreviated, time: .omitted))
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(task.title)
    }
}
