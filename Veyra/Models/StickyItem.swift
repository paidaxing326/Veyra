import Foundation
import SwiftData

/// A floating desktop sticky note.
@Model
final class StickyItem {
    @Attribute(.unique) var id: UUID
    var title: String
    var body: String
    var colorHex: String
    /// Window origin/size in screen points, so a note reopens where it was left.
    var positionX: Double
    var positionY: Double
    var width: Double
    var height: Double
    var isCollapsed: Bool
    var sortOrder: Int
    var createdAt: Date
    var modifiedAt: Date
    var deletedAt: Date?

    init(
        id: UUID = UUID(),
        title: String = "",
        body: String = "",
        colorHex: String = "#FFD60A",
        positionX: Double = 0,
        positionY: Double = 0,
        width: Double = 240,
        height: Double = 200,
        isCollapsed: Bool = false,
        sortOrder: Int = 0,
        createdAt: Date = .now,
        modifiedAt: Date = .now,
        deletedAt: Date? = nil
    ) {
        self.id = id
        self.title = title
        self.body = body
        self.colorHex = colorHex
        self.positionX = positionX
        self.positionY = positionY
        self.width = width
        self.height = height
        self.isCollapsed = isCollapsed
        self.sortOrder = sortOrder
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
        self.deletedAt = deletedAt
    }

    var isTrashed: Bool { deletedAt != nil }
}
