import SwiftUI

struct CalendarView: View {
    @EnvironmentObject private var model: AppModel
    @State private var month: Date = .now

    private let calendar = Calendar.current
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)

    private var days: [Date] {
        guard let interval = calendar.dateInterval(of: .month, for: month) else { return [] }
        let firstWeekday = calendar.component(.weekday, from: interval.start)
        let leading = (firstWeekday - calendar.firstWeekday + 7) % 7
        let start = calendar.date(byAdding: .day, value: -leading, to: interval.start) ?? interval.start
        return (0..<42).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button {
                    shiftMonth(-1)
                } label: {
                    Image(systemName: "chevron.left")
                }
                .help("Previous month")

                Spacer()

                Text(month, format: .dateTime.month(.wide).year())
                    .font(.title3.bold())

                Spacer()

                Button {
                    shiftMonth(1)
                } label: {
                    Image(systemName: "chevron.right")
                }
                .help("Next month")
            }
            .padding()

            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(calendar.veryShortWeekdaySymbols, id: \.self) { symbol in
                    Text(symbol)
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }

                ForEach(days, id: \.self) { day in
                    DayCell(date: day, tasks: tasks(on: day))
                }
            }
            .padding([.horizontal, .bottom])
        }
        .navigationTitle("Calendar")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Today") {
                    month = .now
                }
            }
        }
    }

    private func shiftMonth(_ value: Int) {
        month = calendar.date(byAdding: .month, value: value, to: month) ?? month
    }

    private func tasks(on date: Date) -> [TaskItem] {
        model.tasks.filter { task in
            guard let dueDate = task.dueDate else { return false }
            return calendar.isDate(dueDate, inSameDayAs: date)
        }
    }
}

private struct DayCell: View {
    @EnvironmentObject private var model: AppModel
    let date: Date
    let tasks: [TaskItem]

    private var isToday: Bool {
        Calendar.current.isDateInToday(date)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(String(Calendar.current.component(.day, from: date)))
                .font(.caption.bold())
                .foregroundStyle(isToday ? Color.white : .primary)
                .frame(width: 20, height: 20)
                .background(isToday ? Color.accentColor : Color.clear, in: Circle())
                .padding(.top, 2)

            ForEach(tasks.prefix(3), id: \.id) { task in
                Text(task.title)
                    .font(.caption2)
                    .lineLimit(1)
                    .padding(.horizontal, 3)
                    .padding(.vertical, 1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.accentColor.opacity(0.15), in: RoundedRectangle(cornerRadius: 3))
                    .onTapGesture {
                        model.selectedTaskID = task.id
                    }
            }

            if tasks.count > 3 {
                Text("+\(tasks.count - 3)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)
        }
        .frame(minHeight: 62, alignment: .topLeading)
        .padding(4)
        .background(
            isToday ? Color.accentColor.opacity(0.08) : Color.clear,
            in: RoundedRectangle(cornerRadius: 6)
        )
    }
}
