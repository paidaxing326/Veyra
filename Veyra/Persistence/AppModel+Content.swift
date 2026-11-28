import Foundation
import SwiftData

// MARK: - Note text helpers

/// Plain-text extraction used by the notes list.
///
/// The list shows a two-line summary, so it needs the *words* of a note without any
/// Markdown decoration. Rendering is a view concern (`MarkdownDocument`); this helper
/// only has to be stable and cheap enough to run on every row.
enum NoteText {
    /// Removes the Markdown markers that survive into running text: ATX headings,
    /// list bullets, block quotes, emphasis, inline code, strikethrough and links.
    static func plainText(_ markdown: String) -> String {
        var lines: [String] = []

        for rawLine in markdown.components(separatedBy: .newlines) {
            var line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { continue }

            // Fenced code markers are noise in a summary.
            if line.hasPrefix("```") { continue }

            line = strippingHeadingMarker(line)

            if line.hasPrefix("- ") || line.hasPrefix("* ") || line.hasPrefix("+ ") {
                line.removeFirst(2)
            }
            if line.hasPrefix("> ") {
                line.removeFirst(2)
            }
            line = strippingOrderedMarker(line)

            line = line
                .replacingOccurrences(of: "**", with: "")
                .replacingOccurrences(of: "__", with: "")
                .replacingOccurrences(of: "`", with: "")
                .replacingOccurrences(of: "~~", with: "")

            lines.append(line.trimmingCharacters(in: .whitespaces))
        }

        var text = lines.joined(separator: " ")
        text = replacingLinks(text)
        return text
    }

    /// A single-line summary, capped so list rows never grow taller than two lines.
    static func snippet(_ markdown: String, maxLength: Int = 140) -> String {
        let text = plainText(markdown)
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > maxLength else { return trimmed }

        let index = trimmed.index(trimmed.startIndex, offsetBy: maxLength)
        let head = String(trimmed[..<index]).trimmingCharacters(in: .whitespaces)
        return head.isEmpty ? trimmed : head + "…"
    }

    /// Falls back to the first meaningful line of the body when a note is created
    /// without a title (UX_FLOWS §18.4: "empty title → use the first line").
    static func title(fromBody body: String, fallback: String) -> String {
        for rawLine in body.components(separatedBy: .newlines) {
            let line = plainText(rawLine).trimmingCharacters(in: .whitespacesAndNewlines)
            if !line.isEmpty { return line }
        }
        return fallback
    }

    // MARK: Private

    private static func strippingHeadingMarker(_ line: String) -> String {
        var index = line.startIndex
        var hashes = 0
        while index < line.endIndex, line[index] == "#", hashes < 6 {
            index = line.index(after: index)
            hashes += 1
        }
        // `#hashtag` is text, `# Heading` is a heading. Only strip when the marker is
        // followed by whitespace or ends the line.
        guard hashes > 0, index == line.endIndex || line[index].isWhitespace else { return line }
        return String(line[index...]).trimmingCharacters(in: .whitespaces)
    }

    private static func strippingOrderedMarker(_ line: String) -> String {
        var index = line.startIndex
        var digits = 0
        while index < line.endIndex, line[index].isNumber, digits < 3 {
            index = line.index(after: index)
            digits += 1
        }
        guard digits > 0, index < line.endIndex, line[index] == "." || line[index] == ")" else {
            return line
        }
        let afterMarker = line.index(after: index)
        guard afterMarker == line.endIndex || line[afterMarker].isWhitespace else { return line }
        return String(line[afterMarker...]).trimmingCharacters(in: .whitespaces)
    }

    private static func replacingLinks(_ text: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: "\\[([^\\]]*)\\]\\([^)]*\\)") else {
            return text
        }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.stringByReplacingMatches(
            in: text,
            options: [],
            range: range,
            withTemplate: "$1"
        )
    }
}

// MARK: - Content store

/// Observable data layer for notes and templates.
///
/// Mirrors `ModuleStore`: `AppModel` keeps its `ModelContext` private, so content data
/// gets its own long-lived context over the same container. Every write saves
/// immediately and republishes freshly fetched `@Model` objects, which keeps the notes
/// list and its editor in sync. One store is shared per container.
@MainActor
final class ContentStore: ObservableObject {
    @Published private(set) var notes: [NoteItem] = []
    @Published private(set) var templates: [TemplateItem] = []
    /// The blank note currently open in the editor but not yet written to the store.
    ///
    /// REQ-NOTE-001 "空笔记不保存": a note the user never typed into must not survive
    /// as an empty row, so the draft lives *outside* the context until the first
    /// non-empty save. `note(withID:)` resolves it so the editor can still bind to it.
    @Published private(set) var draftNote: NoteItem?
    /// Surfaced by the notes and templates screens as an alert. Cleared by the view.
    @Published var errorMessage: String?

    let container: ModelContainer
    /// Internal (not private) so previews and tests can reach the exact same context
    /// as the published arrays.
    let context: ModelContext

    init(container: ModelContainer) {
        self.container = container
        self.context = ModelContext(container)
        context.autosaveEnabled = false
        reload()
    }

    // MARK: Loading

    func reload() {
        let noteDescriptor = FetchDescriptor<NoteItem>(
            sortBy: [SortDescriptor(\.modifiedAt, order: .reverse)]
        )
        let templateDescriptor = FetchDescriptor<TemplateItem>(
            sortBy: [SortDescriptor(\.createdAt)]
        )

        notes = ((try? context.fetch(noteDescriptor)) ?? []).sorted { lhs, rhs in
            if lhs.isPinned != rhs.isPinned { return lhs.isPinned }
            if lhs.modifiedAt != rhs.modifiedAt { return lhs.modifiedAt > rhs.modifiedAt }
            // Two notes written in the same microsecond still need a stable order, and
            // the one captured later has the higher sort order.
            if lhs.sortOrder != rhs.sortOrder { return lhs.sortOrder > rhs.sortOrder }
            return lhs.createdAt > rhs.createdAt
        }
        templates = ((try? context.fetch(templateDescriptor)) ?? []).sorted { lhs, rhs in
            if lhs.createdAt != rhs.createdAt { return lhs.createdAt < rhs.createdAt }
            return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        }
    }

    // MARK: Derived collections

    var activeNotes: [NoteItem] { notes.filter { !$0.isTrashed } }
    var trashedNotes: [NoteItem] { notes.filter { $0.isTrashed } }
    var activeTemplates: [TemplateItem] { templates.filter { !$0.isTrashed } }
    var trashedTemplates: [TemplateItem] { templates.filter { $0.isTrashed } }

    var noteCount: Int { activeNotes.count }
    var templateCount: Int { activeTemplates.count }

    func note(withID id: UUID) -> NoteItem? {
        if let draftNote, draftNote.id == id { return draftNote }
        return notes.first { $0.id == id }
    }

    func template(withID id: UUID) -> TemplateItem? {
        templates.first { $0.id == id }
    }

    /// Every active note belonging to one list (`nil` = Inbox), matching the
    /// "notes per list" grouping in TickTick.
    func notes(inProject projectID: UUID?) -> [NoteItem] {
        activeNotes.filter { $0.projectID == projectID }
    }

    func searchNotes(_ query: String, inProject projectID: UUID? = nil) -> [NoteItem] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let pool = projectID == nil ? activeNotes : notes(inProject: projectID)
        guard !trimmed.isEmpty else { return pool }
        return pool.filter { note in
            note.title.localizedStandardContains(trimmed)
                || note.body.localizedStandardContains(trimmed)
                || note.tags.contains { $0.localizedStandardContains(trimmed) }
        }
    }

    // MARK: Notes

    /// Creates a note. A blank title falls back to the first line of the body
    /// (UX_FLOWS §18.4); if both are empty the call is rejected and returns `nil`.
    @discardableResult
    func addNote(
        title: String,
        body: String = "",
        projectID: UUID? = nil,
        tags: [String] = [],
        isPinned: Bool = false,
        untitledTitle: String = "New Note"
    ) -> NoteItem? {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedBody = body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty || !trimmedBody.isEmpty else {
            errorMessage = VeyraL10n.text(
                "note.error.empty",
                en: "A note needs a title or some content.",
                zh: "笔记需要标题或内容。"
            )
            return nil
        }

        let resolvedTitle = trimmedTitle.isEmpty
            ? NoteText.title(fromBody: body, fallback: untitledTitle)
            : trimmedTitle

        let note = NoteItem(
            title: resolvedTitle,
            body: body,
            projectID: projectID,
            tags: normalizedTags(tags),
            isPinned: isPinned,
            sortOrder: nextNoteSortOrder()
        )
        context.insert(note)
        persist()
        return note
    }

    /// Creates an empty draft for the "New Note" button.
    ///
    /// The draft is deliberately **not** inserted into the context: an untouched blank
    /// note must never reach the store (REQ-NOTE-001). The title stays empty so the
    /// editor can show a real placeholder and put the cursor in the title field;
    /// `updateNote` inserts the object the first time real content is written.
    @discardableResult
    func addBlankNote() -> NoteItem {
        // Only one untouched draft can be open at a time. The previous one was never
        // persisted, so dropping the reference is the whole cleanup.
        if let previous = draftNote, previous.modelContext == nil {
            draftNote = nil
        }

        let note = NoteItem(
            title: "",
            body: "",
            sortOrder: nextNoteSortOrder()
        )
        draftNote = note
        return note
    }

    /// Rewrites the editable text. A no-op when nothing changed, so the editor can
    /// debounce-save on every keystroke without churning `modifiedAt`.
    func updateNote(_ note: NoteItem, title: String, body: String) {
        guard !note.isDeleted else { return }

        let nextTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        // An emptied title resolves to the first line of the body, so the comparison has
        // to use the resolved value: otherwise every keystroke in a title-less note would
        // rewrite the same title and bump `modifiedAt`.
        let resolvedTitle = nextTitle.isEmpty
            ? NoteText.title(fromBody: body, fallback: note.title)
            : nextTitle
        let isDraft = note.modelContext == nil
        if !isDraft, note.title == resolvedTitle, note.body == body { return }

        note.title = resolvedTitle
        note.body = body
        note.modifiedAt = .now

        if isDraft {
            // A draft is only allowed into the store once it says something. Until then
            // it stays a purely in-memory placeholder that disappears with the editor.
            let hasContent = !resolvedTitle.isEmpty
                || !body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            guard hasContent else { return }
            context.insert(note)
            if draftNote === note { draftNote = nil }
        }
        persist()
    }

    func setProject(_ projectID: UUID?, for note: NoteItem) {
        guard note.projectID != projectID else { return }
        note.projectID = projectID
        note.modifiedAt = .now
        persist()
    }

    func setTags(_ tags: [String], for note: NoteItem) {
        let next = normalizedTags(tags)
        guard note.tags != next else { return }
        note.tags = next
        note.modifiedAt = .now
        persist()
    }

    func setPinned(_ pinned: Bool, for note: NoteItem) {
        guard note.isPinned != pinned else { return }
        note.isPinned = pinned
        note.modifiedAt = .now
        persist()
    }

    func softDeleteNote(_ note: NoteItem) {
        guard !note.isTrashed else { return }
        // An untouched draft was never persisted, so there is nothing to trash.
        guard note.modelContext != nil else {
            if draftNote === note { draftNote = nil }
            return
        }
        note.deletedAt = .now
        note.isPinned = false
        note.modifiedAt = .now
        persist()
    }

    func restoreNote(_ note: NoteItem) {
        guard note.isTrashed else { return }
        note.deletedAt = nil
        note.modifiedAt = .now
        persist()
    }

    func permanentlyDeleteNote(_ note: NoteItem) {
        guard note.modelContext != nil else {
            if draftNote === note { draftNote = nil }
            return
        }
        context.delete(note)
        persist()
    }

    func emptyTrash() {
        let targets = trashedNotes
        guard !targets.isEmpty else { return }
        targets.forEach { context.delete($0) }
        persist()
    }

    // MARK: Templates

    func isTemplateNameTaken(_ name: String, excluding template: TemplateItem? = nil) -> Bool {
        let needle = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !needle.isEmpty else { return false }
        return templates.contains { candidate in
            candidate.id != template?.id
                && !candidate.isTrashed
                && candidate.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == needle
        }
    }

    @discardableResult
    func addTemplate(
        name: String,
        taskTitle: String,
        taskNotes: String = "",
        checklist: [String] = [],
        tags: [String] = [],
        priority: Int = 0,
        projectID: UUID? = nil,
        dueOffsetDays: Int? = nil
    ) -> TemplateItem? {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedTitle = taskTitle.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !trimmedName.isEmpty else {
            errorMessage = VeyraL10n.text(
                "template.error.nameRequired",
                en: "Give the template a name.",
                zh: "请给模板起个名字。"
            )
            return nil
        }
        guard !trimmedTitle.isEmpty else {
            errorMessage = VeyraL10n.text(
                "template.error.titleRequired",
                en: "A template needs a task title.",
                zh: "模板需要一个任务标题。"
            )
            return nil
        }
        guard !isTemplateNameTaken(trimmedName) else {
            errorMessage = VeyraL10n.text(
                "template.error.duplicateName",
                en: "A template with this name already exists.",
                zh: "已经存在同名模板。"
            )
            return nil
        }

        let template = TemplateItem(
            name: trimmedName,
            taskTitle: trimmedTitle,
            taskNotes: taskNotes,
            checklist: checklist.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty },
            tags: normalizedTags(tags),
            priority: max(0, min(priority, 3)),
            projectID: projectID,
            dueOffsetDays: dueOffsetDays
        )
        context.insert(template)
        persist()
        return template
    }

    /// Rewrites every editable field. Returns `false` (and sets `errorMessage`) when
    /// the new name collides with another template.
    @discardableResult
    func updateTemplate(
        _ template: TemplateItem,
        name: String,
        taskTitle: String,
        taskNotes: String,
        checklist: [String],
        tags: [String],
        priority: Int,
        projectID: UUID?,
        dueOffsetDays: Int?
    ) -> Bool {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedTitle = taskTitle.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !trimmedName.isEmpty else {
            errorMessage = VeyraL10n.text(
                "template.error.nameRequired",
                en: "Give the template a name.",
                zh: "请给模板起个名字。"
            )
            return false
        }
        guard !trimmedTitle.isEmpty else {
            errorMessage = VeyraL10n.text(
                "template.error.titleRequired",
                en: "A template needs a task title.",
                zh: "模板需要一个任务标题。"
            )
            return false
        }
        guard !isTemplateNameTaken(trimmedName, excluding: template) else {
            errorMessage = VeyraL10n.text(
                "template.error.duplicateName",
                en: "A template with this name already exists.",
                zh: "已经存在同名模板。"
            )
            return false
        }

        template.name = trimmedName
        template.taskTitle = trimmedTitle
        template.taskNotes = taskNotes
        template.checklist = checklist.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        template.tags = normalizedTags(tags)
        template.priority = max(0, min(priority, 3))
        template.projectID = projectID
        template.dueOffsetDays = dueOffsetDays
        template.modifiedAt = .now
        persist()
        return true
    }

    func deleteTemplate(_ template: TemplateItem) {
        guard !template.isTrashed else { return }
        template.deletedAt = .now
        template.modifiedAt = .now
        persist()
    }

    func restoreTemplate(_ template: TemplateItem) {
        guard template.isTrashed else { return }
        template.deletedAt = nil
        template.modifiedAt = .now
        persist()
    }

    func permanentlyDeleteTemplate(_ template: TemplateItem) {
        context.delete(template)
        persist()
    }

    func emptyTemplateTrash() {
        let targets = trashedTemplates
        guard !targets.isEmpty else { return }
        targets.forEach { context.delete($0) }
        persist()
    }

    /// Copies a template under a "2" suffix so the user can iterate on a variant.
    @discardableResult
    func duplicateTemplate(_ template: TemplateItem) -> TemplateItem? {
        let baseName = template.name
        var candidate = baseName
        var suffix = 2
        while isTemplateNameTaken(candidate) {
            candidate = "\(baseName) \(suffix)"
            suffix += 1
        }
        return addTemplate(
            name: candidate,
            taskTitle: template.taskTitle,
            taskNotes: template.taskNotes,
            checklist: template.checklist,
            tags: template.tags,
            priority: template.priority,
            projectID: template.projectID,
            dueOffsetDays: template.dueOffsetDays
        )
    }

    // MARK: Private

    private func persist() {
        do {
            try context.save()
        } catch {
            errorMessage = error.localizedDescription
        }
        reload()
    }

    private func nextNoteSortOrder() -> Int {
        (notes.map(\.sortOrder).max() ?? 0) + 1
    }

    private func normalizedTags(_ tags: [String]) -> [String] {
        var seen: Set<String> = []
        var result: [String] = []
        for raw in tags {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let key = trimmed.lowercased()
            guard !seen.contains(key) else { continue }
            seen.insert(key)
            result.append(trimmed)
        }
        return result
    }
}

// MARK: - Store registry

/// One `ContentStore` per `ModelContainer`, keyed by object identity (same pattern as
/// `ModuleStoreRegistry`).
@MainActor
private enum ContentStoreRegistry {
    private static var stores: [ObjectIdentifier: ContentStore] = [:]

    static func store(for container: ModelContainer) -> ContentStore {
        let key = ObjectIdentifier(container)
        if let existing = stores[key] { return existing }
        let store = ContentStore(container: container)
        stores[key] = store
        return store
    }
}

// MARK: - Template content options

/// What "Save as template" copies from the current task (UX_FLOWS §19.2 step 1).
struct TemplateContentOptions: OptionSet {
    let rawValue: Int

    static let notes = TemplateContentOptions(rawValue: 1 << 0)
    static let tags = TemplateContentOptions(rawValue: 1 << 1)
    static let checklist = TemplateContentOptions(rawValue: 1 << 2)
    static let priority = TemplateContentOptions(rawValue: 1 << 3)
    static let project = TemplateContentOptions(rawValue: 1 << 4)

    static let all: TemplateContentOptions = [.notes, .tags, .checklist, .priority, .project]
}

// MARK: - AppModel bridge

extension AppModel {
    /// The shared notes / templates data layer for this model's store.
    var contentStore: ContentStore {
        ContentStoreRegistry.store(for: container)
    }

    /// Creates a task from a template and selects it, so the inspector opens on the
    /// new task and the list it landed in is obvious.
    ///
    /// Attachments, completion state and identity are never copied (UX_FLOWS §19.4).
    /// The due offset is day-granular: the created task is due on "today + N days"
    /// as an all-day task, because a template stores no time of day.
    @discardableResult
    func applyTemplate(_ template: TemplateItem, toProjectID projectID: UUID? = nil) -> TaskItem? {
        var dueDate: Date?
        if let offset = template.dueOffsetDays {
            let calendar = Calendar.current
            dueDate = calendar.date(
                byAdding: .day,
                value: offset,
                to: calendar.startOfDay(for: .now)
            )
        }

        addTask(
            title: template.taskTitle,
            notes: template.taskNotes,
            dueDate: dueDate,
            isAllDay: dueDate != nil,
            priority: template.priority,
            projectID: projectID ?? template.projectID,
            tags: template.tags
        )

        guard let newID = selectedTaskID,
              let task = tasks.first(where: { $0.id == newID }) else {
            return nil
        }

        // `addTask` already pushed an "Add task" entry whose undo removes the task row
        // only, and whose *redo* is the only public way to re-insert a task with its
        // original identifier. Checklist rows are a separate entity with no cascade, so
        // that entry would leave them orphaned. Reuse both closures (they run under the
        // model's auto-undo suppression, so they don't push a second-hand entry) and
        // layer a composite entry on top that owns the task *and* its checklist.
        let autoEntry = undoStack.undoEntries.last
        let removeTask = autoEntry?.undo
        let restoreTask = autoEntry?.redo

        for item in template.checklist {
            addChecklistItem(to: task, title: item)
        }

        if !template.checklist.isEmpty {
            registerTemplateApplicationUndo(
                taskID: task.id,
                removeTask: removeTask,
                restoreTask: restoreTask
            )
        }

        return task
    }

    /// One ⌘Z must remove a task created from a template *together with* the checklist
    /// rows the template produced (they are separate entities, so nothing cascades).
    private func registerTemplateApplicationUndo(
        taskID: UUID,
        removeTask: (@MainActor () -> Void)?,
        restoreTask: (@MainActor () -> Void)?
    ) {
        let checklistSnapshots = checklistItems
            .filter { $0.taskID == taskID }
            .sorted { $0.sortOrder < $1.sortOrder }
            .map { ($0.id, $0.title) }
        guard !checklistSnapshots.isEmpty else { return }

        undoStack.register(
            UndoableChange(
                name: "Add task from template",
                undo: { [weak self] in
                    guard let self else { return }
                    let ids = Set(checklistSnapshots.map { $0.0 })
                    // Look each row up again: deleting one refreshes the store, and the
                    // objects captured before the loop may already be gone.
                    for id in ids {
                        if let item = self.checklistItems.first(where: { $0.id == id }) {
                            self.deleteChecklistItem(item)
                        }
                    }
                    if let removeTask {
                        removeTask()
                    } else if let task = self.tasks.first(where: { $0.id == taskID }) {
                        self.deleteTask(task)
                    }
                },
                redo: { [weak self] in
                    guard let self else { return }
                    restoreTask?()
                    guard let task = self.tasks.first(where: { $0.id == taskID }) else { return }
                    for snapshot in checklistSnapshots {
                        self.addChecklistItem(to: task, title: snapshot.1)
                    }
                }
            )
        )
        // `undoRevision` is `private(set)` in `AppModel`; the stack change still has to
        // reach SwiftUI so the Edit menu re-renders with the new entry.
        objectWillChange.send()
    }

    /// Saves the current task as a reusable template.
    ///
    /// Rejects an empty task (REQ-TPL-004 AC-4) and returns `nil` with
    /// `contentStore.errorMessage` set when the name is already taken.
    @discardableResult
    func saveAsTemplate(
        from task: TaskItem,
        name: String,
        include options: TemplateContentOptions = .all
    ) -> TemplateItem? {
        guard !task.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            contentStore.errorMessage = VeyraL10n.text(
                "template.error.emptyTask",
                en: "An empty task can't be saved as a template.",
                zh: "空任务不能存为模板。"
            )
            return nil
        }

        let checklist: [String] = options.contains(.checklist)
            ? checklistItems
                .filter { $0.taskID == task.id }
                .sorted { $0.sortOrder < $1.sortOrder }
                .map(\.title)
            : []

        return contentStore.addTemplate(
            name: name,
            taskTitle: task.title,
            taskNotes: options.contains(.notes) ? task.notes : "",
            checklist: checklist,
            tags: options.contains(.tags) ? task.tags : [],
            priority: options.contains(.priority) ? task.priority : 0,
            projectID: options.contains(.project) ? task.projectID : nil,
            dueOffsetDays: nil
        )
    }

    /// A task with subtasks can't become a note (UX_FLOWS §18.4): the subtasks would
    /// be silently lost.
    func canConvertTaskToNote(_ task: TaskItem) -> Bool {
        !checklistItems.contains { $0.taskID == task.id }
    }

    /// Converts a task into a note in the same list, carrying the title, notes, tags
    /// and list. Returns `nil` when the task has subtasks.
    @discardableResult
    func createNote(from task: TaskItem) -> NoteItem? {
        guard canConvertTaskToNote(task) else {
            contentStore.errorMessage = VeyraL10n.text(
                "note.error.hasSubtasks",
                en: "A task with subtasks can't be converted to a note.",
                zh: "有子任务的任务不能转成笔记。"
            )
            return nil
        }

        let note = contentStore.addNote(
            title: task.title,
            body: task.notes,
            projectID: task.projectID,
            tags: task.tags
        )

        if note != nil {
            softDeleteTask(task)
        }
        return note
    }
}
