import SwiftUI

// MARK: - Calendar modes

/// Calendar granularity. Order matches the picker (TickTick's view switcher).
enum CalendarMode: String, CaseIterable, Identifiable {
    case month
    case week
    case threeDay
    case day
    case agenda

    var id: String { rawValue }

    var title: String {
        switch self {
        case .month: VeyraL10n.text("calendar.mode.month", en: "Month", zh: "月")
        case .week: VeyraL10n.text("calendar.mode.week", en: "Week", zh: "周")
        case .threeDay: VeyraL10n.text("calendar.mode.threeDay", en: "3 Days", zh: "3天")
        case .day: VeyraL10n.text("calendar.mode.day", en: "Day", zh: "日")
        case .agenda: VeyraL10n.text("calendar.mode.agenda", en: "Agenda", zh: "议程")
        }
    }

    var symbol: String {
        switch self {
        case .month: "calendar"
        case .week, .threeDay: "rectangle.split.3x1"
        case .day: "rectangle.portrait"
        case .agenda: "list.bullet.rectangle"
        }
    }

    /// Days shown at once by the time-based modes.
    var dayCount: Int {
        switch self {
        case .day: 1
        case .threeDay: 3
        case .week: 7
        case .month, .agenda: 0
        }
    }
}

// MARK: - Calendar

struct CalendarView: View {
    @EnvironmentObject private var model: AppModel

    @State private var anchor: Date = .now
    @State private var mode: CalendarMode = .month
    @State private var newTaskDraft: CalendarNewTaskDraft?
    @State private var overflowDay: Date?

    private let calendar = Calendar.current
    private let hourHeight: CGFloat = 48
    private let gutterWidth: CGFloat = 48

    // MARK: Visible range

    private var anchorDay: Date { calendar.startOfDay(for: anchor) }

    private var startOfWeek: Date {
        let weekday = calendar.component(.weekday, from: anchorDay)
        let delta = (weekday - calendar.firstWeekday + 7) % 7
        return calendar.date(byAdding: .day, value: -delta, to: anchorDay) ?? anchorDay
    }

    private var visibleDays: [Date] {
        switch mode {
        case .month:
            guard let interval = calendar.dateInterval(of: .month, for: anchor) else { return [] }
            let firstWeekday = calendar.component(.weekday, from: interval.start)
            let leading = (firstWeekday - calendar.firstWeekday + 7) % 7
            let start = calendar.date(byAdding: .day, value: -leading, to: interval.start) ?? interval.start
            return (0..<42).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
        case .week:
            return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: startOfWeek) }
        case .threeDay:
            return (0..<3).compactMap { calendar.date(byAdding: .day, value: $0, to: anchorDay) }
        case .day:
            return [anchorDay]
        case .agenda:
            return (0..<14).compactMap { calendar.date(byAdding: .day, value: $0, to: anchorDay) }
        }
    }

    /// One pass over `model.tasks`, built once per render (DESIGN §4.5 performance rule).
    /// Tasks with a start date are fanned out across every day they span.
    private var taskIndex: [Date: [TaskItem]] {
        var index: [Date: [TaskItem]] = [:]
        for task in model.tasks {
            if task.isCompleted && !model.showCompleted { continue }
            guard let end = task.dueDate ?? task.startDate else { continue }

            let endDay = calendar.startOfDay(for: end)
            guard let start = task.startDate.map({ calendar.startOfDay(for: $0) }) else {
                index[endDay, default: []].append(task)
                continue
            }

            let span = calendar.dateComponents([.day], from: start, to: endDay).day ?? 0
            guard span >= 0, span <= 62 else {
                index[endDay, default: []].append(task)
                continue
            }
            for offset in 0...span {
                guard let day = calendar.date(byAdding: .day, value: offset, to: start) else { continue }
                index[day, default: []].append(task)
            }
        }
        return index
    }

    private func tasks(on day: Date, index: [Date: [TaskItem]]) -> [TaskItem] {
        (index[calendar.startOfDay(for: day)] ?? []).sorted { lhs, rhs in
            let left = lhs.dueDate ?? .distantPast
            let right = rhs.dueDate ?? .distantPast
            if left != right { return left < right }
            return lhs.createdAt < rhs.createdAt
        }
    }

    private func allDayTasks(on day: Date, index: [Date: [TaskItem]]) -> [TaskItem] {
        tasks(on: day, index: index).filter(\.isAllDay)
    }

    private func timedTasks(on day: Date, index: [Date: [TaskItem]]) -> [TaskItem] {
        tasks(on: day, index: index).filter { !$0.isAllDay && $0.dueDate != nil }
    }

    // MARK: Body

    var body: some View {
        let index = taskIndex
        VStack(spacing: 0) {
            header
            Divider().opacity(0.5)

            switch mode {
            case .month:
                monthGrid(index)
            case .week, .threeDay, .day:
                timeGrid(index)
            case .agenda:
                AgendaListView(
                    days: visibleDays,
                    index: index,
                    onSelect: { model.selectedTaskID = $0.id },
                    onCreate: { newTaskDraft = CalendarNewTaskDraft(date: $0, isAllDay: true) }
                )
            }
        }
        .background(VeyraTheme.windowBackground)
        .navigationTitle("calendar.title")
        .sheet(item: $newTaskDraft) { draft in
            CalendarNewTaskSheet(draft: draft)
                .environmentObject(model)
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 10) {
            Button {
                shift(-1)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(Color.primary.opacity(0.05)))
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.leftArrow, modifiers: .command)
            .accessibilityLabel(Text("calendar.previousMonth"))

            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .layoutPriority(1)
                .frame(minWidth: 120, alignment: .leading)
                .accessibilityAddTraits(.isHeader)

            Button {
                shift(1)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(Color.primary.opacity(0.05)))
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.rightArrow, modifiers: .command)
            .accessibilityLabel(Text("calendar.nextMonth"))

            Spacer(minLength: 8)

            Button("calendar.today") {
                anchor = .now
            }
            .controlSize(.small)
            .buttonStyle(.bordered)
            .keyboardShortcut("t", modifiers: .command)
            .disabled(calendar.isDateInToday(anchor))

            Picker("calendar.viewMode", selection: $mode) {
                ForEach(CalendarMode.allCases) { mode in
                    Label(mode.title, systemImage: mode.symbol).tag(mode)
                }
            }
            .pickerStyle(.menu)
            .labelsHidden()
            .fixedSize()
            .accessibilityLabel(Text(VeyraL10n.text("calendar.viewMode", en: "Calendar view", zh: "日历视图")))

            Button {
                newTaskDraft = CalendarNewTaskDraft(
                    date: anchorDay,
                    isAllDay: mode == .month || mode == .agenda
                )
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(VeyraTheme.accent)
                    .frame(width: 24, height: 24)
                    .background(Circle().fill(VeyraTheme.accentSoft))
            }
            .buttonStyle(.plain)
            .keyboardShortcut("n", modifiers: [.command, .shift])
            .help(VeyraL10n.text("calendar.newTask", en: "New task on this date", zh: "在此日期新建任务"))
            .accessibilityLabel(Text(VeyraL10n.text("calendar.newTask", en: "New task", zh: "新建任务")))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    private var title: String {
        switch mode {
        case .month:
            return anchor.formatted(.dateTime.month(.wide).year())
        case .day:
            return anchorDay.formatted(date: .complete, time: .omitted)
        case .week, .threeDay, .agenda:
            guard let first = visibleDays.first, let last = visibleDays.last else { return "" }
            return rangeTitle(first, last)
        }
    }

    private func rangeTitle(_ start: Date, _ end: Date) -> String {
        if calendar.isDate(start, equalTo: end, toGranularity: .month) {
            return "\(start.formatted(.dateTime.day())) – \(end.formatted(.dateTime.day().month(.wide).year()))"
        }
        return "\(start.formatted(.dateTime.day().month(.abbreviated))) – \(end.formatted(.dateTime.day().month(.abbreviated).year()))"
    }

    private func shift(_ direction: Int) {
        let component: Calendar.Component
        let value: Int

        switch mode {
        case .month:
            component = .month
            value = direction
        case .week:
            component = .weekOfYear
            value = direction
        case .threeDay:
            component = .day
            value = direction * 3
        case .day:
            component = .day
            value = direction
        case .agenda:
            component = .day
            value = direction * 14
        }

        anchor = calendar.date(byAdding: component, value: value, to: anchor) ?? anchor
    }

    // MARK: Month

    private var weekdaySymbols: [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        return (0..<7).map { symbols[(calendar.firstWeekday - 1 + $0) % 7] }
    }

    /// Six rows that always fill the available height (DESIGN §4.5 "单元格高度自适应"),
    /// so a tall window does not leave dead space under the grid.
    private func monthGrid(_ index: [Date: [TaskItem]]) -> some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)
        let days = visibleDays

        return GeometryReader { geometry in
            let rowHeight = max(
                68,
                (geometry.size.height - 36 - CGFloat(5) * 6) / 6
            )

            VStack(spacing: 0) {
                HStack(spacing: 6) {
                    ForEach(Array(weekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                        Text(symbol)
                            .font(.system(size: 10, weight: .semibold))
                            .kerning(0.5)
                            .foregroundStyle(.tertiary)
                            .frame(maxWidth: .infinity)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)

                LazyVGrid(columns: columns, spacing: 6) {
                    ForEach(days, id: \.self) { day in
                        MonthDayCell(
                            date: day,
                            tasks: tasks(on: day, index: index),
                            isCurrentMonth: calendar.isDate(day, equalTo: anchor, toGranularity: .month),
                            overflowDay: $overflowDay,
                            onSelect: { model.selectedTaskID = $0.id },
                            onCreate: {
                                newTaskDraft = CalendarNewTaskDraft(date: day, isAllDay: true)
                            }
                        )
                        .frame(height: rowHeight)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
            }
        }
    }

    // MARK: Time grid (week / 3-day / day)

    /// Week / 3-day / day share one explicit column width so the header, the all-day
    /// row and the grid can never drift apart.
    ///
    /// The grid is *layout driven*: one `HStack` per hour, one cell per day. Absolute
    /// positioning (`.offset` / `.position` on a canvas) was measurably unreliable
    /// inside `ScrollView` on macOS 14, so every y offset here comes from padding or
    /// a frame height instead.
    private func timeGrid(_ index: [Date: [TaskItem]]) -> some View {
        let days = visibleDays
        let allDayRows = days.map { allDayTasks(on: $0, index: index).count }.max() ?? 0

        return VStack(spacing: 0) {
            HStack(spacing: 0) {
                Color.clear.frame(width: gutterWidth, height: 32)
                ForEach(days, id: \.self) { day in
                    dayHeader(day)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.bottom, 2)

            if allDayRows > 0 {
                HStack(spacing: 0) {
                    Text(VeyraL10n.text("calendar.allDay", en: "All-day", zh: "全天"))
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(.tertiary)
                        .padding(.trailing, 4)
                        .frame(width: gutterWidth, alignment: .trailing)
                    ForEach(days, id: \.self) { day in
                        allDayCell(for: day, index: index)
                            .frame(maxWidth: .infinity)
                    }
                }
                .frame(height: CGFloat(min(allDayRows, 3)) * 18 + 6)
            }

            Divider()

            ScrollViewReader { proxy in
                ScrollView(.vertical) {
                    VStack(spacing: 0) {
                        ForEach(0..<24, id: \.self) { hour in
                            CalendarHourRow(
                                days: days,
                                hour: hour,
                                events: eventsByHour(index: index),
                                hourHeight: hourHeight,
                                gutterWidth: gutterWidth,
                                calendar: calendar,
                                onSelect: { model.selectedTaskID = $0.id },
                                onCreate: { date in
                                    newTaskDraft = CalendarNewTaskDraft(date: date, isAllDay: false)
                                }
                            )
                            .id("hour.\(hour)")
                        }
                    }
                }
                .onAppear { scrollToWorkHours(proxy) }
                .onChange(of: mode) { _, _ in scrollToWorkHours(proxy) }
                .onChange(of: anchor) { _, _ in scrollToWorkHours(proxy) }
            }
        }
    }

    /// Timed tasks bucketed by the hour they start in.
    ///
    /// A task without a start date is a point-in-time item, so it belongs to the hour
    /// of its **due** date. Using `due - 30min` here drew 09:00 tasks in the 08:00 row
    /// (TEST_REPORT_M13 §6.2 P1-7).
    private func eventsByHour(index: [Date: [TaskItem]]) -> [Int: [TaskItem]] {
        var buckets: [Int: [TaskItem]] = [:]
        for day in visibleDays {
            for task in timedTasks(on: day, index: index) {
                guard let due = task.dueDate else { continue }
                let start = task.startDate ?? due
                buckets[calendar.component(.hour, from: start), default: []].append(task)
            }
        }
        for key in buckets.keys {
            buckets[key]?.sort { ($0.dueDate ?? .distantPast) < ($1.dueDate ?? .distantPast) }
        }
        return buckets
    }

    private func scrollToWorkHours(_ proxy: ScrollViewProxy) {
        // `onChange(of: mode)` fires before the new grid is in the hierarchy, so the
        // scroll has to wait one turn (TEST_REPORT_M13 P2-8).
        DispatchQueue.main.async {
            proxy.scrollTo("hour.8", anchor: .top)
        }
    }

    private func dayHeader(_ day: Date) -> some View {
        let isToday = calendar.isDateInToday(day)
        return VStack(spacing: 2) {
            Text(day.formatted(.dateTime.weekday(.abbreviated)))
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(isToday ? VeyraTheme.accent : .secondary)
                .lineLimit(1)
                .fixedSize()

            Text(day.formatted(.dateTime.day()))
                .font(.system(size: 12, weight: isToday ? .bold : .medium).monospacedDigit())
                .foregroundStyle(isToday ? Color.white : Color.primary)
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, 5)
                .frame(minWidth: 22, minHeight: 20)
                // Circle hugs the text, so `28日` (zh) and `28` (en) both fit.
                .background(Circle().fill(isToday ? VeyraTheme.accent : Color.clear))
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func allDayCell(for day: Date, index: [Date: [TaskItem]]) -> some View {
        let items = allDayTasks(on: day, index: index)
        return VStack(alignment: .leading, spacing: 2) {
            ForEach(items.prefix(3), id: \.id) { task in
                CalendarChip(task: task, showsTime: false, compact: true)
            }
            if items.count > 3 {
                Text("+\(items.count - 3)")
                    .font(.system(size: 8.5, weight: .medium))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 2)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}

// MARK: - Month cell

private struct MonthDayCell: View {
    @EnvironmentObject private var model: AppModel
    let date: Date
    let tasks: [TaskItem]
    let isCurrentMonth: Bool
    @Binding var overflowDay: Date?
    let onSelect: (TaskItem) -> Void
    let onCreate: () -> Void

    @State private var isHovering = false

    private var isToday: Bool { Calendar.current.isDateInToday(date) }
    private var isWeekend: Bool {
        [1, 7].contains(Calendar.current.component(.weekday, from: date))
    }

    private var background: Color {
        if isToday { return VeyraTheme.accentSoft }
        if isWeekend { return Color.primary.opacity(0.028) }
        return Color.primary.opacity(0.014)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(String(Calendar.current.component(.day, from: date)))
                .font(.system(size: 11.5, weight: isToday ? .bold : .medium).monospacedDigit())
                .foregroundStyle(isToday ? Color.white : (isCurrentMonth ? Color.primary : Color.secondary))
                .frame(width: 20, height: 20)
                .background(Circle().fill(isToday ? VeyraTheme.accent : Color.clear))

            if !isCurrentMonth {
                Spacer(minLength: 0)
            } else {
                ForEach(tasks.prefix(3), id: \.id) { task in
                    CalendarChip(task: task, showsTime: !task.isAllDay, compact: false) {
                        onSelect(task)
                    }
                }

                if tasks.count > 3 {
                    Button {
                        overflowDay = date
                    } label: {
                        Text("+\(tasks.count - 3)")
                            .font(.system(size: 9, weight: .medium))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(
                        String(
                            format: String(localized: "calendar.moreTasks.format"),
                            tasks.count - 3
                        )
                    )
                }

                Spacer(minLength: 0)

                if isHovering && tasks.isEmpty {
                    Button(action: onCreate) {
                        Text(VeyraL10n.text("calendar.addCell", en: "Add", zh: "添加"))
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(VeyraTheme.accent)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(.bottom, 2)
                    .accessibilityLabel(Text(VeyraL10n.text("calendar.newTask", en: "New task", zh: "新建任务")))
                }
            }
        }
        .padding(4)
        .frame(maxWidth: .infinity, minHeight: 72, maxHeight: .infinity, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(isHovering ? Color.primary.opacity(0.055) : background)
        )
        .contentShape(Rectangle())
        // REQ-CAL-006 AC-2: a single click only selects the day, a double click creates.
        .onTapGesture(count: 2) { _ in onCreate() }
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
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(Text(VeyraL10n.text("calendar.addCell.hint", en: "Creates an all-day task", zh: "新建一个全天任务")))
        .popover(
            isPresented: Binding(
                get: { overflowDay == date },
                set: { if !$0 { overflowDay = nil } }
            ),
            arrowEdge: .bottom
        ) {
            CalendarDayPopover(
                date: date,
                tasks: tasks,
                onSelect: { onSelect($0); overflowDay = nil },
                onCreate: { overflowDay = nil; onCreate() }
            )
            .environmentObject(model)
        }
    }
}

// MARK: - Overflow popover

private struct CalendarDayPopover: View {
    let date: Date
    let tasks: [TaskItem]
    let onSelect: (TaskItem) -> Void
    let onCreate: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(date.formatted(date: .complete, time: .omitted))
                .font(.system(size: 12, weight: .semibold))

            Divider()

            ForEach(tasks, id: \.id) { task in
                CalendarChip(task: task, showsTime: !task.isAllDay, compact: false) {
                    onSelect(task)
                }
            }

            Divider()

            Button(action: onCreate) {
                Label(
                    VeyraL10n.text("calendar.newTask", en: "New task", zh: "新建任务"),
                    systemImage: "plus"
                )
                .font(.system(size: 11, weight: .medium))
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            .foregroundStyle(VeyraTheme.accent)
        }
        .padding(10)
        .frame(width: 260)
    }
}

// MARK: - Task chip

struct CalendarChip: View {
    @EnvironmentObject private var model: AppModel
    let task: TaskItem
    var showsTime = true
    var compact = false
    var action: (() -> Void)?

    private var color: Color {
        if let projectID = task.projectID,
           let project = model.projects.first(where: { $0.id == projectID }) {
            return VeyraTheme.projectColor(project.colorHex)
        }
        return VeyraTheme.accent
    }

    var body: some View {
        Button {
            action?()
        } label: {
            HStack(spacing: 3) {
                Circle()
                    .fill(color)
                    .frame(width: 3.5, height: 3.5)

                Text(task.title)
                    .font(.system(size: compact ? 9 : 9.5, weight: .medium))
                    .foregroundStyle(task.isCompleted ? Color.secondary : Color.primary)
                    .strikethrough(task.isCompleted)
                    .lineLimit(1)

                Spacer(minLength: 0)

                if showsTime, let due = task.dueDate {
                    Text(due.formatted(.dateTime.hour().minute()))
                        .font(.system(size: 8))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 4)
            .padding(.vertical, compact ? 1 : 2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(color.opacity(task.isCompleted ? 0.10 : 0.18))
            )
            .opacity(task.isCompleted ? 0.6 : 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(task.title)
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        var parts = [task.title]
        if let due = task.dueDate {
            parts.append(due.formatted(date: .omitted, time: .shortened))
        }
        return parts.joined(separator: ", ")
    }
}

// MARK: - Hour row (layout-driven time grid)

/// One hour of the week / 3-day / day grid: gutter label + one cell per day.
private struct CalendarHourRow: View {
    let days: [Date]
    let hour: Int
    let events: [Int: [TaskItem]]
    let hourHeight: CGFloat
    let gutterWidth: CGFloat
    let calendar: Calendar
    let onSelect: (TaskItem) -> Void
    let onCreate: (Date) -> Void

    private var hourStart: Date {
        calendar.date(
            bySettingHour: hour,
            minute: 0,
            second: 0,
            of: days.first ?? .now
        ) ?? .now
    }

    var body: some View {
        HStack(spacing: 0) {
            Text(hourLabel)
                .font(.system(size: 9))
                .monospacedDigit()
                .foregroundStyle(.tertiary)
                .lineLimit(1)
                .fixedSize()
                .padding(.trailing, 4)
                .frame(width: gutterWidth, height: hourHeight, alignment: .topTrailing)
                .padding(.top, 2)

            ForEach(Array(days.enumerated()), id: \.element) { index, day in
                CalendarHourCell(
                    day: day,
                    hour: hour,
                    events: events[hour] ?? [],
                    hourHeight: hourHeight,
                    isToday: calendar.isDateInToday(day),
                    calendar: calendar,
                    onSelect: onSelect,
                    onCreate: onCreate
                )
                .frame(maxWidth: .infinity)
                .overlay(alignment: .trailing) {
                    if index < days.count - 1 {
                        Rectangle()
                            .fill(VeyraTheme.separator)
                            .frame(width: 0.5)
                    }
                }
            }
        }
        .frame(height: hourHeight)
    }

    private var hourLabel: String {
        hourStart.formatted(.dateTime.hour(.defaultDigits(amPM: .abbreviated)))
    }
}

private struct CalendarHourCell: View {
    @EnvironmentObject private var model: AppModel
    let day: Date
    let hour: Int
    let events: [TaskItem]
    let hourHeight: CGFloat
    let isToday: Bool
    let calendar: Calendar
    let onSelect: (TaskItem) -> Void
    let onCreate: (Date) -> Void

    /// Tasks from other days must not leak into this cell.
    private var ownedEvents: [TaskItem] {
        events.filter { task in
            guard let due = task.dueDate else { return false }
            let start = task.startDate ?? due
            return calendar.isDate(start, inSameDayAs: day)
        }
    }

    private var slotDate: Date {
        calendar.date(
            bySettingHour: hour,
            minute: 0,
            second: 0,
            of: day
        ) ?? day
    }

    var body: some View {
        let items = ownedEvents

        ZStack(alignment: .topLeading) {
            VStack(alignment: .leading, spacing: 2) {
                Rectangle()
                    .fill(VeyraTheme.separator.opacity(0.9))
                    .frame(height: 1)

                ForEach(items.prefix(2), id: \.id) { task in
                    CalendarChip(task: task, showsTime: false, compact: false) {
                        onSelect(task)
                    }
                }

                if items.count > 2 {
                    Text("+\(items.count - 2)")
                        .font(.system(size: 8.5, weight: .medium))
                        .foregroundStyle(.secondary)
                        .padding(.leading, 2)
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 2)

            if isToday {
                nowLine
            }
        }
        .frame(height: hourHeight, alignment: .topLeading)
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { _ in
            onCreate(slotDate)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(accessibilityText)
    }

    /// Minutes are converted to padding, not `offset`, so the line can never detach
    /// from its hour row.
    @ViewBuilder
    private var nowLine: some View {
        let minutes = calendar.dateComponents([.hour, .minute], from: .now)
        let minuteOfDay = (minutes.hour ?? 0) * 60 + (minutes.minute ?? 0)
        let minuteInHour = CGFloat(minuteOfDay - hour * 60)

        if minuteInHour >= 0, minuteInHour < 60 {
            let top = minuteInHour / 60 * hourHeight

            VStack(spacing: 0) {
                Color.clear.frame(height: max(top - 1, 0))

                HStack(spacing: 0) {
                    Circle().fill(Color.red).frame(width: 5, height: 5)
                    Rectangle().fill(Color.red).frame(height: 1.5)
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 1)
            .allowsHitTesting(false)
        }
    }

    private var accessibilityText: String {
        let time = slotDate.formatted(date: .omitted, time: .shortened)
        let count = ownedEvents.count
        return "\(time), \(count)"
    }
}

// MARK: - Agenda

private struct AgendaListView: View {
    @EnvironmentObject private var model: AppModel
    let days: [Date]
    let index: [Date: [TaskItem]]
    let onSelect: (TaskItem) -> Void
    let onCreate: (Date) -> Void

    private var sections: [(day: Date, tasks: [TaskItem])] {
        days.compactMap { day in
            let key = Calendar.current.startOfDay(for: day)
            let items = (index[key] ?? []).sorted { lhs, rhs in
                if lhs.isAllDay != rhs.isAllDay { return lhs.isAllDay }
                let left = lhs.dueDate ?? .distantPast
                let right = rhs.dueDate ?? .distantPast
                if left != right { return left < right }
                return lhs.createdAt < rhs.createdAt
            }
            guard !items.isEmpty || Calendar.current.isDateInToday(day) else { return nil }
            return (day, items)
        }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(sections, id: \.day) { section in
                    agendaSection(section.day, tasks: section.tasks)
                }

                if sections.isEmpty {
                    EmptyStateView(
                        title: String(localized: "calendar.empty.title"),
                        subtitle: String(localized: "calendar.empty.subtitle"),
                        systemImage: "calendar.badge.clock"
                    )
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
    }

    @ViewBuilder
    private func agendaSection(_ day: Date, tasks: [TaskItem]) -> some View {
        let isToday = Calendar.current.isDateInToday(day)
        let isTomorrow = Calendar.current.isDateInTomorrow(day)

        HStack(spacing: 8) {
            Text(isToday ? String(localized: "task.due.today") : day.formatted(.dateTime.weekday(.wide)))
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(isToday ? VeyraTheme.accent : Color.primary)
            Text(isTomorrow ? String(localized: "task.due.tomorrow") : day.formatted(.dateTime.month(.abbreviated).day()))
                .font(.system(size: 12))
                .foregroundStyle(.secondary)

            Spacer()

            Button {
                onCreate(day)
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 20, height: 20)
            }
            .buttonStyle(.plain)
            .help(Text(VeyraL10n.text("calendar.newTask", en: "New task", zh: "新建任务")))
        }
        .padding(.top, 14)
        .padding(.bottom, 4)
        .accessibilityAddTraits(.isHeader)

        if tasks.isEmpty {
            Text(VeyraL10n.text("calendar.agenda.empty", en: "No tasks", zh: "暂无任务"))
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)
                .padding(.bottom, 6)
                .padding(.leading, 2)
        } else {
            VStack(spacing: 3) {
                ForEach(tasks, id: \.id) { task in
                    AgendaRow(task: task) { onSelect(task) }
                }
            }
            .padding(.bottom, 6)
        }

        Divider().opacity(0.5)
    }
}

private struct AgendaRow: View {
    @EnvironmentObject private var model: AppModel
    let task: TaskItem
    let action: () -> Void

    private var color: Color {
        if let projectID = task.projectID,
           let project = model.projects.first(where: { $0.id == projectID }) {
            return VeyraTheme.projectColor(project.colorHex)
        }
        return VeyraTheme.accent
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(color)
                    .frame(width: 3, height: 30)

                VStack(alignment: .leading, spacing: 2) {
                    Text(task.title)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(task.isCompleted ? Color.secondary : Color.primary)
                        .strikethrough(task.isCompleted)
                        .lineLimit(1)

                    HStack(spacing: 6) {
                        if task.isAllDay {
                            Text(VeyraL10n.text("calendar.allDay", en: "All-day", zh: "全天"))
                        } else if let due = task.dueDate {
                            Text(due.formatted(.dateTime.hour().minute()))
                        }

                        if task.priority > 0 {
                            Text(VeyraTheme.priorityTitle(task.priority))
                        }

                        if let project = model.projects.first(where: { $0.id == task.projectID }) {
                            Text(project.name)
                        }
                    }
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(task.title)
    }
}

// MARK: - New task sheet

struct CalendarNewTaskDraft: Identifiable {
    let id = UUID()
    let date: Date
    var isAllDay: Bool
}

private struct CalendarNewTaskSheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    let draft: CalendarNewTaskDraft

    @State private var title = ""
    @State private var isAllDay: Bool
    @State private var dueDate: Date
    @State private var projectID: UUID?
    @FocusState private var titleFocused: Bool

    init(draft: CalendarNewTaskDraft) {
        self.draft = draft
        _isAllDay = State(initialValue: draft.isAllDay)
        _dueDate = State(initialValue: draft.date)
    }

    private var canAdd: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(VeyraL10n.text("calendar.newTask.title", en: "New Task", zh: "新建任务"))
                    .font(.system(size: 18, weight: .semibold))
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("action.cancel"))
            }

            TextField("quickadd.placeholder", text: $title, axis: .vertical)
                .font(.system(size: 20, weight: .semibold))
                .lineLimit(1...2)
                .textFieldStyle(.plain)
                .focused($titleFocused)
                .onSubmit(add)
                .accessibilityLabel(Text("detail.title"))

            Toggle("detail.allDay", isOn: $isAllDay)
                .toggleStyle(.checkbox)
                .font(.system(size: 12))

            DatePicker(
                "detail.dueDate",
                selection: $dueDate,
                displayedComponents: isAllDay ? [.date] : [.date, .hourAndMinute]
            )
            .datePickerStyle(.compact)
            .font(.system(size: 12))

            HStack(spacing: 6) {
                Text("detail.project")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)

                Menu {
                    Button("detail.project.inbox") { projectID = nil }
                    ForEach(model.projects, id: \.id) { project in
                        Button(project.name) { projectID = project.id }
                    }
                } label: {
                    HStack(spacing: 4) {
                        if let projectID,
                           let project = model.projects.first(where: { $0.id == projectID }) {
                            Circle()
                                .fill(VeyraTheme.projectColor(project.colorHex))
                                .frame(width: 7, height: 7)
                            Text(project.name)
                        } else {
                            Text("detail.project.inbox")
                        }
                        Image(systemName: "chevron.down")
                            .font(.system(size: 8, weight: .semibold))
                    }
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Color.primary.opacity(0.06)))
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
            }

            HStack {
                Spacer()
                Button("action.cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("action.addTask", action: add)
                    .buttonStyle(.borderedProminent)
                    .tint(VeyraTheme.accent)
                    .disabled(!canAdd)
                    .keyboardShortcut(.return, modifiers: [])
            }
        }
        .padding(20)
        .frame(width: 380)
        .onAppear { titleFocused = true }
    }

    private func add() {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        model.addTask(
            title: trimmed,
            dueDate: dueDate,
            isAllDay: isAllDay,
            projectID: projectID
        )
        dismiss()
    }
}
