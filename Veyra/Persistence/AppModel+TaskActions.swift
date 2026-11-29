import Foundation
import SwiftData
import AppKit
import UniformTypeIdentifiers

// MARK: - Menu model

/// The entries of the task-detail `…` menu, in display order.
///
/// TickTick's detail menu (TICKTICK_UI_AUDIT §5.1) runs: add subtask → pin → give up
/// → tags → upload attachment → start focus → task activity → save as template →
/// duplicate → copy link → open sticky → convert to note → export → print → delete.
/// Veyra keeps that sequence inside two blocks — "add content / start focus" and
/// "status" — instead of interleaving pin and give-up between the add actions, and it
/// puts its own extras (complete, manage templates, move to) in the block they belong
/// to. "Convert to Note" comes before "Duplicate", as in TickTick. Task activity and
/// the sticky note depend on later workstreams and are intentionally absent.
///
/// The view renders this list verbatim, which turns "menu order" into a property a
/// unit test can assert instead of something only a screenshot can show.
enum TaskDetailMenuKind: String, Equatable {
    case addSubtask
    case addTags
    case uploadAttachment
    case startFocus
    case separator
    case complete
    case pin
    case giveUp
    case saveAsTemplate
    case convertToNote
    case duplicate
    case copyLink
    /// IMP-11: share the task as text or as a rendered image.
    case share
    case manageTemplates
    case moveTo
    case exportAsText
    case print
    case delete
}

/// One row of the menu, including whether it is actionable for the current task.
struct TaskDetailMenuEntry: Equatable {
    let kind: TaskDetailMenuKind
    let isEnabled: Bool

    static let separator = TaskDetailMenuEntry(kind: .separator, isEnabled: true)
}

@MainActor
enum TaskDetailMenuModel {
    /// The full ordered menu for `task`.
    ///
    /// `isEnabled` is decided here (not in the view) so a disabled entry can never
    /// drift from the action it guards.
    static func entries(for task: TaskItem, model: AppModel) -> [TaskDetailMenuEntry] {
        var entries: [TaskDetailMenuEntry] = [
            TaskDetailMenuEntry(kind: .addSubtask, isEnabled: true),
            TaskDetailMenuEntry(kind: .addTags, isEnabled: true),
            TaskDetailMenuEntry(kind: .uploadAttachment, isEnabled: true),
            TaskDetailMenuEntry(
                kind: .startFocus,
                isEnabled: TaskDetailActions.canStartFocus(on: task)
            ),
            .separator
        ]

        // Status group. A "Won't Do" task is a terminal state, so it offers "Reopen"
        // instead of "Complete"; a completed task cannot be given up as well.
        if task.status == .wontDo {
            entries.append(TaskDetailMenuEntry(kind: .giveUp, isEnabled: true))
            entries.append(TaskDetailMenuEntry(kind: .pin, isEnabled: true))
        } else {
            entries.append(TaskDetailMenuEntry(kind: .complete, isEnabled: true))
            entries.append(TaskDetailMenuEntry(kind: .pin, isEnabled: true))
            if !task.isCompleted {
                entries.append(TaskDetailMenuEntry(kind: .giveUp, isEnabled: true))
            }
        }

        entries.append(.separator)
        entries.append(contentsOf: [
            TaskDetailMenuEntry(kind: .saveAsTemplate, isEnabled: true),
            TaskDetailMenuEntry(
                kind: .convertToNote,
                isEnabled: model.canConvertTaskToNote(task)
            ),
            TaskDetailMenuEntry(kind: .duplicate, isEnabled: true),
            TaskDetailMenuEntry(
                kind: .copyLink,
                isEnabled: TaskDetailActions.linkURL(for: task) != nil
            ),
            TaskDetailMenuEntry(
                kind: .share,
                isEnabled: task.modelContext != nil && !task.isTrashed
            ),
            TaskDetailMenuEntry(kind: .manageTemplates, isEnabled: true),
            TaskDetailMenuEntry(kind: .moveTo, isEnabled: true)
        ])
        entries.append(.separator)
        entries.append(contentsOf: [
            TaskDetailMenuEntry(kind: .exportAsText, isEnabled: true),
            TaskDetailMenuEntry(kind: .print, isEnabled: true)
        ])
        entries.append(.separator)
        entries.append(TaskDetailMenuEntry(kind: .delete, isEnabled: true))

        return entries
    }
}

// MARK: - Focus

/// Starts a focus session for one task.
///
/// A completed or "Won't Do" task is a terminal state — there is nothing left to
/// focus on — so `canStartFocus` is `false` and `startFocus` does nothing. A running
/// or paused session is *relinked* rather than restarted: throwing away a live
/// pomodoro because the user retargeted it would be destructive.
@MainActor
enum TaskDetailActions {
    static func canStartFocus(on task: TaskItem) -> Bool {
        !task.isCompleted && task.status != .wontDo && !task.isTrashed
    }

    /// `veyra://task/<uuid>`, or `nil` while the task is not attached to a store yet
    /// (no model context, so the UUID cannot be resolved by anything later).
    ///
    /// The URL scheme handler is a later workstream; the link format is fixed now so
    /// anything that stores it keeps working when the handler lands.
    static func linkURL(for task: TaskItem) -> URL? {
        guard task.modelContext != nil else { return nil }
        var components = URLComponents()
        components.scheme = "veyra"
        components.host = "task"
        components.path = "/\(task.id.uuidString)"
        return components.url
    }

    /// Puts the task link on the pasteboard. `false` when there is no resolvable link.
    @discardableResult
    static func copyLink(for task: TaskItem) -> Bool {
        guard let url = linkURL(for: task) else { return false }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(url.absoluteString, forType: .string)
        return true
    }

    static func startFocus(on task: TaskItem, timer: FocusTimerCenter = .shared) {
        guard canStartFocus(on: task) else { return }
        // `start()` resets a finished session (which clears the previous link),
        // so assign the new link after the state transition.
        if timer.phase == .idle || timer.phase == .finished {
            timer.start()
        }
        timer.linkedTaskID = task.id
    }
}

// MARK: - Text export

enum TaskExportFormat: String, CaseIterable, Identifiable {
    case markdown
    case plainText

    var id: String { rawValue }

    var fileExtension: String {
        switch self {
        case .markdown: "md"
        case .plainText: "txt"
        }
    }

    var contentType: UTType {
        switch self {
        case .markdown: UTType(filenameExtension: "md") ?? .plainText
        case .plainText: .plainText
        }
    }

    var localizedTitle: String {
        switch self {
        case .markdown: VeyraL10n.text("export.format.markdown", en: "Markdown", zh: "Markdown")
        case .plainText: VeyraL10n.text("export.format.plainText", en: "Plain Text", zh: "纯文本")
        }
    }
}

/// Renders a task as Markdown or plain text for export, sharing and printing.
///
/// The shape is deliberately close to what TickTick exports (title, metadata,
/// description, checklist) without copying any of its wording.
@MainActor
enum TaskTextExporter {
    /// `listName` is the list (project) the task belongs to. `nil` omits the 清单 row,
    /// which is what the single-task print document does (M1.6-C behaviour).
    /// `includesNonePriority` prints "优先级: 无" for an unprioritized task. The export
    /// and the printout keep that row (M1.6-C behaviour); the share format omits it,
    /// because §4.3A.2 says empty fields are never printed as 「无」.
    static func text(
        for task: TaskItem,
        checklist: [ChecklistItem],
        format: TaskExportFormat,
        listName: String? = nil,
        includesNonePriority: Bool = true
    ) -> String {
        let title = task.title.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedTitle = title.isEmpty
            ? VeyraL10n.text("detail.untitled", en: "Untitled Task", zh: "未命名任务")
            : title

        switch format {
        case .markdown:
            return markdown(
                resolvedTitle,
                task: task,
                checklist: checklist,
                listName: listName,
                includesNonePriority: includesNonePriority
            )
        case .plainText:
            return plainText(
                resolvedTitle,
                task: task,
                checklist: checklist,
                listName: listName,
                includesNonePriority: includesNonePriority
            )
        }
    }

    private static func markdown(
        _ title: String,
        task: TaskItem,
        checklist: [ChecklistItem],
        listName: String?,
        includesNonePriority: Bool
    ) -> String {
        var lines: [String] = ["# \(title)", ""]
        let rows = metadata(
            task,
            listName: listName,
            includesNonePriority: includesNonePriority
        )

        for (label, value) in rows {
            lines.append("**\(label):** \(value)")
        }
        if !rows.isEmpty { lines.append("") }

        appendNotes(task.notes, to: &lines, prefix: nil)
        appendChecklist(checklist, to: &lines, heading: VeyraL10n.text("export.subtasks", en: "Subtasks", zh: "子任务"), markdown: true)

        return lines.joined(separator: "\n") + "\n"
    }

    private static func plainText(
        _ title: String,
        task: TaskItem,
        checklist: [ChecklistItem],
        listName: String?,
        includesNonePriority: Bool
    ) -> String {
        var lines: [String] = [title, ""]
        let rows = metadata(
            task,
            listName: listName,
            includesNonePriority: includesNonePriority
        )

        for (label, value) in rows {
            lines.append("\(label): \(value)")
        }
        if !rows.isEmpty { lines.append("") }

        appendNotes(task.notes, to: &lines, prefix: nil)
        appendChecklist(checklist, to: &lines, heading: VeyraL10n.text("export.subtasks", en: "Subtasks", zh: "子任务"), markdown: false)

        return lines.joined(separator: "\n") + "\n"
    }

    /// The metadata rows in the fixed order of the share/export format (§4.3A.2):
    /// 清单 → 截止 → 优先级 → 标签. Empty rows are omitted entirely, never printed as
    /// 「无」.
    static func metadata(
        _ task: TaskItem,
        listName: String? = nil,
        includesNonePriority: Bool = true
    ) -> [(String, String)] {
        var rows: [(String, String)] = []

        if let listName, !listName.isEmpty {
            rows.append((
                VeyraL10n.text("export.list", en: "List", zh: "清单"),
                listName
            ))
        }

        if let due = task.dueDate {
            let text = task.isAllDay
                ? due.formatted(date: .abbreviated, time: .omitted)
                : due.formatted(date: .abbreviated, time: .shortened)
            rows.append((VeyraL10n.text("export.due", en: "Due", zh: "截止"), text))
        }

        if includesNonePriority || task.priority > 0 {
            rows.append((
                VeyraL10n.text("export.priority", en: "Priority", zh: "优先级"),
                VeyraTheme.priorityTitle(task.priority)
            ))
        }

        if !task.tags.isEmpty {
            rows.append((
                VeyraL10n.text("export.tags", en: "Tags", zh: "标签"),
                task.tags.map { "#\($0)" }.joined(separator: " ")
            ))
        }

        return rows
    }

    private static func appendNotes(_ notes: String, to lines: inout [String], prefix: String?) {
        let trimmed = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if let prefix {
            lines.append("\(prefix)\(trimmed)")
        } else {
            lines.append(trimmed)
        }
        lines.append("")
    }

    private static func appendChecklist(
        _ checklist: [ChecklistItem],
        to lines: inout [String],
        heading: String,
        markdown: Bool
    ) {
        guard !checklist.isEmpty else { return }
        lines.append(markdown ? "## \(heading)" : heading)
        lines.append("")
        for item in checklist.sorted(by: { $0.sortOrder < $1.sortOrder }) {
            let mark = item.isCompleted ? "x" : " "
            lines.append("- [\(mark)] \(item.title)")
        }
    }
}

// MARK: - Print document

/// The printable representation of one task: title, metadata, notes and checklist.
///
/// Kept separate from `NSPrintOperation` so the content is testable without a print
/// panel or a window.
@MainActor
enum TaskPrintDocument {
    static func attributedString(for task: TaskItem, checklist: [ChecklistItem]) -> NSAttributedString {
        let title = task.title.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedTitle = title.isEmpty
            ? VeyraL10n.text("detail.untitled", en: "Untitled Task", zh: "未命名任务")
            : title

        let result = NSMutableAttributedString()
        let titleParagraph = NSMutableParagraphStyle()
        titleParagraph.paragraphSpacing = 8

        result.append(NSAttributedString(
            string: resolvedTitle + "\n",
            attributes: [
                .font: NSFont.systemFont(ofSize: 20, weight: .semibold),
                .paragraphStyle: titleParagraph
            ]
        ))

        let meta = TaskTextExporter.metadata(task)
            .map { "\($0.0) \($0.1)" }
            .joined(separator: "   ·   ")
        if !meta.isEmpty {
            let metaParagraph = NSMutableParagraphStyle()
            metaParagraph.paragraphSpacing = 12
            result.append(NSAttributedString(
                string: meta + "\n",
                attributes: [
                    .font: NSFont.systemFont(ofSize: 11),
                    // Fixed, not `secondaryLabelColor`: that resolves to white in dark
                    // mode, and a printed page always has a white background.
                    .foregroundColor: NSColor.gray,
                    .paragraphStyle: metaParagraph
                ]
            ))
        }

        let notes = task.notes.trimmingCharacters(in: .whitespacesAndNewlines)
        if !notes.isEmpty {
            let notesParagraph = NSMutableParagraphStyle()
            notesParagraph.paragraphSpacing = 14
            result.append(NSAttributedString(
                string: notes + "\n",
                attributes: [
                    .font: NSFont.systemFont(ofSize: 12),
                    .paragraphStyle: notesParagraph
                ]
            ))
        }

        let sorted = checklist.sorted(by: { $0.sortOrder < $1.sortOrder })
        if !sorted.isEmpty {
            let headingParagraph = NSMutableParagraphStyle()
            headingParagraph.paragraphSpacing = 6
            result.append(NSAttributedString(
                string: VeyraL10n.text("export.subtasks", en: "Subtasks", zh: "子任务") + "\n",
                attributes: [
                    .font: NSFont.systemFont(ofSize: 13, weight: .semibold),
                    .paragraphStyle: headingParagraph
                ]
            ))

            for item in sorted {
                let mark = item.isCompleted ? "☑" : "☐"
                result.append(NSAttributedString(
                    string: "\(mark)  \(item.title)\n",
                    attributes: [.font: NSFont.systemFont(ofSize: 12)]
                ))
            }
        }

        return result
    }
}

// MARK: - Print pagination

/// One printed page: the character range of the document that lands on it.
struct TaskPrintPage: Equatable {
    /// One-based page number, matching `NSPrintOperation.currentPage`.
    let number: Int
    let characterRange: NSRange
}

/// Splits an attributed string into page-sized character ranges with TextKit.
///
/// One `NSTextContainer` per page lets TextKit flow the text exactly the way it is
/// drawn, so a page break never lands mid-line and a page never repeats text. This is
/// the single source of truth for both `knowsPageRange` and `draw`, which is what
/// keeps multi-page output from repeating or truncating.
@MainActor
enum TaskPrintPaginator {
    static func pages(
        for text: NSAttributedString,
        pageWidth: CGFloat,
        pageHeight: CGFloat
    ) -> [TaskPrintPage] {
        let fullRange = NSRange(location: 0, length: text.length)

        guard text.length > 0, pageWidth > 0, pageHeight > 0 else {
            return [TaskPrintPage(number: 1, characterRange: fullRange)]
        }

        let storage = NSTextStorage(attributedString: text)
        let layoutManager = NSLayoutManager()
        storage.addLayoutManager(layoutManager)

        var pages: [TaskPrintPage] = []

        while true {
            let container = NSTextContainer(size: NSSize(width: pageWidth, height: pageHeight))
            container.lineFragmentPadding = 0
            layoutManager.addTextContainer(container)

            let glyphRange = layoutManager.glyphRange(for: container)
            let characterRange = layoutManager.characterRange(
                forGlyphRange: glyphRange,
                actualGlyphRange: nil
            )
            guard characterRange.length > 0 else { break }

            pages.append(
                TaskPrintPage(number: pages.count + 1, characterRange: characterRange)
            )

            if NSMaxRange(glyphRange) >= layoutManager.numberOfGlyphs { break }
            // Safety valve against a pathological layout that never advances.
            if pages.count > 10_000 { break }
        }

        return pages.isEmpty ? [TaskPrintPage(number: 1, characterRange: fullRange)] : pages
    }
}

// MARK: - Attachment actions

/// Errors raised by the attachment actions added with the detail menu. `AttachmentError`
/// lives in the base attachment workstream and cannot gain cases here, so the new
/// actions use their own enum.
enum TaskDetailActionError: LocalizedError, Equatable {
    case emptyAttachmentName
    case duplicateAttachmentName
    case attachmentFileMissing
    case copyFailed(String)

    var errorDescription: String? {
        switch self {
        case .emptyAttachmentName:
            VeyraL10n.text(
                "attachment.error.emptyName",
                en: "Enter a name for the attachment.",
                zh: "请输入附件名称。"
            )
        case .duplicateAttachmentName:
            VeyraL10n.text(
                "attachment.error.renameDuplicate",
                en: "Another attachment on this task already uses this name.",
                zh: "该任务中已有同名附件。"
            )
        case .attachmentFileMissing:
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
        }
    }
}

extension Notification.Name {
    /// Posted by the list row context menu to open the share sheet for one task.
    static let veyraShareRequested = Notification.Name("veyra.share.requested")

    /// Posted after the detail menu imports, renames or copies an attachment.
    ///
    /// `AppModel` has no published attachment collection, so the attachment section
    /// reloads on this instead of on `undoRevision` (which attachment writes do not
    /// bump).
    static let veyraAttachmentsDidChange = Notification.Name("veyra.attachments.didChange")
}

// MARK: - AppModel API

extension AppModel {
    /// Imports several files, returning the ones that were rejected as duplicates so
    /// the caller can offer "Add Anyway". Any other failure stops the batch and is
    /// thrown; files imported before it stay attached.
    @discardableResult
    func importAttachments(
        to task: TaskItem,
        fileURLs: [URL],
        allowDuplicate: Bool = false
    ) throws -> (imported: [AttachmentItem], duplicates: [URL]) {
        var imported: [AttachmentItem] = []
        var duplicates: [URL] = []

        for url in fileURLs {
            do {
                imported.append(
                    try importAttachment(to: task, fileURL: url, allowDuplicate: allowDuplicate)
                )
            } catch AttachmentError.duplicateName {
                duplicates.append(url)
            }
        }

        return (imported, duplicates)
    }

    /// Copies one file into the container and creates its metadata row.
    ///
    /// Two-phase on purpose: the copy is made first, and if the metadata write fails
    /// the row *and* the copied bytes are removed, so a failed import never leaves an
    /// orphaned file or a row pointing at nothing.
    ///
    /// `persist` is a seam for tests that need to simulate a store failure; production
    /// callers leave it `nil` and the context saves itself.
    @discardableResult
    func importAttachment(
        to task: TaskItem,
        fileURL: URL,
        allowDuplicate: Bool = false,
        persist: ((ModelContext) throws -> Void)? = nil
    ) throws -> AttachmentItem {
        guard let context = task.modelContext else { throw AttachmentError.fileMissing }

        let incomingName = fileURL.lastPathComponent
        if !allowDuplicate,
           attachments(for: task).contains(where: {
               $0.filename.caseInsensitiveCompare(incomingName) == .orderedSame
           }) {
            throw AttachmentError.duplicateName
        }

        let attachmentID = UUID()
        let copied = try AttachmentStorage.copy(
            fileURL,
            taskID: task.id,
            attachmentID: attachmentID
        )

        let item = AttachmentItem(
            id: attachmentID,
            taskID: task.id,
            filename: incomingName,
            localPath: copied.relativePath,
            fileSize: copied.size,
            fileType: copied.type.identifier
        )

        context.insert(item)
        task.modifiedAt = .now

        do {
            if let persist {
                try persist(context)
            } else {
                try context.save()
            }
        } catch {
            // Roll back both halves of the import, and the task directory that the
            // copy created, so the container looks exactly as it did before.
            context.delete(item)
            AttachmentStorage.removeFile(relativePath: copied.relativePath)
            let directory = AttachmentStorage.directory(for: task.id)
            if let contents = try? FileManager.default.contentsOfDirectory(atPath: directory.path),
               contents.isEmpty {
                try? FileManager.default.removeItem(at: directory)
            }
            throw TaskDetailActionError.copyFailed(error.localizedDescription)
        }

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

        NotificationCenter.default.post(name: .veyraAttachmentsDidChange, object: task.id)
        return item
    }

    /// Renames the *display name* only.
    ///
    /// The file on disk keeps its `<uuid>-<original name>` name: attachment paths are
    /// relative to the container and are referenced by the sync/export layer, so
    /// renaming bytes on disk would break links that already point at the old path.
    /// The user-facing name is metadata, which is what every list and menu shows.
    func renameAttachment(_ item: AttachmentItem, to rawName: String) throws {
        let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw TaskDetailActionError.emptyAttachmentName }

        if let task = tasks.first(where: { $0.id == item.taskID }),
           attachments(for: task).contains(where: {
               $0.id != item.id && $0.filename.caseInsensitiveCompare(trimmed) == .orderedSame
           }) {
            throw TaskDetailActionError.duplicateAttachmentName
        }

        item.filename = trimmed
        item.modifiedAt = .now
        save()
        NotificationCenter.default.post(name: .veyraAttachmentsDidChange, object: item.taskID)
    }

    /// Absolute URL for Quick Look, or `nil` when the file is gone.
    func quickLookURL(for item: AttachmentItem) -> URL? {
        guard !item.isLink else { return nil }
        guard let url = resolvedURL(for: item),
              FileManager.default.fileExists(atPath: url.path) else {
            return nil
        }
        return url
    }

    /// Copies the attachment's bytes to a user-chosen location.
    func copyAttachment(_ item: AttachmentItem, to destination: URL) throws {
        guard let source = quickLookURL(for: item) else {
            throw TaskDetailActionError.attachmentFileMissing
        }

        do {
            if FileManager.default.fileExists(atPath: destination.path) {
                try FileManager.default.removeItem(at: destination)
            }
            try FileManager.default.copyItem(at: source, to: destination)
        } catch {
            throw TaskDetailActionError.copyFailed(error.localizedDescription)
        }
    }

    /// Attaches or detaches a tag and returns whether it is attached afterwards.
    ///
    /// A tag that does not exist in the index yet is created by `addTag`, so the
    /// picker can create and attach in one step.
    @discardableResult
    func toggleTag(_ raw: String, on task: TaskItem) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }

        if task.tags.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) {
            removeTag(trimmed, from: task)
            return false
        }

        addTag(trimmed, to: task)
        return true
    }
}

// MARK: - Share (IMP-11)

extension AppModel {
    /// The list (project) name a task belongs to, or 收件箱 for an Inbox task.
    ///
    /// Share and export both print this as the `清单:` row; the card prints it next to
    /// the Veyra mark.
    func listName(of task: TaskItem) -> String {
        if let id = task.projectID,
           let project = projects.first(where: { $0.id == id }) {
            return project.name
        }
        return String(localized: "sidebar.inbox")
    }

    /// The task's subtasks in display order.
    func subtasks(of task: TaskItem) -> [ChecklistItem] {
        checklistItems
            .filter { $0.taskID == task.id }
            .sorted { $0.sortOrder < $1.sortOrder }
    }

    /// IMP-11 entry point: builds the share payload and shows the system share sheet.
    ///
    /// Returns `false` when nothing could be shared — no window to anchor the popover
    /// to, or a PNG that failed to render. Callers surface that instead of silently
    /// doing nothing.
    @discardableResult
    func share(
        task: TaskItem,
        as kind: TaskShareKind,
        format: TaskExportFormat = .markdown,
        from view: NSView? = nil
    ) -> Bool {
        let items = subtasks(of: task)
        let listName = listName(of: task)

        switch kind {
        case .text:
            let text = TaskShareService.text(
                for: task,
                checklist: items,
                format: format,
                listName: listName
            )
            let payload = TaskSharePayload.text(
                text,
                filename: TaskShareService.filename(for: task, format: format)
            )
            return TaskShareService.share(payload: payload, from: view)

        case .image:
            guard let data = TaskShareService.pngData(
                for: task,
                checklist: items,
                listName: listName
            ) else {
                return false
            }
            let payload = TaskSharePayload.image(
                data,
                filename: TaskShareService.imageFilename(for: task)
            )
            return TaskShareService.share(payload: payload, from: view)
        }
    }

    /// Shares the task the user is looking at, if there is one.
    @discardableResult
    func shareSelectedTask(
        as kind: TaskShareKind,
        format: TaskExportFormat = .markdown,
        from view: NSView? = nil
    ) -> Bool {
        guard let task = selectedTask else { return false }
        return share(task: task, as: kind, format: format, from: view)
    }
}
