import SwiftUI

struct TaskDetailView: View {
    @AppStorage(SettingsKeys.fontSize) private var fontSize = "standard"
    @AppStorage(SettingsKeys.accent) private var accent = "indigo"
    @AppStorage(SettingsKeys.timeFormat) private var timeFormat = "24"
    @AppStorage(SettingsKeys.shortcutRevision) private var shortcutRevision = 0
    @EnvironmentObject private var model: AppModel
    @Bindable var task: TaskItem

    @State private var newSubtask = ""
    @State private var tagInput = ""
    @State private var draftTitle = ""
    @State private var draftNotes = ""
    @State private var showingSaveAsTemplate = false
    @State private var showingTemplateManager = false
    @State private var showingConversionError = false
    @State private var showingTagPicker = false
    @State private var showingExportSheet = false
    @State private var showingShareSheet = false
    @State private var pendingDuplicateImports: [URL] = []
    @State private var attachmentErrorText: String?
    /// Bumped by the "Add Subtask" menu item; the field takes focus on the next
    /// render so the closing menu cannot steal it back.
    @State private var subtaskFocusRequest = 0
    /// TickTick keeps the date / reminder / repeat controls inside the date button's
    /// popover instead of stacking three cards under the title.
    @State private var showingSchedule = false
    @FocusState private var titleFocused: Bool
    @FocusState private var notesFocused: Bool
    @FocusState private var subtaskFocused: Bool

    private var subtasks: [ChecklistItem] {
        model.checklistItems.filter { $0.taskID == task.id }
    }

    private var completedSubtasks: Int {
        subtasks.filter(\.isCompleted).count
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    headerCard
                    subtasksCard.id("detail.subtasks")
                    attachmentsCard
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 16)
            }
            .background(VeyraTheme.cardBackground)
            // TickTick pins the list + action row to the bottom of the detail pane,
            // under a hairline, instead of scrolling it away with the notes.
            .safeAreaInset(edge: .bottom, spacing: 0) { actionBar }
            .navigationTitle(task.title.isEmpty ? String(localized: "detail.untitled") : task.title)
            .onAppear {
                // No print-scope claim here: appearing is not the same as being worked
                // in. The pane claims ⌘P only when one of its fields takes focus, so a row
                // click in the list keeps "print the list" even though the inspector just
                // opened (N-01).
                draftTitle = task.title
                draftNotes = task.notes
            }
            .onDisappear {
                PrintRouting.shared.scope = .list
            }
            .onChange(of: titleFocused) { _, focused in
                if focused { claimPrintScope() }
            }
            .onChange(of: notesFocused) { _, focused in
                if focused { claimPrintScope() }
            }
            .onChange(of: subtaskFocused) { _, focused in
                if focused { claimPrintScope() }
            }
            .onChange(of: task.id) { _, _ in
                draftTitle = task.title
                draftNotes = task.notes
            }
            .onChange(of: subtaskFocusRequest) { _, _ in
                subtaskFocused = true
                withAnimation(.easeOut(duration: 0.2)) {
                    proxy.scrollTo("detail.subtasks", anchor: .center)
                }
            }
            .onDisappear {
                commitNotes()
            }
        }
    }

    /// Typing in the detail is the strongest "I am working on this task" signal there
    /// is, so ⌘P prints this task again.
    private func claimPrintScope() {
        PrintRouting.shared.scope = .task(task.id)
    }

    // MARK: - Header

    /// TickTick's detail header, top to bottom (research §5.1):
    ///
    ///     [○] [📅 今天, 11月28日, 17:00]                    [🚩]
    ///     标题（20pt）
    ///     正文（14pt，无卡片外壳）
    ///     #tag #tag
    ///
    /// The schedule / repeat controls live in the date button's popover, not in
    /// stacked cards — that was the single biggest structural difference.
    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                CheckboxButton(
                    isCompleted: task.isCompleted,
                    isWontDo: task.status == .wontDo,
                    size: 20
                ) {
                    if task.status == .wontDo {
                        model.setWontDo(false, for: task)
                    } else {
                        model.toggleCompletion(task)
                    }
                }
                .accessibilityIdentifier("detail.checkbox")

                scheduleButton

                Spacer(minLength: 6)

                priorityFlag
            }
            .padding(.bottom, 2)

            TextField("detail.title.placeholder", text: $draftTitle, axis: .vertical)
                .font(VeyraFont.scaled(20, weight: .semibold))
                .lineLimit(1...4)
                .textFieldStyle(.plain)
                .focused($titleFocused)
                .onSubmit(commitTitle)
                .onChange(of: titleFocused) { _, focused in
                    if !focused { commitTitle() }
                }
                .accessibilityLabel(Text("detail.title"))

            if task.isCompleted {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                    Text(
                        String(
                            format: String(localized: "detail.completedOn.format"),
                            task.completedAt.map { VeyraDateFormatting.dateTime($0) } ?? ""
                        )
                    )
                    .foregroundStyle(.secondary)
                }
                .font(VeyraFont.scaled(11, weight: .medium))
            }

            // REQ-TASK-007: "decided not to do it" is a terminal state of its own, so it
            // gets its own badge — never the green completed checkmark.
            if task.status == .wontDo {
                HStack(spacing: 6) {
                    Image(systemName: "nosign")
                        .foregroundStyle(.secondary)
                    Text("task.wontDo")
                        .foregroundStyle(.secondary)
                    Button("task.wontDo.reopen") {
                        model.setWontDo(false, for: task)
                    }
                    .buttonStyle(.link)
                    .font(VeyraFont.scaled(11, weight: .medium))
                }
                .font(VeyraFont.scaled(11, weight: .medium))
            }

            notesEditor
                .padding(.top, 2)

            tagsRow
        }
    }

    // MARK: - Schedule popover trigger

    /// `今天, 11月28日, 17:00` — the same order TickTick uses: relative day, then
    /// calendar day, then time. An all-day task drops the time component.
    private var dateButtonLabel: String {
        guard let due = task.dueDate else {
            return String(localized: "detail.setDate")
        }

        var parts: [String] = []
        if Calendar.current.isDateInToday(due) {
            parts.append(String(localized: "task.due.today"))
        } else if Calendar.current.isDateInTomorrow(due) {
            parts.append(String(localized: "task.due.tomorrow"))
        } else {
            parts.append(due.formatted(.dateTime.month(.abbreviated).day()))
        }

        if !task.isAllDay {
            parts.append(VeyraDateFormatting.time(due))
        }

        return parts.joined(separator: ", ")
    }

    private var scheduleButton: some View {
        Button {
            showingSchedule = true
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "calendar")
                    .font(VeyraFont.scaled(11, weight: .medium))
                Text(dateButtonLabel)
                    .font(VeyraFont.scaled(12, weight: .medium))
                    .lineLimit(1)
                Image(systemName: "chevron.down")
                    .font(VeyraFont.scaled(8, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
            .foregroundStyle(task.dueDate == nil ? Color.secondary : VeyraTheme.accent)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(task.dueDate == nil ? Color.clear : VeyraTheme.accent.opacity(0.08))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("detail.schedule"))
        .accessibilityValue(Text(dateButtonLabel))
        .accessibilityIdentifier("detail.scheduleButton")
        .popover(isPresented: $showingSchedule, arrowEdge: .top) {
            SchedulePopover(task: task)
                .environmentObject(model)
                .frame(width: 340)
        }
    }

    /// TickTick shows the priority as a flag at the trailing edge of the header row:
    /// filled and coloured when set, a faint outline when there is none (so the
    /// control stays discoverable without reading as "high priority").
    private var priorityFlag: some View {
        let color = VeyraTheme.priorityColor(task.priority)
        let isSet = task.priority > 0

        return Menu {
            ForEach([0, 1, 2, 3], id: \.self) { value in
                Button(VeyraTheme.priorityTitle(value)) {
                    model.updateTask(task, name: "Set priority") { $0.priority = value }
                }
            }
        } label: {
            Image(systemName: isSet ? "flag.fill" : "flag")
                .font(VeyraFont.scaled(14, weight: .semibold))
                .frame(width: 26, height: 24)
                .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        // `borderlessButton` repaints the label with the control tint, so the colour
        // has to be applied outside the label or the flag renders black.
        .foregroundStyle(isSet ? color : Color.secondary.opacity(0.5))
        .tint(isSet ? color : Color.secondary.opacity(0.5))
        .fixedSize()
        .accessibilityLabel(Text("detail.priority"))
        .accessibilityValue(Text(VeyraTheme.priorityTitle(task.priority)))
    }

    /// TickTick's description sits on the pane background, not in a grey well.
    private var notesEditor: some View {
        ZStack(alignment: .topLeading) {
            TextEditor(text: $draftNotes)
                .font(VeyraFont.scaled(14))
                .frame(minHeight: 48)
                .scrollContentBackground(.hidden)
                .focused($notesFocused)
                .onChange(of: notesFocused) { _, focused in
                    if !focused { commitNotes() }
                }
                .accessibilityLabel(Text("detail.notes"))

            if draftNotes.isEmpty {
                Text("detail.notes.placeholder")
                    .font(VeyraFont.scaled(14))
                    .foregroundStyle(.tertiary)
                    .padding(.top, 8)
                    .padding(.leading, 5)
                    .allowsHitTesting(false)
            }
        }
    }

    /// Tags render inline under the description, exactly like TickTick — no section
    /// header, no uppercase label.
    private var tagsRow: some View {
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: 88), spacing: 6)],
            alignment: .leading,
            spacing: 6
        ) {
            ForEach(task.tags, id: \.self) { tag in
                TagPill(title: "#\(tag)", color: VeyraTheme.tagColor(tag)) {
                    model.removeTag(tag, from: task)
                }
            }

            TextField("detail.tags.placeholder", text: $tagInput)
                .textFieldStyle(.plain)
                .font(VeyraFont.scaled(11))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Capsule().fill(Color.primary.opacity(0.05)))
                .frame(minWidth: 72)
                .onSubmit {
                    model.addTag(tagInput, to: task)
                    tagInput = ""
                }
                .accessibilityLabel(Text("detail.tags.placeholder"))
        }
    }

    // MARK: - Bottom action bar

    /// TickTick's detail footer: the owning list on the left, icon-only actions on
    /// the right. Every action also exists in the `…` menu, so the bar is a shortcut
    /// layer rather than the only entry point.
    private var actionBar: some View {
        HStack(spacing: 2) {
            projectChip

            Spacer(minLength: 8)

            barButton("square.and.arrow.up", label: "share.action") {
                showingShareSheet = true
            }

            barButton("link", label: "detail.menu.copyLink") {
                _ = TaskDetailActions.copyLink(for: task)
            }

            barButton("trash", label: "detail.delete") {
                model.requestDelete(task)
            }

            headerMenu
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .background(VeyraTheme.windowBackground)
        .overlay(alignment: .top) {
            Divider()
        }
    }

    private func barButton(
        _ systemImage: String,
        label: LocalizedStringKey,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(VeyraFont.scaled(13, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 28, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(label)
        .accessibilityLabel(Text(label))
    }

    private var projectChip: some View {
        let project = model.projects.first(where: { $0.id == task.projectID })
        let color = project.map { VeyraTheme.projectColor($0.colorHex) } ?? .secondary
        let name = project?.name ?? String(localized: "detail.project.inbox")

        return Menu {
            Button("detail.project.inbox") {
                model.moveTask(task, toProjectID: nil)
            }
            ForEach(model.projects, id: \.id) { candidate in
                Button(candidate.name) {
                    model.moveTask(task, toProjectID: candidate.id)
                }
            }
        } label: {
            HStack(spacing: 5) {
                Circle().fill(color).frame(width: 7, height: 7)
                Text(name)
                    .font(VeyraFont.scaled(11, weight: .medium))
                    .lineLimit(1)
                Image(systemName: "chevron.down")
                    .font(VeyraFont.scaled(8, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel(Text("detail.project"))
    }

    private var priorityChip: some View {
        let color = VeyraTheme.priorityColor(task.priority)
        return Menu {
            ForEach([0, 1, 2, 3], id: \.self) { value in
                Button(VeyraTheme.priorityTitle(value)) {
                    model.updateTask(task, name: "Set priority") { $0.priority = value }
                }
            }
        } label: {
            HStack(spacing: 5) {
                Circle().fill(color).frame(width: 7, height: 7)
                Text(VeyraTheme.priorityTitle(task.priority))
                    .font(VeyraFont.scaled(11, weight: .medium))
                    .lineLimit(1)
                Image(systemName: "chevron.down")
                    .font(VeyraFont.scaled(8, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Capsule().fill(color.opacity(0.11)))
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .accessibilityLabel(Text("detail.priority"))
    }

    private var pinChip: some View {
        Button {
            model.updateTask(task, name: "Pin task") { $0.isPinned.toggle() }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: task.isPinned ? "pin.fill" : "pin")
                    .font(VeyraFont.scaled(9, weight: .semibold))
                if task.isPinned {
                    Text("detail.pinned")
                        .font(VeyraFont.scaled(11, weight: .medium))
                        .lineLimit(1)
                } else {
                    Text("detail.pin")
                        .font(VeyraFont.scaled(11, weight: .medium))
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                Capsule().fill(
                    task.isPinned ? VeyraTheme.accentSoft : Color.primary.opacity(0.05)
                )
            )
            .foregroundStyle(task.isPinned ? VeyraTheme.accent : Color.secondary)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(task.isPinned ? [.isSelected] : [])
        .accessibilityLabel(Text("detail.pinned"))
    }

    // MARK: - Attachments

    /// REQ-ATT-01: the attachment section lives after the checklist, matching
    /// TickTick's detail order (description → checklist → attachments). It owns its
    /// own reload signal because attachment rows are not part of `AppModel.tasks`.
    private var attachmentsCard: some View {
        AttachmentsView(task: task, chromeless: true)
    }

    // MARK: - Subtasks

    private var subtasksCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                SectionHeader(title: String(localized: "detail.subtasks"))
                Spacer()
                Text(String(
                    format: String(localized: "detail.subtasks.progress.format"),
                    completedSubtasks,
                    subtasks.count
                ))
                .font(VeyraFont.scaled(11).monospacedDigit())
                .foregroundStyle(.secondary)
            }

            if !subtasks.isEmpty {
                ProgressView(value: Double(completedSubtasks), total: Double(subtasks.count))
                    .tint(VeyraTheme.accent)
                    .animation(.easeOut(duration: 0.2), value: completedSubtasks)
            }

            ForEach(subtasks, id: \.id) { item in
                HStack(spacing: 8) {
                    CheckboxButton(isCompleted: item.isCompleted, size: 16) {
                        model.toggleChecklistItem(item)
                    }

                    Text(item.title)
                        .font(VeyraFont.scaled(13))
                        .strikethrough(item.isCompleted)
                        .foregroundStyle(item.isCompleted ? Color.secondary : Color.primary)
                        .lineLimit(2)

                    Spacer()

                    Button {
                        model.deleteChecklistItem(item)
                    } label: {
                        Image(systemName: "xmark")
                            .font(VeyraFont.scaled(9, weight: .semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("detail.subtasks.delete"))
                }
                .padding(.vertical, 2)
            }

            HStack(spacing: 8) {
                TextField("detail.subtasks.add", text: $newSubtask)
                    .textFieldStyle(.plain)
                    .font(VeyraFont.scaled(13))
                    .focused($subtaskFocused)
                    .onSubmit(addSubtask)

                Button(action: addSubtask) {
                    Image(systemName: "plus.circle.fill")
                        .font(VeyraFont.scaled(16))
                        .foregroundStyle(VeyraTheme.accent)
                }
                .buttonStyle(.plain)
                .disabled(newSubtask.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityLabel(Text("detail.subtasks.add"))
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: VeyraRadius.control, style: .continuous)
                    .fill(Color.primary.opacity(0.045))
            )
        }
        .padding(.top, 12)
        .overlay(alignment: .top) {
            Divider()
        }
    }

    /// Header `…` menu. DESIGN §4.3: destructive actions live here, not in a bare
    /// bottom button that is easy to mis-tap.
    ///
    /// Rows come from `TaskDetailMenuModel`, so order, separators and disabled states
    /// are shared with the tests instead of being implicit in this view.
    private var headerMenu: some View {
        Menu {
            ForEach(
                Array(TaskDetailMenuModel.entries(for: task, model: model).enumerated()),
                id: \.offset
            ) { _, entry in
                menuRow(entry)
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(VeyraFont.scaled(13, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 22, height: 22)
                .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel(
            Text(VeyraL10n.text("detail.moreActions", en: "More actions", zh: "更多操作"))
        )
        .sheet(isPresented: $showingSaveAsTemplate) {
            SaveTaskAsTemplateSheet(task: task)
                .environmentObject(model)
        }
        .sheet(isPresented: $showingTemplateManager) {
            NavigationStack {
                TemplatesView()
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button(TemplateL10n.dismiss) {
                                showingTemplateManager = false
                            }
                        }
                    }
            }
            .environmentObject(model)
            .frame(minWidth: 760, minHeight: 540)
        }
        .sheet(isPresented: $showingTagPicker) {
            TagPickerSheet(task: task)
                .environmentObject(model)
        }
        .sheet(isPresented: $showingExportSheet) {
            TaskExportSheet(task: task, checklist: subtasks)
                .environmentObject(model)
        }
        .sheet(isPresented: $showingShareSheet) {
            TaskShareSheet(
                task: task,
                checklist: subtasks,
                listName: model.listName(of: task)
            )
            .environmentObject(model)
        }
        .alert(
            String(localized: "error.general"),
            isPresented: $showingConversionError,
            actions: {
                Button(String(localized: "action.ok")) {
                    model.contentStore.errorMessage = nil
                }
            },
            message: {
                Text(model.contentStore.errorMessage ?? "")
            }
        )
        .alert(
            VeyraL10n.text("attachment.error.title", en: "Attachment", zh: "附件"),
            isPresented: Binding(
                get: { attachmentErrorText != nil },
                set: { if !$0 { attachmentErrorText = nil } }
            )
        ) {
            Button(VeyraL10n.text("action.ok", en: "OK", zh: "好"), role: .cancel) {}
        } message: {
            Text(attachmentErrorText ?? "")
        }
        .alert(
            VeyraL10n.text(
                "attachment.duplicate.title",
                en: "Attachment already exists",
                zh: "附件已存在"
            ),
            isPresented: Binding(
                get: { !pendingDuplicateImports.isEmpty },
                set: { if !$0 { pendingDuplicateImports = [] } }
            )
        ) {
            Button(VeyraL10n.text("attachment.duplicate.addAnyway", en: "Add Anyway", zh: "仍然添加")) {
                addPendingDuplicateImports()
            }
            Button(VeyraL10n.text("action.cancel", en: "Cancel", zh: "取消"), role: .cancel) {
                pendingDuplicateImports = []
            }
        } message: {
            Text(
                VeyraL10n.text(
                    "attachment.duplicate.message",
                    en: "An attachment with this name is already on the task.",
                    zh: "任务中已存在同名附件。"
                )
            )
        }
    }

    /// One row of the `…` menu. Every row sets an explicit `accessibilityLabel` so
    /// VoiceOver reads the action, not the SF Symbol name.
    @ViewBuilder
    private func menuRow(_ entry: TaskDetailMenuEntry) -> some View {
        switch entry.kind {
        case .separator:
            Divider()

        case .addSubtask:
            Button {
                requestAddSubtask()
            } label: {
                Label(
                    VeyraL10n.text("detail.menu.addSubtask", en: "Add Subtask", zh: "添加子任务"),
                    systemImage: "checklist"
                )
            }
            .accessibilityLabel(
                Text(VeyraL10n.text("detail.menu.addSubtask", en: "Add Subtask", zh: "添加子任务"))
            )

        case .addTags:
            Button {
                showingTagPicker = true
            } label: {
                Label(
                    VeyraL10n.text("detail.menu.addTags", en: "Add Tags…", zh: "添加标签…"),
                    systemImage: "tag"
                )
            }
            .accessibilityLabel(
                Text(VeyraL10n.text("detail.menu.addTags", en: "Add Tags…", zh: "添加标签…"))
            )

        case .uploadAttachment:
            Button {
                showAttachmentPicker()
            } label: {
                Label(
                    VeyraL10n.text(
                        "detail.menu.uploadAttachment",
                        en: "Upload Attachment…",
                        zh: "上传附件…"
                    ),
                    systemImage: "square.and.arrow.up"
                )
            }
            .accessibilityLabel(
                Text(
                    VeyraL10n.text(
                        "detail.menu.uploadAttachment",
                        en: "Upload Attachment…",
                        zh: "上传附件…"
                    )
                )
            )

        case .startFocus:
            Button {
                TaskDetailActions.startFocus(on: task)
                model.selection = .focus
            } label: {
                Label(
                    VeyraL10n.text("detail.menu.startFocus", en: "Start Focus", zh: "开始专注"),
                    systemImage: "timer"
                )
            }
            .disabled(!entry.isEnabled)
            .accessibilityLabel(
                Text(VeyraL10n.text("detail.menu.startFocus", en: "Start Focus", zh: "开始专注"))
            )

        case .complete:
            Button {
                model.toggleCompletion(task)
            } label: {
                Label(
                    task.isCompleted
                        ? VeyraL10n.text("task.row.incomplete", en: "Reopen", zh: "重新打开")
                        : VeyraL10n.text("task.row.complete", en: "Complete", zh: "完成"),
                    systemImage: task.isCompleted ? "arrow.uturn.backward.circle" : "checkmark.circle"
                )
            }
            .accessibilityLabel(
                Text(
                    task.isCompleted
                        ? VeyraL10n.text("task.row.incomplete", en: "Reopen", zh: "重新打开")
                        : VeyraL10n.text("task.row.complete", en: "Complete", zh: "完成")
                )
            )

        case .pin:
            Button {
                TaskActions.togglePin(task, model: model)
            } label: {
                Label(
                    task.isPinned
                        ? VeyraL10n.text("task.unpin", en: "Unpin", zh: "取消置顶")
                        : VeyraL10n.text("detail.pin", en: "Pin", zh: "置顶"),
                    systemImage: task.isPinned ? "pin.slash" : "pin"
                )
            }
            .accessibilityLabel(
                Text(
                    task.isPinned
                        ? VeyraL10n.text("task.unpin", en: "Unpin", zh: "取消置顶")
                        : VeyraL10n.text("detail.pin", en: "Pin", zh: "置顶")
                )
            )

        case .giveUp:
            if task.status == .wontDo {
                Button {
                    model.setWontDo(false, for: task)
                } label: {
                    Label(
                        VeyraL10n.text("task.wontDo.reopen", en: "Reopen", zh: "重新打开"),
                        systemImage: "arrow.uturn.backward.circle"
                    )
                }
                .accessibilityLabel(
                    Text(VeyraL10n.text("task.wontDo.reopen", en: "Reopen", zh: "重新打开"))
                )
            } else {
                Button {
                    model.setWontDo(true, for: task)
                } label: {
                    Label(VeyraL10n.text("task.wontDo", en: "Won't Do", zh: "不做"), systemImage: "nosign")
                }
                .accessibilityLabel(
                    Text(VeyraL10n.text("task.wontDo", en: "Won't Do", zh: "不做"))
                )
            }

        case .saveAsTemplate:
            Button {
                showingSaveAsTemplate = true
            } label: {
                Label(ContentL10n.saveAsTemplate, systemImage: "doc.badge.plus")
            }
            .accessibilityLabel(Text(ContentL10n.saveAsTemplate))

        case .duplicate:
            Button {
                TaskActions.duplicate(task, model: model)
            } label: {
                Label(
                    VeyraL10n.text("task.duplicate", en: "Duplicate", zh: "复制任务"),
                    systemImage: "plus.square.on.square"
                )
            }
            .accessibilityLabel(
                Text(VeyraL10n.text("task.duplicate", en: "Duplicate", zh: "复制任务"))
            )

        case .convertToNote:
            Button {
                convertToNote()
            } label: {
                Label(
                    VeyraL10n.text("note.convert.title", en: "Convert to Note", zh: "转为笔记"),
                    systemImage: "note.text"
                )
            }
            .disabled(!entry.isEnabled)
            .accessibilityLabel(
                Text(VeyraL10n.text("note.convert.title", en: "Convert to Note", zh: "转为笔记"))
            )

        case .copyLink:
            Button {
                _ = TaskDetailActions.copyLink(for: task)
            } label: {
                Label(
                    VeyraL10n.text("detail.menu.copyLink", en: "Copy Link", zh: "复制链接"),
                    systemImage: "link"
                )
            }
            .disabled(!entry.isEnabled)
            .accessibilityLabel(
                Text(VeyraL10n.text("detail.menu.copyLink", en: "Copy Link", zh: "复制链接"))
            )

        case .share:
            Button {
                showingShareSheet = true
            } label: {
                Label(
                    VeyraL10n.text("detail.menu.share", en: "Share…", zh: "分享…"),
                    systemImage: "square.and.arrow.up"
                )
            }
            .disabled(!entry.isEnabled)
            .accessibilityLabel(
                Text(VeyraL10n.text("detail.menu.share", en: "Share…", zh: "分享…"))
            )

        case .manageTemplates:
            Button {
                showingTemplateManager = true
            } label: {
                Label(
                    VeyraL10n.text("template.manage", en: "Manage Templates…", zh: "管理模板…"),
                    systemImage: "square.grid.2x2"
                )
            }
            .accessibilityLabel(
                Text(VeyraL10n.text("template.manage", en: "Manage Templates…", zh: "管理模板…"))
            )

        case .moveTo:
            Menu {
                Button("detail.project.inbox") {
                    TaskActions.move(task, toProject: nil, model: model)
                }
                ForEach(model.projects, id: \.id) { project in
                    Button(project.name) {
                        TaskActions.move(task, toProject: project.id, model: model)
                    }
                }
            } label: {
                Label(
                    VeyraL10n.text("task.moveTo", en: "Move to", zh: "移动到"),
                    systemImage: "folder"
                )
            }
            .accessibilityLabel(
                Text(VeyraL10n.text("task.moveTo", en: "Move to", zh: "移动到"))
            )

        case .exportAsText:
            Button {
                showingExportSheet = true
            } label: {
                Label(
                    VeyraL10n.text("detail.menu.exportAsText", en: "Export as Text…", zh: "导出为文本…"),
                    systemImage: "arrow.up.doc"
                )
            }
            .accessibilityLabel(
                Text(VeyraL10n.text("detail.menu.exportAsText", en: "Export as Text…", zh: "导出为文本…"))
            )

        case .print:
            Button {
                TaskPrintJob.print(task: task, checklist: subtasks)
            } label: {
                Label(
                    VeyraL10n.text("detail.menu.print", en: "Print…", zh: "打印…"),
                    systemImage: "printer"
                )
            }
            .veyraShortcut("view.print", default: "cmd+p", revision: shortcutRevision)
            .accessibilityLabel(
                Text(VeyraL10n.text("detail.menu.print", en: "Print…", zh: "打印…"))
            )

        case .delete:
            Button(role: .destructive) {
                model.requestDelete(task)
            } label: {
                Label(String(localized: "detail.delete"), systemImage: "trash")
            }
            .accessibilityLabel(Text(String(localized: "detail.delete")))
        }
    }

    /// TickTick's "转换为笔记": the task becomes a note in the same list. A task with
    /// subtasks can't be converted — the menu item is disabled and `createNote` refuses.
    private func convertToNote() {
        if model.createNote(from: task) == nil {
            showingConversionError = true
        }
    }

    // MARK: - Editable text (undoable)

    /// Text fields keep a local draft so the model is only written once, as a single
    /// undoable change (REQ-TASK-013 AC-1).
    private func commitTitle() {
        let trimmed = draftTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed != task.title else { return }
        guard !trimmed.isEmpty else {
            draftTitle = task.title
            return
        }
        model.updateTask(task, name: "Rename task") { $0.title = trimmed }
        draftTitle = task.title
    }

    private func commitNotes() {
        guard task.modelContext != nil else { return }
        guard draftNotes != task.notes else { return }
        model.updateTask(task, name: "Edit notes") { $0.notes = draftNotes }
    }

    private func addSubtask() {
        let trimmed = newSubtask.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        model.addChecklistItem(to: task, title: trimmed)
        newSubtask = ""
    }

    /// "Add Subtask" from the `…` menu: focus the existing checklist input instead of
    /// building a second entry point for the same action.
    private func requestAddSubtask() {
        newSubtask = ""
        subtaskFocusRequest += 1
    }

    /// "Upload Attachment…" from the `…` menu. Uses the same panel and import path as
    /// the attachment card so both entry points behave identically.
    private func showAttachmentPicker() {
        let urls = AttachmentFilePicker.pickFiles(
            title: VeyraL10n.text(
                "detail.menu.uploadAttachment",
                en: "Upload Attachment…",
                zh: "上传附件…"
            )
        )
        guard !urls.isEmpty else { return }

        do {
            let result = try model.importAttachments(to: task, fileURLs: urls)
            if !result.duplicates.isEmpty {
                pendingDuplicateImports = result.duplicates
            }
        } catch {
            attachmentErrorText = error.localizedDescription
        }
    }

    private func addPendingDuplicateImports() {
        let urls = pendingDuplicateImports
        pendingDuplicateImports = []

        do {
            _ = try model.importAttachments(to: task, fileURLs: urls, allowDuplicate: true)
        } catch {
            attachmentErrorText = error.localizedDescription
        }
    }
}

// MARK: - Schedule popover

/// The date / reminder / repeat controls, opened from the header's date button.
///
/// TickTick keeps all of this behind one affordance instead of stacking three cards
/// under the title; the popover is the whole scheduling surface.
private struct SchedulePopover: View {
    @EnvironmentObject private var model: AppModel
    @Bindable var task: TaskItem

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("detail.schedule")
                    .font(VeyraFont.scaled(13, weight: .semibold))
                Spacer()
                if task.dueDate != nil {
                    Button("detail.clearDate") {
                        model.updateTask(task, name: "Clear due date") { $0.dueDate = nil }
                        model.scheduleReminderIfNeeded(for: task)
                    }
                    .buttonStyle(.link)
                    .font(VeyraFont.scaled(11))
                }
            }

            Toggle(isOn: Binding(
                get: { task.dueDate != nil },
                set: { value in
                    model.updateTask(task, name: "Set due date") {
                        $0.dueDate = value ? Date.now : nil
                    }
                    model.scheduleReminderIfNeeded(for: task)
                }
            )) {
                Text("detail.dueDate")
                    .font(VeyraFont.scaled(13))
            }
            .toggleStyle(.switch)

            if task.dueDate != nil {
                DatePicker(
                    "",
                    selection: Binding(
                        get: { task.dueDate ?? .now },
                        set: { value in
                            model.updateTask(task, name: "Set due date") { $0.dueDate = value }
                            model.scheduleReminderIfNeeded(for: task)
                        }
                    ),
                    displayedComponents: task.isAllDay ? [.date] : [.date, .hourAndMinute]
                )
                .labelsHidden()
                .datePickerStyle(.field)

                Toggle(isOn: Binding(
                    get: { task.isAllDay },
                    set: { value in
                        model.updateTask(task, name: "Toggle all-day") { $0.isAllDay = value }
                        model.scheduleReminderIfNeeded(for: task)
                    }
                )) {
                    Text("detail.allDay")
                        .font(VeyraFont.scaled(13))
                }
                .toggleStyle(.switch)

                Picker("detail.reminder", selection: Binding(
                    get: { task.reminderMinutesBefore },
                    set: { model.setReminder($0, for: task) }
                )) {
                    Text("detail.reminder.none").tag(Int?.none)
                    if task.isAllDay {
                        Text("detail.reminder.atNine").tag(Int?.some(0))
                    } else {
                        Text("detail.reminder.atDueTime").tag(Int?.some(0))
                    }
                    Text("detail.reminder.10min").tag(Int?.some(10))
                    Text("detail.reminder.1hour").tag(Int?.some(60))
                    Text("detail.reminder.1day").tag(Int?.some(1_440))
                }
                .pickerStyle(.menu)

                Toggle(isOn: Binding(
                    get: { task.startDate != nil },
                    set: { value in
                        model.updateTask(task, name: "Set start date") {
                            $0.startDate = value ? Date.now : nil
                        }
                    }
                )) {
                    Text("detail.startDate")
                        .font(VeyraFont.scaled(13))
                }
                .toggleStyle(.switch)

                if task.startDate != nil {
                    DatePicker(
                        "",
                        selection: Binding(
                            get: { task.startDate ?? .now },
                            set: { value in
                                model.updateTask(task, name: "Set start date") { $0.startDate = value }
                            }
                        ),
                        displayedComponents: task.isAllDay ? [.date] : [.date, .hourAndMinute]
                    )
                    .labelsHidden()
                    .datePickerStyle(.field)
                }

                if let start = task.startDate, let due = task.dueDate, start > due {
                    Label("detail.warning.startAfterDue", systemImage: "exclamationmark.triangle.fill")
                        .font(VeyraFont.scaled(11, weight: .medium))
                        .foregroundStyle(VeyraTheme.priorityMedium)
                }
            }

            Divider().opacity(0.5)

            VStack(alignment: .leading, spacing: 8) {
                Text("detail.repeat")
                    .font(VeyraFont.scaled(11, weight: .semibold))
                    .foregroundStyle(.secondary)
                RecurrenceEditor(task: task)
            }
        }
        .padding(16)
    }
}

// MARK: - Recurrence editor

private struct RecurrenceEditor: View {
    @EnvironmentObject private var model: AppModel
    @Bindable var task: TaskItem

    private enum MonthlyMode: Hashable {
        case monthDay
        case weekday
    }

    private var rule: RecurrenceRule? { task.recurrenceRule }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            PillPicker(
                options: [nil, RecurrenceFrequency.daily, .weekly, .monthly, .yearly],
                labels: [
                    nil: String(localized: "recurrence.none"),
                    .daily: String(localized: "recurrence.daily"),
                    .weekly: String(localized: "recurrence.weekly"),
                    .monthly: String(localized: "recurrence.monthly"),
                    .yearly: String(localized: "recurrence.yearly")
                ],
                selection: frequencyBinding
            )

            if let rule {
                Stepper(value: intervalBinding(rule), in: 1...365) {
                    Text(intervalLabel(rule))
                        .font(VeyraFont.scaled(13))
                }

                if rule.frequency == .weekly {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("recurrence.weekdays")
                            .font(VeyraFont.scaled(12))
                            .foregroundStyle(.secondary)
                        WeekdayPicker(selection: weekdayBinding)
                    }
                }

                if rule.frequency == .monthly {
                    VStack(alignment: .leading, spacing: 8) {
                        Picker("recurrence.monthly.mode", selection: monthlyModeBinding) {
                            Text("recurrence.monthly.mode.monthDay").tag(MonthlyMode.monthDay)
                            Text("recurrence.monthly.mode.weekday").tag(MonthlyMode.weekday)
                        }
                        .pickerStyle(.segmented)

                        Text("recurrence.monthDays")
                            .font(VeyraFont.scaled(12))
                            .foregroundStyle(.secondary)
                        MonthDayPicker(selection: monthDayBinding)
                            .disabled(monthlyMode == .weekday)
                            .opacity(monthlyMode == .weekday ? 0.45 : 1)

                        MonthlyWeekdayPicker(
                            ordinal: monthlyOrdinalBinding,
                            weekday: monthlyWeekdayBinding
                        )
                        .disabled(monthlyMode == .monthDay)
                        .opacity(monthlyMode == .monthDay ? 0.45 : 1)
                    }
                }

                Divider().opacity(0.5)

                endSection(rule)

                Divider().opacity(0.5)

                VStack(alignment: .leading, spacing: 6) {
                    Picker("recurrence.repeatFrom", selection: repeatFromBinding) {
                        ForEach(RepeatFrom.allCases, id: \.rawValue) { value in
                            Text(value.localizedTitle).tag(value)
                        }
                    }

                    Text(rule.repeatFrom.localizedExplanation)
                        .font(VeyraFont.scaled(11))
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func intervalLabel(_ rule: RecurrenceRule) -> String {
        if rule.interval == 1 {
            switch rule.frequency {
            case .daily: String(localized: "recurrence.every.day")
            case .weekly: String(localized: "recurrence.every.week")
            case .monthly: String(localized: "recurrence.every.month")
            case .yearly: String(localized: "recurrence.every.year")
            }
        } else {
            String(
                format: String(localized: "recurrence.every.format"),
                rule.interval,
                rule.frequency.localizedUnit
            )
        }
    }

    private var frequencyBinding: Binding<RecurrenceFrequency?> {
        Binding(
            get: { task.recurrenceRule?.frequency },
            set: { frequency in
                if let frequency {
                    var updated = task.recurrenceRule ?? RecurrenceRule(frequency: frequency)
                    updated.frequency = frequency
                    model.setRecurrence(updated, for: task)
                } else {
                    model.setRecurrence(nil, for: task)
                }
            }
        )
    }

    private func intervalBinding(_ rule: RecurrenceRule) -> Binding<Int> {
        Binding(
            get: { rule.interval },
            set: { value in
                var updated = rule
                updated.interval = value
                model.setRecurrence(updated, for: task)
            }
        )
    }

    private var weekdayBinding: Binding<Set<Int>> {
        Binding(
            get: { task.recurrenceRule?.weekdays ?? [] },
            set: { value in
                guard var updated = task.recurrenceRule else { return }
                updated.weekdays = value
                model.setRecurrence(updated, for: task)
            }
        )
    }

    private var monthDayBinding: Binding<Set<Int>> {
        Binding(
            get: { task.recurrenceRule?.monthDays ?? [] },
            set: { value in
                guard var updated = task.recurrenceRule else { return }
                updated.monthDays = value
                if !value.isEmpty {
                    // The two monthly modes are mutually exclusive.
                    updated.monthlyWeekday = nil
                    updated.monthlyWeekdayOrdinal = nil
                }
                model.setRecurrence(updated, for: task)
            }
        )
    }

    private var monthlyMode: MonthlyMode {
        guard let rule else { return .monthDay }
        return rule.usesMonthlyWeekday ? .weekday : .monthDay
    }

    private var monthlyModeBinding: Binding<MonthlyMode> {
        Binding(
            get: { monthlyMode },
            set: { mode in
                guard var updated = task.recurrenceRule else { return }
                switch mode {
                case .monthDay:
                    updated.monthlyWeekday = nil
                    updated.monthlyWeekdayOrdinal = nil
                    if updated.monthDays.isEmpty {
                        updated.monthDays = [1]
                    }
                case .weekday:
                    updated.monthDays = []
                    if updated.monthlyWeekday == nil {
                        updated.monthlyWeekday = 2
                    }
                    if updated.monthlyWeekdayOrdinal == nil {
                        updated.monthlyWeekdayOrdinal = 1
                    }
                }
                model.setRecurrence(updated, for: task)
            }
        )
    }

    private var monthlyWeekdayBinding: Binding<Int> {
        Binding(
            get: { task.recurrenceRule?.monthlyWeekday ?? 2 },
            set: { value in
                guard var updated = task.recurrenceRule else { return }
                updated.monthDays = []
                updated.monthlyWeekday = value
                if updated.monthlyWeekdayOrdinal == nil {
                    updated.monthlyWeekdayOrdinal = 1
                }
                model.setRecurrence(updated, for: task)
            }
        )
    }

    private var monthlyOrdinalBinding: Binding<Int> {
        Binding(
            get: { task.recurrenceRule?.monthlyWeekdayOrdinal ?? 1 },
            set: { value in
                guard var updated = task.recurrenceRule else { return }
                updated.monthDays = []
                updated.monthlyWeekdayOrdinal = value
                if updated.monthlyWeekday == nil {
                    updated.monthlyWeekday = 2
                }
                model.setRecurrence(updated, for: task)
            }
        )
    }

    private enum EndMode: Int {
        case never = 0
        case after = 1
        case on = 2
    }

    private func endSection(_ rule: RecurrenceRule) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker("recurrence.ends", selection: endModeBinding(rule)) {
                Text("recurrence.ends.never").tag(EndMode.never)
                Text("recurrence.ends.after").tag(EndMode.after)
                Text("recurrence.ends.on").tag(EndMode.on)
            }

            if rule.count != nil {
                Stepper(value: countBinding(rule), in: 1...999) {
                    Text(String(
                        format: String(localized: "recurrence.count.format"),
                        rule.count ?? 1
                    ))
                    .font(VeyraFont.scaled(13))
                }
            }

            if rule.until != nil {
                DatePicker(
                    "recurrence.until",
                    selection: untilBinding(rule),
                    in: Calendar.current.startOfDay(for: task.dueDate ?? .now)...,
                    displayedComponents: [.date]
                )
            }
        }
    }

    private func endModeBinding(_ rule: RecurrenceRule) -> Binding<EndMode> {
        Binding(
            get: {
                if rule.count != nil { return .after }
                if rule.until != nil { return .on }
                return .never
            },
            set: { mode in
                var updated = rule
                switch mode {
                case .never:
                    updated.count = nil
                    updated.until = nil
                case .after:
                    updated.count = max(updated.count ?? 1, 1)
                    updated.until = nil
                case .on:
                    updated.count = nil
                    updated.until = updated.until ?? Calendar.current.startOfDay(for: .now)
                }
                model.setRecurrence(updated, for: task)
            }
        )
    }

    private func countBinding(_ rule: RecurrenceRule) -> Binding<Int> {
        Binding(
            get: { rule.count ?? 1 },
            set: { value in
                var updated = rule
                updated.count = value
                model.setRecurrence(updated, for: task)
            }
        )
    }

    private func untilBinding(_ rule: RecurrenceRule) -> Binding<Date> {
        Binding(
            get: { rule.until ?? .now },
            set: { value in
                var updated = rule
                updated.until = value
                model.setRecurrence(updated, for: task)
            }
        )
    }

    private var repeatFromBinding: Binding<RepeatFrom> {
        Binding(
            get: { task.recurrenceRule?.repeatFrom ?? .originalDate },
            set: { value in
                guard var updated = task.recurrenceRule else { return }
                updated.repeatFrom = value
                model.setRecurrence(updated, for: task)
            }
        )
    }
}

// MARK: - Localized recurrence titles

extension RecurrenceFrequency {
    var localizedTitle: String {
        switch self {
        case .daily: String(localized: "recurrence.daily")
        case .weekly: String(localized: "recurrence.weekly")
        case .monthly: String(localized: "recurrence.monthly")
        case .yearly: String(localized: "recurrence.yearly")
        }
    }

    var localizedUnit: String {
        switch self {
        case .daily: String(localized: "recurrence.unit.days")
        case .weekly: String(localized: "recurrence.unit.weeks")
        case .monthly: String(localized: "recurrence.unit.months")
        case .yearly: String(localized: "recurrence.unit.years")
        }
    }
}

extension RepeatFrom {
    var localizedTitle: String {
        switch self {
        case .originalDate: String(localized: "recurrence.repeatFrom.original")
        case .completionDate: String(localized: "recurrence.repeatFrom.completion")
        case .calendarDefault: String(localized: "recurrence.repeatFrom.calendar")
        }
    }

    var localizedExplanation: String {
        switch self {
        case .originalDate: String(localized: "recurrence.repeatFrom.original.detail")
        case .completionDate: String(localized: "recurrence.repeatFrom.completion.detail")
        case .calendarDefault: String(localized: "recurrence.repeatFrom.calendar.detail")
        }
    }
}
