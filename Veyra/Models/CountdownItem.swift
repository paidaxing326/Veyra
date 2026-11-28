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
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
        self.deletedAt = deletedAt
    }

    var isTrashed: Bool { deletedAt != nil }
}
