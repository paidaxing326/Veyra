import SwiftUI

/// The icon rail on the far left (UI/UX gate M1.3-B §2.1).
///
/// TickTick puts the *modules* (tasks / calendar / search / settings) in a narrow
/// icon column and keeps the list tree in the sidebar next to it. Veyra mirrors that
/// split: this view is the module switcher, `SidebarView` is the navigation tree.
struct SidebarRailView: View {
    @EnvironmentObject private var model: AppModel
    @Binding var showingTrash: Bool

    var body: some View {
        VStack(spacing: 6) {
            Spacer(minLength: 10)

            railButton(
                isSelected: !model.showingCalendar && !showingTrash,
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

    // MARK: - Actions

    private func showTasks() {
        showingTrash = false
        model.showingCalendar = false
        // Summary / Archived Lists are not task lists; fall back to the widest scope.
        if case .summary = model.selection { model.selection = .all }
        if case .archivedProjects = model.selection { model.selection = .all }
    }

    private func showCalendar() {
        showingTrash = false
        model.showingCalendar = true
    }

    private func focusSearch() {
        showingTrash = false
        model.showingCalendar = false
        if case .summary = model.selection { model.selection = .all }
        if case .archivedProjects = model.selection { model.selection = .all }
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
