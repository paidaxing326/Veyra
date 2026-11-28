import SwiftUI

/// The rail item under the pointer, reported up to `ContentView` so the tooltip can
/// be drawn in a layer above both the rail and the sidebar.
struct RailHover: Equatable {
    let id: String
    let frame: CGRect
}

struct RailHoverKey: PreferenceKey {
    static let defaultValue: RailHover? = nil

    static func reduce(value: inout RailHover?, nextValue: () -> RailHover?) {
        value = value ?? nextValue()
    }
}

/// The icon rail on the far left (UI/UX gate M1.3-B §2.1, M1.3-C §1).
///
/// TickTick puts the *modules* in a narrow icon column and keeps the list tree in the
/// sidebar next to it. Veyra mirrors that split: this view is the module switcher,
/// `SidebarView` is the navigation tree. Module order follows TickTick: tasks,
/// calendar, matrix, habits, focus, countdown, summary, then search; trash and
/// settings stay at the bottom. Notes live in the sidebar tree, not here.
struct SidebarRailView: View {
    @EnvironmentObject private var model: AppModel
    @Binding var showingTrash: Bool

    /// The rail item currently under the pointer. Used for the darker hover color and
    /// the small module-name tooltip, matching TickTick's rail behavior.
    @State private var hoveredItemID: String?

    /// The modules that get an icon in the rail, in visual order.
    ///
    /// Notes and Templates are deliberately absent (UI/UX gate M1.4 §2.1): notes are a
    /// list type reached from the sidebar tree, and templates are a task-level action
    /// ("Save as template" / "Add from template"), not a module of their own.
    static let railModules: [SidebarSelection] = [.matrix, .habit, .focus, .countdown, .summary]

    /// The rail is a fixed 58pt column; the collapsed sidebar column shrinks to it.
    nonisolated static let width: CGFloat = 58

    var body: some View {
        VStack(spacing: 6) {
            railButton(
                id: "tasks",
                isSelected: isTaskSurface,
                systemImage: "checklist",
                label: "rail.tasks",
                action: showTasks
            )

            railButton(
                id: "calendar",
                isSelected: model.showingCalendar,
                systemImage: "calendar",
                label: "rail.calendar",
                action: showCalendar
            )

            railButton(
                id: "matrix",
                isSelected: !model.showingCalendar && !showingTrash && model.selection == .matrix,
                systemImage: "square.grid.2x2",
                label: "rail.matrix",
                action: { showModule(.matrix) }
            )

            railButton(
                id: "habit",
                isSelected: !model.showingCalendar && !showingTrash && model.selection == .habit,
                systemImage: "circle.dotted",
                label: "rail.habit",
                action: { showModule(.habit) }
            )

            railButton(
                id: "focus",
                isSelected: !model.showingCalendar && !showingTrash && model.selection == .focus,
                systemImage: "timer",
                label: "rail.focus",
                action: { showModule(.focus) }
            )

            railButton(
                id: "countdown",
                isSelected: !model.showingCalendar && !showingTrash && model.selection == .countdown,
                systemImage: "hourglass",
                label: "rail.countdown",
                action: { showModule(.countdown) }
            )

            railButton(
                id: "summary",
                isSelected: !model.showingCalendar && !showingTrash && model.selection == .summary,
                systemImage: "chart.bar.doc.horizontal",
                label: "rail.summary",
                action: { showModule(.summary) }
            )

            railButton(
                id: "search",
                isSelected: false,
                systemImage: "magnifyingglass",
                label: "rail.search",
                action: focusSearch
            )

            Spacer(minLength: 0)

            railButton(
                id: "trash",
                isSelected: showingTrash,
                systemImage: "trash",
                label: "rail.trash",
                action: { showingTrash = true }
            )

            SettingsLink {
                railLabel(
                    id: "settings",
                    systemImage: "gearshape",
                    label: "rail.settings",
                    isSelected: false,
                    isHovered: hoveredItemID == "settings"
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("rail.settings"))
            .onHover { hovering in
                if hovering { hoveredItemID = "settings" }
                else if hoveredItemID == "settings" { hoveredItemID = nil }
            }

        }
        .padding(.vertical, 10)
        .frame(width: Self.width)
        .frame(maxHeight: .infinity)
        .background(.ultraThinMaterial)
    }

    // MARK: - Selection helpers

    /// The Tasks rail icon owns every list surface (smart lists, lists, tags, filters)
    /// but none of the standalone modules.
    private var isTaskSurface: Bool {
        if model.showingCalendar || showingTrash { return false }
        switch model.selection {
        case .matrix, .summary, .habit, .focus, .countdown, .templates, .archivedProjects:
            return false
        default:
            // `.notes` is a sidebar row inside the task surface (TickTick keeps notes
            // in the list tree), so the Tasks icon stays lit while it is selected.
            return true
        }
    }

    private func isModule(_ selection: SidebarSelection) -> Bool {
        switch selection {
        case .matrix, .summary, .habit, .focus, .countdown, .notes, .templates: true
        default: false
        }
    }

    /// Archived Lists is a task-adjacent screen but not a list the Tasks rail owns.
    private func resetsToAll(_ selection: SidebarSelection) -> Bool {
        if case .archivedProjects = selection { return true }
        return isModule(selection)
    }

    // MARK: - Actions

    private func showTasks() {
        showingTrash = false
        model.showingCalendar = false
        if resetsToAll(model.selection) { model.selection = .all }
    }

    private func showCalendar() {
        showingTrash = false
        model.showingCalendar = true
    }

    private func showModule(_ selection: SidebarSelection) {
        showingTrash = false
        model.showingCalendar = false
        model.selection = selection
    }

    private func focusSearch() {
        showingTrash = false
        model.showingCalendar = false
        if resetsToAll(model.selection) { model.selection = .all }
        model.searchFocusRequest += 1
    }

    // MARK: - Building blocks

    private func railButton(
        id: String,
        isSelected: Bool,
        systemImage: String,
        label: LocalizedStringKey,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            railLabel(
                id: id,
                systemImage: systemImage,
                label: label,
                isSelected: isSelected,
                isHovered: hoveredItemID == id
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label))
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .onHover { hovering in
            if hovering {
                hoveredItemID = id
            } else if hoveredItemID == id {
                hoveredItemID = nil
            }
        }
    }

    private func railLabel(
        id: String,
        systemImage: String,
        label: LocalizedStringKey,
        isSelected: Bool,
        isHovered: Bool = false
    ) -> some View {
        Image(systemName: systemImage)
            .font(.system(size: 15, weight: .medium))
            .foregroundStyle(
                isSelected
                    ? VeyraTheme.accent
                    : (isHovered ? VeyraTheme.accentStrong : Color.secondary)
            )
            .frame(width: 34, height: 34)
            .background(
                RoundedRectangle(cornerRadius: VeyraRadius.small, style: .continuous)
                    .fill(
                        isSelected
                            ? VeyraTheme.accentSoft
                            : (isHovered ? VeyraTheme.accentSoft.opacity(0.55) : Color.clear)
                    )
            )
            .background(
                GeometryReader { proxy in
                    Color.clear.preference(
                        key: RailHoverKey.self,
                        value: isHovered
                            ? RailHover(id: id, frame: proxy.frame(in: .named("content")))
                            : nil
                    )
                }
            )
            .contentShape(Rectangle())
            .animation(.easeOut(duration: 0.12), value: isHovered)
            .accessibilityHint(Text(label))
    }
}
