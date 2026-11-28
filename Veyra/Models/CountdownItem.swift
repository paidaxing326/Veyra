import Foundation
import SwiftData

/// A countdown to a future date (birthday, exam, launch).
@Model
final class CountdownItem {
    @Attribute(.unique) var id: UUID
    var name: String
    var targetDate: Date
    /// Repeat the countdown every year (birthdays).
    var repeatYearly: Bool
    /// Minutes before the target date, mirroring `TaskItem.reminderOffsets`.
    var reminderOffsets: [Int]
    var colorHex: String
    var icon: String
    var sortOrder: Int
    var isPinned: Bool
    /// Archived countdowns stay in the store (and keep their history) but leave the
    /// main grid. Defaulted so pre-existing rows survive the additive migration.
    var isArchived: Bool = false
    var createdAt: Date
    var modifiedAt: Date
    var deletedAt: Date?

    init(
        id: UUID = UUID(),
        name: String,
        targetDate: Date,
        repeatYearly: Bool = false,
        reminderOffsets: [Int] = [],
        colorHex: String = "#0A84FF",
        icon: String = "hourglass",
        sortOrder: Int = 0,
        isPinned: Bool = false,
        isArchived: Bool = false,
        createdAt: Date = .now,
        modifiedAt: Date = .now,
        deletedAt: Date? = nil
    ) {
        self.id = id
        self.name = name
        self.targetDate = targetDate
        self.repeatYearly = repeatYearly
        self.reminderOffsets = Array(Set(reminderOffsets)).sorted()
        self.colorHex = colorHex
        self.icon = icon
        self.sortOrder = sortOrder
        self.isPinned = isPinned
        self.isArchived = isArchived
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
        self.deletedAt = deletedAt
    }

    var isTrashed: Bool { deletedAt != nil }

    var isActive: Bool { !isArchived && deletedAt == nil }
}

extension CountdownItem {
    /// The date this countdown currently points at.
    ///
    /// A yearly countdown that has already passed this year rolls forward to the
    /// next anniversary, which is what makes a birthday card always show a future
    /// number while keeping the original date for display.
    func effectiveTargetDate(from now: Date = .now, calendar: Calendar = .current) -> Date {
        let today = calendar.startOfDay(for: now)
        let target = calendar.startOfDay(for: targetDate)
        guard repeatYearly, target < today else { return targetDate }

        var year = calendar.component(.year, from: today)
        // Search far enough to clear a February 29 target: leap years are four
        // years apart, but century years (2100) are not leap years, so a 12-year
        // window is the smallest bound that always contains the next valid date.
        for _ in 0..<12 {
            var components = calendar.dateComponents([.month, .day], from: targetDate)
            components.year = year
            if let candidate = calendar.date(from: components),
               // February 29 rolls to March 1 in a non-leap year instead of
               // failing, so the month/day must be verified before using it.
               calendar.component(.month, from: candidate) == components.month,
               calendar.component(.day, from: candidate) == components.day,
               calendar.startOfDay(for: candidate) >= today {
                return candidate
            }
            year += 1
        }
        return targetDate
    }

    /// Whole local-calendar days from today to the effective target. Negative
    /// values mean the date is in the past (for non-repeating countdowns).
    func daysUntil(from now: Date = .now, calendar: Calendar = .current) -> Int {
        let today = calendar.startOfDay(for: now)
        let target = calendar.startOfDay(for: effectiveTargetDate(from: now, calendar: calendar))
        return calendar.dateComponents([.day], from: today, to: target).day ?? 0
    }
}
