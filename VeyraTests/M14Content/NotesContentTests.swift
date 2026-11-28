import XCTest
@testable import Veyra

/// M1.4 Workstream I: note CRUD, ordering, search and the task → note conversion guard.
@MainActor
final class NotesContentTests: XCTestCase {
    private var model: AppModel!
    private var store: ContentStore!

    override func setUp() async throws {
        model = AppModel(inMemory: true)
        store = model.contentStore
    }

    // MARK: - CRUD

    func testAddingANotePutsItInTheActiveList() throws {
        let note = try XCTUnwrap(store.addNote(title: "Meeting notes", body: "- Attendees"))

        XCTAssertEqual(store.activeNotes.count, 1)
        XCTAssertEqual(store.activeNotes.first?.id, note.id)
        XCTAssertEqual(note.body, "- Attendees")
        XCTAssertFalse(note.isTrashed)
    }

    func testBlankTitleFallsBackToTheFirstLineOfTheBody() throws {
        let note = try XCTUnwrap(store.addNote(title: "   ", body: "# Heading\nBody text"))

        XCTAssertEqual(note.title, "Heading")
    }

    func testANoteWithNoTitleAndNoBodyIsRejected() {
        XCTAssertNil(store.addNote(title: "", body: "  \n "))
        XCTAssertNotNil(store.errorMessage)
        XCTAssertTrue(store.activeNotes.isEmpty)
    }

    func testABlankDraftKeepsAnEmptyTitleUntilTheUserTypes() throws {
        let note = store.addBlankNote()

        XCTAssertEqual(note.title, "", "the editor must show a real placeholder, not a baked-in title")
        XCTAssertTrue(note.body.isEmpty)
        // The draft is a pure in-memory placeholder until the user writes something.
        XCTAssertTrue(store.activeNotes.isEmpty)
        XCTAssertEqual(store.note(withID: note.id)?.id, note.id, "the editor must still resolve the draft")
    }

    /// REQ-NOTE-001 "空笔记不保存": an untouched draft must never be persisted as an
    /// empty row. The editor opens on the draft, but nothing reaches the store.
    func testAnUntouchedBlankDraftIsNotKeptAsAnEmptyNote() {
        let draft = store.addBlankNote()

        XCTAssertTrue(draft.title.isEmpty)
        XCTAssertTrue(draft.body.isEmpty)
        XCTAssertFalse(
            store.activeNotes.contains { $0.id == draft.id },
            "an untouched blank draft must not be persisted as an empty note"
        )
        XCTAssertTrue(store.notes.isEmpty)
    }

    func testATitledDraftCanBeWrittenAfterCreation() throws {
        let note = store.addBlankNote()

        store.updateNote(note, title: "Named later", body: "body")

        XCTAssertEqual(note.title, "Named later")
        XCTAssertEqual(note.body, "body")
        XCTAssertEqual(store.activeNotes.map(\.id), [note.id], "the first save inserts the draft")
        XCTAssertNil(store.draftNote, "once persisted it is a normal note, not a draft")
    }

    func testWritingOnlyWhitespaceDoesNotPersistTheDraft() {
        let note = store.addBlankNote()

        store.updateNote(note, title: "   ", body: "  \n ")

        XCTAssertTrue(store.activeNotes.isEmpty)
        XCTAssertEqual(store.note(withID: note.id)?.id, note.id)
    }

    func testDeletingAnUntouchedDraftJustDropsIt() {
        let note = store.addBlankNote()

        store.softDeleteNote(note)

        XCTAssertNil(store.draftNote)
        XCTAssertTrue(store.notes.isEmpty)
        XCTAssertTrue(store.trashedNotes.isEmpty)
    }

    func testLeavingTheEditorWithoutTypingDoesNotCreateAnEmptyNote() {
        let note = store.addBlankNote()

        // NoteDetailView.onDisappear flushes the (still empty) draft.
        store.updateNote(note, title: "", body: "")

        XCTAssertTrue(store.notes.isEmpty)
        XCTAssertTrue(store.activeNotes.isEmpty)
    }

    func testTagsAreTrimmedAndDeDuplicatedCaseInsensitively() throws {
        let note = try XCTUnwrap(
            store.addNote(title: "Tags", body: "x", tags: [" Work ", "work", "Home", ""])
        )

        XCTAssertEqual(note.tags, ["Work", "Home"])
    }

    func testUpdatingRewritesTitleAndBody() throws {
        let note = try XCTUnwrap(store.addNote(title: "Draft", body: "one"))

        store.updateNote(note, title: "Final", body: "two")

        let reloaded = try XCTUnwrap(store.note(withID: note.id))
        XCTAssertEqual(reloaded.title, "Final")
        XCTAssertEqual(reloaded.body, "two")
    }

    func testUpdatingWithTheSameContentDoesNotBumpTheModificationDate() throws {
        let note = try XCTUnwrap(store.addNote(title: "Stable", body: "same"))
        let created = note.modifiedAt

        store.updateNote(note, title: "Stable", body: "same")

        XCTAssertEqual(note.modifiedAt, created)
    }

    // MARK: - Ordering

    func testPinnedNotesSortBeforeUnpinnedOnes() throws {
        let older = try XCTUnwrap(store.addNote(title: "Older", body: "a"))
        let newer = try XCTUnwrap(store.addNote(title: "Newer", body: "b"))

        store.setPinned(true, for: older)

        XCTAssertEqual(store.activeNotes.map(\.id), [older.id, newer.id])
    }

    func testUnpinnedNotesSortByMostRecentlyModified() throws {
        let first = try XCTUnwrap(store.addNote(title: "First", body: "a"))
        let second = try XCTUnwrap(store.addNote(title: "Second", body: "b"))

        XCTAssertEqual(store.activeNotes.map(\.id), [second.id, first.id])
    }

    // MARK: - Lists

    func testNotesAreGroupedByListAndInbox() throws {
        let project = model.addProjectNamed("Work")
        let inbox = try XCTUnwrap(store.addNote(title: "Inbox note", body: "a"))
        let work = try XCTUnwrap(store.addNote(title: "Work note", body: "b", projectID: project.id))

        XCTAssertEqual(store.notes(inProject: nil).map(\.id), [inbox.id])
        XCTAssertEqual(store.notes(inProject: project.id).map(\.id), [work.id])
    }

    func testSettingAListMovesTheNoteBetweenGroups() throws {
        let note = try XCTUnwrap(store.addNote(title: "Loose", body: "a"))
        let project = model.addProjectNamed("Home")

        store.setProject(project.id, for: note)

        XCTAssertTrue(store.notes(inProject: nil).isEmpty)
        XCTAssertEqual(store.notes(inProject: project.id).count, 1)
    }

    // MARK: - Search

    func testSearchMatchesTitleBodyAndTagsCaseInsensitively() throws {
        let title = try XCTUnwrap(store.addNote(title: "Quarterly plan", body: "nothing"))
        let body = try XCTUnwrap(store.addNote(title: "Untitled", body: "Plan the OFFSITE"))
        let tag = try XCTUnwrap(store.addNote(title: "Untitled", body: "x", tags: ["Planning"]))
        _ = try XCTUnwrap(store.addNote(title: "Groceries", body: "milk"))

        let results = store.searchNotes("plan")

        XCTAssertEqual(Set(results.map(\.id)), Set([title.id, body.id, tag.id]))
    }

    func testEmptySearchReturnsEveryActiveNote() throws {
        _ = store.addNote(title: "A", body: "a")
        _ = store.addNote(title: "B", body: "b")

        XCTAssertEqual(store.searchNotes("  ").count, 2)
    }

    func testSearchIsScopedToAList() throws {
        let project = model.addProjectNamed("Work")
        _ = store.addNote(title: "Plan A", body: "a")
        _ = store.addNote(title: "Plan B", body: "b", projectID: project.id)

        XCTAssertEqual(store.searchNotes("plan", inProject: project.id).count, 1)
    }

    // MARK: - Trash

    func testDeletingANoteMovesItToTheTrashAndUnpinsIt() throws {
        let note = try XCTUnwrap(store.addNote(title: "Temp", body: "a", isPinned: true))

        store.softDeleteNote(note)

        XCTAssertTrue(note.isTrashed)
        XCTAssertFalse(note.isPinned)
        XCTAssertTrue(store.activeNotes.isEmpty)
        XCTAssertEqual(store.trashedNotes.count, 1)
    }

    func testRestoringANoteBringsItBack() throws {
        let note = try XCTUnwrap(store.addNote(title: "Temp", body: "a"))
        store.softDeleteNote(note)

        store.restoreNote(note)

        XCTAssertFalse(note.isTrashed)
        XCTAssertEqual(store.activeNotes.count, 1)
        XCTAssertTrue(store.trashedNotes.isEmpty)
    }

    func testPermanentlyDeletingRemovesTheNoteEntirely() throws {
        let note = try XCTUnwrap(store.addNote(title: "Temp", body: "a"))
        store.softDeleteNote(note)
        let id = note.id

        store.permanentlyDeleteNote(note)

        XCTAssertNil(store.note(withID: id))
        XCTAssertTrue(store.trashedNotes.isEmpty)
    }

    func testEmptyingTheTrashOnlyRemovesTrashedNotes() throws {
        let kept = try XCTUnwrap(store.addNote(title: "Keep", body: "a"))
        let gone = try XCTUnwrap(store.addNote(title: "Gone", body: "b"))
        store.softDeleteNote(gone)

        store.emptyTrash()

        XCTAssertEqual(store.activeNotes.map(\.id), [kept.id])
        XCTAssertTrue(store.trashedNotes.isEmpty)
    }

    // MARK: - Snippets

    func testSnippetStripsMarkdownAndCapsTheLength() {
        let body = """
        # Heading
        Some **bold** text with `code` and a [link](https://example.com).
        - a list item
        """

        let snippet = NoteText.snippet(body, maxLength: 40)

        XCTAssertFalse(snippet.contains("#"))
        XCTAssertFalse(snippet.contains("**"))
        XCTAssertFalse(snippet.contains("]"))
        XCTAssertLessThanOrEqual(snippet.count, 41)
        XCTAssertTrue(snippet.hasSuffix("…"))
    }

    func testPlainTextKeepsHashtagsInsideSentences() {
        XCTAssertEqual(NoteText.plainText("Talk about #product later"), "Talk about #product later")
    }

    func testSnippetOfAnEmptyBodyIsEmpty() {
        XCTAssertTrue(NoteText.snippet("").isEmpty)
        XCTAssertTrue(NoteText.snippet("   \n ").isEmpty)
    }

    // MARK: - Task → note

    func testATaskBecomesANoteInTheSameListAndIsTrashed() throws {
        let project = model.addProjectNamed("Work")
        model.addTask(title: "Read the spec", notes: "Chapters 1-3", projectID: project.id, tags: ["reading"])
        let task = try XCTUnwrap(model.tasks.first)

        let note = try XCTUnwrap(model.createNote(from: task))

        XCTAssertEqual(note.title, "Read the spec")
        XCTAssertEqual(note.body, "Chapters 1-3")
        XCTAssertEqual(note.projectID, project.id)
        XCTAssertEqual(note.tags, ["reading"])
        XCTAssertTrue(task.isTrashed, "the source task is moved to the Trash")
    }

    func testATaskWithSubtasksCannotBecomeANote() throws {
        model.addTask(title: "Parent")
        let task = try XCTUnwrap(model.tasks.first)
        model.addChecklistItem(to: task, title: "Child")

        XCTAssertFalse(model.canConvertTaskToNote(task))
        XCTAssertNil(model.createNote(from: task))
        XCTAssertFalse(task.isTrashed, "the task is untouched when the conversion is refused")
    }

    // MARK: - Cross-store isolation

    func testNotesBelongToOneContainerOnly() throws {
        let other = AppModel(inMemory: true)

        let note = try XCTUnwrap(store.addNote(title: "Mine", body: "a"))

        XCTAssertEqual(other.contentStore.activeNotes.count, 0)
        XCTAssertEqual(store.note(withID: note.id)?.title, "Mine")
    }
}

@MainActor
private extension AppModel {
    /// Small helper so the tests read like the domain, not like the persistence layer.
    @discardableResult
    func addProjectNamed(_ name: String) -> ProjectItem {
        addProject(name: name)
        return projects.first { $0.name == name }!
    }
}
