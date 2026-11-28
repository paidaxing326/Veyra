import SwiftUI

struct TaskDetailView: View {
    @EnvironmentObject private var model: AppModel
    @Bindable var task: TaskItem
    @State private var newSubtask = ""
    @State private var tagsText: String

    init(task: TaskItem) {
        self._task = Bindable(task)
        _tagsText = State(initialValue: task.tags.joined(separator: ", "))
    }

    var body: some View {
        Form {
            Section {
                TextField("Title", text: $task.title)
                    .font(.title2.bold())
                    .onSubmit { model.touch(task) }

                TextEditor(text: $task.notes)
                    .frame(minHeight: 80)
                    .onChange(of: task.notes) { _, _ in
                        model.saveOnly()
                    }
            }

            Section("Schedule") {
                Toggle("All-day", isOn: $task.isAllDay)
                    .onChange(of: task.isAllDay) { _, _ in
                        model.touch(task)
                    }

                Toggle("Due date", isOn: Binding(
                    get: { task.dueDate != nil },
                    set: { task.dueDate = $0 ? .now : nil; model.touch(task) }
                ))

                if let dueDate = task.dueDate {
                    DatePicker(
                        "Due",
                        selection: Binding(
                            get: { dueDate },
                            set: { task.dueDate = $0; model.touch(task) }
                        ),
                        displayedComponents: task.isAllDay ? [.date] : [.date, .hourAndMinute]
                    )
                }

                Toggle("Start date", isOn: Binding(
                    get: { task.startDate != nil },
                    set: { task.startDate = $0 ? .now : nil; model.touch(task) }
                ))

                if let startDate = task.startDate {
                    DatePicker(
                        "Start",
                        selection: Binding(
                            get: { startDate },
                            set: { task.startDate = $0; model.touch(task) }
                        ),
                        displayedComponents: task.isAllDay ? [.date] : [.date, .hourAndMinute]
                    )
                }
            }

            Section("Details") {
                Picker("Priority", selection: $task.priority) {
                    Text("None").tag(0)
                    Text("Low").tag(1)
                    Text("Medium").tag(2)
                    Text("High").tag(3)
                }
                .onChange(of: task.priority) { _, _ in
                    model.touch(task)
                }

                Picker("Project", selection: $task.projectID) {
                    Text("Inbox").tag(UUID?.none)
                    ForEach(model.projects, id: \.id) { project in
                        Text(project.name).tag(UUID?.some(project.id))
                    }
                }
                .onChange(of: task.projectID) { _, _ in
                    model.touch(task)
                }

                TextField("Tags (comma separated)", text: $tagsText)
                    .onSubmit {
                        task.tags = tagsText
                            .split(separator: ",")
                            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                            .filter { !$0.isEmpty }
                        model.touch(task)
                    }

                Toggle("Pinned", isOn: $task.isPinned)
                    .onChange(of: task.isPinned) { _, _ in
                        model.touch(task)
                    }
            }

            Section("Repeat") {
                RecurrenceEditor(task: task)
            }

            Section("Subtasks") {
                ForEach(model.checklistItems.filter { $0.taskID == task.id }, id: \.id) { item in
                    HStack(spacing: 8) {
                        Button {
                            model.toggleChecklistItem(item)
                        } label: {
                            Image(systemName: item.isCompleted ? "checkmark.square.fill" : "square")
                        }
                        .buttonStyle(.plain)

                        Text(item.title)
                            .strikethrough(item.isCompleted)
                            .foregroundStyle(item.isCompleted ? .secondary : .primary)
                    }
                }

                HStack {
                    TextField("Add subtask", text: $newSubtask)
                        .onSubmit(addSubtask)
                    Button("Add", action: addSubtask)
                        .disabled(newSubtask.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }

            Section {
                Button("Delete Task", role: .destructive) {
                    model.deleteTask(task)
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle(task.title)
        .onDisappear {
            model.touch(task)
        }
    }

    private func addSubtask() {
        let trimmed = newSubtask.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        model.addChecklistItem(to: task, title: trimmed)
        newSubtask = ""
    }
}

private struct RecurrenceEditor: View {
    @EnvironmentObject private var model: AppModel
    @Bindable var task: TaskItem

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Menu {
                Button("None") {
                    task.recurrenceRule = nil
                    model.touch(task)
                }

                ForEach(RecurrenceFrequency.allCases, id: \.self) { frequency in
                    Button(frequency.title) {
                        task.recurrenceRule = RecurrenceRule(frequency: frequency)
                        model.touch(task)
                    }
                }
            } label: {
                LabeledContent("Repeat", value: task.recurrenceRule?.frequency.title ?? "None")
            }

            if let rule = task.recurrenceRule {
                Stepper(
                    "Every \(rule.interval) \(rule.frequency.unitTitle)",
                    value: Binding(
                        get: { rule.interval },
                        set: {
                            var updated = rule
                            updated.interval = $0
                            task.recurrenceRule = updated
                            model.touch(task)
                        }
                    ),
                    in: 1...365
                )

                Picker("Repeat from", selection: Binding(
                    get: { rule.repeatFrom },
                    set: {
                        var updated = rule
                        updated.repeatFrom = $0
                        task.recurrenceRule = updated
                        model.touch(task)
                    }
                )) {
                    ForEach(RepeatFrom.allCases, id: \.rawValue) { repeatFrom in
                        Text(repeatFrom.title).tag(repeatFrom)
                    }
                }
            }
        }
    }
}

extension RecurrenceFrequency {
    var title: String {
        switch self {
        case .daily: "Daily"
        case .weekly: "Weekly"
        case .monthly: "Monthly"
        case .yearly: "Yearly"
        }
    }

    var unitTitle: String {
        switch self {
        case .daily: "day(s)"
        case .weekly: "week(s)"
        case .monthly: "month(s)"
        case .yearly: "year(s)"
        }
    }
}

extension RepeatFrom {
    var title: String {
        switch self {
        case .originalDate: "Original date"
        case .completionDate: "Completion date"
        case .calendarDefault: "Calendar default"
        }
    }
}
