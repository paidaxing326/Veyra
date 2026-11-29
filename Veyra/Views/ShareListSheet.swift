import SwiftUI
import AppKit

/// "共享" from the list `...` menu: shares the **list**, not the selected task.
/// TickTick's share entry is list-scoped; the per-task share lives in the row menu.
struct ShareListSheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    var projectID: UUID?

    private var listName: String {
        if let projectID, let project = model.projects.first(where: { $0.id == projectID }) {
            return project.name
        }
        switch model.selection {
        case .inbox: return String(localized: "sidebar.inbox")
        case .today: return String(localized: "sidebar.today")
        case .upcoming: return String(localized: "sidebar.upcoming")
        case .all: return String(localized: "sidebar.all")
        default: return String(localized: "app.name")
        }
    }

    private var tasks: [TaskItem] {
        if let projectID {
            return model.filteredTasks.filter { $0.projectID == projectID }
        }
        return model.filteredTasks
    }

    private var text: String {
        var lines = ["# \(listName)", ""]
        for task in tasks where !task.isCompleted {
            lines.append("- [ ] \(task.title)")
        }
        return lines.joined(separator: "\n")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("list.menu.shareList")
                .font(.system(size: 15, weight: .semibold))

            Text(text)
                .font(.system(size: 11, design: .monospaced))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(8)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(VeyraTheme.cardBackground)
                )

            HStack {
                Spacer()
                Button("action.cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button {
                    let picker = NSSharingServicePicker(items: [text])
                    if let view = NSApp.keyWindow?.contentView {
                        picker.show(relativeTo: .zero, of: view, preferredEdge: .minY)
                    }
                } label: {
                    Label("list.menu.shareList", systemImage: "square.and.arrow.up")
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(16)
        .frame(width: 460, height: 380)
        .background(VeyraTheme.windowBackground)
    }
}
