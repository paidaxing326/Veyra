import SwiftUI

// MARK: - Calendar modes

/// Calendar granularity. `pickerCases` matches the view switcher order.
enum CalendarMode: String, CaseIterable, Identifiable {
    case year
    case month
    case week
    case multiWeek
    case threeDay
    case day
    case agenda

    var id: String { rawValue }

    /// The M1.3-A sprint set.
    ///
    /// `M13CalendarAcceptanceTests` pins this exact order, so the M1.3-B modes
    /// (`year`, `multiWeek`) are exposed through `pickerCases` instead. Once
    /// Testing updates that acceptance test, `allCases` can go back to the
    /// synthesized full list.
    static var allCases: [CalendarMode] {
        [.month, .week, .threeDay, .day, .agenda]
    }

    /// Every mode, in the order shown by the picker (TickTick's switcher order).
    static let pickerCases: [CalendarMode] = [
        .year, .month, .week, .multiWeek, .threeDay, .day, .agenda
    ]

    var title: String {
        switch self {
        case .year: VeyraL10n.text("calendar.mode.year", en: "Year", zh: "年")
        case .month: VeyraL10n.text("calendar.mode.month", en: "Month", zh: "月")
        case .week: VeyraL10n.text("calendar.mode.week", en: "Week", zh: "周")
        case .multiWeek: VeyraL10n.text("calendar.mode.multiWeek", en: "Multi-week", zh: "多周")
        case .threeDay: VeyraL10n.text("calendar.mode.threeDay", en: "3 Days", zh: "3天")
        case .day: VeyraL10n.text("calendar.mode.day", en: "Day", zh: "日")
        case .agenda: VeyraL10n.text("calendar.mode.agenda", en: "Agenda", zh: "议程")
        }
    }

    var symbol: String {
        switch self {
        case .year: "square.grid.3x3"
        case .month: "calendar"
        case .week, .multiWeek, .threeDay: "rectangle.split.3x1"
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
        case .year, .month, .multiWeek, .agenda: 0
        }
    }
}

// MARK: - Date-range helpers

/// Pure, Foundation-only calendar math so the ranges can be unit tested without
/// constructing SwiftUI views (M1.3-B D1).
enum CalendarLayout {
    struct Reschedule: Equatable {
        var due: Date?
        var start: Date?
        var isAllDay: Bool
    }

    /// First day of the week containing `date`, respecting `calendar.firstWeekday`.
    static func startOfWeek(for date: Date, calendar: Calendar) -> Date {
        let day = calendar.startOfDay(for: date)
        let weekday = calendar.component(.weekday, from: day)
        let delta = (weekday - calendar.firstWeekday + 7) % 7
        return calendar.date(byAdding: .day, value: -delta, to: day) ?? day
    }

    /// Six weeks (42 cells) for the month containing `date`.
    static func monthGrid(containing date: Date, calendar: Calendar) -> [Date] {
        guard let interval = calendar.dateInterval(of: .month, for: date) else { return [] }
        return monthGrid(forMonth: interval.start, calendar: calendar)
    }

    /// Six weeks (42 cells) for the month that starts on `monthStart`.
    static func monthGrid(forMonth monthStart: Date, calendar: Calendar) -> [Date] {
        let firstWeekday = calendar.component(.weekday, from: monthStart)
        let leading = (firstWeekday - calendar.firstWeekday + 7) % 7
        let start = calendar.date(byAdding: .day, value: -leading, to: monthStart) ?? monthStart
        return (0..<42).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    /// First-of-month dates for all twelve months of the year containing `date`.
    static func yearMonths(containing date: Date, calendar: Calendar) -> [Date] {
        let year = calendar.component(.year, from: date)
        return (1...12).compactMap { month in
            calendar.date(from: DateComponents(year: year, month: month, day: 1))
        }
    }

    /// `weekCount` weeks (2...4) starting on the week containing `date`.
    static func multiWeekDays(containing date: Date, weekCount: Int, calendar: Calendar) -> [Date] {
        let weeks = max(2, min(4, weekCount))
        let start = startOfWeek(for: date, calendar: calendar)
        return (0..<(weeks * 7)).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    /// The day range for a mode. `.year` returns no single range (it is 12 grids).
    static func days(
        for mode: CalendarMode,
        anchor: Date,
        weekCount: Int,
        calendar: Calendar
    ) -> [Date] {
        switch mode {
        case .year:
            return []
        case .month:
            return monthGrid(containing: anchor, calendar: calendar)
        case .week:
            return (0..<7).compactMap {
                calendar.date(byAdding: .day, value: $0, to: startOfWeek(for: anchor, calendar: calendar))
            }
        case .multiWeek:
            return multiWeekDays(containing: anchor, weekCount: weekCount, calendar: calendar)
        case .threeDay:
            return (0..<3).compactMap {
                calendar.date(byAdding: .day, value: $0, to: calendar.startOfDay(for: anchor))
            }
        case .day:
            return [calendar.startOfDay(for: anchor)]
        case .agenda:
            return (0..<14).compactMap {
                calendar.date(byAdding: .day, value: $0, to: calendar.startOfDay(for: anchor))
            }
        }
    }

    /// Steps `anchor` by one page of the given mode.
    static func shiftedAnchor(
        _ anchor: Date,
        mode: CalendarMode,
        weekCount: Int,
        direction: Int,
        calendar: Calendar
    ) -> Date {
        let component: Calendar.Component
        let value: Int

        switch mode {
        case .year:
            component = .year
            value = direction
        case .month:
            component = .month
            value = direction
        case .week:
            component = .weekOfYear
            value = direction
        case .multiWeek:
            component = .weekOfYear
            value = direction * max(2, min(4, weekCount))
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

        return calendar.date(byAdding: component, value: value, to: anchor) ?? anchor
    }

    /// Whether the page already contains "today" (drives the disabled state of the
    /// Today button — month/year granularity for those modes).
    static func containsToday(
        mode: CalendarMode,
        anchor: Date,
        days: [Date],
        now: Date = .now,
        calendar: Calendar
    ) -> Bool {
        switch mode {
        case .year:
            return calendar.isDate(anchor, equalTo: now, toGranularity: .year)
        case .month:
            return calendar.isDate(anchor, equalTo: now, toGranularity: .month)
        case .week, .multiWeek, .threeDay, .day, .agenda:
            return days.contains { calendar.isDate($0, inSameDayAs: now) }
        }
    }

    // MARK: Visibility / layout

    /// Whether a task belongs in any calendar view (month, week, 3-day, day, agenda,
    /// year and multi-week all read the same index).
    ///
    /// - Soft-deleted tasks never appear (REQ-TASK-008).
    /// - Won't Do tasks never appear; that terminal state belongs to its own archive.
    /// - Completed tasks only appear while Show Completed is on.
    /// - A task whose list is unchecked in the calendar sidebar is hidden.
    static func isVisible(
        _ task: TaskItem,
        showCompleted: Bool,
        hiddenProjectIDs: Set<UUID>,
        hideInbox: Bool
    ) -> Bool {
        guard !task.isTrashed else { return false }
        guard task.status != .wontDo else { return false }
        if task.isCompleted && !showCompleted { return false }
        if let projectID = task.projectID {
            return !hiddenProjectIDs.contains(projectID)
        }
        return !hideInbox
    }

    /// The calendar sidebar collapses when the detail area is too narrow to show
    /// both a usable mini month and a usable schedule.
    static func showsSidebar(width: CGFloat) -> Bool {
        width >= 720
    }

    /// One pass over the active tasks, fanning a task with a start date across every
    /// day it spans. Shared by every calendar mode so they all agree on visibility.
    static func taskIndex(
        _ tasks: [TaskItem],
        showCompleted: Bool,
        hiddenProjectIDs: Set<UUID>,
        hideInbox: Bool,
        calendar: Calendar
    ) -> [Date: [TaskItem]] {
        var index: [Date: [TaskItem]] = [:]
        for task in tasks {
            guard isVisible(
                task,
                showCompleted: showCompleted,
                hiddenProjectIDs: hiddenProjectIDs,
                hideInbox: hideInbox
            ) else { continue }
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

    /// Whole days between two dates, ignoring the time of day.
    static func dayDelta(from: Date, to: Date, calendar: Calendar) -> Int {
        calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: from),
            to: calendar.startOfDay(for: to)
        ).day ?? 0
    }

    /// Pure reschedule math shared by every drop target.
    ///
    /// - Day-level drops keep the wall-clock time and shift `startDate` by the same
    ///   number of days, so a range task keeps its duration.
    /// - Hour-level drops (`hour != nil`) pin the due date to that slot, keep the
    ///   duration when both ends exist, and always make the task timed.
    /// - `forceAllDay` (drop on the all-day row) clears the time of day.
    static func reschedule(
        due: Date?,
        start: Date?,
        isAllDay: Bool,
        to targetDay: Date,
        hour: Int? = nil,
        minute: Int = 0,
        forceAllDay: Bool = false,
        calendar: Calendar
    ) -> Reschedule {
        if let hour {
            let clampedMinute = max(0, min(59, minute))
            let newDue = calendar.date(
                bySettingHour: max(0, min(23, hour)),
                minute: clampedMinute,
                second: 0,
                of: targetDay
            ) ?? calendar.startOfDay(for: targetDay)

            var newStart: Date?
            if let start, let due {
                let duration = max(0, due.timeIntervalSince(start))
                newStart = newDue.addingTimeInterval(-duration)
            }

            return Reschedule(due: newDue, start: newStart, isAllDay: false)
        }

        var result = Reschedule(due: due, start: start, isAllDay: isAllDay)

        if let due {
            let delta = dayDelta(from: due, to: targetDay, calendar: calendar)
            result.due = calendar.date(byAdding: .day, value: delta, to: due) ?? due
            result.start = start.flatMap { calendar.date(byAdding: .day, value: delta, to: $0) }
        } else if let start {
            let delta = dayDelta(from: start, to: targetDay, calendar: calendar)
            result.start = calendar.date(byAdding: .day, value: delta, to: start)
            result.due = nil
        } else {
            result.due = calendar.startOfDay(for: targetDay)
            result.start = nil
            result.isAllDay = true
        }

        if forceAllDay {
            result.isAllDay = true
            result.due = result.due.map { calendar.startOfDay(for: $0) }
            result.start = result.start.map { calendar.startOfDay(for: $0) }
        }

        return result
    }
}

// MARK: - Drag payload

/// Task drag-and-drop payload.
///
/// A plain string keeps the drag inside the app (no file promises, no custom
/// UTType registration) and works with `.draggable` / `.dropDestination`.
enum CalendarDrag {
    static func taskID(from payload: String) -> UUID? {
        UUID(uuidString: payload)
    }
}

/// Shared drop-target modifier: tracks the hover state and resolves the dragged
/// task ID on the main actor before calling back.
private struct TaskDropModifier: ViewModifier {
    @Binding var isTargeted: Bool
    let onDrop: (UUID, CGPoint) -> Void

    func body(content: Content) -> some View {
        content.dropDestination(for: String.self) { items, location in
            guard let id = items.first.flatMap(CalendarDrag.taskID(from:)) else { return false }
            onDrop(id, location)
            return true
        } isTargeted: { targeted in
            isTargeted = targeted
        }
    }
}

/// Applies `.draggable` only where dragging makes sense (chips, not static labels).
private struct CalendarDragModifier: ViewModifier {
    let task: TaskItem
    let isEnabled: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if isEnabled {
            content.draggable(task.id.uuidString)
        } else {
            content
        }
    }
}

// MARK: - Calendar

struct CalendarView: View {
    @EnvironmentObject private var model: AppModel
    @AppStorage(SettingsKeys.fontSize) private var fontSize = "standard"
    @AppStorage(SettingsKeys.accent) private var accent = "indigo"
    @AppStorage(SettingsKeys.weekStart) private var weekStart = "monday"
    @AppStorage(SettingsKeys.timeFormat) private var timeFormat = "24"
    @AppStorage(SettingsKeys.calendarShowCompleted) private var calendarShowCompleted = false
    @AppStorage(SettingsKeys.calendarDefaultView) private var calendarDefaultViewRaw = "month"
    @AppStorage(SettingsKeys.shortcutRevision) private var shortcutRevision = 0

    @State private var anchor: Date = .now
    @State private var mode: CalendarMode = SettingsStore.calendarDefaultView.calendarMode
    @State private var multiWeekCount = 2
    @State private var newTaskDraft: CalendarNewTaskDraft?
    @State private var overflowDay: Date?
    /// The month shown in the left mini calendar. It follows `anchor` but can be
    /// paged independently so the user can browse without moving the schedule.
    @State private var miniMonthAnchor: Date = .now
    /// List visibility filters for the calendar sidebar (TickTick's list checkboxes).
    @State private var hiddenProjectIDs: Set<UUID> = []
    @State private var hideInbox = false

    private var calendar: Calendar { Calendar.veyraCurrent }
    private let hourHeight: CGFloat = 48
    private let gutterWidth: CGFloat = 48

    // MARK: Visible range

    private var anchorDay: Date { calendar.startOfDay(for: anchor) }

    private var startOfWeek: Date {
        CalendarLayout.startOfWeek(for: anchor, calendar: calendar)
    }

    private var visibleDays: [Date] {
        CalendarLayout.days(for: mode, anchor: anchor, weekCount: multiWeekCount, calendar: calendar)
    }

    private var yearMonths: [Date] {
        CalendarLayout.yearMonths(containing: anchor, calendar: calendar)
    }

    /// One pass over the active tasks, built once per render (DESIGN §4.5 performance
    /// rule). Trash, Won't Do and hidden-list tasks are filtered inside the helper, so
    /// every mode (month, week, 3-day, day, agenda, year, multi-week) agrees.
    private var taskIndex: [Date: [TaskItem]] {
        CalendarLayout.taskIndex(
            model.activeTasks,
            showCompleted: model.showCompleted || calendarShowCompleted,
            hiddenProjectIDs: hiddenProjectIDs,
            hideInbox: hideInbox,
            calendar: calendar
        )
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
        GeometryReader { geometry in
            let index = taskIndex
            HStack(spacing: 0) {
                // TickTick's calendar is a three-pane layout: mini month + list
                // checkboxes on the left, schedule in the middle, task detail on the
                // right (the detail pane is owned by `ContentView`).
                if CalendarLayout.showsSidebar(width: geometry.size.width) {
                    CalendarSidebar(
                        anchor: $anchor,
                        miniMonthAnchor: $miniMonthAnchor,
                        mode: $mode,
                        hiddenProjectIDs: $hiddenProjectIDs,
                        hideInbox: $hideInbox,
                        index: index
                    )
                    Divider()
                }
                mainArea(index)
            }
        }
        .background(VeyraTheme.windowBackground)
        .navigationTitle("calendar.title")
        .sheet(item: $newTaskDraft) { draft in
            CalendarNewTaskSheet(draft: draft)
                .environmentObject(model)
        }
        .onChange(of: anchor) { _, newAnchor in
            miniMonthAnchor = newAnchor
        }
        .onChange(of: calendarDefaultViewRaw) { _, newValue in
            if let view = CalendarDefaultView(rawValue: newValue) {
                mode = view.calendarMode
            }
        }
    }

    /// The schedule pane: mode header plus the active mode's grid.
    private func mainArea(_ index: [Date: [TaskItem]]) -> some View {
        VStack(spacing: 0) {
            header
            Divider().opacity(0.5)

            switch mode {
            case .year:
                yearGrid(index)
            case .month:
                monthGrid(index)
            case .multiWeek:
                multiWeekGrid(index)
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
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 10) {
            Button {
                shift(-1)
            } label: {
                Image(systemName: "chevron.left")
                    .font(VeyraFont.scaled(11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(Color.primary.opacity(0.05)))
            }
            .buttonStyle(.plain)
            .veyraShortcut("navigation.calendarPrevious", default: "cmd+leftArrow", revision: shortcutRevision)
            .accessibilityLabel(Text("calendar.previousMonth"))

            Text(title)
                .font(VeyraFont.scaled(14, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .layoutPriority(1)
                .frame(minWidth: 120, alignment: .leading)
                .accessibilityAddTraits(.isHeader)

            Button {
                shift(1)
            } label: {
                Image(systemName: "chevron.right")
                    .font(VeyraFont.scaled(11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(Color.primary.opacity(0.05)))
            }
            .buttonStyle(.plain)
            .veyraShortcut("navigation.calendarNext", default: "cmd+rightArrow", revision: shortcutRevision)
            .accessibilityLabel(Text("calendar.nextMonth"))

            Spacer(minLength: 8)

            Button("calendar.today") {
                anchor = .now
            }
            .controlSize(.small)
            .buttonStyle(.bordered)
            .veyraShortcut("navigation.calendarToday", default: "cmd+t", revision: shortcutRevision)
            .disabled(todayIsVisible)

            if mode == .multiWeek {
                weekCountPicker
            }

            Picker("calendar.viewMode", selection: $mode) {
                ForEach(CalendarMode.pickerCases) { mode in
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
                    isAllDay: mode == .month || mode == .agenda || mode == .year || mode == .multiWeek
                )
            } label: {
                Image(systemName: "plus")
                    .font(VeyraFont.scaled(11, weight: .semibold))
                    .foregroundStyle(VeyraTheme.accent)
                    .frame(width: 24, height: 24)
                    .background(Circle().fill(VeyraTheme.accentSoft))
            }
            .buttonStyle(.plain)
            .veyraShortcut("navigation.calendarNewTask", default: "cmd+shift+n", revision: shortcutRevision)
            .help(VeyraL10n.text("calendar.newTask", en: "New task on this date", zh: "在此日期新建任务"))
            .accessibilityLabel(Text(VeyraL10n.text("calendar.newTask", en: "New task", zh: "新建任务")))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    private var weekCountPicker: some View {
        Picker(
            VeyraL10n.text("calendar.weeks", en: "Weeks", zh: "周数"),
            selection: $multiWeekCount
        ) {
            ForEach([2, 3, 4], id: \.self) { count in
                Text(weekCountTitle(count)).tag(count)
            }
        }
        .pickerStyle(.menu)
        .fixedSize()
        .accessibilityLabel(Text(VeyraL10n.text("calendar.weeks", en: "Weeks", zh: "周数")))
    }

    private func weekCountTitle(_ count: Int) -> String {
        VeyraL10n.text(
            "calendar.weeks.\(count)",
            en: "\(count) Weeks",
            zh: "\(count) 周"
        )
    }

    private var todayIsVisible: Bool {
        CalendarLayout.containsToday(
            mode: mode,
            anchor: anchor,
            days: visibleDays,
            calendar: calendar
        )
    }

    private var title: String {
        switch mode {
        case .year:
            return anchor.formatted(.dateTime.year())
        case .month:
            return anchor.formatted(.dateTime.month(.wide).year())
        case .day:
            return anchorDay.formatted(date: .complete, time: .omitted)
        case .week, .multiWeek, .threeDay, .agenda:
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
        anchor = CalendarLayout.shiftedAnchor(
            anchor,
            mode: mode,
            weekCount: multiWeekCount,
            direction: direction,
            calendar: calendar
        )
    }

    // MARK: Reschedule (drag & drop)

    /// Day-level drop (month / year / multi-week cells and the all-day row).
    private func reschedule(_ task: TaskItem, to day: Date, allDay: Bool = false) {
        let result = CalendarLayout.reschedule(
            due: task.dueDate,
            start: task.startDate,
            isAllDay: task.isAllDay,
            to: day,
            forceAllDay: allDay,
            calendar: calendar
        )
        applyReschedule(task, result)
    }

    /// Timed drop (week / 3-day / day hour cells). The location inside the cell
    /// determines the minute.
    private func reschedule(_ task: TaskItem, toSlot date: Date) {
        let components = calendar.dateComponents([.hour, .minute], from: date)
        let result = CalendarLayout.reschedule(
            due: task.dueDate,
            start: task.startDate,
            isAllDay: task.isAllDay,
            to: date,
            hour: components.hour ?? 0,
            minute: components.minute ?? 0,
            calendar: calendar
        )
        applyReschedule(task, result)
    }

    private func applyReschedule(_ task: TaskItem, _ result: CalendarLayout.Reschedule) {
        model.updateTask(task, name: "Reschedule task") { edited in
            edited.dueDate = result.due
            edited.startDate = result.start
            edited.isAllDay = result.isAllDay
        }
        model.scheduleReminderIfNeeded(for: task)
        model.selectedTaskID = task.id
    }

    // MARK: Weekday symbols

    private var weekdaySymbols: [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        return (0..<7).map { symbols[(calendar.firstWeekday - 1 + $0) % 7] }
    }

    // MARK: Year

    private func yearGrid(_ index: [Date: [TaskItem]]) -> some View {
        ScrollView {
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 210, maximum: 320), spacing: 16)],
                spacing: 16
            ) {
                ForEach(yearMonths, id: \.self) { month in
                    YearMonthView(
                        month: month,
                        index: index,
                        onSelectMonth: { date in
                            anchor = date
                            mode = .month
                        },
                        onDropTask: { task, date in
                            reschedule(task, to: date)
                        }
                    )
                }
            }
            .padding(16)
        }
    }

    // MARK: Month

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
                            .font(VeyraFont.scaled(10, weight: .semibold))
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
                            },
                            onDropTask: { task, date in
                                reschedule(task, to: date)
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
                        .font(VeyraFont.scaled(9, weight: .medium))
                        .foregroundStyle(.tertiary)
                        .padding(.trailing, 4)
                        .frame(width: gutterWidth, alignment: .trailing)
                    ForEach(days, id: \.self) { day in
                        AllDayCell(
                            day: day,
                            tasks: allDayTasks(on: day, index: index),
                            onDropTask: { task, date in
                                reschedule(task, to: date, allDay: true)
                            }
                        )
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
                                },
                                onDropTask: { task, date in
                                    reschedule(task, toSlot: date)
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
                .font(VeyraFont.scaled(9, weight: .semibold))
                .foregroundStyle(isToday ? VeyraTheme.accent : .secondary)
                .lineLimit(1)
                .fixedSize()

            Text(day.formatted(.dateTime.day()))
                .font(VeyraFont.scaled(12, weight: isToday ? .bold : .medium).monospacedDigit())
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

    // MARK: Multi-week

    private func multiWeekGrid(_ index: [Date: [TaskItem]]) -> some View {
        let days = visibleDays
        let weeks = stride(from: 0, to: days.count, by: 7).map {
            Array(days[$0..<min($0 + 7, days.count)])
        }

        return VStack(spacing: 0) {
            HStack(spacing: 0) {
                ForEach(weekdaySymbols, id: \.self) { symbol in
                    Text(symbol)
                        .font(VeyraFont.scaled(9, weight: .semibold))
                        .foregroundStyle(.tertiary)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)

            Divider().opacity(0.5)

            VStack(spacing: 6) {
                ForEach(Array(weeks.enumerated()), id: \.offset) { _, week in
                    MultiWeekRow(
                        days: week,
                        index: index,
                        onSelect: { model.selectedTaskID = $0.id },
                        onCreate: { newTaskDraft = CalendarNewTaskDraft(date: $0, isAllDay: true) },
                        onDropTask: { task, date in
                            reschedule(task, to: date)
                        }
                    )
                    .frame(maxHeight: .infinity)
                }
            }
            .frame(maxHeight: .infinity)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .frame(maxHeight: .infinity)
    }
}

// MARK: - Calendar sidebar (mini month + list filters)

/// TickTick's calendar left pane: a mini month for navigation and the list
/// checkboxes that decide which lists appear in the schedule.
private struct CalendarSidebar: View {
    @EnvironmentObject private var model: AppModel

    @Binding var anchor: Date
    @Binding var miniMonthAnchor: Date
    @Binding var mode: CalendarMode
    @Binding var hiddenProjectIDs: Set<UUID>
    @Binding var hideInbox: Bool
    let index: [Date: [TaskItem]]

    private var calendar: Calendar { Calendar.veyraCurrent }

    private var miniDays: [Date] {
        CalendarLayout.monthGrid(containing: miniMonthAnchor, calendar: calendar)
    }

    private var weekdaySymbols: [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        return (0..<7).map { symbols[(calendar.firstWeekday - 1 + $0) % 7] }
    }

    private var allListsVisible: Bool {
        hiddenProjectIDs.isEmpty && !hideInbox
    }

    var body: some View {
        VStack(spacing: 0) {
            miniMonthHeader
            miniMonthGrid
            Divider().opacity(0.5)
            listsSection
        }
        .frame(width: 220)
        .background(
            VeyraTheme.windowBackground
                .overlay(Color.primary.opacity(0.015))
        )
    }

    // MARK: Mini month

    private var miniMonthHeader: some View {
        VStack(spacing: 6) {
            HStack(spacing: 4) {
                Button {
                    shiftMiniMonth(-1)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(VeyraFont.scaled(9, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 20, height: 20)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("calendar.previousMonth"))

                Spacer(minLength: 0)

                Text(miniMonthAnchor.formatted(.dateTime.month(.abbreviated).year()))
                    .font(VeyraFont.scaled(11, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .accessibilityAddTraits(.isHeader)

                Spacer(minLength: 0)

                Button {
                    shiftMiniMonth(1)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(VeyraFont.scaled(9, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 20, height: 20)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("calendar.nextMonth"))
            }

            HStack {
                Spacer(minLength: 0)
                Button("calendar.today") {
                    selectDay(.now)
                }
                .controlSize(.small)
                .buttonStyle(.bordered)
                .font(VeyraFont.scaled(10))
            }
        }
        .padding(.horizontal, 10)
        .padding(.top, 10)
        .padding(.bottom, 6)
    }

    private var miniMonthGrid: some View {
        let days = miniDays

        return VStack(spacing: 2) {
            HStack(spacing: 2) {
                ForEach(weekdaySymbols, id: \.self) { symbol in
                    Text(symbol)
                        .font(VeyraFont.scaled(8, weight: .medium))
                        .foregroundStyle(.tertiary)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, 8)

            VStack(spacing: 1) {
                ForEach(0..<6, id: \.self) { row in
                    HStack(spacing: 1) {
                        ForEach(0..<7, id: \.self) { column in
                            let day = days[row * 7 + column]
                            MiniMonthDayCell(
                                date: day,
                                isCurrentMonth: calendar.isDate(day, equalTo: miniMonthAnchor, toGranularity: .month),
                                taskCount: (index[calendar.startOfDay(for: day)] ?? []).count,
                                isSelected: calendar.isDate(day, inSameDayAs: anchor),
                                isToday: calendar.isDateInToday(day),
                                action: { selectDay(day) }
                            )
                        }
                    }
                }
            }
            .padding(.horizontal, 8)
        }
        .padding(.bottom, 8)
    }

    private func shiftMiniMonth(_ direction: Int) {
        miniMonthAnchor = calendar.date(
            byAdding: .month,
            value: direction,
            to: miniMonthAnchor
        ) ?? miniMonthAnchor
    }

    private func selectDay(_ day: Date) {
        anchor = day
        miniMonthAnchor = day
        if mode == .year { mode = .month }
    }

    // MARK: List filters

    private var listsSection: some View {
        let counts = taskCounts

        return ScrollView {
            VStack(alignment: .leading, spacing: 2) {
                Text("sidebar.projects")
                    .font(VeyraFont.scaled(9, weight: .semibold))
                    .foregroundStyle(.tertiary)
                    .padding(.horizontal, 10)
                    .padding(.top, 8)
                    .padding(.bottom, 4)
                    .accessibilityAddTraits(.isHeader)

                Toggle(isOn: allListsBinding) {
                    Text("filter.match.all")
                        .font(VeyraFont.scaled(11))
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .toggleStyle(.checkbox)
                .padding(.horizontal, 10)

                Divider().opacity(0.5).padding(.vertical, 4)

                Toggle(isOn: inboxBinding) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(VeyraTheme.accent)
                            .frame(width: 7, height: 7)
                        Text("sidebar.inbox")
                            .font(VeyraFont.scaled(11))
                            .lineLimit(1)
                        Spacer(minLength: 0)
                        Text("\(counts[nil] ?? 0)")
                            .font(VeyraFont.scaled(9).monospacedDigit())
                            .foregroundStyle(.tertiary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .toggleStyle(.checkbox)
                .padding(.horizontal, 10)

                ForEach(model.projects, id: \.id) { project in
                    Toggle(isOn: projectBinding(project.id)) {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(VeyraTheme.projectColor(project.colorHex))
                                .frame(width: 7, height: 7)
                            Text(project.name)
                                .font(VeyraFont.scaled(11))
                                .lineLimit(1)
                            Spacer(minLength: 0)
                            Text("\(counts[project.id] ?? 0)")
                                .font(VeyraFont.scaled(9).monospacedDigit())
                                .foregroundStyle(.tertiary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .toggleStyle(.checkbox)
                    .padding(.horizontal, 10)
                }
            }
            .padding(.bottom, 10)
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    /// Counts are independent of the checkbox state: a hidden list still shows how
    /// many tasks it contains, so the user knows what re-enabling it will reveal.
    private var taskCounts: [UUID?: Int] {
        var counts: [UUID?: Int] = [:]
        for task in model.activeTasks {
            guard !task.isTrashed, task.status != .wontDo else { continue }
            if task.isCompleted && !model.showCompleted { continue }
            counts[task.projectID, default: 0] += 1
        }
        return counts
    }

    private var allListsBinding: Binding<Bool> {
        Binding(
            get: { allListsVisible },
            set: { visible in
                if visible {
                    hiddenProjectIDs.removeAll()
                    hideInbox = false
                } else {
                    hiddenProjectIDs = Set(model.projects.map(\.id))
                    hideInbox = true
                }
            }
        )
    }

    private var inboxBinding: Binding<Bool> {
        Binding(
            get: { !hideInbox },
            set: { hideInbox = !$0 }
        )
    }

    private func projectBinding(_ id: UUID) -> Binding<Bool> {
        Binding(
            get: { !hiddenProjectIDs.contains(id) },
            set: { visible in
                if visible {
                    hiddenProjectIDs.remove(id)
                } else {
                    hiddenProjectIDs.insert(id)
                }
            }
        )
    }
}

private struct MiniMonthDayCell: View {
    let date: Date
    let isCurrentMonth: Bool
    let taskCount: Int
    let isSelected: Bool
    let isToday: Bool
    let action: () -> Void

    private var hasTasks: Bool { taskCount > 0 }

    var body: some View {
        VStack(spacing: 1) {
            Text(String(Calendar.current.component(.day, from: date)))
                .font(VeyraFont.scaled(9.5, weight: isToday || isSelected ? .bold : .regular).monospacedDigit())
                .foregroundStyle(
                    isToday
                        ? Color.white
                        : (isCurrentMonth ? Color.primary : Color.secondary.opacity(0.5))
                )
                .frame(width: 20, height: 20)
                .background(
                    Circle().fill(
                        isToday ? VeyraTheme.accent
                            : (isSelected ? VeyraTheme.accentSoft : Color.clear)
                    )
                )
                .overlay(
                    Circle().stroke(
                        isSelected && !isToday ? VeyraTheme.accent : Color.clear,
                        lineWidth: 1
                    )
                )

            Circle()
                .fill(hasTasks ? VeyraTheme.accent : Color.clear)
                .frame(width: 3, height: 3)
        }
        .frame(maxWidth: .infinity, minHeight: 26)
        .contentShape(Rectangle())
        .onTapGesture(perform: action)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            String(
                format: String(localized: "calendar.day.accessibility.format"),
                date.formatted(date: .complete, time: .omitted),
                taskCount
            )
        )
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Year view

private struct YearMonthView: View {
    @EnvironmentObject private var model: AppModel
    let month: Date
    let index: [Date: [TaskItem]]
    let onSelectMonth: (Date) -> Void
    let onDropTask: (TaskItem, Date) -> Void

    private var calendar: Calendar { Calendar.veyraCurrent }
    private var isCurrentMonth: Bool {
        calendar.isDate(month, equalTo: .now, toGranularity: .month)
    }

    private var days: [Date] {
        CalendarLayout.monthGrid(forMonth: month, calendar: calendar)
    }

    private var weekdaySymbols: [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        return (0..<7).map { symbols[(calendar.firstWeekday - 1 + $0) % 7] }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Button {
                onSelectMonth(month)
            } label: {
                Text(month.formatted(.dateTime.month(.wide)))
                    .font(VeyraFont.scaled(11.5, weight: .semibold))
                    .foregroundStyle(isCurrentMonth ? VeyraTheme.accent : Color.primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(.isHeader)

            HStack(spacing: 0) {
                ForEach(weekdaySymbols, id: \.self) { symbol in
                    Text(symbol)
                        .font(VeyraFont.scaled(7.5, weight: .medium))
                        .foregroundStyle(.tertiary)
                        .frame(maxWidth: .infinity)
                }
            }

            VStack(spacing: 1) {
                ForEach(0..<6, id: \.self) { row in
                    HStack(spacing: 1) {
                        ForEach(0..<7, id: \.self) { column in
                            let date = days[row * 7 + column]
                            YearDayCell(
                                date: date,
                                isCurrentMonth: calendar.isDate(date, equalTo: month, toGranularity: .month),
                                tasks: tasks(on: date),
                                onSelect: { onSelectMonth(date) },
                                onDropTask: onDropTask
                            )
                        }
                    }
                }
            }
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(VeyraTheme.cardBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(
                    isCurrentMonth ? VeyraTheme.accent.opacity(0.45) : VeyraTheme.separator,
                    lineWidth: isCurrentMonth ? 1 : 0.5
                )
        )
    }

    private func tasks(on day: Date) -> [TaskItem] {
        index[calendar.startOfDay(for: day)] ?? []
    }
}

private struct YearDayCell: View {
    @EnvironmentObject private var model: AppModel
    let date: Date
    let isCurrentMonth: Bool
    let tasks: [TaskItem]
    let onSelect: () -> Void
    let onDropTask: (TaskItem, Date) -> Void

    @State private var isDropTargeted = false

    private var isToday: Bool { Calendar.current.isDateInToday(date) }

    var body: some View {
        VStack(spacing: 1) {
            Text(String(Calendar.current.component(.day, from: date)))
                .font(VeyraFont.scaled(8, weight: isToday ? .bold : .regular).monospacedDigit())
                .foregroundStyle(
                    isToday
                        ? Color.white
                        : (isCurrentMonth ? Color.primary : Color.secondary.opacity(0.55))
                )
                .frame(width: 14, height: 14)
                .background(Circle().fill(isToday ? VeyraTheme.accent : Color.clear))

            HStack(spacing: 1.5) {
                ForEach(tasks.prefix(3), id: \.id) { task in
                    Circle()
                        .fill(dotColor(task))
                        .frame(width: 2.5, height: 2.5)
                }
            }
            .frame(height: 3)

            Text(tasks.count > 3 ? "+\(tasks.count - 3)" : " ")
                .font(VeyraFont.scaled(6.5, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .frame(height: 7)
        }
        .frame(maxWidth: .infinity, minHeight: 24)
        .background(
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(isDropTargeted ? VeyraTheme.accentSoft : Color.clear)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .stroke(isDropTargeted ? VeyraTheme.accent : Color.clear, lineWidth: 1)
        )
        .contentShape(Rectangle())
        .onTapGesture(perform: onSelect)
        .modifier(
            TaskDropModifier(isTargeted: $isDropTargeted) { id, _ in
                guard let task = model.tasks.first(where: { $0.id == id }) else { return }
                onDropTask(task, date)
            }
        )
        .contextMenu {
            if tasks.isEmpty {
                Text(VeyraL10n.text("calendar.task.noTasks", en: "No tasks", zh: "暂无任务"))
            } else {
                ForEach(tasks, id: \.id) { task in
                    Menu(task.title) {
                        CalendarTaskMenu(task: task)
                    }
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            String(
                format: String(localized: "calendar.day.accessibility.format"),
                date.formatted(date: .complete, time: .omitted),
                tasks.count
            )
        )
        .accessibilityAddTraits(.isButton)
    }

    private func dotColor(_ task: TaskItem) -> Color {
        if let projectID = task.projectID,
           let project = model.projects.first(where: { $0.id == projectID }) {
            return VeyraTheme.projectColor(project.colorHex)
        }
        return VeyraTheme.accent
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
    let onDropTask: (TaskItem, Date) -> Void

    @State private var isHovering = false
    @State private var isDropTargeted = false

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
                .font(VeyraFont.scaled(11.5, weight: isToday ? .bold : .medium).monospacedDigit())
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
                            .font(VeyraFont.scaled(9, weight: .medium))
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
                            .font(VeyraFont.scaled(9, weight: .semibold))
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
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(isDropTargeted ? VeyraTheme.accent : Color.clear, lineWidth: 1.5)
        )
        .contentShape(Rectangle())
        // REQ-CAL-006 AC-2: a single click only selects the day, a double click creates.
        .onTapGesture(count: 2) { _ in onCreate() }
        .onHover { isHovering = $0 }
        .modifier(
            TaskDropModifier(isTargeted: $isDropTargeted) { id, _ in
                guard let task = model.tasks.first(where: { $0.id == id }) else { return }
                onDropTask(task, date)
            }
        )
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

// MARK: - All-day cell

private struct AllDayCell: View {
    @EnvironmentObject private var model: AppModel
    let day: Date
    let tasks: [TaskItem]
    let onDropTask: (TaskItem, Date) -> Void

    @State private var isDropTargeted = false

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(tasks.prefix(3), id: \.id) { task in
                CalendarChip(task: task, showsTime: false, compact: true)
            }
            if tasks.count > 3 {
                Text("+\(tasks.count - 3)")
                    .font(VeyraFont.scaled(8.5, weight: .medium))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 2)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(isDropTargeted ? VeyraTheme.accentSoft.opacity(0.7) : Color.clear)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .stroke(isDropTargeted ? VeyraTheme.accent : Color.clear, lineWidth: 1.5)
        )
        .contentShape(Rectangle())
        .modifier(
            TaskDropModifier(isTargeted: $isDropTargeted) { id, _ in
                guard let task = model.tasks.first(where: { $0.id == id }) else { return }
                onDropTask(task, day)
            }
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel(
            String(
                format: String(localized: "calendar.day.accessibility.format"),
                day.formatted(date: .complete, time: .omitted),
                tasks.count
            )
        )
    }
}

// MARK: - Multi-week

private struct MultiWeekRow: View {
    let days: [Date]
    let index: [Date: [TaskItem]]
    let onSelect: (TaskItem) -> Void
    let onCreate: (Date) -> Void
    let onDropTask: (TaskItem, Date) -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 4) {
            ForEach(days, id: \.self) { day in
                MultiWeekDayCell(
                    day: day,
                    tasks: tasks(on: day),
                    onSelect: onSelect,
                    onCreate: { onCreate(day) },
                    onDropTask: onDropTask
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private func tasks(on day: Date) -> [TaskItem] {
        (index[Calendar.current.startOfDay(for: day)] ?? []).sorted { lhs, rhs in
            let left = lhs.dueDate ?? .distantPast
            let right = rhs.dueDate ?? .distantPast
            if left != right { return left < right }
            return lhs.createdAt < rhs.createdAt
        }
    }
}

private struct MultiWeekDayCell: View {
    @EnvironmentObject private var model: AppModel
    let day: Date
    let tasks: [TaskItem]
    let onSelect: (TaskItem) -> Void
    let onCreate: () -> Void
    let onDropTask: (TaskItem, Date) -> Void

    @State private var isHovering = false
    @State private var isDropTargeted = false

    private var calendar: Calendar { Calendar.veyraCurrent }
    private var isToday: Bool { calendar.isDateInToday(day) }
    private var isWeekend: Bool {
        [1, 7].contains(calendar.component(.weekday, from: day))
    }

    private var background: Color {
        if isToday { return VeyraTheme.accentSoft.opacity(0.65) }
        if isWeekend { return Color.primary.opacity(0.025) }
        return Color.primary.opacity(0.012)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Text(String(calendar.component(.day, from: day)))
                    .font(VeyraFont.scaled(10.5, weight: isToday ? .bold : .medium).monospacedDigit())
                    .foregroundStyle(isToday ? Color.white : Color.primary)
                    .frame(width: 17, height: 17)
                    .background(Circle().fill(isToday ? VeyraTheme.accent : Color.clear))

                Text(day.formatted(.dateTime.weekday(.abbreviated)))
                    .font(VeyraFont.scaled(8.5, weight: .medium))
                    .foregroundStyle(isToday ? VeyraTheme.accent : Color.secondary)
                    .lineLimit(1)

                Spacer(minLength: 0)
            }

            ForEach(tasks.prefix(4), id: \.id) { task in
                CalendarChip(task: task, showsTime: !task.isAllDay, compact: true) {
                    onSelect(task)
                }
            }

            if tasks.count > 4 {
                Text("+\(tasks.count - 4)")
                    .font(VeyraFont.scaled(8.5, weight: .medium))
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)
        }
        .padding(4)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(isHovering ? Color.primary.opacity(0.05) : background)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .stroke(isDropTargeted ? VeyraTheme.accent : Color.clear, lineWidth: 1.5)
        )
        .overlay(alignment: .top) { nowLine }
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { _ in onCreate() }
        .onHover { isHovering = $0 }
        .modifier(
            TaskDropModifier(isTargeted: $isDropTargeted) { id, _ in
                guard let task = model.tasks.first(where: { $0.id == id }) else { return }
                onDropTask(task, day)
            }
        )
        .animation(.easeOut(duration: 0.14), value: isHovering)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(
            String(
                format: String(localized: "calendar.day.accessibility.format"),
                day.formatted(date: .complete, time: .omitted),
                tasks.count
            )
        )
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(Text(VeyraL10n.text("calendar.addCell.hint", en: "Creates an all-day task", zh: "新建一个全天任务")))
    }

    /// Red current-time line at the wall-clock fraction of the day. The row is not
    /// inside a `ScrollView`, so a `GeometryReader` + `position` overlay is reliable.
    @ViewBuilder
    private var nowLine: some View {
        if isToday {
            GeometryReader { geometry in
                let components = calendar.dateComponents([.hour, .minute], from: .now)
                let minuteOfDay = (components.hour ?? 0) * 60 + (components.minute ?? 0)
                let y = geometry.size.height * CGFloat(minuteOfDay) / 1440

                Rectangle()
                    .fill(Color.red)
                    .frame(height: 1.5)
                    .position(x: geometry.size.width / 2, y: y)
            }
            .allowsHitTesting(false)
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
                .font(VeyraFont.scaled(12, weight: .semibold))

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
                .font(VeyraFont.scaled(11, weight: .medium))
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            .foregroundStyle(VeyraTheme.accent)
        }
        .padding(10)
        .frame(width: 260)
    }
}

// MARK: - Task chip actions

/// Everything the calendar task context menu can do.
///
/// A value type (not a closure) so the menu stays a thin wrapper and the behaviour
/// is unit-testable without spinning up a SwiftUI menu.
enum CalendarTaskAction: Equatable, Sendable {
    /// Complete, reopen, or reopen a Won't Do task — whichever applies.
    case toggleCompletion
    case dueToday
    case dueTomorrow
    /// `nil` moves the task to the Inbox.
    case move(UUID?)
    case delete
    case openDetail

    func title(for task: TaskItem) -> String {
        switch self {
        case .toggleCompletion:
            if task.status == .wontDo {
                return String(localized: "task.wontDo.reopen")
            }
            return task.isCompleted
                ? VeyraL10n.text("task.row.incomplete", en: "Reopen", zh: "重新打开")
                : VeyraL10n.text("task.row.complete", en: "Complete", zh: "完成")
        case .dueToday:
            return String(localized: "task.due.today")
        case .dueTomorrow:
            return String(localized: "task.due.tomorrow")
        case .move:
            return VeyraL10n.text("task.moveTo", en: "Move to", zh: "移动到")
        case .delete:
            return String(localized: "action.delete")
        case .openDetail:
            return VeyraL10n.text("calendar.task.openDetail", en: "Open Detail", zh: "打开详情")
        }
    }

    /// SF Symbol for the menu item. Completion is state-dependent (Reopen glyph).
    func systemImage(for task: TaskItem) -> String {
        switch self {
        case .toggleCompletion:
            task.status == .wontDo || task.isCompleted
                ? "arrow.uturn.backward.circle"
                : "checkmark.circle"
        case .dueToday: "sun.max"
        case .dueTomorrow: "arrow.right.circle"
        case .move: "folder"
        case .delete: "trash"
        case .openDetail: "sidebar.right"
        }
    }

    /// Applies the action through the same undoable `AppModel` paths the task list
    /// uses, so a calendar edit lands on the undo stack exactly like a list edit.
    @MainActor
    func apply(to task: TaskItem, model: AppModel) {
        switch self {
        case .toggleCompletion:
            if task.status == .wontDo {
                model.setWontDo(false, for: task)
            } else {
                model.toggleCompletion(task)
            }
        case .dueToday:
            TaskActions.reschedule(task, toDay: .now, model: model)
        case .dueTomorrow:
            let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: .now) ?? .now
            TaskActions.reschedule(task, toDay: tomorrow, model: model)
        case .move(let projectID):
            TaskActions.move(task, toProject: projectID, model: model)
        case .delete:
            model.requestDelete(task)
        case .openDetail:
            model.selectedTaskID = task.id
        }
    }
}

/// Right-click menu for a calendar task chip. Mirrors the task-row menu so the same
/// intent works in both surfaces (UX_FLOWS §15 / REQ-VIEW-006).
private struct CalendarTaskMenu: View {
    @EnvironmentObject private var model: AppModel
    let task: TaskItem

    var body: some View {
        Button {
            CalendarTaskAction.toggleCompletion.apply(to: task, model: model)
        } label: {
            Label(
                CalendarTaskAction.toggleCompletion.title(for: task),
                systemImage: CalendarTaskAction.toggleCompletion.systemImage(for: task)
            )
        }

        Divider()

        Button {
            CalendarTaskAction.dueToday.apply(to: task, model: model)
        } label: {
            Label(
                CalendarTaskAction.dueToday.title(for: task),
                systemImage: CalendarTaskAction.dueToday.systemImage(for: task)
            )
        }

        Button {
            CalendarTaskAction.dueTomorrow.apply(to: task, model: model)
        } label: {
            Label(
                CalendarTaskAction.dueTomorrow.title(for: task),
                systemImage: CalendarTaskAction.dueTomorrow.systemImage(for: task)
            )
        }

        Divider()

        Menu {
            Button("detail.project.inbox") {
                CalendarTaskAction.move(nil).apply(to: task, model: model)
            }
            ForEach(model.projects, id: \.id) { project in
                Button(project.name) {
                    CalendarTaskAction.move(project.id).apply(to: task, model: model)
                }
            }
        } label: {
            Label(
                CalendarTaskAction.move(nil).title(for: task),
                systemImage: CalendarTaskAction.move(nil).systemImage(for: task)
            )
        }

        Divider()

        Button {
            CalendarTaskAction.openDetail.apply(to: task, model: model)
        } label: {
            Label(
                CalendarTaskAction.openDetail.title(for: task),
                systemImage: CalendarTaskAction.openDetail.systemImage(for: task)
            )
        }

        Button(role: .destructive) {
            CalendarTaskAction.delete.apply(to: task, model: model)
        } label: {
            Label(
                CalendarTaskAction.delete.title(for: task),
                systemImage: CalendarTaskAction.delete.systemImage(for: task)
            )
        }
    }
}

// MARK: - Task chip

struct CalendarChip: View {
    @EnvironmentObject private var model: AppModel
    let task: TaskItem
    var showsTime = true
    var compact = false
    var isDraggable = true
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
            if let action {
                action()
            } else {
                // All-day and hour-grid chips have no explicit select callback; the
                // tap should still open the task in the inspector.
                model.selectedTaskID = task.id
            }
        } label: {
            HStack(spacing: 3) {
                Circle()
                    .fill(color)
                    .frame(width: 3.5, height: 3.5)

                Text(task.title)
                    .font(VeyraFont.scaled(compact ? 9 : 9.5, weight: .medium))
                    .foregroundStyle(task.isCompleted ? Color.secondary : Color.primary)
                    .strikethrough(task.isCompleted)
                    .lineLimit(1)

                Spacer(minLength: 0)

                if showsTime, let due = task.dueDate {
                    Text(due.formatted(.dateTime.hour().minute()))
                        .font(VeyraFont.scaled(8))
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
        .contextMenu {
            CalendarTaskMenu(task: task)
        }
        .modifier(CalendarDragModifier(task: task, isEnabled: isDraggable))
        .help(task.title)
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        var parts = [task.title]
        if let due = task.dueDate {
            parts.append(VeyraDateFormatting.time(due))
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
    let onDropTask: (TaskItem, Date) -> Void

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
                .font(VeyraFont.scaled(9))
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
                    onCreate: onCreate,
                    onDropTask: onDropTask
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
    let onDropTask: (TaskItem, Date) -> Void

    @State private var isDropTargeted = false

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
                        .font(VeyraFont.scaled(8.5, weight: .medium))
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
        .background(
            Rectangle()
                .fill(isDropTargeted ? VeyraTheme.accentSoft.opacity(0.6) : Color.clear)
        )
        .overlay(
            Rectangle()
                .stroke(isDropTargeted ? VeyraTheme.accent : Color.clear, lineWidth: 1.5)
        )
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { _ in
            onCreate(slotDate)
        }
        .modifier(
            TaskDropModifier(isTargeted: $isDropTargeted) { id, location in
                guard let task = model.tasks.first(where: { $0.id == id }) else { return }
                let minute = max(0, min(59, Int(location.y / hourHeight * 60)))
                let slot = calendar.date(
                    bySettingHour: hour,
                    minute: minute,
                    second: 0,
                    of: day
                ) ?? slotDate
                onDropTask(task, slot)
            }
        )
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
        let time = VeyraDateFormatting.time(slotDate)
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
                .font(VeyraFont.scaled(12, weight: .semibold))
                .foregroundStyle(isToday ? VeyraTheme.accent : Color.primary)
            Text(isTomorrow ? String(localized: "task.due.tomorrow") : day.formatted(.dateTime.month(.abbreviated).day()))
                .font(VeyraFont.scaled(12))
                .foregroundStyle(.secondary)

            Spacer()

            Button {
                onCreate(day)
            } label: {
                Image(systemName: "plus")
                    .font(VeyraFont.scaled(10, weight: .semibold))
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
                .font(VeyraFont.scaled(11))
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
                        .font(VeyraFont.scaled(12.5, weight: .medium))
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
                    .font(VeyraFont.scaled(10))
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
        .contextMenu {
            CalendarTaskMenu(task: task)
        }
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
                    .font(VeyraFont.scaled(18, weight: .semibold))
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(VeyraFont.scaled(16))
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("action.cancel"))
            }

            TextField("quickadd.placeholder", text: $title, axis: .vertical)
                .font(VeyraFont.scaled(20, weight: .semibold))
                .lineLimit(1...2)
                .textFieldStyle(.plain)
                .focused($titleFocused)
                .onSubmit(add)
                .accessibilityLabel(Text("detail.title"))

            Toggle("detail.allDay", isOn: $isAllDay)
                .toggleStyle(.checkbox)
                .font(VeyraFont.scaled(12))

            DatePicker(
                "detail.dueDate",
                selection: $dueDate,
                displayedComponents: isAllDay ? [.date] : [.date, .hourAndMinute]
            )
            .datePickerStyle(.compact)
            .font(VeyraFont.scaled(12))

            HStack(spacing: 6) {
                Text("detail.project")
                    .font(VeyraFont.scaled(12))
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
                            .font(VeyraFont.scaled(8, weight: .semibold))
                    }
                    .font(VeyraFont.scaled(11))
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
            projectID: projectID,
            reminderOffsets: SettingsStore.defaultReminderOffsets(isAllDay: isAllDay)
        )
        dismiss()
    }
}
