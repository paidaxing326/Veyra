import XCTest
@testable import Veyra

/// M1.3-B D1 — pure date-range and reschedule math for the calendar.
///
/// These helpers back the year view (12 month grids), the multi-week view
/// (2–4 week ranges) and drag-to-reschedule. They are Foundation-only so they can
/// be verified without constructing SwiftUI views.
final class CalendarLayoutTests: XCTestCase {

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2 // Monday, like TickTick's default
        calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        calendar.locale = Locale(identifier: "en_US")
        return calendar
    }

    private func date(
        _ year: Int,
        _ month: Int,
        _ day: Int,
        hour: Int = 12,
        minute: Int = 0
    ) -> Date {
        calendar.date(
            from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)
        )!
    }

    private func assertComponents(
        _ value: Date,
        year: Int,
        month: Int,
        day: Int,
        hour: Int? = nil,
        minute: Int? = nil,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: value)
        XCTAssertEqual(parts.year, year, file: file, line: line)
        XCTAssertEqual(parts.month, month, file: file, line: line)
        XCTAssertEqual(parts.day, day, file: file, line: line)
        if let hour { XCTAssertEqual(parts.hour, hour, file: file, line: line) }
        if let minute { XCTAssertEqual(parts.minute, minute, file: file, line: line) }
    }

    // MARK: - Month grid

    func testMonthGridAlwaysHasSixWeeks() {
        for month in 1...12 {
            let days = CalendarLayout.monthGrid(
                containing: date(2026, month, 15),
                calendar: calendar
            )
            XCTAssertEqual(days.count, 42, "month \(month) must render six weeks")
        }
    }

    func testMonthGridStartsOnTheConfiguredFirstWeekday() {
        let days = CalendarLayout.monthGrid(containing: date(2026, 6, 15), calendar: calendar)
        XCTAssertEqual(calendar.component(.weekday, from: days[0]), 2, "grid starts on Monday")
    }

    func testMonthGridIsConsecutive() {
        let days = CalendarLayout.monthGrid(containing: date(2026, 2, 1), calendar: calendar)
        for index in 1..<days.count {
            let delta = calendar.dateComponents([.day], from: days[index - 1], to: days[index]).day
            XCTAssertEqual(delta, 1, "cells must advance one day at a time")
        }
    }

    func testMonthGridContainsTheFirstOfTheMonth() {
        let days = CalendarLayout.monthGrid(containing: date(2026, 12, 20), calendar: calendar)
        XCTAssertTrue(days.contains { calendar.isDate($0, inSameDayAs: date(2026, 12, 1)) })
    }

    func testMonthGridForMonthStartsBeforeTheFirstWhenMonthStartsMidWeek() {
        let days = CalendarLayout.monthGrid(forMonth: date(2026, 7, 1), calendar: calendar)
        // 2026-07-01 is a Wednesday, so the grid starts on Monday 2026-06-29.
        assertComponents(days[0], year: 2026, month: 6, day: 29)
        XCTAssertEqual(days.count, 42)
    }

    // MARK: - Year

    func testYearMonthsReturnsTwelveFirstsOfTheSameYear() {
        let months = CalendarLayout.yearMonths(containing: date(2026, 6, 15), calendar: calendar)
        XCTAssertEqual(months.count, 12)
        for (index, month) in months.enumerated() {
            let parts = calendar.dateComponents([.year, .month, .day], from: month)
            XCTAssertEqual(parts.year, 2026)
            XCTAssertEqual(parts.month, index + 1)
            XCTAssertEqual(parts.day, 1)
        }
        for index in 1..<months.count {
            XCTAssertLessThan(months[index - 1], months[index], "months must be ascending")
        }
    }

    func testYearMonthsAcrossYearBoundary() {
        let months = CalendarLayout.yearMonths(containing: date(2026, 1, 1), calendar: calendar)
        XCTAssertEqual(calendar.component(.year, from: months[0]), 2026)
        XCTAssertEqual(calendar.component(.year, from: months[11]), 2026)
    }

    // MARK: - Multi-week

    func testMultiWeekDaysDefaultsToTwoWeeksStartingMonday() {
        let days = CalendarLayout.multiWeekDays(
            containing: date(2026, 6, 17), // Wednesday
            weekCount: 2,
            calendar: calendar
        )
        XCTAssertEqual(days.count, 14)
        assertComponents(days[0], year: 2026, month: 6, day: 15)
        assertComponents(days[13], year: 2026, month: 6, day: 28)
    }

    func testMultiWeekDaysClampsWeekCountToTwoThroughFour() {
        XCTAssertEqual(
            CalendarLayout.multiWeekDays(containing: date(2026, 6, 17), weekCount: 1, calendar: calendar).count,
            14
        )
        XCTAssertEqual(
            CalendarLayout.multiWeekDays(containing: date(2026, 6, 17), weekCount: 3, calendar: calendar).count,
            21
        )
        XCTAssertEqual(
            CalendarLayout.multiWeekDays(containing: date(2026, 6, 17), weekCount: 9, calendar: calendar).count,
            28
        )
    }

    func testMultiWeekDaysAreConsecutive() {
        let days = CalendarLayout.multiWeekDays(
            containing: date(2026, 6, 17),
            weekCount: 4,
            calendar: calendar
        )
        for index in 1..<days.count {
            let delta = calendar.dateComponents([.day], from: days[index - 1], to: days[index]).day
            XCTAssertEqual(delta, 1)
        }
    }

    // MARK: - Mode ranges

    func testDayRangePerMode() {
        let anchor = date(2026, 6, 17) // Wednesday

        XCTAssertEqual(CalendarLayout.days(for: .year, anchor: anchor, weekCount: 2, calendar: calendar).count, 0)
        XCTAssertEqual(CalendarLayout.days(for: .month, anchor: anchor, weekCount: 2, calendar: calendar).count, 42)

        let week = CalendarLayout.days(for: .week, anchor: anchor, weekCount: 2, calendar: calendar)
        XCTAssertEqual(week.count, 7)
        assertComponents(week[0], year: 2026, month: 6, day: 15)

        let threeDay = CalendarLayout.days(for: .threeDay, anchor: anchor, weekCount: 2, calendar: calendar)
        XCTAssertEqual(threeDay.count, 3)
        assertComponents(threeDay[0], year: 2026, month: 6, day: 17)

        let day = CalendarLayout.days(for: .day, anchor: anchor, weekCount: 2, calendar: calendar)
        XCTAssertEqual(day.count, 1)
        assertComponents(day[0], year: 2026, month: 6, day: 17)

        let agenda = CalendarLayout.days(for: .agenda, anchor: anchor, weekCount: 2, calendar: calendar)
        XCTAssertEqual(agenda.count, 14)
        assertComponents(agenda[0], year: 2026, month: 6, day: 17)
        assertComponents(agenda[13], year: 2026, month: 6, day: 30)
    }

    func testShiftedAnchorPerMode() {
        let anchor = date(2026, 6, 15) // Monday
        let cal = calendar

        assertComponents(
            CalendarLayout.shiftedAnchor(anchor, mode: .year, weekCount: 2, direction: 1, calendar: cal),
            year: 2027, month: 6, day: 15
        )
        assertComponents(
            CalendarLayout.shiftedAnchor(anchor, mode: .month, weekCount: 2, direction: 1, calendar: cal),
            year: 2026, month: 7, day: 15
        )
        assertComponents(
            CalendarLayout.shiftedAnchor(anchor, mode: .week, weekCount: 2, direction: 1, calendar: cal),
            year: 2026, month: 6, day: 22
        )
        assertComponents(
            CalendarLayout.shiftedAnchor(anchor, mode: .multiWeek, weekCount: 2, direction: 1, calendar: cal),
            year: 2026, month: 6, day: 29
        )
        assertComponents(
            CalendarLayout.shiftedAnchor(anchor, mode: .multiWeek, weekCount: 3, direction: -1, calendar: cal),
            year: 2026, month: 5, day: 25
        )
        assertComponents(
            CalendarLayout.shiftedAnchor(anchor, mode: .threeDay, weekCount: 2, direction: 1, calendar: cal),
            year: 2026, month: 6, day: 18
        )
        assertComponents(
            CalendarLayout.shiftedAnchor(anchor, mode: .day, weekCount: 2, direction: 1, calendar: cal),
            year: 2026, month: 6, day: 16
        )
        assertComponents(
            CalendarLayout.shiftedAnchor(anchor, mode: .agenda, weekCount: 2, direction: 1, calendar: cal),
            year: 2026, month: 6, day: 29
        )
    }

    func testShiftedAnchorCrossesTheYearBoundary() {
        let december = date(2026, 12, 15)
        assertComponents(
            CalendarLayout.shiftedAnchor(december, mode: .month, weekCount: 2, direction: 1, calendar: calendar),
            year: 2027, month: 1, day: 15
        )
    }

    // MARK: - Today

    func testContainsTodayForYearAndMonthUsesTheMatchingGranularity() {
        let now = date(2026, 6, 15)
        XCTAssertTrue(CalendarLayout.containsToday(mode: .year, anchor: date(2026, 1, 1), days: [], now: now, calendar: calendar))
        XCTAssertFalse(CalendarLayout.containsToday(mode: .year, anchor: date(2025, 1, 1), days: [], now: now, calendar: calendar))
        XCTAssertTrue(CalendarLayout.containsToday(mode: .month, anchor: date(2026, 6, 1), days: [], now: now, calendar: calendar))
        XCTAssertFalse(CalendarLayout.containsToday(mode: .month, anchor: date(2026, 7, 1), days: [], now: now, calendar: calendar))
    }

    func testContainsTodayForDayBasedModesChecksTheRange() {
        let now = date(2026, 6, 15)
        let days = CalendarLayout.days(for: .week, anchor: date(2026, 6, 17), weekCount: 2, calendar: calendar)
        XCTAssertTrue(CalendarLayout.containsToday(mode: .week, anchor: date(2026, 6, 17), days: days, now: now, calendar: calendar))

        let otherWeek = CalendarLayout.days(for: .week, anchor: date(2026, 7, 17), weekCount: 2, calendar: calendar)
        XCTAssertFalse(CalendarLayout.containsToday(mode: .week, anchor: date(2026, 7, 17), days: otherWeek, now: now, calendar: calendar))
    }

    // MARK: - Day delta

    func testDayDeltaIgnoresTheTimeOfDay() {
        XCTAssertEqual(
            CalendarLayout.dayDelta(from: date(2026, 1, 1, hour: 23, minute: 59), to: date(2026, 1, 2, hour: 0, minute: 1), calendar: calendar),
            1
        )
        XCTAssertEqual(
            CalendarLayout.dayDelta(from: date(2026, 1, 10), to: date(2026, 1, 13), calendar: calendar),
            3
        )
        XCTAssertEqual(
            CalendarLayout.dayDelta(from: date(2026, 1, 13), to: date(2026, 1, 10), calendar: calendar),
            -3
        )
    }

    // MARK: - Reschedule

    func testRescheduleToAnotherDayKeepsTheWallClockTime() {
        let result = CalendarLayout.reschedule(
            due: date(2026, 1, 10, hour: 14, minute: 30),
            start: nil,
            isAllDay: false,
            to: date(2026, 1, 13),
            calendar: calendar
        )
        assertComponents(result.due!, year: 2026, month: 1, day: 13, hour: 14, minute: 30)
        XCTAssertNil(result.start)
        XCTAssertFalse(result.isAllDay)
    }

    func testRescheduleShiftsTheStartAndKeepsTheDuration() {
        let result = CalendarLayout.reschedule(
            due: date(2026, 1, 10, hour: 18),
            start: date(2026, 1, 10, hour: 9),
            isAllDay: false,
            to: date(2026, 1, 13),
            calendar: calendar
        )
        assertComponents(result.due!, year: 2026, month: 1, day: 13, hour: 18)
        assertComponents(result.start!, year: 2026, month: 1, day: 13, hour: 9)
        XCTAssertEqual(result.due!.timeIntervalSince(result.start!), 9 * 3600)
    }

    func testRescheduleToAllDayClearsTheTimeOfDay() {
        let result = CalendarLayout.reschedule(
            due: date(2026, 1, 10, hour: 14, minute: 30),
            start: date(2026, 1, 10, hour: 9),
            isAllDay: false,
            to: date(2026, 1, 13),
            forceAllDay: true,
            calendar: calendar
        )
        assertComponents(result.due!, year: 2026, month: 1, day: 13, hour: 0, minute: 0)
        assertComponents(result.start!, year: 2026, month: 1, day: 13, hour: 0, minute: 0)
        XCTAssertTrue(result.isAllDay)
    }

    func testRescheduleToAnHourSlotPinsTheDueTimeAndKeepsDuration() {
        let result = CalendarLayout.reschedule(
            due: date(2026, 1, 10, hour: 18),
            start: date(2026, 1, 10, hour: 9),
            isAllDay: false,
            to: date(2026, 1, 13),
            hour: 10,
            minute: 30,
            calendar: calendar
        )
        assertComponents(result.due!, year: 2026, month: 1, day: 13, hour: 10, minute: 30)
        assertComponents(result.start!, year: 2026, month: 1, day: 13, hour: 1, minute: 30)
        XCTAssertEqual(result.due!.timeIntervalSince(result.start!), 9 * 3600)
        XCTAssertFalse(result.isAllDay)
    }

    func testRescheduleAPointTaskToAnHourSlotClearsTheStart() {
        let result = CalendarLayout.reschedule(
            due: date(2026, 1, 10, hour: 14, minute: 30),
            start: nil,
            isAllDay: true,
            to: date(2026, 1, 13),
            hour: 9,
            minute: 15,
            calendar: calendar
        )
        assertComponents(result.due!, year: 2026, month: 1, day: 13, hour: 9, minute: 15)
        XCTAssertNil(result.start)
        XCTAssertFalse(result.isAllDay)
    }

    func testRescheduleKeepsTheWallClockAcrossDST() {
        // America/Los_Angeles springs forward on 2026-03-08.
        let result = CalendarLayout.reschedule(
            due: date(2026, 3, 7, hour: 14, minute: 30),
            start: nil,
            isAllDay: false,
            to: date(2026, 3, 9),
            calendar: calendar
        )
        assertComponents(result.due!, year: 2026, month: 3, day: 9, hour: 14, minute: 30)
    }

    func testRescheduleWithNoDatesCreatesAnAllDayTask() {
        let result = CalendarLayout.reschedule(
            due: nil,
            start: nil,
            isAllDay: false,
            to: date(2026, 1, 13),
            calendar: calendar
        )
        assertComponents(result.due!, year: 2026, month: 1, day: 13, hour: 0, minute: 0)
        XCTAssertNil(result.start)
        XCTAssertTrue(result.isAllDay)
    }

    func testRescheduleStartOnlyTaskShiftsTheStart() {
        let result = CalendarLayout.reschedule(
            due: nil,
            start: date(2026, 1, 10, hour: 8),
            isAllDay: false,
            to: date(2026, 1, 13),
            calendar: calendar
        )
        XCTAssertNil(result.due)
        assertComponents(result.start!, year: 2026, month: 1, day: 13, hour: 8)
    }

    // MARK: - Modes

    func testPickerCasesExposeYearAndMultiWeekInOrder() {
        XCTAssertEqual(
            CalendarMode.pickerCases,
            [.year, .month, .week, .multiWeek, .threeDay, .day, .agenda]
        )
        XCTAssertTrue(CalendarMode.pickerCases.contains(.year))
        XCTAssertTrue(CalendarMode.pickerCases.contains(.multiWeek))
    }

    func testNewModesHaveVisibleTitlesAndSymbols() {
        for mode in [CalendarMode.year, .multiWeek] {
            XCTAssertFalse(mode.title.isEmpty)
            XCTAssertFalse(mode.symbol.isEmpty)
            XCTAssertNotEqual(mode.title, "calendar.mode.\(mode.rawValue)")
        }
        XCTAssertNotEqual(CalendarMode.year.title, CalendarMode.month.title)
        XCTAssertNotEqual(CalendarMode.multiWeek.title, CalendarMode.week.title)
    }

    // MARK: - Calendar visibility (P0: trash / Won't Do / list filters)

    /// REQ-TASK-008: a soft-deleted task must not appear in any calendar mode.
    func testTrashedTasksAreHiddenFromTheCalendar() {
        let task = TaskItem(
            title: "Deleted",
            dueDate: date(2026, 6, 15),
            deletedAt: date(2026, 6, 15)
        )
        XCTAssertFalse(
            CalendarLayout.isVisible(
                task, showCompleted: true, hiddenProjectIDs: [], hideInbox: false
            )
        )
    }

    /// Won't Do is a terminal state; it belongs to its own archive, never the calendar.
    func testWontDoTasksAreHiddenFromTheCalendar() {
        let task = TaskItem(
            title: "Abandoned",
            dueDate: date(2026, 6, 15),
            wontDoAt: date(2026, 6, 15)
        )
        XCTAssertFalse(
            CalendarLayout.isVisible(
                task, showCompleted: true, hiddenProjectIDs: [], hideInbox: false
            )
        )
    }

    func testCompletedTasksFollowShowCompleted() {
        let task = TaskItem(
            title: "Done",
            completedAt: date(2026, 6, 15),
            dueDate: date(2026, 6, 15)
        )
        XCTAssertFalse(
            CalendarLayout.isVisible(
                task, showCompleted: false, hiddenProjectIDs: [], hideInbox: false
            )
        )
        XCTAssertTrue(
            CalendarLayout.isVisible(
                task, showCompleted: true, hiddenProjectIDs: [], hideInbox: false
            )
        )
    }

    func testHiddenListTasksAreHidden() {
        let projectID = UUID()
        let task = TaskItem(
            title: "Hidden",
            dueDate: date(2026, 6, 15),
            projectID: projectID
        )
        XCTAssertFalse(
            CalendarLayout.isVisible(
                task, showCompleted: true, hiddenProjectIDs: [projectID], hideInbox: false
            )
        )
        XCTAssertTrue(
            CalendarLayout.isVisible(
                task, showCompleted: true, hiddenProjectIDs: [], hideInbox: false
            )
        )
    }

    func testInboxTasksFollowTheInboxToggle() {
        let task = TaskItem(title: "Inbox", dueDate: date(2026, 6, 15))
        XCTAssertFalse(
            CalendarLayout.isVisible(
                task, showCompleted: true, hiddenProjectIDs: [], hideInbox: true
            )
        )
        XCTAssertTrue(
            CalendarLayout.isVisible(
                task, showCompleted: true, hiddenProjectIDs: [], hideInbox: false
            )
        )
    }

    func testANormalActiveTaskIsVisible() {
        let task = TaskItem(title: "Visible", dueDate: date(2026, 6, 15))
        XCTAssertTrue(
            CalendarLayout.isVisible(
                task, showCompleted: false, hiddenProjectIDs: [], hideInbox: false
            )
        )
    }

    // MARK: - Responsive layout

    func testCalendarSidebarCollapsesBelowTheBreakpoint() {
        XCTAssertFalse(CalendarLayout.showsSidebar(width: 319))
        XCTAssertFalse(CalendarLayout.showsSidebar(width: 719))
        XCTAssertTrue(CalendarLayout.showsSidebar(width: 720))
        XCTAssertTrue(CalendarLayout.showsSidebar(width: 1200))
    }

    // MARK: - Task index (the index every calendar mode reads)

    func testTaskIndexExcludesTrashedAndWontDoTasks() {
        let day = date(2026, 6, 15)
        let active = TaskItem(title: "Active", dueDate: day)
        let trashed = TaskItem(title: "Trashed", dueDate: day, deletedAt: day)
        let abandoned = TaskItem(title: "Abandoned", dueDate: day, wontDoAt: day)

        let index = CalendarLayout.taskIndex(
            [active, trashed, abandoned],
            showCompleted: false,
            hiddenProjectIDs: [],
            hideInbox: false,
            calendar: calendar
        )

        XCTAssertEqual(index[calendar.startOfDay(for: day)]?.map(\.title), ["Active"])
    }

    func testTaskIndexExcludesHiddenListsAndInbox() {
        let day = date(2026, 6, 15)
        let projectID = UUID()
        let projectTask = TaskItem(title: "Project", dueDate: day, projectID: projectID)
        let inboxTask = TaskItem(title: "Inbox", dueDate: day)

        let index = CalendarLayout.taskIndex(
            [projectTask, inboxTask],
            showCompleted: false,
            hiddenProjectIDs: [projectID],
            hideInbox: true,
            calendar: calendar
        )

        XCTAssertTrue(index.isEmpty)
    }

    func testTaskIndexFansARangeTaskAcrossEveryDayItSpans() {
        let task = TaskItem(
            title: "Range",
            dueDate: date(2026, 6, 17),
            startDate: date(2026, 6, 15)
        )

        let index = CalendarLayout.taskIndex(
            [task],
            showCompleted: false,
            hiddenProjectIDs: [],
            hideInbox: false,
            calendar: calendar
        )

        XCTAssertEqual(index.count, 3)
        for day in [15, 16, 17] {
            XCTAssertEqual(index[calendar.startOfDay(for: date(2026, 6, day))]?.count, 1)
        }
    }

    func testTaskIndexRespectsShowCompleted() {
        let day = date(2026, 6, 15)
        let done = TaskItem(title: "Done", completedAt: day, dueDate: day)

        let hidden = CalendarLayout.taskIndex(
            [done], showCompleted: false,
            hiddenProjectIDs: [], hideInbox: false, calendar: calendar
        )
        XCTAssertTrue(hidden.isEmpty)

        let shown = CalendarLayout.taskIndex(
            [done], showCompleted: true,
            hiddenProjectIDs: [], hideInbox: false, calendar: calendar
        )
        XCTAssertEqual(shown[calendar.startOfDay(for: day)]?.count, 1)
    }
}
