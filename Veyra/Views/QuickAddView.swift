import SwiftUI

struct QuickAddView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    /// Prefilled by a `veyra://add` link (REQ-IMP-001).
    ///
    /// The window shell presents this view with no arguments, so a link's draft also
    /// travels through `QuickAddPrefill.pending`; `prefill` exists for callers that do
    /// have the draft in hand.
    var prefill: QuickAddDraft?

    @State private var title = ""
    @State private var notes = ""
    @State private var hasDueDate = false
    @State private var customDueDate = false
    @State private var dueDate = Date.now
    @State private var isAllDay = false
    @State private var priority = 0
    @State private var projectID: UUID?
    @State private var tags: [String] = []
    /// Non-fatal problems from a `veyra://add` link, e.g. a list that doesn't exist.
    @State private var prefillWarnings: [String] = []
    @FocusState private var titleFocused: Bool

    init(prefill: QuickAddDraft? = nil) {
        self.prefill = prefill
        // REQ-SET-005: the default list preference seeds the Quick Add project chip.
        // A `veyra://add` draft overrides it when the link names a list.
        _projectID = State(initialValue: prefill?.projectID ?? SettingsStore.defaultListProjectID)
    }

    private var canAdd: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text("quickadd.title")
                    .font(.system(size: 20, weight: .semibold))
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("action.cancel"))
            }

            VStack(alignment: .leading, spacing: 10) {
                TextField("quickadd.placeholder", text: $title, axis: .vertical)
                    .font(.system(size: 26, weight: .semibold))
                    .lineLimit(1...3)
                    .textFieldStyle(.plain)
                    .focused($titleFocused)
                    .onSubmit(addTask)
                    .accessibilityLabel(Text("quickadd.placeholder"))

                ZStack(alignment: .topLeading) {
                    TextEditor(text: $notes)
                        .font(.system(size: 13))
                        .frame(minHeight: 64, maxHeight: 90)
                        .scrollContentBackground(.hidden)
                        .padding(8)
                        .background(
                            RoundedRectangle(cornerRadius: VeyraRadius.control, style: .continuous)
                                .fill(Color.primary.opacity(0.045))
                        )

                    if notes.isEmpty {
                        Text("quickadd.notes.placeholder")
                            .font(.system(size: 13))
                            .foregroundStyle(.tertiary)
                            .padding(.top, 16)
                            .padding(.leading, 13)
                            .allowsHitTesting(false)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                if !prefillWarnings.isEmpty {
                    ForEach(prefillWarnings, id: \.self) { warning in
                        Text(warning)
                            .font(.system(size: 11))
                            .foregroundStyle(.orange)
                    }
                }

                HStack(spacing: 6) {
                    dueChip
                    priorityChip
                    projectChip
                    allDayChip
                }

                if hasDueDate {
                    if customDueDate {
                        DatePicker(
                            "quickadd.due.pick",
                            selection: $dueDate,
                            displayedComponents: isAllDay ? [.date] : [.date, .hourAndMinute]
                        )
                        .datePickerStyle(.compact)
                        .labelsHidden()
                    }
                }
            }

            Spacer(minLength: 0)

            HStack(spacing: 8) {
                Text("quickadd.hint")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)

                Spacer()

                Button("action.cancel") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Button("action.addTask", action: addTask)
                    .buttonStyle(.borderedProminent)
                    .tint(VeyraTheme.accent)
                    .keyboardShortcut(.return, modifiers: .command)
                    .disabled(!canAdd)
            }
        }
        .padding(24)
        .frame(width: 480, height: 420)
        .background(.regularMaterial)
        .onAppear {
            applyPendingPrefill()
            titleFocused = true
        }
    }

    /// Applies a `veyra://add` draft: the title, notes, due date, priority and tags the
    /// link carried, plus the list it named.
    private func applyPendingPrefill() {
        // Always drain the mailbox, otherwise a link that arrived while the sheet was
        // already open would prefill the *next* Quick Add.
        let pending = QuickAddPrefill.consume()
        guard let draft = prefill ?? pending else { return }

        title = draft.title
        notes = draft.notes
        priority = draft.priority
        tags = draft.tags
        prefillWarnings = draft.warnings

        if let due = draft.dueDate {
            dueDate = due
            hasDueDate = true
            customDueDate = false
        }
        isAllDay = draft.isAllDay

        if let name = draft.listName {
            projectID = model.projects.first {
                $0.name.caseInsensitiveCompare(name) == .orderedSame
            }?.id
        }
    }

    // MARK: - Chips

    private var dueLabel: String {
        guard hasDueDate else { return String(localized: "quickadd.due") }
        if Calendar.current.isDateInToday(dueDate) { return String(localized: "task.due.today") }
        if Calendar.current.isDateInTomorrow(dueDate) { return String(localized: "task.due.tomorrow") }
        if isAllDay { return dueDate.formatted(.dateTime.month(.abbreviated).day()) }
        return dueDate.formatted(.dateTime.month(.abbreviated).day().hour().minute())
    }

    private var dueChip: some View {
        Menu {
            Button("quickadd.due.none") {
                hasDueDate = false
                customDueDate = false
            }
            Button("quickadd.due.today") {
                dueDate = dateAt(9)
                hasDueDate = true
                customDueDate = false
            }
            Button("quickadd.due.tomorrow") {
                dueDate = dateAt(9, addingDays: 1)
                hasDueDate = true
                customDueDate = false
            }
            Divider()
            Button("quickadd.due.pick") {
                hasDueDate = true
                customDueDate = true
            }
        } label: {
            chipLabel(
                title: dueLabel,
                systemImage: "calendar",
                isActive: hasDueDate
            )
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .accessibilityLabel(Text("quickadd.due"))
    }

    private var priorityChip: some View {
        Menu {
            ForEach([0, 1, 2, 3], id: \.self) { value in
                Button(VeyraTheme.priorityTitle(value)) {
                    priority = value
                }
            }
        } label: {
            chipLabel(
                title: VeyraTheme.priorityTitle(priority),
                systemImage: "flag",
                isActive: priority > 0
            )
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .accessibilityLabel(Text("quickadd.priority"))
    }

    private var projectChip: some View {
        Menu {
            Button("detail.project.inbox") { projectID = nil }
            ForEach(model.projects, id: \.id) { project in
                Button(project.name) { projectID = project.id }
            }
        } label: {
            let name = model.projects.first(where: { $0.id == projectID })?.name
                ?? String(localized: "detail.project.inbox")
            chipLabel(title: name, systemImage: "folder", isActive: projectID != nil)
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .accessibilityLabel(Text("quickadd.project"))
    }

    private var allDayChip: some View {
        Button {
            isAllDay.toggle()
        } label: {
            chipLabel(
                title: String(localized: "quickadd.allDay"),
                systemImage: "sun.max",
                isActive: isAllDay
            )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isAllDay ? [.isSelected] : [])
    }

    private func chipLabel(title: String, systemImage: String, isActive: Bool) -> some View {
        HStack(spacing: 5) {
            Image(systemName: systemImage)
                .font(.system(size: 10, weight: .semibold))
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            Capsule().fill(
                isActive ? VeyraTheme.accent : VeyraTheme.accentSoft.opacity(0.5)
            )
        )
        .foregroundStyle(isActive ? .white : .secondary)
    }

    // MARK: - Actions

    private func addTask() {
        guard canAdd else { return }
        let resolvedProjectID = projectID.flatMap { id in
            model.projects.first(where: { $0.id == id })?.id
        }
        model.addTask(
            title: title,
            notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
            dueDate: hasDueDate ? dueDate : nil,
            isAllDay: isAllDay,
            priority: priority,
            projectID: resolvedProjectID,
            tags: tags,
            reminderOffsets: hasDueDate
                ? SettingsStore.defaultReminderOffsets(isAllDay: isAllDay)
                : []
        )
        // `addTask` selects the new task, so a link that opened Quick Add lands on the
        // task it created ("创建后可跳转").
        dismiss()
    }

    private func dateAt(_ hour: Int, addingDays: Int = 0) -> Date {
        let calendar = Calendar.current
        var components = calendar.dateComponents([.year, .month, .day], from: .now)
        components.hour = hour
        components.minute = 0
        let base = calendar.date(from: components) ?? .now
        return calendar.date(byAdding: .day, value: addingDays, to: base) ?? base
    }
}
