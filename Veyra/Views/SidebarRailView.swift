import SwiftUI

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

    /// The modules that get an icon in the rail, in visual order.
    ///
    /// Notes and Templates are deliberately absent (UI/UX gate M1.4 §2.1): notes are a
    /// list type reached from the sidebar tree, and templates are a task-level action
    /// ("Save as template" / "Add from template"), not a module of their own.
    static let railModules: [SidebarSelection] = [.matrix, .habit, .focus, .countdown, .summary]

    var body: some View {
        VStack(spacing: 6) {
            Spacer(minLength: 10)

            railButton(
                isSelected: isTaskSurface,
                systemImage: "checklist",
                label: "rail.tasks",
                action: showTasks
            )

            railButton(
                isSelected: model.showingCalendar,
                systemImage: "calendar",
                label: "rail.calendar",
                action: showCalendar
            )

            railButton(
                isSelected: !model.showingCalendar && !showingTrash && model.selection == .matrix,
                systemImage: "square.grid.2x2",
                label: "rail.matrix",
                action: { showModule(.matrix) }
            )

            railButton(
                isSelected: !model.showingCalendar && !showingTrash && model.selection == .habit,
                systemImage: "circle.dotted",
                label: "rail.habit",
                action: { showModule(.habit) }
            )

            railButton(
                isSelected: !model.showingCalendar && !showingTrash && model.selection == .focus,
                systemImage: "timer",
                label: "rail.focus",
                action: { showModule(.focus) }
            )

            railButton(
                isSelected: !model.showingCalendar && !showingTrash && model.selection == .countdown,
                systemImage: "hourglass",
                label: "rail.countdown",
                action: { showModule(.countdown) }
            )

            railButton(
                isSelected: !model.showingCalendar && !showingTrash && model.selection == .summary,
                systemImage: "chart.bar.doc.horizontal",
                label: "rail.summary",
                action: { showModule(.summary) }
            )

            railButton(
                isSelected: false,
                systemImage: "magnifyingglass",
                label: "rail.search",
                action: focusSearch
            )

            Spacer(minLength: 0)

            railButton(
                isSelected: showingTrash,
                systemImage: "trash",
                label: "rail.trash",
                action: { showingTrash = true }
            )

            SettingsLink {
                railLabel(systemImage: "gearshape", label: "rail.settings", isSelected: false)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("rail.settings"))

            Spacer(minLength: 10)
        }
        .frame(width: 58)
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
        isSelected: Bool,
        systemImage: String,
        label: LocalizedStringKey,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            railLabel(systemImage: systemImage, label: label, isSelected: isSelected)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label))
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    private func railLabel(
        systemImage: String,
        label: LocalizedStringKey,
        isSelected: Bool
    ) -> some View {
        Image(systemName: systemImage)
            .font(.system(size: 15, weight: .medium))
            .foregroundStyle(isSelected ? VeyraTheme.accent : Color.secondary)
            .frame(width: 34, height: 34)
            .background(
                RoundedRectangle(cornerRadius: VeyraRadius.small, style: .continuous)
                    .fill(isSelected ? VeyraTheme.accentSoft : Color.clear)
            )
            .contentShape(Rectangle())
            .help(Text(label))
    }
}
