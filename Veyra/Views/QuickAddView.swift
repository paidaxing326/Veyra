import SwiftUI

struct QuickAddView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var notes = ""
    @State private var hasDueDate = false
    @State private var dueDate = Date.now
    @State private var priority = 0
    @State private var projectID: UUID?

    var body: some View {
        NavigationStack {
            Form {
                TextField("Task title", text: $title)
                    .font(.title3)

                TextEditor(text: $notes)
                    .frame(minHeight: 60)

                Toggle("Due date", isOn: $hasDueDate)

                if hasDueDate {
                    DatePicker("Due", selection: $dueDate, displayedComponents: [.date, .hourAndMinute])
                }

                Picker("Priority", selection: $priority) {
                    Text("None").tag(0)
                    Text("Low").tag(1)
                    Text("Medium").tag(2)
                    Text("High").tag(3)
                }

                Picker("Project", selection: $projectID) {
                    Text("Inbox").tag(UUID?.none)
                    ForEach(model.projects, id: \.id) { project in
                        Text(project.name).tag(UUID?.some(project.id))
                    }
                }
            }
            .formStyle(.grouped)
            .padding()
            .frame(width: 480, height: 380)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Add Task") {
                        addTask()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private func addTask() {
        model.addTask(
            title: title,
            notes: notes,
            dueDate: hasDueDate ? dueDate : nil,
            priority: priority,
            projectID: projectID
        )
        dismiss()
    }
}
