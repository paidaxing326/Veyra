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
    ///
    /// - `start`: the inclusive lower bound. When `seriesAnchor` is `nil` it is also
    ///   the first occurrence of the series and supplies the wall-clock time.
    /// - `seriesAnchor`: the first occurrence of the series. It defines the interval
    ///   grid (so `interval > 1` keeps working when expanding from a later date) and
    ///   the time of day of every occurrence.
    public func occurrences(
        start: Date,
        rule: RecurrenceRule,
        limit: Int = 100,
        seriesAnchor: Date? = nil
    ) -> [Date] {
        guard rule.isEffective else { return [] }

        let anchorDate = seriesAnchor ?? start
        let anchorDay = calendar.startOfDay(for: anchorDate)
        let anchorTime = calendar.dateComponents([.hour, .minute, .second], from: anchorDate)
        let startDay = max(calendar.startOfDay(for: start), anchorDay)

        var maximum = limit
        if let count = rule.count {
            let elapsed = elapsedMatchCount(from: anchorDay, to: startDay, rule: rule)
            maximum = min(limit, max(0, count - elapsed))
        }
        guard maximum > 0 else { return [] }

        var result: [Date] = []
        var cursor = startDay
        var iterations = 0

        while result.count < maximum && iterations < 10_000 {
            iterations += 1

            if let until = rule.until, cursor > until { break }
            if matches(cursor, anchor: anchorDay, rule: rule),
               let occurrence = occurrence(on: cursor, time: anchorTime),
               occurrence >= start {
                if let until = rule.until, occurrence > until { break }
                result.append(occurrence)
                if result.count >= maximum { break }
            }

            guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
            cursor = next
        }

        return result
    }

    /// Returns the next occurrence for a repeating task.
    ///
    /// - `.originalDate`: the next occurrence of the original series strictly after
    ///   `date` (the series grid stays anchored at `anchor`).
    /// - `.completionDate`: the next matching day strictly after the completion day;
    ///   the interval is measured from completion and the anchor's time of day is kept.
    /// - `.calendarDefault`: the next occurrence of the original series strictly after
    ///   `date`, which lets callers skip occurrences that expired before completion.
    public func nextOccurrence(
        after date: Date,
        rule: RecurrenceRule,
        anchor: Date,
        completion: Date? = nil
    ) -> Date? {
        guard rule.isEffective else { return nil }

        switch rule.repeatFrom {
        case .completionDate:
            let completionDate = completion ?? date
            let completionDay = calendar.startOfDay(for: completionDate)
            let anchorTime = calendar.dateComponents([.hour, .minute, .second], from: anchor)
            // The new series starts on the completion day so the interval is measured
            // from completion, but the completion day itself is never returned.
            let seriesStart = occurrence(on: completionDay, time: anchorTime) ?? completionDate
            let nextDay = calendar.date(byAdding: .day, value: 1, to: completionDay) ?? completionDate
            return occurrences(start: nextDay, rule: rule, limit: 2, seriesAnchor: seriesStart).first

        case .originalDate, .calendarDefault:
            return occurrences(start: date, rule: rule, limit: 2, seriesAnchor: anchor)
                .first { $0 > date }
        }
    }

    // MARK: - Matching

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
            // Count whole calendar weeks from the anchor's own week (R-4), not from
            // the anchor's day of week, so an interval of 2 skips alternate weeks.
            let anchorWeek = startOfWeek(anchor)
            let week = startOfWeek(date)
            let days = calendar.dateComponents([.day], from: anchorWeek, to: week).day ?? 0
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

    private func startOfWeek(_ date: Date) -> Date {
        let day = calendar.startOfDay(for: date)
        let weekday = calendar.component(.weekday, from: day)
        let offset = (weekday - calendar.firstWeekday + 7) % 7
        return calendar.date(byAdding: .day, value: -offset, to: day) ?? day
    }

    /// Builds an occurrence by combining the calendar day with a wall-clock time.
    ///
    /// Using `DateComponents` instead of adding a time interval keeps 09:00 at 09:00
    /// across DST transitions (the absolute duration becomes 23h or 25h).
    private func occurrence(on day: Date, time: DateComponents) -> Date? {
        var components = calendar.dateComponents([.year, .month, .day], from: day)
        components.hour = time.hour
        components.minute = time.minute
        components.second = time.second
        return calendar.date(from: components)
    }

    /// Counts matching days in `[anchorDay, startDay)` so `count` is measured from the
    /// series anchor rather than from the query start (R-1).
    private func elapsedMatchCount(from anchorDay: Date, to startDay: Date, rule: RecurrenceRule) -> Int {
        guard startDay > anchorDay else { return 0 }
        var count = 0
        var cursor = anchorDay
        var iterations = 0

        while cursor < startDay && iterations < 100_000 {
            if matches(cursor, anchor: anchorDay, rule: rule) { count += 1 }
            guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
            cursor = next
            iterations += 1
        }

        return count
    }
}
