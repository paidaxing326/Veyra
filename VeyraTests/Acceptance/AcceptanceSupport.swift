import Foundation
import XCTest
@testable import Veyra

/// Shared fixtures for the acceptance suite.
///
/// Recurrence/filter assertions are pinned to America/Los_Angeles so they do not
/// depend on the timezone of the machine running the suite.
enum AcceptanceDates {
    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        calendar.firstWeekday = 1
        return calendar
    }

    static var engine: RecurrenceEngine {
        RecurrenceEngine(calendar: calendar, timeZone: calendar.timeZone)
    }

    static func date(
        _ year: Int,
        _ month: Int,
        _ day: Int,
        hour: Int = 9,
        minute: Int = 0
    ) -> Date {
        calendar.date(
            from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)
        )!
    }

    /// Convenience overload: `date(2026, 1, 10, 23)` == 10 Jan 2026 at 23:00.
    static func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int) -> Date {
        date(year, month, day, hour: hour, minute: 0)
    }

    static func year(_ date: Date) -> Int { calendar.component(.year, from: date) }
    static func month(_ date: Date) -> Int { calendar.component(.month, from: date) }
    static func day(_ date: Date) -> Int { calendar.component(.day, from: date) }
    static func weekday(_ date: Date) -> Int { calendar.component(.weekday, from: date) }
    static func hour(_ date: Date) -> Int { calendar.component(.hour, from: date) }

    static func stamp(_ date: Date) -> String {
        "\(year(date))-\(month(date))-\(day(date))"
    }
}
