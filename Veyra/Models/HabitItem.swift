import Foundation
import SwiftData

/// How often a habit repeats.
public enum HabitFrequency: String, Codable, CaseIterable, Sendable, Equatable {
    case daily
    case weekly
    case monthly
    case everyNDays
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
    /// Target check-ins per period (default 1).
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
    var createdAt: Date

    init(
        id: UUID = UUID(),
        habitID: UUID,
        date: Date,
        value: Double = 1,
        note: String = "",
        createdAt: Date = .now
    ) {
        self.id = id
        self.habitID = habitID
        self.date = date
        self.value = value
        self.note = note
        self.createdAt = createdAt
    }
}
