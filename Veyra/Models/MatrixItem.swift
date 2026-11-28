import Foundation
import SwiftData

/// A saved Eisenhower-matrix configuration.
///
/// The matrix is not a task container: tasks stay in their lists and are displayed
/// in a quadrant by comparing urgency and importance.
@Model
final class MatrixProfile {
    @Attribute(.unique) var id: UUID
    var name: String
    var isDefault: Bool
    var sortOrder: Int
    var createdAt: Date
    var modifiedAt: Date
    var deletedAt: Date?

    init(
        id: UUID = UUID(),
        name: String,
        isDefault: Bool = false,
        sortOrder: Int = 0,
        createdAt: Date = .now,
        modifiedAt: Date = .now,
        deletedAt: Date? = nil
    ) {
        self.id = id
        self.name = name
        self.isDefault = isDefault
        self.sortOrder = sortOrder
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
        self.deletedAt = deletedAt
    }

    var isTrashed: Bool { deletedAt != nil }
}

/// One of the four quadrants of a matrix profile.
@Model
final class MatrixQuadrant {
    @Attribute(.unique) var id: UUID
    var profileID: UUID
    /// 0 = urgent+important, 1 = not urgent+important,
    /// 2 = urgent+not important, 3 = neither.
    var index: Int
    var name: String
    var colorHex: String
    var sortOrder: Int
    var createdAt: Date
    var modifiedAt: Date

    init(
        id: UUID = UUID(),
        profileID: UUID,
        index: Int,
        name: String,
        colorHex: String = "#0A84FF",
        sortOrder: Int = 0,
        createdAt: Date = .now,
        modifiedAt: Date = .now
    ) {
        self.id = id
        self.profileID = profileID
        self.index = index
        self.name = name
        self.colorHex = colorHex
        self.sortOrder = sortOrder
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
    }
}
