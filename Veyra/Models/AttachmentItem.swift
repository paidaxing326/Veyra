import Foundation
import SwiftData

/// A file attached to a task.
///
/// `localPath` is relative to the app container (never an absolute user path) so a
/// backup can be restored on another machine.
@Model
final class AttachmentItem {
    @Attribute(.unique) var id: UUID
    var taskID: UUID
    var filename: String
    var localPath: String
    var fileSize: Int64
    /// Uniform Type Identifier, e.g. `public.png`.
    var fileType: String
    var createdAt: Date
    var modifiedAt: Date
    var deletedAt: Date?

    init(
        id: UUID = UUID(),
        taskID: UUID,
        filename: String,
        localPath: String,
        fileSize: Int64 = 0,
        fileType: String = "public.data",
        createdAt: Date = .now,
        modifiedAt: Date = .now,
        deletedAt: Date? = nil
    ) {
        self.id = id
        self.taskID = taskID
        self.filename = filename
        self.localPath = localPath
        self.fileSize = fileSize
        self.fileType = fileType
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
        self.deletedAt = deletedAt
    }

    var isTrashed: Bool { deletedAt != nil }
}
