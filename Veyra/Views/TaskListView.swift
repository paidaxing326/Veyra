import SwiftUI

struct TaskListView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        List(selection: $model.selectedTaskID) {
            ForEach(model.filteredTasks, id: \.id) { task in
                TaskRowView(task: task)
                    .tag(task.id)
            }
        }
        .listStyle(.inset)
        .searchable(
            text: $model.searchText,
            placement: .toolbar,
            prompt: "Search tasks"
        )
        .navigationTitle(model.currentFilter.title)
        .overlay {
            if model.filteredTasks.isEmpty {
                ContentUnavailableView(
                    "No Tasks",
                    systemImage: "checklist",
                    description: Text("Create a task to get started.")
                )
            }
        }
    }
}

struct TaskRowView: View {
    @EnvironmentObject private var model: AppModel
    let task: TaskItem

    private var priorityColor: Color {
        switch task.priority {
        case 3: .red
        case 2: .orange
        case 1: .blue
        default: .secondary
        }
    }

    var body: some View {
        HStack(spacing: 10) {
            Button {
                model.toggleCompletion(task)
            } label: {
                Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(task.isCompleted ? .green : .secondary)
            }
            .buttonStyle(.plain)
            .help(task.isCompleted ? "Mark as incomplete" : "Mark as complete")

            VStack(alignment: .leading, spacing: 3) {
                Text(task.title)
                    .font(.body)
                    .strikethrough(task.isCompleted)
                    .foregroundStyle(task.isCompleted ? .secondary : .primary)
                    .lineLimit(2)

                HStack(spacing: 7) {
                    if task.isPinned {
                        Image(systemName: "pin.fill")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }

                    if let dueDate = task.dueDate {
                        HStack(spacing: 3) {
                            Image(systemName: "clock")
                            Text(dueDate, style: .date)
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }

                    if task.priority > 0 {
                        Circle()
                            .fill(priorityColor)
                            .frame(width: 6, height: 6)
                    }

                    ForEach(task.tags, id: \.self) { tag in
                        Text("#\(tag)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            model.selectedTaskID = task.id
        }
    }
}
