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

/// A SwiftData-free description of one deviation from a repeating series.
///
/// The persistence layer owns `RepeatException`; the engine only needs these three
/// fields, which keeps recurrence testable without a model container.
public struct RecurrenceException: Equatable, Sendable {
    public var kind: RepeatExceptionKind
    /// The occurrence this exception replaces, as originally generated.
    public var originalDate: Date
    /// The replacement date. Only meaningful for `.override`.
    public var newDate: Date?

    public init(kind: RepeatExceptionKind, originalDate: Date, newDate: Date? = nil) {
        self.kind = kind
        self.originalDate = originalDate
        self.newDate = newDate
    }

    /// Convenience for the common "skip this one" case.
    public static func exdate(_ date: Date) -> RecurrenceException {
        RecurrenceException(kind: .exdate, originalDate: date)
    }

    /// Convenience for "this occurrence moved to another day".
    public static func override(original: Date, movedTo newDate: Date) -> RecurrenceException {
        RecurrenceException(kind: .override, originalDate: original, newDate: newDate)
    }

    /// Convenience for "the series continues as a new series from here".
    public static func split(at date: Date) -> RecurrenceException {
        RecurrenceException(kind: .split, originalDate: date)
    }
}

/// A small, deterministic RRULE-like rule used by Veyra.
public struct RecurrenceRule: Codable, Equatable, Sendable {
    public var frequency: RecurrenceFrequency
    public var interval: Int
    /// Calendar weekday numbers (1 = Sunday ... 7 = Saturday).
    public var weekdays: Set<Int>
    /// Day-of-month numbers. Negative values count from the end of the month.
    public var monthDays: Set<Int>
    /// Monthly "Nth weekday" mode: 1 = Sunday ... 7 = Saturday.
    /// Only used when `frequency == .monthly` and `monthDays` is empty.
    public var monthlyWeekday: Int?
    /// 1...5 = first...fifth occurrence; -1 = last occurrence.
    /// Only used with `monthlyWeekday`.
    public var monthlyWeekdayOrdinal: Int?
    public var count: Int?
    public var until: Date?
    public var repeatFrom: RepeatFrom

    public init(
        frequency: RecurrenceFrequency,
        interval: Int = 1,
        weekdays: Set<Int> = [],
        monthDays: Set<Int> = [],
        monthlyWeekday: Int? = nil,
        monthlyWeekdayOrdinal: Int? = nil,
        count: Int? = nil,
        until: Date? = nil,
        repeatFrom: RepeatFrom = .originalDate
    ) {
        self.frequency = frequency
        self.interval = max(1, interval)
        self.weekdays = weekdays
        self.monthDays = monthDays
        self.monthlyWeekday = monthlyWeekday
        self.monthlyWeekdayOrdinal = monthlyWeekdayOrdinal
        self.count = count
        self.until = until
        self.repeatFrom = repeatFrom
    }

    public var isEffective: Bool { interval > 0 && (count ?? 1) > 0 }

    /// `true` when the monthly rule uses "Nth weekday" rather than a day of month.
    /// `monthDays` wins when both are present, matching the RRULE export precedence.
    public var usesMonthlyWeekday: Bool {
        frequency == .monthly && monthDays.isEmpty && monthlyWeekday != nil && monthlyWeekdayOrdinal != nil
    }

    public static let none = RecurrenceRule(frequency: .daily, interval: 1)
}

/// Generates occurrences for a recurrence rule.
///
/// The engine intentionally supports only the subset needed by Veyra:
/// daily/weekly/monthly/yearly, interval, weekday, month-day, count and until,
/// plus EXDATE / single-occurrence override / series split through
/// `RecurrenceException`. It does not implement BYSETPOS, RDATE, or
/// timezone-rewriting rules.
public struct RecurrenceEngine: Sendable {
    public var calendar: Calendar
    public var timeZone: TimeZone

    public init(calendar: Calendar = .current, timeZone: TimeZone = .current) {
        self.calendar = calendar
        self.timeZone = timeZone
    }

    /// Returns up to `limit` occurrences on or after `start`, with exceptions applied.
    ///
    /// `exdate` removes an occurrence, `override` moves it to `newDate`, and `split`
    /// ends the series at that occurrence (which belongs to the new series).
    public func occurrences(
        start: Date,
        rule: RecurrenceRule,
        limit: Int = 100,
        seriesAnchor: Date? = nil,
        exceptions: [RecurrenceException] = []
    ) -> [Date] {
        guard rule.isEffective else { return [] }
        guard !exceptions.isEmpty else {
            return expand(start: start, rule: rule, limit: limit, seriesAnchor: seriesAnchor)
        }
        // Over-fetch so that removing exceptions still leaves `limit` results.
        let raw = expand(
            start: start,
            rule: rule,
            limit: limit + exceptions.count,
            seriesAnchor: seriesAnchor
        )
        return Array(applying(exceptions, to: raw).prefix(limit))
    }

    /// Expands a rule without looking at exceptions.
    private func expand(
        start: Date,
        rule: RecurrenceRule,
        limit: Int,
        seriesAnchor: Date?
    ) -> [Date] {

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

    /// Returns the next occurrence for a repeating task, skipping exceptions.
    ///
    /// - `.originalDate`: the next occurrence of the original series strictly after
    ///   `date` (the series grid stays anchored at `anchor`).
    /// - `.completionDate`: the next matching day strictly after the completion day;
    ///   the interval is measured from completion and the anchor's time of day is kept.
    /// - `.calendarDefault`: the next occurrence of the original series strictly after
    ///   `date`, which lets callers skip occurrences that expired before completion.
    ///
    /// `exdate` and `split` are honoured: a skipped occurrence is never returned, and a
    /// series that was split returns `nil` once the split point is reached. `override`
    /// is deliberately ignored here — an override moves an *already materialised*
    /// instance, it does not move the grid the next instance is generated from.
    public func nextOccurrence(
        after date: Date,
        rule: RecurrenceRule,
        anchor: Date,
        completion: Date? = nil,
        exceptions: [RecurrenceException] = []
    ) -> Date? {
        guard rule.isEffective else { return nil }

        // Wide enough that a run of exdates cannot exhaust the candidate window.
        let window = max(8, min(64, (rule.count ?? 0) + exceptions.count + 4))
        let candidates = rawNextOccurrences(
            after: date,
            rule: rule,
            anchor: anchor,
            completion: completion,
            window: window
        )

        let excluded = exceptions.filter { $0.kind == .exdate || $0.kind == .split }
        let splitStart = exceptions
            .compactMap { $0.kind == .split ? calendar.startOfDay(for: $0.originalDate) : nil }
            .min()

        for candidate in candidates {
            if let splitStart, calendar.startOfDay(for: candidate) >= splitStart {
                return nil
            }
            if excluded.contains(where: { isSameDay($0.originalDate, candidate) }) {
                continue
            }
            return candidate
        }
        return nil
    }

    /// Raw candidates for `nextOccurrence`, before exceptions are applied.
    private func rawNextOccurrences(
        after date: Date,
        rule: RecurrenceRule,
        anchor: Date,
        completion: Date?,
        window: Int
    ) -> [Date] {
        switch rule.repeatFrom {
        case .completionDate:
            let completionDate = completion ?? date
            let completionDay = calendar.startOfDay(for: completionDate)
            let anchorTime = calendar.dateComponents([.hour, .minute, .second], from: anchor)
            // The new series starts on the completion day so the interval is measured
            // from completion, but the completion day itself is never returned.
            let seriesStart = occurrence(on: completionDay, time: anchorTime) ?? completionDate
            let nextDay = calendar.date(byAdding: .day, value: 1, to: completionDay) ?? completionDate
            return expand(start: nextDay, rule: rule, limit: window, seriesAnchor: seriesStart)

        case .originalDate, .calendarDefault:
            return expand(start: date, rule: rule, limit: window, seriesAnchor: anchor)
                .filter { $0 > date }
        }
    }

    // MARK: - Exceptions

    /// Applies exceptions to an already-expanded occurrence list.
    ///
    /// - `exdate`: the occurrence disappears.
    /// - `override`: the occurrence is replaced by `newDate` (dropped when `nil`).
    /// - `split`: the occurrence and everything after it leave this series.
    public func applying(
        _ exceptions: [RecurrenceException],
        to dates: [Date]
    ) -> [Date] {
        guard !exceptions.isEmpty else { return dates }

        let splitStart = exceptions
            .compactMap { $0.kind == .split ? calendar.startOfDay(for: $0.originalDate) : nil }
            .min()

        var result: [Date] = []
        for date in dates {
            if let splitStart, calendar.startOfDay(for: date) >= splitStart { break }

            guard let exception = exceptions.first(where: { isSameDay($0.originalDate, date) }) else {
                result.append(date)
                continue
            }
            switch exception.kind {
            case .exdate, .split:
                continue
            case .override:
                if let newDate = exception.newDate { result.append(newDate) }
            }
        }
        return result.sorted()
    }

    /// Two timestamps belong to the same calendar day in the engine's calendar.
    public func isSameDay(_ lhs: Date, _ rhs: Date) -> Bool {
        calendar.isDate(lhs, inSameDayAs: rhs)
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

            // Day-of-month wins if both modes are stored (defensive: the UI keeps
            // them mutually exclusive).
            if !rule.monthDays.isEmpty {
                let allowed = Array(rule.monthDays)
                if allowed.contains(day) { return true }
                if allowed.contains(where: { $0 < 0 }) {
                    let daysInMonth = calendar.range(of: .day, in: .month, for: date)?.count ?? 0
                    return allowed.contains { $0 < 0 && day == daysInMonth + $0 + 1 }
                }
                return false
            }

            if let weekday = rule.monthlyWeekday,
               let ordinal = rule.monthlyWeekdayOrdinal {
                guard weekday == comps.weekday else { return false }
                if ordinal > 0 {
                    return (day - 1) / 7 + 1 == ordinal
                }
                let daysInMonth = calendar.range(of: .day, in: .month, for: date)?.count ?? 0
                return day + 7 > daysInMonth
            }

            return day == anchorDay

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
