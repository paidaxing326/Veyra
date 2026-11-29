import SwiftUI

/// TickTick's third list view: a date-ordered vertical timeline. Tasks without a date
/// collect in a trailing "no date" lane so nothing disappears.
struct TimelineView: View {
    @EnvironmentObject private var model: AppModel
    let projectID: UUID
    @Binding var listMode: TaskListMode

    private var tasks: [TaskItem] {
        model.filteredTasks.filter { $0.projectID == projectID && !$0.isCompleted }
    }

    private var days: [(day: Date, tasks: [TaskItem])] {
        let calendar = Calendar.current
        var byDay: [Date: [TaskItem]] = [:]
        var undated: [TaskItem] = []
        for task in tasks {
            guard let date = task.dueDate ?? task.startDate else {
                undated.append(task)
                continue
            }
            byDay[calendar.startOfDay(for: date), default: []].append(task)
        }
        var result = byDay.keys.sorted().map { key in
            (key, byDay[key, default: []].sorted { ($0.dueDate ?? .distantFuture) < ($1.dueDate ?? .distantFuture) })
        }
        if !undated.isEmpty {
            result.append((Date.distantFuture, undated))
        }
        return result
    }

    var body: some View {
        VStack(spacing: 0) {
            timelineHeader
            ScrollView {
            if days.isEmpty {
                Text("timeline.empty")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 60)
            } else {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(days, id: \.day) { entry in
                        HStack(alignment: .top, spacing: 14) {
                            VStack(alignment: .trailing, spacing: 1) {
                                Text(dayTitle(entry.day))
                                    .font(.system(size: 12, weight: .semibold))
                                Text(daySubtitle(entry.day))
                                    .font(.system(size: 10))
                                    .foregroundStyle(.tertiary)
                            }
                            .frame(width: 74, alignment: .trailing)

                            Rectangle()
                                .fill(VeyraTheme.separator)
                                .frame(width: 1)
                                .frame(maxHeight: .infinity)

                            VStack(alignment: .leading, spacing: 4) {
                                ForEach(entry.tasks, id: \.id) { task in
                                    TimelineCard(task: task)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
                .padding(16)
            }
        }
        .background(VeyraTheme.windowBackground)
        }
        .navigationTitle("")
    }

    private func dayTitle(_ day: Date) -> String {
        guard day != .distantFuture else { return String(localized: "timeline.noDate") }
        return day.formatted(.dateTime.month(.twoDigits).day(.twoDigits))
    }

    private func daySubtitle(_ day: Date) -> String {
        guard day != .distantFuture else { return "" }
        let calendar = Calendar.current
        if calendar.isDateInToday(day) { return String(localized: "matrix.group.today") }
        if calendar.isDateInTomorrow(day) { return String(localized: "matrix.group.tomorrow") }
        return day.formatted(.dateTime.weekday(.abbreviated))
    }
}

private struct TimelineCard: View {
    @EnvironmentObject private var model: AppModel
    let task: TaskItem

    var body: some View {
        Button {
            model.selectedTaskID = task.id
        } label: {
            HStack(spacing: 8) {
                Circle()
                    .fill(VeyraTheme.accent.opacity(0.55))
                    .frame(width: 6, height: 6)
                Text(task.title)
                    .font(.system(size: 13))
                    .lineLimit(1)
                Spacer(minLength: 0)
                if let due = task.dueDate, !task.isAllDay {
                    Text(due.formatted(date: .omitted, time: .shortened))
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 36)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(VeyraTheme.cardBackground)
            )
        }
        .buttonStyle(.plain)
    }
}

private extension TimelineView {
    var timelineHeader: some View {
        ListColumnHeader(
            title: model.projects.first { $0.id == projectID }?.name ?? "",
            subtitle: String(
                format: String(localized: "board.subtitle.format"),
                model.filteredTasks.filter { $0.projectID == projectID }.count
            )
        ) {
            ListSortGroupMenu()
            ListCommandMenu(
                listMode: $listMode,
                projectID: projectID,
                canUseBoard: true,
                onAddSection: {},
                onShareList: {},
                onShowActivity: {},
                onPrint: {}
            )
        }
    }
}
