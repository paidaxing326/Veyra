import Foundation
import SwiftData

/// How often a habit repeats.
public enum HabitFrequency: String, Codable, CaseIterable, Sendable, Equatable {
    case daily
    case weekly
    case monthly
    case everyNDays
}

/// What a check-in record means.
///
/// A skip satisfies the day without adding any value, which is what lets a user
/// take a day off without breaking a streak (UX_FLOWS §16.3).
public enum HabitCheckinKind: String, Codable, CaseIterable, Sendable {
    case checkin
    case skip
}

/// A habit the user wants to build or break.
@Model
final class HabitItem {
    @Attribute(.unique) var id: UUID
    var name: String
    var emoji: String
    var colorHex: String
    var frequencyRaw: String
    /// Weekdays (1 = Sunday ... 7 = Saturday) for weekly habits.
    var daysOfWeek: [Int]
    /// Every N days, for `everyNDays`.
    var interval: Int
    /// Target check-ins per period (default 1). The period is a day for `.daily`
    /// and `.everyNDays`, a week for `.weekly` and a month for `.monthly`.
    var targetCount: Int
    var startDate: Date
    /// Minutes after midnight for the daily reminder, e.g. 9 * 60.
    var reminderMinutes: Int?
    var isArchived: Bool
    var sortOrder: Int
    var createdAt: Date
    var modifiedAt: Date
    var deletedAt: Date?

    init(
        id: UUID = UUID(),
        name: String,
        emoji: String = "✓",
        colorHex: String = "#5B5BD6",
        frequency: HabitFrequency = .daily,
        daysOfWeek: [Int] = [],
        interval: Int = 1,
        targetCount: Int = 1,
        startDate: Date = .now,
        reminderMinutes: Int? = nil,
        isArchived: Bool = false,
        sortOrder: Int = 0,
        createdAt: Date = .now,
        modifiedAt: Date = .now,
        deletedAt: Date? = nil
    ) {
        self.id = id
        self.name = name
        self.emoji = emoji
        self.colorHex = colorHex
        self.frequencyRaw = frequency.rawValue
        self.daysOfWeek = daysOfWeek
        self.interval = max(1, interval)
        self.targetCount = max(1, targetCount)
        self.startDate = startDate
        self.reminderMinutes = reminderMinutes
        self.isArchived = isArchived
        self.sortOrder = sortOrder
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
        self.deletedAt = deletedAt
    }

    var frequency: HabitFrequency {
        get { HabitFrequency(rawValue: frequencyRaw) ?? .daily }
        set { frequencyRaw = newValue.rawValue }
    }

    var isTrashed: Bool { deletedAt != nil }

    /// Archived habits keep their history but stop appearing in "today" lists.
    var isActive: Bool { !isArchived && deletedAt == nil }
}

/// One check-in against a habit. `date` is stored as the local start-of-day so a
/// check-in is unique per calendar day regardless of time zone drift.
@Model
final class HabitCheckinItem {
    @Attribute(.unique) var id: UUID
    var habitID: UUID
    var date: Date
    /// Number of units completed (gym sessions, glasses of water...).
    var value: Double
    var note: String
    /// `checkin` or `skip`. Defaulted so stores created before this column existed
    /// still open (the same additive-migration contract as the other v2 columns).
    var kindRaw: String = HabitCheckinKind.checkin.rawValue
    var createdAt: Date

    init(
        id: UUID = UUID(),
        habitID: UUID,
        date: Date,
        value: Double = 1,
        note: String = "",
        kind: HabitCheckinKind = .checkin,
        createdAt: Date = .now
    ) {
        self.id = id
        self.habitID = habitID
        self.date = date
        self.value = value
        self.note = note
        self.kindRaw = kind.rawValue
        self.createdAt = createdAt
    }

    var kind: HabitCheckinKind {
        get { HabitCheckinKind(rawValue: kindRaw) ?? .checkin }
        set { kindRaw = newValue.rawValue }
    }
}

// MARK: - Pure habit arithmetic

/// Streaks, completion rates and due-day maths.
///
/// Deliberately free of SwiftData and of `Date.now`: every function takes the
/// records and a reference date, so the behaviour is unit-testable and a change
/// to the calendar rules cannot silently drift.
enum HabitMath {
    /// Guard against pathological stores (start date year 1) in the period walk.
    private static let maxPeriods = 1_200

    static func dayStart(_ date: Date, calendar: Calendar = .current) -> Date {
        calendar.startOfDay(for: date)
    }

    /// Whether the habit expects anything of the user on this calendar day.
    static func isDue(_ habit: HabitItem, on date: Date, calendar: Calendar = .current) -> Bool {
        let day = calendar.startOfDay(for: date)
        let start = calendar.startOfDay(for: habit.startDate)
        guard day >= start else { return false }

        switch habit.frequency {
        case .daily, .monthly:
            return true
        case .weekly:
            if habit.daysOfWeek.isEmpty { return true }
            return habit.daysOfWeek.contains(calendar.component(.weekday, from: day))
        case .everyNDays:
            let days = calendar.dateComponents([.day], from: start, to: day).day ?? 0
            return days % max(1, habit.interval) == 0
        }
    }

    /// The reporting window a date belongs to, or `nil` when the day is not part
    /// of the habit's schedule (a rest day, or before the start date).
    static func period(
        for habit: HabitItem,
        containing date: Date,
        calendar: Calendar = .current
    ) -> DateInterval? {
        let day = calendar.startOfDay(for: date)
        guard day >= calendar.startOfDay(for: habit.startDate) else { return nil }

        switch habit.frequency {
        case .daily, .everyNDays:
            guard isDue(habit, on: day, calendar: calendar) else { return nil }
            return calendar.dateInterval(of: .day, for: day)
        case .weekly:
            return calendar.dateInterval(of: .weekOfYear, for: day)
        case .monthly:
            return calendar.dateInterval(of: .month, for: day)
        }
    }

    /// Sum of check-in values inside a period. Skips contribute 0.
    static func value(
        _ habit: HabitItem,
        checkins: [HabitCheckinItem],
        in interval: DateInterval
    ) -> Double {
        checkins
            .filter {
                $0.habitID == habit.id
                    && $0.kind == .checkin
                    && $0.date >= interval.start
                    && $0.date < interval.end
            }
            .reduce(0) { $0 + $1.value }
    }

    static func hasSkip(
        _ habit: HabitItem,
        checkins: [HabitCheckinItem],
        in interval: DateInterval
    ) -> Bool {
        checkins.contains {
            $0.habitID == habit.id
                && $0.kind == .skip
                && $0.date >= interval.start
                && $0.date < interval.end
        }
    }

    /// A period is satisfied by reaching the target, or by an explicit skip.
    static func isSatisfied(
        _ habit: HabitItem,
        checkins: [HabitCheckinItem],
        in interval: DateInterval
    ) -> Bool {
        value(habit, checkins: checkins, in: interval) >= Double(habit.targetCount)
            || hasSkip(habit, checkins: checkins, in: interval)
    }

    /// Check-in value recorded on this specific calendar day (not the whole week /
    /// month period). The week grid draws one circle per day, so a weekly habit
    /// must show which days actually have a check-in rather than painting every
    /// day of a satisfied week.
    static func dayValue(
        _ habit: HabitItem,
        checkins: [HabitCheckinItem],
        on date: Date,
        calendar: Calendar = .current
    ) -> Double {
        let day = calendar.startOfDay(for: date)
        return checkins
            .filter {
                $0.habitID == habit.id
                    && $0.kind == .checkin
                    && calendar.isDate($0.date, inSameDayAs: day)
            }
            .reduce(0) { $0 + $1.value }
    }

    static func isCompleted(
        _ habit: HabitItem,
        checkins: [HabitCheckinItem],
        on date: Date,
        calendar: Calendar = .current
    ) -> Bool {
        guard let period = period(for: habit, containing: date, calendar: calendar) else {
            return false
        }
        return isSatisfied(habit, checkins: checkins, in: period)
    }

    /// 0…1 fill level for a heatmap cell. Non-due days are 0.
    static func intensity(
        _ habit: HabitItem,
        checkins: [HabitCheckinItem],
        on date: Date,
        calendar: Calendar = .current
    ) -> Double {
        guard isDue(habit, on: date, calendar: calendar),
              let period = period(for: habit, containing: date, calendar: calendar) else {
            return 0
        }
        let value = value(habit, checkins: checkins, in: period)
        return min(1, value / Double(max(1, habit.targetCount)))
    }

    /// Consecutive satisfied periods ending at `now`.
    ///
    /// Today's unfinished period is a grace period: a daily habit read at 09:00
    /// still shows yesterday's streak rather than 0.
    static func currentStreak(
        _ habit: HabitItem,
        checkins: [HabitCheckinItem],
        asOf now: Date = .now,
        calendar: Calendar = .current
    ) -> Int {
        let periods = duePeriods(habit, asOf: now, calendar: calendar)
        guard !periods.isEmpty else { return 0 }

        var index = periods.count - 1
        if !isSatisfied(habit, checkins: checkins, in: periods[index]) {
            index -= 1
        }

        var streak = 0
        while index >= 0, isSatisfied(habit, checkins: checkins, in: periods[index]) {
            streak += 1
            index -= 1
        }
        return streak
    }

    /// Longest run of satisfied periods since the start date.
    static func bestStreak(
        _ habit: HabitItem,
        checkins: [HabitCheckinItem],
        asOf now: Date = .now,
        calendar: Calendar = .current
    ) -> Int {
        var best = 0
        var run = 0
        for period in duePeriods(habit, asOf: now, calendar: calendar) {
            if isSatisfied(habit, checkins: checkins, in: period) {
                run += 1
                best = max(best, run)
            } else {
                run = 0
            }
        }
        return best
    }

    /// Share of due periods satisfied over the trailing `days` days (0…1).
    static func completionRate(
        _ habit: HabitItem,
        checkins: [HabitCheckinItem],
        days: Int = 30,
        asOf now: Date = .now,
        calendar: Calendar = .current
    ) -> Double {
        guard days > 0 else { return 0 }
        let end = calendar.startOfDay(for: now)
        guard let start = calendar.date(byAdding: .day, value: -(days - 1), to: end) else {
            return 0
        }

        var seen: Set<Date> = []
        var total = 0
        var done = 0
        var day = start
        while day <= end {
            if let period = period(for: habit, containing: day, calendar: calendar),
               !seen.contains(period.start) {
                seen.insert(period.start)
                total += 1
                if isSatisfied(habit, checkins: checkins, in: period) {
                    done += 1
                }
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        guard total > 0 else { return 0 }
        return Double(done) / Double(total)
    }

    static func totalValue(_ habit: HabitItem, checkins: [HabitCheckinItem]) -> Double {
        checkins
            .filter { $0.habitID == habit.id && $0.kind == .checkin }
            .reduce(0) { $0 + $1.value }
    }

    static func totalCheckins(_ habit: HabitItem, checkins: [HabitCheckinItem]) -> Int {
        checkins.filter { $0.habitID == habit.id && $0.kind == .checkin }.count
    }

    // MARK: - Period walk

    private static func duePeriods(
        _ habit: HabitItem,
        asOf now: Date,
        calendar: Calendar
    ) -> [DateInterval] {
        let today = calendar.startOfDay(for: now)
        let start = calendar.startOfDay(for: habit.startDate)
        guard start <= today else { return [] }

        var periods: [DateInterval] = []

        switch habit.frequency {
        case .daily, .everyNDays:
            var day = start
            while day <= today, periods.count < maxPeriods {
                if isDue(habit, on: day, calendar: calendar),
                   let interval = calendar.dateInterval(of: .day, for: day) {
                    periods.append(interval)
                }
                guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
                day = next
            }

        case .weekly:
            var week = calendar.dateInterval(of: .weekOfYear, for: start)?.start ?? start
            while week <= today, periods.count < maxPeriods {
                if let interval = calendar.dateInterval(of: .weekOfYear, for: week) {
                    periods.append(interval)
                }
                guard let next = calendar.date(byAdding: .weekOfYear, value: 1, to: week) else {
                    break
                }
                week = next
            }

        case .monthly:
            var month = calendar.dateInterval(of: .month, for: start)?.start ?? start
            while month <= today, periods.count < maxPeriods {
                if let interval = calendar.dateInterval(of: .month, for: month) {
                    periods.append(interval)
                }
                guard let next = calendar.date(byAdding: .month, value: 1, to: month) else {
                    break
                }
                month = next
            }
        }

        return periods
    }
}
