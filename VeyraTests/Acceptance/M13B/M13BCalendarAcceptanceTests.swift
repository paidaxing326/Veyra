import XCTest
@testable import Veyra

/// M1.3-B Workstream D1 acceptance: year / multi-week ranges and drag-to-reschedule.
///
/// The SwiftUI grid is covered by the manual UI audit; these tests pin the pure
/// calendar math that the views and drop targets share.
final class M13BCalendarAcceptanceTests: XCTestCase {

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2 // Monday
        calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        calendar.locale = Locale(identifier: "en_US")
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 9, minute: Int = 0) -> Date {
        calendar.date(
            from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)
        )!
    }

    private func assertDay(
        _ value: Date,
        _ year: Int,
        _ month: Int,
        _ day: Int,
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

    // MARK: - Mode catalog

    func testPickerExposesAllSevenModesInTickTickOrder() {
        XCTAssertEqual(
            CalendarMode.pickerCases,
            [.year, .month, .week, .multiWeek, .threeDay, .day, .agenda]
        )
        XCTAssertTrue(CalendarMode.pickerCases.contains(.year))
        XCTAssertTrue(CalendarMode.pickerCases.contains(.multiWeek))
    }

    func testYearAndMultiWeekTitlesResolveToReadableCopy() {
        for mode in [CalendarMode.year, .multiWeek] {
            XCTAssertFalse(mode.title.isEmpty)
            XCTAssertFalse(mode.title.contains("calendar.mode."))
        }
    }

    // MARK: - Year / multi-week ranges

    func testYearMonthsReturnsTwelveFirstsOfTheSameYear() {
        let months = CalendarLayout.yearMonths(containing: date(2026, 6, 15), calendar: calendar)
        XCTAssertEqual(months.count, 12)
        for (index, month) in months.enumerated() {
            let parts = calendar.dateComponents([.year, .month, .day], from: month)
            XCTAssertEqual(parts.year, 2026)
            XCTAssertEqual(parts.month, index + 1)
            XCTAssertEqual(parts.day, 1)
        }
    }

    func testMultiWeekDaysClampsToTwoThroughFourWeeks() {
        XCTAssertEqual(CalendarLayout.multiWeekDays(containing: date(2026, 6, 17), weekCount: 1, calendar: calendar).count, 14)
        XCTAssertEqual(CalendarLayout.multiWeekDays(containing: date(2026, 6, 17), weekCount: 3, calendar: calendar).count, 21)
        XCTAssertEqual(CalendarLayout.multiWeekDays(containing: date(2026, 6, 17), weekCount: 9, calendar: calendar).count, 28)
    }

    func testShiftedAnchorStepsYearAndMultiWeekCorrectly() {
        let anchor = date(2026, 6, 15)
        assertDay(
            CalendarLayout.shiftedAnchor(anchor, mode: .year, weekCount: 2, direction: 1, calendar: calendar),
            2027, 6, 15
        )
        assertDay(
            CalendarLayout.shiftedAnchor(anchor, mode: .multiWeek, weekCount: 2, direction: 1, calendar: calendar),
            2026, 6, 29
        )
        assertDay(
            CalendarLayout.shiftedAnchor(anchor, mode: .multiWeek, weekCount: 3, direction: -1, calendar: calendar),
            2026, 5, 25
        )
    }

    func testContainsTodayUsesYearAndRangeGranularity() {
        let now = date(2026, 6, 15, hour: 12)
        XCTAssertTrue(CalendarLayout.containsToday(mode: .year, anchor: date(2026, 1, 1), days: [], now: now, calendar: calendar))
        XCTAssertFalse(CalendarLayout.containsToday(mode: .year, anchor: date(2027, 1, 1), days: [], now: now, calendar: calendar))

        let days = CalendarLayout.multiWeekDays(containing: now, weekCount: 2, calendar: calendar)
        XCTAssertTrue(CalendarLayout.containsToday(mode: .multiWeek, anchor: now, days: days, now: now, calendar: calendar))
    }

    // MARK: - Reschedule math

    func testDayLevelDropKeepsWallClockTimeAndShiftsStart() throws {
        let due = date(2026, 6, 10, hour: 14, minute: 30)
        let start = date(2026, 6, 9, hour: 14, minute: 30)
        let target = date(2026, 6, 12)

        let result = CalendarLayout.reschedule(
            due: due, start: start, isAllDay: false, to: target, calendar: calendar
        )

        let newDue = try XCTUnwrap(result.due)
        let newStart = try XCTUnwrap(result.start)
        assertDay(newDue, 2026, 6, 12, hour: 14, minute: 30)
        assertDay(newStart, 2026, 6, 11, hour: 14, minute: 30)
        XCTAssertFalse(result.isAllDay)
    }

    func testHourLevelDropPinsTheTimeAndKeepsDuration() throws {
        let due = date(2026, 6, 10, hour: 15, minute: 0)
        let start = date(2026, 6, 10, hour: 14, minute: 0)
        let target = date(2026, 6, 12)

        let result = CalendarLayout.reschedule(
            due: due, start: start, isAllDay: false, to: target,
            hour: 10, minute: 30, calendar: calendar
        )

        let newDue = try XCTUnwrap(result.due)
        let newStart = try XCTUnwrap(result.start)
        assertDay(newDue, 2026, 6, 12, hour: 10, minute: 30)
        assertDay(newStart, 2026, 6, 12, hour: 9, minute: 30)
        XCTAssertFalse(result.isAllDay)
    }

    func testAllDayDropClearsTheTimeOfDay() throws {
        let due = date(2026, 6, 10, hour: 15, minute: 0)
        let result = CalendarLayout.reschedule(
            due: due, start: nil, isAllDay: false, to: date(2026, 6, 12),
            forceAllDay: true, calendar: calendar
        )

        XCTAssertTrue(result.isAllDay)
        let newDue = try XCTUnwrap(result.due)
        assertDay(newDue, 2026, 6, 12, hour: 0, minute: 0)
    }

    func testDroppingATaskWithoutDatesCreatesAnAllDayTaskOnTheTargetDay() throws {
        let result = CalendarLayout.reschedule(
            due: nil, start: nil, isAllDay: false, to: date(2026, 6, 12), calendar: calendar
        )

        XCTAssertTrue(result.isAllDay)
        let newDue = try XCTUnwrap(result.due)
        assertDay(newDue, 2026, 6, 12, hour: 0, minute: 0)
        XCTAssertNil(result.start)
    }

    func testDayLevelDropAcrossAMonthBoundary() throws {
        let due = date(2026, 12, 31, hour: 9)
        let result = CalendarLayout.reschedule(
            due: due, start: nil, isAllDay: false, to: date(2027, 1, 2), calendar: calendar
        )
        let newDue = try XCTUnwrap(result.due)
        assertDay(newDue, 2027, 1, 2, hour: 9, minute: 0)
    }
}
