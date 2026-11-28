import Foundation
import SwiftData
import UniformTypeIdentifiers
import AppKit

// MARK: - Errors

enum AttachmentError: LocalizedError {
    case fileMissing
    case copyFailed(String)
    case duplicateName
    case invalidLink

    var errorDescription: String? {
        switch self {
        case .fileMissing:
            VeyraL10n.text(
                "attachment.error.missing",
                en: "The file can’t be found. It may have been moved or deleted.",
                zh: "找不到该文件，它可能已被移动或删除。"
            )
        case .copyFailed(let message):
            String(
                format: VeyraL10n.text(
                    "attachment.error.copyFailed.format",
                    en: "The attachment couldn’t be copied (%@).",
                    zh: "附件复制失败（%@）。"
                ),
                message
            )
        case .duplicateName:
            VeyraL10n.text(
                "attachment.error.duplicate",
                en: "An attachment with this name already exists on the task.",
                zh: "任务中已存在同名附件。"
            )
        case .invalidLink:
            VeyraL10n.text(
                "attachment.error.invalidLink",
                en: "Enter a valid http or https link.",
                zh: "请输入有效的 http 或 https 链接。"
            )
        }
    }
}

// MARK: - Storage

/// Where attachment bytes live and how stored paths are resolved.
///
/// Everything is relative to `<Application Support>/Veyra/Attachments` so a library can
/// be moved or restored without leaking absolute paths into the store (NFR-006 / A8).
@MainActor
enum AttachmentStorage {
    /// Test hook: when non-nil, attachment bytes live here instead of the app
    /// container. Production code never sets it.
    static var overrideRoot: URL?

    static var rootDirectory: URL {
        let base = overrideRoot
            ?? FileManager.default
                .urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                .map { $0.appendingPathComponent("Veyra", isDirectory: true) }
            ?? FileManager.default.temporaryDirectory
                .appendingPathComponent("Veyra", isDirectory: true)
        return base.appendingPathComponent("Attachments", isDirectory: true)
    }

    static func directory(for taskID: UUID) -> URL {
        rootDirectory.appendingPathComponent(taskID.uuidString, isDirectory: true)
    }

    /// Canonical form of a stored path: `/` separators, no leading slash, no `.` or
    /// empty segments. `nil` means the path is unusable (escapes the container).
    static func normalize(_ path: String) -> String? {
        guard !path.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        let parts = path
            .replacingOccurrences(of: "\\", with: "/")
            .split(separator: "/")
            .map(String.init)
            .filter { !$0.isEmpty && $0 != "." }
        guard !parts.isEmpty, !parts.contains("..") else { return nil }
        return parts.joined(separator: "/")
    }

    /// Absolute URL for a stored path, or `nil` when it would escape the container.
    static func url(forRelativePath path: String) -> URL? {
        guard let normalized = normalize(path) else { return nil }
        let root = rootDirectory.standardizedFileURL
        let url = root.appendingPathComponent(normalized).standardizedFileURL
        guard url.path.hasPrefix(root.path) else { return nil }
        return url
    }

    /// Strips path separators and characters Finder/Windows cannot represent.
    static func sanitizeFilename(_ name: String) -> String {
        let invalid = CharacterSet(charactersIn: "/\\:?%*|\"<>\0")
        let cleaned = name
            .components(separatedBy: invalid)
            .joined(separator: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmed = String(cleaned.prefix(120))
        return trimmed.isEmpty
            ? VeyraL10n.text("attachment.untitled", en: "Attachment", zh: "附件")
            : trimmed
    }

    struct CopiedFile {
        let relativePath: String
        let size: Int64
        let type: UTType
    }

    /// Copies a user-chosen file into the container and returns its relative path.
    ///
    /// The UUID prefix keeps the on-disk name unique even when two attachments share a
    /// display name, so neither file ever overwrites the other.
    static func copy(_ source: URL, taskID: UUID, attachmentID: UUID) throws -> CopiedFile {
        let didStart = source.startAccessingSecurityScopedResource()
        defer { if didStart { source.stopAccessingSecurityScopedResource() } }

        guard FileManager.default.fileExists(atPath: source.path) else {
            throw AttachmentError.fileMissing
        }

        let values = try? source.resourceValues(forKeys: [.fileSizeKey, .contentTypeKey])
        let type = values?.contentType
            ?? UTType(filenameExtension: source.pathExtension)
            ?? .data
        let size = Int64(values?.fileSize ?? 0)

        let destinationDirectory = directory(for: taskID)
        do {
            try FileManager.default.createDirectory(
                at: destinationDirectory,
                withIntermediateDirectories: true
            )
        } catch {
            throw AttachmentError.copyFailed(error.localizedDescription)
        }

        let name = sanitizeFilename(source.lastPathComponent)
        let destination = destinationDirectory
            .appendingPathComponent("\(attachmentID.uuidString)-\(name)", isDirectory: false)

        do {
            if FileManager.default.fileExists(atPath: destination.path) {
                try FileManager.default.removeItem(at: destination)
            }
            try FileManager.default.copyItem(at: source, to: destination)
        } catch {
            throw AttachmentError.copyFailed(error.localizedDescription)
        }

        return CopiedFile(
            relativePath: "\(taskID.uuidString)/\(attachmentID.uuidString)-\(name)",
            size: size,
            type: type
        )
    }

    /// Best-effort file removal. A missing file is not an error: the row may already
    /// have been cleaned up and the user should never see a failure for it.
    static func removeFile(relativePath: String) {
        guard let url = url(forRelativePath: relativePath) else { return }
        try? FileManager.default.removeItem(at: url)
    }
}

// MARK: - AppModel API

extension AppModel {
    /// Attachments that are not in the Trash, oldest first.
    func attachments(for task: TaskItem) -> [AttachmentItem] {
        attachmentRows(taskID: task.id, context: task.modelContext, includeDeleted: false)
    }

    /// Soft-deleted attachments, newest first. Kept so the user can undo a removal.
    func deletedAttachments(for task: TaskItem) -> [AttachmentItem] {
        attachmentRows(taskID: task.id, context: task.modelContext, includeDeleted: true)
            .filter(\.isTrashed)
            .sorted { ($0.deletedAt ?? .distantPast) > ($1.deletedAt ?? .distantPast) }
    }

    func attachmentCount(for task: TaskItem) -> Int {
        attachments(for: task).count
    }

    /// Absolute URL for the attachment, or `nil` when the stored path is unusable.
    func resolvedURL(for item: AttachmentItem) -> URL? {
        if item.isLink { return URL(string: item.localPath) }
        return AttachmentStorage.url(forRelativePath: item.localPath)
    }

    /// `false` for a missing or unresolvable file. Links are never "missing".
    func attachmentFileExists(_ item: AttachmentItem) -> Bool {
        guard !item.isLink, let url = resolvedURL(for: item) else { return item.isLink }
        return FileManager.default.fileExists(atPath: url.path)
    }

    /// Copies a file into the container and attaches it to `task`.
    ///
    /// Throws `duplicateName` when the task already has an attachment with the same
    /// filename, so the caller can ask before adding a second copy.
    @discardableResult
    func addAttachment(
        to task: TaskItem,
        fileURL: URL,
        allowDuplicate: Bool = false
    ) throws -> AttachmentItem {
        guard task.modelContext != nil else { throw AttachmentError.fileMissing }

        let incomingName = fileURL.lastPathComponent
        if !allowDuplicate,
           attachments(for: task).contains(where: {
               $0.filename.caseInsensitiveCompare(incomingName) == .orderedSame
           }) {
            throw AttachmentError.duplicateName
        }

        let attachmentID = UUID()
        let copied = try AttachmentStorage.copy(fileURL, taskID: task.id, attachmentID: attachmentID)
        let item = AttachmentItem(
            id: attachmentID,
            taskID: task.id,
            filename: incomingName,
            localPath: copied.relativePath,
            fileSize: copied.size,
            fileType: copied.type.identifier
        )
        task.modelContext?.insert(item)
        task.modifiedAt = .now
        save()

        let taskID = task.id
        undoStack.register(UndoableChange(
            name: VeyraL10n.text("attachment.undo.add", en: "Add attachment", zh: "添加附件"),
            undo: { [weak self] in
                self?.setAttachmentDeleted(attachmentID, taskID: taskID, deleted: true)
            },
            redo: { [weak self] in
                self?.setAttachmentDeleted(attachmentID, taskID: taskID, deleted: false)
            }
        ))
        return item
    }

    /// Attaches a web link. No bytes are copied; the URL is the payload.
    @discardableResult
    func addLinkAttachment(to task: TaskItem, url: URL, title: String? = nil) throws -> AttachmentItem {
        guard task.modelContext != nil else { throw AttachmentError.fileMissing }
        guard let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https" else {
            throw AttachmentError.invalidLink
        }

        let trimmedTitle = title?.trimmingCharacters(in: .whitespacesAndNewlines)
        let fallback = url.host ?? url.absoluteString
        let item = AttachmentItem(
            taskID: task.id,
            filename: (trimmedTitle?.isEmpty == false) ? trimmedTitle! : fallback,
            localPath: url.absoluteString,
            fileSize: 0,
            fileType: UTType.url.identifier
        )
        task.modelContext?.insert(item)
        task.modifiedAt = .now
        save()

        let taskID = task.id
        let attachmentID = item.id
        undoStack.register(UndoableChange(
            name: VeyraL10n.text("attachment.undo.addLink", en: "Add link", zh: "添加链接"),
            undo: { [weak self] in
                self?.setAttachmentDeleted(attachmentID, taskID: taskID, deleted: true)
            },
            redo: { [weak self] in
                self?.setAttachmentDeleted(attachmentID, taskID: taskID, deleted: false)
            }
        ))
        return item
    }

    /// Soft delete: the row survives (with `deletedAt`) so the removal can be undone.
    func removeAttachment(_ item: AttachmentItem) {
        guard !item.isTrashed else { return }
        let taskID = item.taskID
        let attachmentID = item.id
        setAttachmentDeleted(attachmentID, taskID: taskID, deleted: true)

        undoStack.register(UndoableChange(
            name: VeyraL10n.text("attachment.undo.remove", en: "Remove attachment", zh: "移除附件"),
            undo: { [weak self] in
                self?.restoreAttachment(id: attachmentID, taskID: taskID)
            },
            redo: { [weak self] in
                self?.setAttachmentDeleted(attachmentID, taskID: taskID, deleted: true)
            }
        ))
    }

    /// Takes a soft-deleted attachment back out of the Trash.
    /// Returns `false` when the row or its file is gone.
    @discardableResult
    func restoreAttachment(id attachmentID: UUID, taskID: UUID) -> Bool {
        guard let task = tasks.first(where: { $0.id == taskID }),
              let context = task.modelContext,
              let item = attachment(with: attachmentID, taskID: taskID, context: context) else {
            return false
        }
        if !item.isLink && !attachmentFileExists(item) { return false }
        item.deletedAt = nil
        item.modifiedAt = .now
        save()
        return true
    }

    /// Irreversible: deletes the row and the file in the container.
    func permanentlyDeleteAttachment(_ item: AttachmentItem) {
        guard let context = item.modelContext else { return }
        let relativePath = item.localPath
        let isLink = item.isLink
        let taskID = item.taskID

        context.delete(item)
        save()

        if !isLink {
            AttachmentStorage.removeFile(relativePath: relativePath)
            removeDirectoryIfEmpty(AttachmentStorage.directory(for: taskID))
        }
    }

    /// Marks an attachment deleted/restored by identifier. Used by undo/redo, where the
    /// original `@Model` instance may already have been released.
    @discardableResult
    func setAttachmentDeleted(_ attachmentID: UUID, taskID: UUID, deleted: Bool) -> Bool {
        guard let task = tasks.first(where: { $0.id == taskID }),
              let context = task.modelContext,
              let item = attachment(with: attachmentID, taskID: taskID, context: context) else {
            return false
        }
        item.deletedAt = deleted ? .now : nil
        item.modifiedAt = .now
        save()
        return true
    }

    /// Opens the attachment with its default application (or the browser for links).
    /// Returns `false` when the file is missing so the caller can explain why.
    @discardableResult
    func openAttachment(_ item: AttachmentItem) -> Bool {
        guard let url = resolvedURL(for: item) else { return false }
        if !item.isLink && !FileManager.default.fileExists(atPath: url.path) { return false }
        return NSWorkspace.shared.open(url)
    }

    /// Reveals the attachment in Finder. Links have nothing to reveal.
    @discardableResult
    func revealAttachmentInFinder(_ item: AttachmentItem) -> Bool {
        guard !item.isLink,
              let url = resolvedURL(for: item),
              FileManager.default.fileExists(atPath: url.path) else {
            return false
        }
        NSWorkspace.shared.activateFileViewerSelecting([url])
        return true
    }

    /// Housekeeping: drops attachment rows whose task no longer exists (the task was
    /// purged from the Trash) and rows that were removed more than `retention` ago,
    /// deleting their files. Returns how many rows were removed.
    ///
    /// `AppModel.permanentlyDeleteTask` lives in the base class, which this workstream
    /// cannot edit, so the sweep runs when the attachments surface appears. It is
    /// idempotent and cheap (one fetch over a small table).
    @discardableResult
    func purgeOrphanedAttachments(retention: TimeInterval = 30 * 24 * 60 * 60) -> Int {
        let maintenance = ModelContext(container)
        maintenance.autosaveEnabled = false

        let descriptor = FetchDescriptor<AttachmentItem>(sortBy: [SortDescriptor(\.createdAt)])
        let rows = (try? maintenance.fetch(descriptor)) ?? []
        let liveTaskIDs = Set(tasks.map(\.id))
        let cutoff = Date.now.addingTimeInterval(-retention)
        var removed = 0

        for row in rows {
            let orphaned = !liveTaskIDs.contains(row.taskID)
            let expired = row.isTrashed && (row.deletedAt ?? .distantPast) < cutoff
            guard orphaned || expired else { continue }

            let relativePath = row.localPath
            let isLink = row.isLink
            maintenance.delete(row)
            if !isLink {
                AttachmentStorage.removeFile(relativePath: relativePath)
            }
            removed += 1
        }

        if removed > 0 {
            try? maintenance.save()
        }
        return removed
    }

    // MARK: - Private

    private func attachmentRows(
        taskID: UUID,
        context: ModelContext?,
        includeDeleted: Bool
    ) -> [AttachmentItem] {
        guard let context else { return [] }
        let descriptor = FetchDescriptor<AttachmentItem>(
            predicate: #Predicate { row in
                row.taskID == taskID && (includeDeleted || row.deletedAt == nil)
            },
            sortBy: [SortDescriptor(\.createdAt)]
        )
        return (try? context.fetch(descriptor)) ?? []
    }

    private func attachment(
        with id: UUID,
        taskID: UUID,
        context: ModelContext
    ) -> AttachmentItem? {
        var descriptor = FetchDescriptor<AttachmentItem>(
            predicate: #Predicate { row in
                row.id == id && row.taskID == taskID
            }
        )
        descriptor.fetchLimit = 1
        return (try? context.fetch(descriptor))?.first
    }

    private func removeDirectoryIfEmpty(_ directory: URL) {
        guard let contents = try? FileManager.default.contentsOfDirectory(atPath: directory.path),
              contents.isEmpty else { return }
        try? FileManager.default.removeItem(at: directory)
    }
}
