import SwiftUI

/// "Archived Lists" (UI/UX gate M1.3-B §2.1).
///
/// An archived list keeps its tasks; it is only hidden from the main navigation.
/// This screen is the way back: every row offers a one-click unarchive.
struct ArchivedProjectsView: View {
    @EnvironmentObject private var model: AppModel

    private var archived: [ProjectItem] {
        model.projects.filter(\.isArchived).sorted { $0.name < $1.name }
    }

    var body: some View {
        Group {
            if archived.isEmpty {
                EmptyStateView(
                    title: String(localized: "sidebar.noArchivedLists"),
                    subtitle: String(localized: "archived.empty.subtitle"),
                    systemImage: "archivebox"
                )
            } else {
                List(archived, id: \.id) { project in
                    HStack(spacing: 10) {
                        Circle()
                            .fill(VeyraTheme.projectColor(project.colorHex))
                            .frame(width: 9, height: 9)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(project.name)
                                .font(.system(size: 13, weight: .medium))

                            Text(
                                String(
                                    format: String(localized: "archived.taskCount.format"),
                                    model.projectCount(project.id)
                                )
                            )
                            .font(.system(size: 11))
                            .foregroundStyle(.tertiary)
                        }

                        Spacer()

                        Button("sidebar.unarchive") {
                            model.setArchived(false, for: project)
                        }
                        .controlSize(.small)
                        .buttonStyle(.bordered)
                    }
                    .padding(.vertical, 2)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(project.name)
                }
                .listStyle(.inset)
                .scrollContentBackground(.hidden)
                .background(VeyraTheme.windowBackground)
            }
        }
        .navigationTitle("sidebar.archivedLists")
    }
}

// MARK: - Archiving + view-layer counts

extension AppModel {
    /// Lists shown in the main "Lists" section.
    var activeProjects: [ProjectItem] {
        projects.filter { !$0.isArchived }
    }

    /// Lists the user has archived (`ProjectItem.isArchived`).
    var archivedProjects: [ProjectItem] {
        projects.filter(\.isArchived)
    }

    /// Archives or restores a list. Archiving is intentionally not on the undo stack:
    /// it is a reversible, non-destructive action with its own visible entry point.
    func setArchived(_ archived: Bool, for project: ProjectItem) {
        guard project.isArchived != archived else { return }
        project.isArchived = archived
        // Never leave the user staring at a list that just disappeared.
        if archived, selection == .project(project.id) {
            selection = .all
        }
        save()
        refresh()
    }

    /// Finished tasks only — "Won't Do" has its own archive, so the Completed badge
    /// must not double count abandoned tasks.
    var completedOnlyCount: Int {
        activeTasks.filter(\.isCompleted).count
    }
}
