import Foundation
import SwiftData

/// A saved smart list (`ZTTFILTER`).
///
/// The condition tree is stored as JSON so the rule survives schema changes and can
/// be exported/imported without a dedicated join table.
@Model
final class FilterItem {
    @Attribute(.unique) var id: UUID
    var name: String
    var conditionJSON: Data
    var colorHex: String
    var icon: String
    var sortOrder: Int
    var createdAt: Date
    var modifiedAt: Date
    var deletedAt: Date?
    /// Hide the smart list from the sidebar while it matches no tasks.
    var showOnlyWhenNonEmpty: Bool
    /// Show tasks that fall due within the next N days even if they are outside today.
    var leadDays: Int

    init(
        id: UUID = UUID(),
        name: String,
        rule: FilterRule,
        colorHex: String = "#5B5BD6",
        icon: String = "line.3.horizontal.decrease.circle",
        sortOrder: Int = 0,
        showOnlyWhenNonEmpty: Bool = false,
        leadDays: Int = 0,
        createdAt: Date = .now,
        modifiedAt: Date = .now,
        deletedAt: Date? = nil
    ) {
        self.id = id
        self.name = name
        self.conditionJSON = (try? FilterCompiler.encode(rule)) ?? Data("null".utf8)
        self.colorHex = colorHex
        self.icon = icon
        self.sortOrder = sortOrder
        self.showOnlyWhenNonEmpty = showOnlyWhenNonEmpty
        self.leadDays = leadDays
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
        self.deletedAt = deletedAt
    }

    var isTrashed: Bool { deletedAt != nil }

    /// The decoded rule, or `nil` when the stored JSON is corrupt or from a newer
    /// schema. Callers must treat `nil` as "matches nothing" rather than crash.
    var rule: FilterRule? {
        get { try? FilterCompiler.decode(conditionJSON) }
        set {
            conditionJSON = newValue.flatMap { try? FilterCompiler.encode($0) } ?? Data("null".utf8)
        }
    }
}
