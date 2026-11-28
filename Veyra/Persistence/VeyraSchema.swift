import Foundation
import SwiftData

/// The complete schema for the local store.
///
/// Every entity is registered here so `AppModel` has exactly one place to reason
/// about what a store contains. Adding an entity is an *additive* change: SwiftData
/// performs a lightweight migration on first launch and leaves existing rows alone.
enum VeyraSchema {
    /// Bumped whenever the entity list or a stored property changes.
    /// - 1: M1.2 (tasks, projects, tags, checklist items)
    /// - 2: M1.3 (folders, sections, filters, repeat exceptions, notes, templates,
    ///   attachments, habits, focus, countdown, stickies, matrix, activity)
    /// - 3: M1.3-B (task↔tag join table, list → folder assignment)
    static let version = 3

    static var entities: [any PersistentModel.Type] {
        [
            TaskItem.self,
            ProjectItem.self,
            TagItem.self,
            TaskTag.self,
            ChecklistItem.self,

            ProjectGroup.self,
            SectionItem.self,
            FilterItem.self,
            RepeatException.self,

            NoteItem.self,
            TemplateItem.self,
            AttachmentItem.self,

            HabitItem.self,
            HabitCheckinItem.self,
            FocusSessionItem.self,
            CountdownItem.self,
            StickyItem.self,

            MatrixProfile.self,
            MatrixQuadrant.self,
            ActivityItem.self
        ]
    }
}
