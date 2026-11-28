import XCTest
@testable import Veyra

final class RecurrenceTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        calendar.firstWeekday = 1
        return calendar
    }

    private func date(
        _ year: Int,
        _ month: Int,
        _ day: Int,
        _ hour: Int = 9,
        _ minute: Int = 0
    ) -> Date {
        calendar.date(
            from: DateComponents(
                year: year,
                month: month,
                day: day,
                hour: hour,
                minute: minute
            )
        )!
    }

    private var engine: RecurrenceEngine {
        RecurrenceEngine(calendar: calendar, timeZone: calendar.timeZone)
    }

    func testDailyInterval() {
        let rule = RecurrenceRule(frequency: .daily, interval: 2)
        let dates = engine.occurrences(
            start: date(2026, 1, 1),
            rule: rule,
            limit: 5
        )

        XCTAssertEqual(dates.count, 5)
        XCTAssertEqual(calendar.component(.day, from: dates[0]), 1)
        XCTAssertEqual(calendar.component(.day, from: dates[1]), 3)
        XCTAssertEqual(calendar.component(.day, from: dates[2]), 5)
    }

    func testWeeklyWeekdayFilter() {
        let rule = RecurrenceRule(
            frequency: .weekly,
            interval: 1,
            weekdays: [2, 4, 6]
        )
        let dates = engine.occurrences(
            start: date(2026, 1, 1),
            rule: rule,
            limit: 5
        )

        XCTAssertEqual(dates.count, 5)
        XCTAssertTrue(dates.allSatisfy { [2, 4, 6].contains(calendar.component(.weekday, from: $0)) })
        XCTAssertEqual(calendar.component(.day, from: dates[0]), 2)
        XCTAssertEqual(calendar.component(.day, from: dates[1]), 5)
    }

    func testMonthlyDay() {
        let rule = RecurrenceRule(frequency: .monthly, interval: 1, monthDays: [15])
        let dates = engine.occurrences(
            start: date(2026, 1, 15),
            rule: rule,
            limit: 3
        )

        XCTAssertEqual(dates.count, 3)
        XCTAssertEqual(calendar.component(.day, from: dates[0]), 15)
        XCTAssertEqual(calendar.component(.month, from: dates[1]), 2)
        XCTAssertEqual(calendar.component(.month, from: dates[2]), 3)
    }

    func testMonthEndSkipsMissingDay() {
        let rule = RecurrenceRule(frequency: .monthly, interval: 1, monthDays: [31])
        let dates = engine.occurrences(
            start: date(2026, 1, 31),
            rule: rule,
            limit: 3
        )

        XCTAssertEqual(dates.count, 3)
        XCTAssertEqual(calendar.component(.month, from: dates[0]), 1)
        XCTAssertEqual(calendar.component(.month, from: dates[1]), 3)
        XCTAssertEqual(calendar.component(.month, from: dates[2]), 5)
    }

    func testNegativeMonthDay() {
        let rule = RecurrenceRule(frequency: .monthly, interval: 1, monthDays: [-1])
        let dates = engine.occurrences(
            start: date(2026, 1, 1),
            rule: rule,
            limit: 2
        )

        XCTAssertEqual(dates.count, 2)
        XCTAssertEqual(calendar.component(.day, from: dates[0]), 31)
        XCTAssertEqual(calendar.component(.day, from: dates[1]), 28)
    }

    func testCountLimit() {
        let rule = RecurrenceRule(frequency: .daily, interval: 1, count: 3)
        let dates = engine.occurrences(
            start: date(2026, 1, 1),
            rule: rule,
            limit: 100
        )

        XCTAssertEqual(dates.count, 3)
    }

    func testUntilLimit() {
        let rule = RecurrenceRule(
            frequency: .daily,
            interval: 1,
            until: date(2026, 1, 5)
        )
        let dates = engine.occurrences(
            start: date(2026, 1, 1),
            rule: rule,
            limit: 100
        )

        XCTAssertEqual(dates.count, 5)
        XCTAssertEqual(calendar.component(.day, from: dates.last!), 5)
    }

    func testCompletionDateRepeatFromUsesCompletionAnchor() {
        let rule = RecurrenceRule(
            frequency: .daily,
            interval: 1,
            repeatFrom: .completionDate
        )
        let next = engine.nextOccurrence(
            after: date(2026, 1, 10),
            rule: rule,
            anchor: date(2026, 1, 1),
            completion: date(2026, 1, 12)
        )

        XCTAssertEqual(calendar.component(.day, from: next!), 13)
    }

    func testCalendarDefaultSkipsExpiredOccurrences() {
        let rule = RecurrenceRule(
            frequency: .daily,
            interval: 1,
            repeatFrom: .calendarDefault
        )
        let next = engine.nextOccurrence(
            after: date(2026, 1, 10),
            rule: rule,
            anchor: date(2026, 1, 1)
        )

        XCTAssertEqual(calendar.component(.day, from: next!), 11)
    }
}
