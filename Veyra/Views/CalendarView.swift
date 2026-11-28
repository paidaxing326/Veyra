import SwiftUI

struct CalendarView: View {
    @EnvironmentObject private var model: AppModel
    @State private var month: Date = .now

    private let calendar = Calendar.current
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)

    private var days: [Date] {
        guard let interval = calendar.dateInterval(of: .month, for: month) else { return [] }
        let firstWeekday = calendar.component(.weekday, from: interval.start)
        let leading = (firstWeekday - calendar.firstWeekday + 7) % 7
        let start = calendar.date(byAdding: .day, value: -leading, to: interval.start) ?? interval.start
        return (0..<42).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    private var weekdaySymbols: [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        return (0..<7).map { offset in
            symbols[(calendar.firstWeekday - 1 + offset) % 7]
        }
    }

    private var tasksByDay: [Date: [TaskItem]] {
        let visible = model.tasks.filter { task in
            guard !task.isCompleted else { return false }
            return task.dueDate != nil || task.startDate != nil
        }
        return Dictionary(grouping: visible) { task in
            calendar.startOfDay(for: task.dueDate ?? task.startDate ?? .now)
        }
    }

    var body: some View {
        let grouped = tasksByDay

        VStack(spacing: 0) {
            header

            Divider().opacity(0.5)

            HStack(spacing: 4) {
                ForEach(Array(weekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                    Text(symbol)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)

            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(days, id: \.self) { day in
                    DayCell(
                        date: day,
                        tasks: (grouped[calendar.startOfDay(for: day)] ?? []).sorted {
                            ($0.dueDate ?? .distantPast) < ($1.dueDate ?? .distantPast)
                        },
                        isCurrentMonth: calendar.isDate(day, equalTo: month, toGranularity: .month)
                    )
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
        }
        .background(VeyraTheme.windowBackground)
        .navigationTitle("calendar.title")
    }

    private var header: some View {
        HStack(spacing: 10) {
            Button {
                shiftMonth(-1)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(Color.primary.opacity(0.05)))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("calendar.previousMonth"))

            Spacer()

            Text(month, format: .dateTime.month(.wide).year())
                .font(.system(size: 20, weight: .semibold))

            Spacer()

            Button("calendar.today") {
                month = .now
            }
            .controlSize(.small)
            .buttonStyle(.bordered)

            Button {
                shiftMonth(1)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(Color.primary.opacity(0.05)))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("calendar.nextMonth"))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    private func shiftMonth(_ value: Int) {
        month = calendar.date(byAdding: .month, value: value, to: month) ?? month
    }
}

// MARK: - Day cell

private struct DayCell: View {
    @EnvironmentObject private var model: AppModel
    let date: Date
    let tasks: [TaskItem]
    let isCurrentMonth: Bool

    @State private var isHovering = false

    private var isToday: Bool { Calendar.current.isDateInToday(date) }
    private var isWeekend: Bool {
        [1, 7].contains(Calendar.current.component(.weekday, from: date))
    }

    private var background: Color {
        if isToday { return VeyraTheme.accentSoft }
        if isWeekend { return Color.primary.opacity(0.035) }
        return Color.primary.opacity(0.018)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(String(Calendar.current.component(.day, from: date)))
                .font(.system(size: 12, weight: isToday ? .bold : .medium).monospacedDigit())
                .foregroundStyle(isToday ? Color.white : (isCurrentMonth ? Color.primary : Color.secondary))
                .frame(width: 22, height: 22)
                .background(Circle().fill(isToday ? VeyraTheme.accent : Color.clear))
                .padding(.top, 2)

            ForEach(tasks.prefix(3), id: \.id) { task in
                CalendarTaskChip(task: task)
            }

            if tasks.count > 3 {
                Text("+\(tasks.count - 3)")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.secondary)
                    .padding(.leading, 2)
            }

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, minHeight: 68, alignment: .topLeading)
        .padding(4)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(isHovering ? Color.primary.opacity(0.06) : background)
        )
        .onHover { isHovering = $0 }
        .animation(.easeOut(duration: 0.14), value: isHovering)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(
            String(
                format: String(localized: "calendar.day.accessibility.format"),
                date.formatted(date: .complete, time: .omitted),
                tasks.count
            )
        )
    }
}

private struct CalendarTaskChip: View {
    @EnvironmentObject private var model: AppModel
    let task: TaskItem

    private var color: Color {
        if let projectID = task.projectID,
           let project = model.projects.first(where: { $0.id == projectID }) {
            return VeyraTheme.projectColor(project.colorHex)
        }
        return VeyraTheme.accent
    }

    var body: some View {
        Button {
            model.selectedTaskID = task.id
        } label: {
            HStack(spacing: 4) {
                if !task.isAllDay {
                    Capsule()
                        .fill(color)
                        .frame(width: 2.5)
                }

                Text(task.title)
                    .font(.system(size: 9.5, weight: task.isAllDay ? .medium : .regular))
                    .foregroundStyle(task.isAllDay ? color : Color.primary)
                    .lineLimit(1)

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(task.isAllDay ? color.opacity(0.20) : color.opacity(0.10))
            )
        }
        .buttonStyle(.plain)
        .help(task.title)
    }
}
