import XCTest
@testable import Veyra

/// Acceptance: recurrence rules expand to the documented TickTick-compatible occurrences.
///
/// Every test uses a fixed America/Los_Angeles calendar so DST transitions and
/// month lengths are deterministic.
final class RecurrenceAcceptanceTests: XCTestCase {
    private var engine: RecurrenceEngine { AcceptanceDates.engine }

    private func d(
        _ year: Int,
        _ month: Int,
        _ day: Int,
        _ hour: Int = 9,
        _ minute: Int = 0
    ) -> Date {
        AcceptanceDates.date(year, month, day, hour: hour, minute: minute)
    }

    private func stamps(_ dates: [Date]) -> [String] {
        dates.map(AcceptanceDates.stamp)
    }

    // MARK: - Frequency + interval

    func testDailyIntervalThreeDays() {
        let rule = RecurrenceRule(frequency: .daily, interval: 3)

        let dates = engine.occurrences(start: d(2026, 1, 1), rule: rule, limit: 4)

        XCTAssertEqual(stamps(dates), ["2026-1-1", "2026-1-4", "2026-1-7", "2026-1-10"])
    }

    func testExpansionIncludesTheStartDay() {
        let rule = RecurrenceRule(frequency: .daily, interval: 1)

        let dates = engine.occurrences(start: d(2026, 1, 8), rule: rule, limit: 2)

        XCTAssertEqual(stamps(dates), ["2026-1-8", "2026-1-9"])
    }

    func testWeeklyWeekdayRule() {
        // 2026-01-01 is a Thursday; weekday 2 = Monday, 4 = Wednesday.
        let rule = RecurrenceRule(frequency: .weekly, interval: 1, weekdays: [2, 4])

        let dates = engine.occurrences(start: d(2026, 1, 1), rule: rule, limit: 4)

        XCTAssertEqual(stamps(dates), ["2026-1-5", "2026-1-7", "2026-1-12", "2026-1-14"])
        XCTAssertTrue(dates.allSatisfy { [2, 4].contains(AcceptanceDates.weekday($0)) })
    }

    func testWeeklyIntervalSkipsAlternateWeeks() {
        let rule = RecurrenceRule(frequency: .weekly, interval: 2, weekdays: [2])

        let dates = engine.occurrences(start: d(2026, 1, 5), rule: rule, limit: 3)

        XCTAssertEqual(stamps(dates), ["2026-1-5", "2026-1-19", "2026-2-2"])
    }

    func testWeeklyIntervalCountsCalendarWeeks() {
        // ARCHITECTURE.md R-4: the interval must be counted in calendar weeks from the
        // anchor's own week, not as floor(daysSinceAnchor / 7) from the anchor day.
        // Anchor = Monday 2026-01-05 (its week runs Sun 4 Jan - Sat 10 Jan), every 2 weeks on Sunday.
        // Sunday 11 Jan belongs to the *next* week, so it must be skipped.
        let rule = RecurrenceRule(frequency: .weekly, interval: 2, weekdays: [1])

        let dates = engine.occurrences(start: d(2026, 1, 5), rule: rule, limit: 2)

        XCTAssertEqual(stamps(dates), ["2026-1-18", "2026-2-1"])
    }

    func testMonthlyDay() {
        let rule = RecurrenceRule(frequency: .monthly, interval: 1, monthDays: [15])

        let dates = engine.occurrences(start: d(2026, 1, 15), rule: rule, limit: 3)

        XCTAssertEqual(stamps(dates), ["2026-1-15", "2026-2-15", "2026-3-15"])
    }

    func testMonthlyDayThirtySkipsFebruaryButKeepsApril() {
        let rule = RecurrenceRule(frequency: .monthly, interval: 1, monthDays: [30])

        let dates = engine.occurrences(start: d(2026, 1, 30), rule: rule, limit: 4)

        // February has no 30th and must be skipped; April does have 30 days and must be kept.
        XCTAssertEqual(stamps(dates), ["2026-1-30", "2026-3-30", "2026-4-30", "2026-5-30"])
    }

    func testMonthlyLastDayUsesNegativeMonthDay() {
        let rule = RecurrenceRule(frequency: .monthly, interval: 1, monthDays: [-1])

        let dates = engine.occurrences(start: d(2026, 1, 1), rule: rule, limit: 3)

        XCTAssertEqual(stamps(dates), ["2026-1-31", "2026-2-28", "2026-3-31"])
    }

    func testNegativeMonthDaysInLeapFebruary() {
        // February 2028 has 29 days: -1 is the 29th, -2 is the 28th.
        let last = RecurrenceRule(frequency: .monthly, interval: 1, monthDays: [-1])
        let secondToLast = RecurrenceRule(frequency: .monthly, interval: 1, monthDays: [-2])

        XCTAssertEqual(stamps(engine.occurrences(start: d(2028, 1, 1), rule: last, limit: 3)),
                       ["2028-1-31", "2028-2-29", "2028-3-31"])
        XCTAssertEqual(stamps(engine.occurrences(start: d(2028, 1, 1), rule: secondToLast, limit: 3)),
                       ["2028-1-30", "2028-2-28", "2028-3-30"])
    }

    // MARK: - Leap year

    func testMonthlyDay29HitsLeapDay() {
        let rule = RecurrenceRule(frequency: .monthly, interval: 1, monthDays: [29])

        let dates = engine.occurrences(start: d(2026, 1, 29), rule: rule, limit: 30)

        XCTAssertTrue(
            dates.contains { AcceptanceDates.stamp($0) == "2028-2-29" },
            "2028 is a leap year, so 29 February must occur"
        )
        XCTAssertFalse(
            dates.contains { AcceptanceDates.year($0) == 2027 && AcceptanceDates.month($0) == 2 },
            "2027 is not a leap year, so February must be skipped"
        )
    }

    func testYearlyRuleSkipsNonLeapYears() {
        let rule = RecurrenceRule(frequency: .yearly, interval: 1)

        let dates = engine.occurrences(start: d(2024, 2, 29), rule: rule, limit: 3)

        XCTAssertEqual(stamps(dates), ["2024-2-29", "2028-2-29", "2032-2-29"])
    }

    // MARK: - count / until

    func testCountLimitsTotalOccurrences() {
        let rule = RecurrenceRule(frequency: .daily, interval: 1, count: 4)

        let dates = engine.occurrences(start: d(2026, 1, 1), rule: rule, limit: 100)

        XCTAssertEqual(stamps(dates), ["2026-1-1", "2026-1-2", "2026-1-3", "2026-1-4"])
    }

    func testUntilBoundsOccurrences() {
        let rule = RecurrenceRule(frequency: .daily, interval: 1, until: d(2026, 1, 5, 9, 0))

        let dates = engine.occurrences(start: d(2026, 1, 1), rule: rule, limit: 100)

        XCTAssertEqual(stamps(dates), ["2026-1-1", "2026-1-2", "2026-1-3", "2026-1-4", "2026-1-5"])
    }

    func testUntilExcludesOccurrencesLaterTheSameDay() {
        let rule = RecurrenceRule(frequency: .daily, interval: 1, until: d(2026, 1, 4, 8, 0))

        let dates = engine.occurrences(start: d(2026, 1, 1), rule: rule, limit: 100)

        XCTAssertEqual(stamps(dates), ["2026-1-1", "2026-1-2", "2026-1-3"])
    }

    // MARK: - repeatFrom

    func testRepeatFromOriginalDateKeepsTheRuleAnchor() {
        // Occurrences of "every 3 days from 1 Jan" are 1, 4, 7, 10, 13 January.
        let rule = RecurrenceRule(frequency: .daily, interval: 3, repeatFrom: .originalDate)

        let next = engine.nextOccurrence(
            after: d(2026, 1, 10),
            rule: rule,
            anchor: d(2026, 1, 1)
        )

        XCTAssertEqual(AcceptanceDates.stamp(next!), "2026-1-13")
    }

    func testRepeatFromCompletionMeasuresTheIntervalFromCompletion() {
        // Due 1 Jan, every 3 days, completed 5 Jan -> the next due date is 8 Jan,
        // three days after completion. The gap must equal the rule interval.
        let rule = RecurrenceRule(frequency: .daily, interval: 3, repeatFrom: .completionDate)

        let next = engine.nextOccurrence(
            after: d(2026, 1, 1),
            rule: rule,
            anchor: d(2026, 1, 1),
            completion: d(2026, 1, 5)
        )

        XCTAssertEqual(AcceptanceDates.stamp(next!), "2026-1-8")
        XCTAssertEqual(next!.timeIntervalSince(d(2026, 1, 5)), 3 * 24 * 60 * 60, accuracy: 60)
    }

    func testRepeatFromCalendarDefaultSkipsExpiredOccurrences() {
        let rule = RecurrenceRule(frequency: .daily, interval: 1, repeatFrom: .calendarDefault)

        let next = engine.nextOccurrence(
            after: d(2026, 1, 10),
            rule: rule,
            anchor: d(2026, 1, 1)
        )

        XCTAssertEqual(AcceptanceDates.stamp(next!), "2026-1-11")
    }

    func testNextOccurrencePreservesTimeOfDay() {
        // A task due at 14:30 must produce its next occurrence at 14:30, not at midnight.
        let rule = RecurrenceRule(frequency: .daily, interval: 1)

        let next = engine.nextOccurrence(
            after: d(2026, 1, 1, 14, 30),
            rule: rule,
            anchor: d(2026, 1, 1, 14, 30)
        )

        XCTAssertEqual(stamps([next!]), ["2026-1-2"])
        XCTAssertEqual(AcceptanceDates.hour(next!), 14)
        XCTAssertEqual(AcceptanceDates.calendar.component(.minute, from: next!), 30)
    }

    // MARK: - DST

    func testDailyOccurrenceKeepsWallClockAcrossSpringForward() {
        // US DST starts on 2026-03-08 in America/Los_Angeles.
        let rule = RecurrenceRule(frequency: .daily, interval: 1)

        let dates = engine.occurrences(start: d(2026, 3, 7), rule: rule, limit: 4)

        XCTAssertEqual(stamps(dates), ["2026-3-7", "2026-3-8", "2026-3-9", "2026-3-10"])
        XCTAssertEqual(dates.map(AcceptanceDates.hour), [9, 9, 9, 9])
        XCTAssertEqual(dates[1].timeIntervalSince(dates[0]), 23 * 60 * 60, accuracy: 1)
        XCTAssertEqual(dates[2].timeIntervalSince(dates[1]), 24 * 60 * 60, accuracy: 1)
    }

    func testDailyOccurrenceKeepsWallClockAcrossFallBack() {
        // US DST ends on 2026-11-01 in America/Los_Angeles.
        let rule = RecurrenceRule(frequency: .daily, interval: 1)

        let dates = engine.occurrences(start: d(2026, 10, 31), rule: rule, limit: 3)

        XCTAssertEqual(stamps(dates), ["2026-10-31", "2026-11-1", "2026-11-2"])
        XCTAssertEqual(dates.map(AcceptanceDates.hour), [9, 9, 9])
        XCTAssertEqual(dates[1].timeIntervalSince(dates[0]), 25 * 60 * 60, accuracy: 1)
    }

    func testNextOccurrenceKeepsWallClockAcrossDST() {
        let rule = RecurrenceRule(frequency: .daily, interval: 1)

        let next = engine.nextOccurrence(
            after: d(2026, 3, 7),
            rule: rule,
            anchor: d(2026, 3, 7)
        )

        XCTAssertEqual(AcceptanceDates.stamp(next!), "2026-3-8")
        XCTAssertEqual(AcceptanceDates.hour(next!), 9)
    }
}
