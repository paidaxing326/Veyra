import SwiftUI

/// The list-level command menu: the `...` overflow TickTick puts at the end of the
/// toolbar. Every entry carries a text label — the audit's biggest complaint was an
/// icon-only toolbar with no discoverable commands (UIUX audit, TB-B1…B5).
struct ListCommandMenu: View {
    @EnvironmentObject private var model: AppModel

    @Binding var listMode: TaskListMode
    var projectID: UUID?
    var canUseBoard: Bool

    var onAddSection: () -> Void
    var onShareList: () -> Void
    var onShowActivity: () -> Void
    var onPrint: () -> Void

    @AppStorage("veyra.list.compact") private var compact = false

    var body: some View {
        Menu {
            Section("list.menu.view") {
                Picker("list.menu.view", selection: $listMode) {
                    Label("viewMode.list", systemImage: "list.bullet").tag(TaskListMode.list)
                    Label("viewMode.board", systemImage: "rectangle.split.3x1")
                        .tag(TaskListMode.board)
                    Label("viewMode.timeline", systemImage: "chart.bar.doc.horizontal")
                        .tag(TaskListMode.timeline)
                }
                // TickTick renders 视图 as three side-by-side icons with the active
                // one tinted, not as a vertical list with a checkmark.
                .pickerStyle(.segmented)
                .disabled(!canUseBoard)
            }

            Toggle("list.menu.hideCompleted", isOn: Binding(
                get: { !model.showCompleted },
                set: { model.showCompleted = !$0 }
            ))
            Toggle("list.menu.hideDetails", isOn: $compact)

            Menu("list.menu.displaySettings") {
                DisplayFieldToggle(field: .date)
                DisplayFieldToggle(field: .project)
                DisplayFieldToggle(field: .tags)
                DisplayFieldToggle(field: .priority)
                DisplayFieldToggle(field: .noteIcon)
            }

            Divider()

            Button(action: onAddSection) {
                Label("list.menu.addSection", systemImage: "plus.rectangle.on.rectangle")
            }
            .disabled(projectID == nil)

            Button(action: onShareList) {
                Label("list.menu.shareList", systemImage: "person.crop.circle.badge.plus")
            }

            Button(action: onShowActivity) {
                Label("list.menu.activity", systemImage: "clock.arrow.circlepath")
            }

            Divider()

            Button(action: onPrint) {
                Label("print.list.action", systemImage: "printer")
            }
        } label: {
            // Icon only, matching the bare `…` in TickTick's list header.
            Image(systemName: "ellipsis")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 26, height: 24)
                .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("list.menu.more")
        .accessibilityLabel(Text("list.menu.more"))
    }
}

/// One field switch inside "显示设置". Backed by `@AppStorage` so the row updates
/// immediately, no reload required.
struct DisplayFieldToggle: View {
    let field: ListDisplayField

    var body: some View {
        Toggle(isOn: Binding(
            get: { ListDisplaySettings.isEnabled(field) },
            set: { ListDisplaySettings.setEnabled($0, for: field) }
        )) {
            Label(LocalizedStringKey(field.titleKey), systemImage: field.systemImage)
        }
    }
}

enum ListDisplayField: String, CaseIterable, Sendable {
    case date
    case project
    case tags
    case priority
    case noteIcon

    var titleKey: String { "list.display.\(rawValue)" }

    var systemImage: String {
        switch self {
        case .date: "calendar"
        case .project: "folder"
        case .tags: "tag"
        case .priority: "flag"
        case .noteIcon: "note.text"
        }
    }
}

enum ListDisplaySettings {
    static let prefix = "veyra.list.display."

    static func isEnabled(_ field: ListDisplayField) -> Bool {
        UserDefaults.standard.object(forKey: prefix + field.rawValue) as? Bool ?? true
    }

    static func setEnabled(_ enabled: Bool, for field: ListDisplayField) {
        UserDefaults.standard.set(enabled, forKey: prefix + field.rawValue)
    }

    static var compactKey: String { "veyra.list.compact" }
    static var groupingKey: String { "veyra.list.grouping" }
}
