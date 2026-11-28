import Foundation

/// The supported recurrence frequencies for the local-first MVP.
public enum RecurrenceFrequency: String, Codable, CaseIterable, Sendable {
    case daily
    case weekly
    case monthly
    case yearly
}

/// TickTick-compatible repeat-from semantics.
///
/// - `originalDate`: repeat from the original due/scheduled date.
/// - `completionDate`: repeat from the completion date while preserving the time of day.
/// - `calendarDefault`: calendar recurrence that skips expired occurrences.
public enum RepeatFrom: Int, Codable, CaseIterable, Sendable {
    case originalDate = 0
    case completionDate = 1
    case calendarDefault = 2
}

/// A small, deterministic RRULE-like rule used by Veyra.
public struct RecurrenceRule: Codable, Equatable, Sendable {
    public var frequency: RecurrenceFrequency
    public var interval: Int
    /// Calendar weekday numbers (1 = Sunday ... 7 = Saturday).
    public var weekdays: Set<Int>
    /// Day-of-month numbers. Negative values count from the end of the month.
    public var monthDays: Set<Int>
    public var count: Int?
    public var until: Date?
    public var repeatFrom: RepeatFrom

    public init(
        frequency: RecurrenceFrequency,
        interval: Int = 1,
        weekdays: Set<Int> = [],
        monthDays: Set<Int> = [],
        count: Int? = nil,
        until: Date? = nil,
        repeatFrom: RepeatFrom = .originalDate
    ) {
        self.frequency = frequency
        self.interval = max(1, interval)
        self.weekdays = weekdays
        self.monthDays = monthDays
        self.count = count
        self.until = until
        self.repeatFrom = repeatFrom
    }

    public var isEffective: Bool { interval > 0 && (count ?? 1) > 0 }

    public static let none = RecurrenceRule(frequency: .daily, interval: 1)
}

/// Generates occurrences for a recurrence rule.
///
/// The engine intentionally supports only the subset needed by Veyra:
/// daily/weekly/monthly/yearly, interval, weekday, month-day, count and until.
/// It does not implement BYSETPOS, RDATE, EXDATE, or timezone-rewriting rules.
public struct RecurrenceEngine: Sendable {
    public var calendar: Calendar
    public var timeZone: TimeZone

    public init(calendar: Calendar = .current, timeZone: TimeZone = .current) {
        self.calendar = calendar
        self.timeZone = timeZone
    }

    /// Returns up to `limit` occurrences on or after `start`.
    public func occurrences(start: Date, rule: RecurrenceRule, limit: Int = 100) -> [Date] {
        guard rule.isEffective else { return [] }

        let anchor = calendar.startOfDay(for: start)
        let time = calendar.dateComponents([.hour, .minute, .second], from: start)
        let maximum = min(limit, rule.count ?? limit)
        var result: [Date] = []
        var cursor = anchor
        var iterations = 0

        while result.count < maximum && iterations < 10_000 {
            iterations += 1

            if let until = rule.until, cursor > until { break }
            if matches(cursor, anchor: anchor, rule: rule) {
                if let occurrence = calendar.date(byAdding: time, to: cursor),
                   occurrence >= start {
                    if let until = rule.until, occurrence > until { break }
                    result.append(occurrence)
                    if result.count >= maximum { break }
                }
            }

            guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
            cursor = next
        }

        return result
    }

    /// Returns the next occurrence strictly after `date`.
    public func nextOccurrence(
        after date: Date,
        rule: RecurrenceRule,
        anchor: Date,
        completion: Date? = nil
    ) -> Date? {
        let afterDate = calendar.date(
            byAdding: .day,
            value: 1,
            to: calendar.startOfDay(for: date)
        ) ?? date.addingTimeInterval(1)

        let start: Date
        switch rule.repeatFrom {
        case .completionDate:
            let completionDay = calendar.startOfDay(for: completion ?? date)
            let afterCompletion = calendar.date(
                byAdding: .day,
                value: 1,
                to: completionDay
            ) ?? afterDate
            start = max(afterDate, afterCompletion)
        case .calendarDefault, .originalDate:
            start = afterDate
        }

        return occurrences(start: start, rule: rule, limit: 1).first
    }

    private func matches(_ date: Date, anchor: Date, rule: RecurrenceRule) -> Bool {
        let comps = calendar.dateComponents([.year, .month, .day, .weekday], from: date)
        guard let year = comps.year,
              let month = comps.month,
              let day = comps.day,
              let weekday = comps.weekday else {
            return false
        }

        let anchorComps = calendar.dateComponents([.year, .month, .day, .weekday], from: anchor)
        guard let anchorYear = anchorComps.year,
              let anchorMonth = anchorComps.month,
              let anchorDay = anchorComps.day,
              let anchorWeekday = anchorComps.weekday else {
            return false
        }

        switch rule.frequency {
        case .daily:
            let days = calendar.dateComponents([.day], from: anchor, to: date).day ?? 0
            guard days % rule.interval == 0 else { return false }
            return true

        case .weekly:
            let days = calendar.dateComponents([.day], from: anchor, to: date).day ?? 0
            guard days >= 0, days / 7 % rule.interval == 0 else { return false }
            let allowed = rule.weekdays.isEmpty ? [anchorWeekday] : Array(rule.weekdays)
            return allowed.contains(weekday)

        case .monthly:
            let months = (year - anchorYear) * 12 + (month - anchorMonth)
            guard months % rule.interval == 0 else { return false }
            let allowed = rule.monthDays.isEmpty ? [anchorDay] : Array(rule.monthDays)
            if allowed.contains(day) { return true }
            if allowed.contains(where: { $0 < 0 }) {
                let daysInMonth = calendar.range(of: .day, in: .month, for: date)?.count ?? 0
                return allowed.contains { $0 < 0 && day == daysInMonth + $0 + 1 }
            }
            return false

        case .yearly:
            guard (year - anchorYear) % rule.interval == 0 else { return false }
            return month == anchorMonth && day == anchorDay
        }
    }
}
