import XCTest
@testable import Veyra

/// REQ-UX-001 AC-1: the menu-bar Today and Calendar views are driven by small,
/// testable data sources.
@MainActor
final class M16ShellMenuBarDataTests: XCTestCase {
    private var model: AppModel!
    private var calendar: Calendar { Calendar.current }

    private var now: Date {
        calendar.date(bySettingHour: 15, minute: 0, second: 0, of: .now)!
    }

    override func setUp() async throws {
        model = AppModel(inMemory: true, autoPurgeTrash: false)
    }

    @discardableResult
    private func add(
        _ title: String,
        dueDate: Date? = nil,
        isAllDay: Bool = false,
        completed: Bool = false,
        trashed: Bool = false
    ) -> TaskItem {
        model.addTask(title: title, dueDate: dueDate, isAllDay: isAllDay)
        let task = model.tasks.first { $0.title == title }!
        if completed { model.toggleCompletion(task) }
        if trashed { model.softDeleteTask(task) }
        return task
    }

    private func day(_ offset: Int, hour: Int, minute: Int = 0) -> Date {
        let start = calendar.startOfDay(for: now)
        let day = calendar.date(byAdding: .day, value: offset, to: start)!
        return calendar.date(byAdding: .hour, value: hour, to: day)!
            .addingTimeInterval(Double(minute) * 60)
    }

    // MARK: - Today

    func testTodayIncludesOverdueAllDayAndTimedTasks() {
        add("overdue", dueDate: day(-1, hour: 9))
        add("all-day", dueDate: calendar.startOfDay(for: now), isAllDay: true)
        add("morning", dueDate: day(0, hour: 8))
        add("afternoon", dueDate: day(0, hour: 14))
        add("evening", dueDate: day(0, hour: 19))
        add("tomorrow", dueDate: day(1, hour: 10))
        add("completed", dueDate: day(0, hour: 10), completed: true)
        add("trashed", dueDate: day(0, hour: 11), trashed: true)
        add("untimed")

        let groups = MenuBarTodayDataSource.grouped(model.tasks, now: now, calendar: calendar)

        XCTAssertEqual(
            groups.map(\.group),
            [.overdue, .allDay, .morning, .afternoon, .evening],
            "groups must follow display order and omit empty buckets"
        )
        XCTAssertEqual(groups.map { $0.tasks.count }, [1, 1, 1, 1, 1])
        XCTAssertEqual(groups.first { $0.group == .overdue }?.tasks.first?.title, "overdue")
        XCTAssertEqual(groups.first { $0.group == .allDay }?.tasks.first?.title, "all-day")
        XCTAssertEqual(groups.first { $0.group == .morning }?.tasks.first?.title, "morning")
        XCTAssertEqual(groups.first { $0.group == .afternoon }?.tasks.first?.title, "afternoon")
        XCTAssertEqual(groups.first { $0.group == .evening }?.tasks.first?.title, "evening")
    }

    func testTodayGroupsUseHourBoundaries() {
        let morning = TaskItem(title: "morning", dueDate: day(0, hour: 11, minute: 59))
        let afternoon = TaskItem(title: "afternoon", dueDate: day(0, hour: 12))
        let lateAfternoon = TaskItem(title: "late", dueDate: day(0, hour: 17, minute: 59))
        let evening = TaskItem(title: "evening", dueDate: day(0, hour: 18))
        let afterMidnight = TaskItem(title: "midnight", dueDate: day(0, hour: 0, minute: 30))

        XCTAssertEqual(MenuBarTodayDataSource.group(for: morning, now: now, calendar: calendar), .morning)
        XCTAssertEqual(MenuBarTodayDataSource.group(for: afternoon, now: now, calendar: calendar), .afternoon)
        XCTAssertEqual(MenuBarTodayDataSource.group(for: lateAfternoon, now: now, calendar: calendar), .afternoon)
        XCTAssertEqual(MenuBarTodayDataSource.group(for: evening, now: now, calendar: calendar), .evening)
        XCTAssertEqual(MenuBarTodayDataSource.group(for: afterMidnight, now: now, calendar: calendar), .morning)
    }

    func testTodayIncludesTasksDueLaterToday() {
        add("later", dueDate: day(0, hour: 23, minute: 30))
        let visible = MenuBarTodayDataSource.visibleTasks(model.tasks, now: now, calendar: calendar)
        XCTAssertEqual(visible.map(\.title), ["later"])
    }

    func testTodayEmptyWhenNothingIsDue() {
        XCTAssertTrue(MenuBarTodayDataSource.grouped(model.tasks, now: now, calendar: calendar).isEmpty)
    }

    func testTodaySortsOverdueFirstThenDueDateThenPriority() {
        let low = TaskItem(title: "low", dueDate: day(0, hour: 10), priority: 1)
        let high = TaskItem(title: "high", dueDate: day(0, hour: 10), priority: 3)
        let later = TaskItem(title: "later", dueDate: day(0, hour: 12), priority: 3)
        let overdue = TaskItem(title: "overdue", dueDate: day(-1, hour: 18), priority: 0)

        let visible = MenuBarTodayDataSource.visibleTasks(
            [later, high, overdue, low],
            now: now,
            calendar: calendar
        )

        XCTAssertEqual(visible.map(\.title), ["overdue", "high", "low", "later"])
    }

    // MARK: - Mini month

    func testMonthGridHas42CellsAndRespectsWeekStart() throws {
        var monday = Calendar(identifier: .gregorian)
        monday.firstWeekday = 2
        monday.timeZone = .current

        let anchor = try XCTUnwrap(monday.date(from: DateComponents(year: 2026, month: 11, day: 15)))
        let days = MenuBarCalendarModel.days(anchor: anchor, tasks: [], calendar: monday)

        XCTAssertEqual(days.count, 42)
        XCTAssertEqual(
            monday.startOfDay(for: days[0].date),
            monday.date(from: DateComponents(year: 2026, month: 10, day: 26))
        )
        XCTAssertEqual(days.filter(\.isCurrentMonth).count, 30)
        XCTAssertTrue(days.filter(\.isToday).allSatisfy { monday.isDate($0.date, inSameDayAs: .now) })

        var sunday = Calendar(identifier: .gregorian)
        sunday.firstWeekday = 1
        sunday.timeZone = .current
        let sundayDays = MenuBarCalendarModel.days(anchor: anchor, tasks: [], calendar: sunday)
        XCTAssertEqual(
            sunday.startOfDay(for: sundayDays[0].date),
            sunday.date(from: DateComponents(year: 2026, month: 11, day: 1))
        )
    }

    func testTaskCountsAndSelectedDayTasks() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        calendar.timeZone = .current
        let anchor = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 11, day: 15)))
        let nextDay = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 11, day: 16)))

        let first = TaskItem(title: "first", dueDate: anchor)
        let second = TaskItem(title: "second", dueDate: nextDay)
        let done = TaskItem(title: "done", completedAt: .now, dueDate: anchor)

        let counts = MenuBarCalendarModel.taskCounts(tasks: [first, second, done], calendar: calendar)
        XCTAssertEqual(counts[calendar.startOfDay(for: anchor)], 1)
        XCTAssertEqual(counts[calendar.startOfDay(for: nextDay)], 1)

        let onAnchor = MenuBarCalendarModel.tasks(on: anchor, tasks: [first, second, done], calendar: calendar)
        XCTAssertEqual(onAnchor.map(\.title), ["first"])
    }

    func testMonthTitleIsNotEmpty() {
        XCTAssertFalse(MenuBarCalendarModel.monthTitle(now).isEmpty)
    }

    // MARK: - Focus

    func testFocusStatusCopy() {
        XCTAssertEqual(MenuBarFocusPresentation.statusText(phase: .idle, isBreak: false), FocusL10n.statusReady)
        XCTAssertEqual(MenuBarFocusPresentation.statusText(phase: .idle, isBreak: true), FocusL10n.statusBreakReady)
        XCTAssertEqual(MenuBarFocusPresentation.statusText(phase: .running, isBreak: false), FocusL10n.statusFocusing)
        XCTAssertEqual(MenuBarFocusPresentation.statusText(phase: .running, isBreak: true), FocusL10n.statusBreaking)
        XCTAssertEqual(MenuBarFocusPresentation.statusText(phase: .paused, isBreak: false), FocusL10n.statusPaused)
        XCTAssertEqual(MenuBarFocusPresentation.statusText(phase: .finished, isBreak: false), FocusL10n.statusFinished)

        XCTAssertEqual(
            Set([
                MenuBarFocusPresentation.statusText(phase: .idle, isBreak: false),
                MenuBarFocusPresentation.statusText(phase: .running, isBreak: false),
                MenuBarFocusPresentation.statusText(phase: .paused, isBreak: false),
                MenuBarFocusPresentation.statusText(phase: .finished, isBreak: false)
            ]).count,
            4
        )
    }

    func testFocusPrimaryControl() {
        XCTAssertEqual(MenuBarFocusPresentation.primaryControl(for: .idle), .start)
        XCTAssertEqual(MenuBarFocusPresentation.primaryControl(for: .running), .pause)
        XCTAssertEqual(MenuBarFocusPresentation.primaryControl(for: .paused), .resume)
        XCTAssertEqual(MenuBarFocusPresentation.primaryControl(for: .finished), .start)
    }

    func testFocusCompletionAvailability() {
        XCTAssertFalse(MenuBarFocusPresentation.canComplete(.idle))
        XCTAssertTrue(MenuBarFocusPresentation.canComplete(.running))
        XCTAssertTrue(MenuBarFocusPresentation.canComplete(.paused))
        XCTAssertFalse(MenuBarFocusPresentation.canComplete(.finished))
    }

    func testFocusModeTitlesAreDistinct() {
        let titles = FocusMode.allCases.map(MenuBarFocusPresentation.modeTitle)
        XCTAssertEqual(titles.count, 3)
        XCTAssertEqual(Set(titles).count, 3)
    }
}
