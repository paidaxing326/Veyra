import Foundation
import SwiftData
import UniformTypeIdentifiers

/// How an attachment is presented and previewed.
///
/// Derived from the stored UTI (`fileType`) instead of being persisted, so adding a
/// kind is a code change rather than a schema migration.
enum AttachmentKind: String {
    case image
    case pdf
    case text
    case audio
    case video
    case link
    case file

    var systemImage: String {
        switch self {
        case .image: "photo"
        case .pdf: "doc.richtext"
        case .text: "doc.text"
        case .audio: "waveform"
        case .video: "film"
        case .link: "link"
        case .file: "doc"
        }
    }

    var localizedTitle: String {
        switch self {
        case .image: VeyraL10n.text("attachment.kind.image", en: "Image", zh: "图片")
        case .pdf: VeyraL10n.text("attachment.kind.pdf", en: "PDF", zh: "PDF")
        case .text: VeyraL10n.text("attachment.kind.text", en: "Text", zh: "文本")
        case .audio: VeyraL10n.text("attachment.kind.audio", en: "Audio", zh: "音频")
        case .video: VeyraL10n.text("attachment.kind.video", en: "Video", zh: "视频")
        case .link: VeyraL10n.text("attachment.kind.link", en: "Link", zh: "链接")
        case .file: VeyraL10n.text("attachment.kind.file", en: "File", zh: "文件")
        }
    }
}

/// A file attached to a task.
///
/// `localPath` is relative to the app container (never an absolute user path) so a
/// backup can be restored on another machine. Link attachments store the absolute
/// web URL here with `fileType == public.url`; a URL is not a filesystem path and
/// never points at the user's disk.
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

    // MARK: - Derived presentation state

    /// Presentation kind, derived from the stored UTI.
    var kind: AttachmentKind {
        if fileType == UTType.url.identifier { return .link }
        guard let type = UTType(fileType) else { return .file }
        if type.conforms(to: .image) { return .image }
        if type.conforms(to: .pdf) { return .pdf }
        if type.conforms(to: .audio) { return .audio }
        if type.conforms(to: .movie) { return .video }
        if type.conforms(to: .text) { return .text }
        return .file
    }

    var isLink: Bool { kind == .link }

    /// Name shown in the list. Falls back to a localized word for malformed rows.
    var displayName: String {
        let trimmed = filename.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty
            ? VeyraL10n.text("attachment.untitled", en: "Attachment", zh: "附件")
            : trimmed
    }

    /// Human-readable file size. Empty for links, which have no bytes on disk.
    var formattedSize: String {
        guard !isLink else { return "" }
        return ByteCountFormatter.string(fromByteCount: fileSize, countStyle: .file)
    }

    /// Host of a link attachment, e.g. `example.com`.
    var linkHost: String? {
        guard isLink, let url = URL(string: localPath) else { return nil }
        return url.host
    }
}
