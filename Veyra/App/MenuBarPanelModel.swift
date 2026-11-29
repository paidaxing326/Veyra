import Foundation

// MARK: - Panel sections

/// The three surfaces of the menu-bar panel (REQ-UX-001).
enum MenuBarSection: String, CaseIterable, Identifiable {
    case today
    case calendar
    case focus

    var id: String { rawValue }

    var titleKey: String { "menubar.view.\(rawValue)" }
}

// MARK: - Today grouping

/// Time buckets used by the menu-bar Today view. The order is the display order.
enum MenuBarTaskGroup: String, CaseIterable, Identifiable {
    case overdue
    case allDay
    case morning
    case afternoon
    case evening

    var id: String { rawValue }

    var titleKey: String { "menubar.today.\(rawValue)" }
}

struct MenuBarTaskGrouping: Identifiable {
    let group: MenuBarTaskGroup
    let tasks: [TaskItem]

    var id: String { group.rawValue }
}

/// Pure-ish data source for the menu-bar Today view.
///
/// It deliberately reads only `TaskItem` fields so the grouping can be unit tested
/// without constructing SwiftUI views. The view owns selection and completion.
@MainActor
enum MenuBarTodayDataSource {
    /// Incomplete, non-trashed tasks due (or starting) before the end of today.
    /// Tasks due later today are included; tasks due tomorrow are not.
    static func visibleTasks(
        _ tasks: [TaskItem],
        now: Date = .now,
        calendar: Calendar = .current
    ) -> [TaskItem] {
        let endOfToday = calendar.date(
            byAdding: .day,
            value: 1,
            to: calendar.startOfDay(for: now)
        ) ?? now

        return tasks
            .filter { task in
                guard !task.isCompleted, !task.isTrashed, task.status != .wontDo else {
                    return false
                }
                if let due = task.dueDate { return due < endOfToday }
                if let start = task.startDate { return start < endOfToday }
                return false
            }
            .sorted { lhs, rhs in
                let lhsOverdue = isOverdue(lhs, now: now, calendar: calendar)
                let rhsOverdue = isOverdue(rhs, now: now, calendar: calendar)
                if lhsOverdue != rhsOverdue { return lhsOverdue }
                let lhsDate = date(of: lhs)
                let rhsDate = date(of: rhs)
                if lhsDate != rhsDate { return lhsDate < rhsDate }
                return lhs.priority > rhs.priority
            }
    }

    /// The bucket a visible task belongs to, or `nil` when it has no date.
    static func group(
        for task: TaskItem,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> MenuBarTaskGroup? {
        guard let date = task.dueDate ?? task.startDate else { return nil }

        let startOfToday = calendar.startOfDay(for: now)
        if date < startOfToday { return .overdue }
        if task.isAllDay { return .allDay }

        switch calendar.component(.hour, from: date) {
        case 0..<12: return .morning
        case 12..<18: return .afternoon
        default: return .evening
        }
    }

    /// Visible tasks grouped in display order; empty groups are omitted.
    static func grouped(
        _ tasks: [TaskItem],
        now: Date = .now,
        calendar: Calendar = .current
    ) -> [MenuBarTaskGrouping] {
        var buckets: [MenuBarTaskGroup: [TaskItem]] = [:]
        for task in visibleTasks(tasks, now: now, calendar: calendar) {
            guard let group = group(for: task, now: now, calendar: calendar) else { continue }
            buckets[group, default: []].append(task)
        }

        return MenuBarTaskGroup.allCases.compactMap { group in
            guard let tasks = buckets[group], !tasks.isEmpty else { return nil }
            return MenuBarTaskGrouping(group: group, tasks: tasks)
        }
    }

    private static func date(of task: TaskItem) -> Date {
        task.dueDate ?? task.startDate ?? .distantFuture
    }

    private static func isOverdue(_ task: TaskItem, now: Date, calendar: Calendar) -> Bool {
        guard let date = task.dueDate ?? task.startDate else { return false }
        return date < calendar.startOfDay(for: now)
    }
}

// MARK: - Mini month

struct MenuBarCalendarDay: Identifiable, Equatable {
    let date: Date
    let isCurrentMonth: Bool
    let isToday: Bool
    let taskCount: Int

    var id: Date { date }
}

/// Date maths for the menu-bar mini month. Reuses `CalendarLayout` so the week-start
/// preference and six-row grid stay identical to the full calendar.
@MainActor
enum MenuBarCalendarModel {
    static func days(
        anchor: Date,
        tasks: [TaskItem],
        calendar: Calendar = .current
    ) -> [MenuBarCalendarDay] {
        let counts = taskCounts(tasks: tasks, calendar: calendar)
        return CalendarLayout.monthGrid(containing: anchor, calendar: calendar).map { day in
            MenuBarCalendarDay(
                date: day,
                isCurrentMonth: calendar.isDate(day, equalTo: anchor, toGranularity: .month),
                isToday: calendar.isDateInToday(day),
                taskCount: counts[calendar.startOfDay(for: day)] ?? 0
            )
        }
    }

    /// Number of active tasks touching each day. A task with both a start and a due
    /// date contributes to both days, matching the full calendar's index.
    static func taskCounts(
        tasks: [TaskItem],
        calendar: Calendar = .current
    ) -> [Date: Int] {
        var counts: [Date: Int] = [:]
        for task in tasks where isActive(task) {
            for date in [task.dueDate, task.startDate].compactMap({ $0 }) {
                counts[calendar.startOfDay(for: date), default: 0] += 1
            }
        }
        return counts
    }

    static func tasks(
        on day: Date,
        tasks: [TaskItem],
        calendar: Calendar = .current
    ) -> [TaskItem] {
        tasks
            .filter { task in
                guard isActive(task) else { return false }
                let dates = [task.dueDate, task.startDate].compactMap { $0 }
                return dates.contains { calendar.isDate($0, inSameDayAs: day) }
            }
            .sorted { lhs, rhs in
                (lhs.dueDate ?? lhs.startDate ?? .distantFuture)
                    < (rhs.dueDate ?? rhs.startDate ?? .distantFuture)
            }
    }

    static func monthTitle(
        _ anchor: Date,
        locale: Locale = .current
    ) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.setLocalizedDateFormatFromTemplate("MMM yyyy")
        return formatter.string(from: anchor)
    }

    private static func isActive(_ task: TaskItem) -> Bool {
        !task.isCompleted && !task.isTrashed && task.status != .wontDo
    }
}

// MARK: - Focus presentation

/// The primary control the menu-bar Focus view offers for a phase.
enum MenuBarFocusControl: String, CaseIterable {
    case start
    case pause
    case resume
    case complete
    case reset

    var titleKey: String {
        switch self {
        case .start: "menubar.focus.start"
        case .pause: "menubar.focus.pause"
        case .resume: "menubar.focus.resume"
        case .complete: "menubar.focus.complete"
        case .reset: "focus.reset"
        }
    }
}

/// Text and control selection for the menu-bar Focus view. Kept separate from
/// `FocusTimerCenter` so the copy can be tested without starting a timer.
@MainActor
enum MenuBarFocusPresentation {
    static func modeTitle(_ mode: FocusMode) -> String {
        switch mode {
        case .pomodoro: FocusL10n.modePomodoro
        case .stopwatch: FocusL10n.modeStopwatch
        case .countdown: FocusL10n.modeCountdown
        }
    }

    static func statusText(phase: FocusPhase, isBreak: Bool) -> String {
        switch phase {
        case .idle:
            isBreak ? FocusL10n.statusBreakReady : FocusL10n.statusReady
        case .running:
            isBreak ? FocusL10n.statusBreaking : FocusL10n.statusFocusing
        case .paused:
            FocusL10n.statusPaused
        case .finished:
            FocusL10n.statusFinished
        }
    }

    static func primaryControl(for phase: FocusPhase) -> MenuBarFocusControl {
        switch phase {
        case .idle, .finished: .start
        case .running: .pause
        case .paused: .resume
        }
    }

    static func canComplete(_ phase: FocusPhase) -> Bool {
        phase == .running || phase == .paused
    }

    static func canReset(_ phase: FocusPhase) -> Bool {
        phase != .idle
    }
}

// MARK: - Dock menu

/// Dock right-click entries in display order (REQ-UX-001).
enum DockMenuEntry: String, CaseIterable, Identifiable {
    case newTask
    case openToday
    case quit

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .newTask: "dock.newTask"
        case .openToday: "dock.openToday"
        case .quit: "dock.quit"
        }
    }

    var systemImage: String {
        switch self {
        case .newTask: "plus.circle"
        case .openToday: "sun.max"
        case .quit: "power"
        }
    }

    var title: String {
        NSLocalizedString(titleKey, comment: "")
    }

    var keyEquivalent: String {
        switch self {
        case .newTask: "n"
        case .openToday: "2"
        case .quit: "q"
        }
    }
}
