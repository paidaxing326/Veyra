import SwiftUI
import SwiftData

/// "清单动态" — the activity feed TickTick keeps per list. Veyra already stores
/// `ActivityItem` rows; this is the missing surface for them.
struct ListActivityView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    var projectID: UUID?

    private var items: [ActivityItem] {
        let descriptor = FetchDescriptor<ActivityItem>(
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
        )
        let all = (try? model.container.mainContext.fetch(descriptor)) ?? []
        guard let projectID else { return Array(all.prefix(200)) }
        let taskIDs = Set(model.tasks.filter { $0.projectID == projectID }.map(\.id))
        return Array(all.filter { item in
            guard let taskID = item.taskID else { return false }
            return taskIDs.contains(taskID)
        }.prefix(200))
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("list.menu.activity")
                    .font(.system(size: 15, weight: .semibold))
                Spacer()
                Button("action.close") { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)

            Divider()

            if items.isEmpty {
                VStack(spacing: 6) {
                    Text("list.activity.empty")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(items, id: \.id) { item in
                            ActivityRow(item: item)
                            Divider().overlay(VeyraTheme.separator.opacity(0.5))
                        }
                    }
                }
            }
        }
        .frame(width: 460, height: 520)
        .background(VeyraTheme.windowBackground)
    }
}

private struct ActivityRow: View {
    let item: ActivityItem

    private var title: String {
        switch item.kind {
        case .created: String(localized: "activity.created")
        case .updated: String(localized: "activity.updated")
        case .completed: String(localized: "activity.completed")
        case .reopened: String(localized: "activity.reopened")
        case .deleted: String(localized: "activity.deleted")
        case .restored: String(localized: "activity.restored")
        case .moved: String(localized: "activity.moved")
        case .wontDo: String(localized: "activity.wontDo")
        }
    }

    private var symbol: String {
        switch item.kind {
        case .created: "plus.circle"
        case .updated: "pencil"
        case .completed: "checkmark.circle"
        case .reopened: "arrow.uturn.backward.circle"
        case .deleted: "trash"
        case .restored: "arrow.uturn.forward.circle"
        case .moved: "folder"
        case .wontDo: "hand.raised"
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .frame(width: 16)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12))
                Text(item.createdAt.formatted(date: .abbreviated, time: .shortened))
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
    }
}
