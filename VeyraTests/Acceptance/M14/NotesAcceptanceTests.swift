import XCTest
@testable import Veyra

/// M1.4 acceptance — Notes module (Workstream I).
///
/// Product contract under test:
///   * a note is a first-class object next to tasks (list, search, pin, trash);
///   * the editor is Markdown, and switching Edit ↔ Preview never rewrites the source;
///   * a task with subtasks can never silently lose them by becoming a note.
@MainActor
final class NotesAcceptanceTests: XCTestCase {
    private var model: AppModel!
    private var store: ContentStore!

    override func setUp() async throws {
        model = AppModel(inMemory: true)
        store = model.contentStore
    }

    private func makeList(_ name: String) throws -> ProjectItem {
        model.addProject(name: name)
        return try XCTUnwrap(model.projects.first { $0.name == name })
    }

    // MARK: - CRUD

    func testNewNoteAppearsInTheActiveListAndCanBeReopenedByID() throws {
        let note = try XCTUnwrap(store.addNote(title: "Meeting notes", body: "- Attendees"))

        XCTAssertEqual(store.activeNotes.map(\.id), [note.id])
        XCTAssertEqual(store.note(withID: note.id)?.body, "- Attendees")
        XCTAssertFalse(note.isTrashed)
    }

    func testANoteWithNeitherTitleNorBodyIsRejectedWithAMessage() {
        XCTAssertNil(store.addNote(title: "", body: "  \n "))
        XCTAssertNotNil(store.errorMessage)
        XCTAssertTrue(store.activeNotes.isEmpty)
    }

    func testBlankTitleFallsBackToTheFirstLineOfTheBody() throws {
        let note = try XCTUnwrap(store.addNote(title: "   ", body: "# Heading\nBody text"))

        XCTAssertEqual(note.title, "Heading")
    }

    func testEditingRewritesTitleBodyAndBumpsModifiedAt() async throws {
        let note = try XCTUnwrap(store.addNote(title: "Draft", body: "one"))
        let before = note.modifiedAt
        try await Task.sleep(nanoseconds: 10_000_000)

        store.updateNote(note, title: "Final", body: "two")

        XCTAssertEqual(note.title, "Final")
        XCTAssertEqual(note.body, "two")
        XCTAssertGreaterThan(note.modifiedAt, before)
    }

    func testAnUntouchedBlankDraftIsNotKeptAsAnEmptyNote() {
        // REQ-NOTE-001: "空笔记不保存". The New Note button may open a draft, but a
        // draft the user never typed into must not survive as an empty row.
        let draft = store.addBlankNote()

        XCTAssertTrue(draft.title.isEmpty)
        XCTAssertTrue(draft.body.isEmpty)
        XCTAssertFalse(
            store.activeNotes.contains { $0.id == draft.id },
            "an untouched blank draft must not be persisted as an empty note"
        )
    }

    func testTagsAreTrimmedAndDeDuplicated() throws {
        let note = try XCTUnwrap(
            store.addNote(title: "Tags", body: "x", tags: [" Work ", "work", "Home", ""])
        )

        XCTAssertEqual(note.tags, ["Work", "Home"])
    }

    func testPinnedNotesSortBeforeUnpinnedOnes() throws {
        let plain = try XCTUnwrap(store.addNote(title: "Plain", body: "a"))
        let pinned = try XCTUnwrap(store.addNote(title: "Pinned", body: "b", isPinned: true))

        XCTAssertEqual(store.activeNotes.first?.id, pinned.id)
        XCTAssertEqual(store.activeNotes.last?.id, plain.id)
    }

    func testProjectAndTagsArePersistedOnTheNote() throws {
        let list = try makeList("Work")
        let note = try XCTUnwrap(
            store.addNote(title: "Spec", body: "body", projectID: list.id, tags: ["product"])
        )

        XCTAssertEqual(note.projectID, list.id)
        XCTAssertEqual(note.tags, ["product"])
        XCTAssertEqual(store.notes(inProject: list.id).map(\.id), [note.id])
        XCTAssertTrue(store.notes(inProject: nil).isEmpty)
    }

    // MARK: - Markdown

    func testMarkdownSourceSurvivesAnEditPreviewRoundTrip() {
        let source = "# Title\n\n- one\n- two\n\n```swift\nlet x = 1\n```\n"

        let document = MarkdownDocument(source: source)

        XCTAssertEqual(document.source, source, "preview must never rewrite what the user typed")
        XCTAssertFalse(document.isEmpty)
    }

    func testMarkdownParserProducesHeadingsListsCodeQuotesAndRules() {
        let source = """
        # Title
        ## Sub
        - one
        - two
        1. first
        2. second
        > quoted
        ---
        ```swift
        let x = 1
        ```
        Plain **bold** text
        """

        let blocks = MarkdownParser.parse(source)

        // An ordered list that follows an unordered list is a *new* list in Markdown:
        // it must start at 1, not continue the bullet block's numbering.
        guard blocks.count == 8 else {
            XCTFail("expected 8 blocks (separate bullet and numbered lists), got \(blocks.count): \(blocks)")
            return
        }
        XCTAssertEqual(blocks[0], .heading(level: 1, text: "Title"))
        XCTAssertEqual(blocks[1], .heading(level: 2, text: "Sub"))
        XCTAssertEqual(
            blocks[2],
            .list(items: [
                MarkdownListItem(ordered: false, text: "one"),
                MarkdownListItem(ordered: false, text: "two"),
            ])
        )
        XCTAssertEqual(
            blocks[3],
            .list(items: [
                MarkdownListItem(ordered: true, text: "first"),
                MarkdownListItem(ordered: true, text: "second"),
            ])
        )
        XCTAssertEqual(blocks[4], .quote("quoted"))
        XCTAssertEqual(blocks[5], .rule)
        XCTAssertEqual(blocks[6], .code(language: "swift", code: "let x = 1"))
        XCTAssertEqual(blocks[7], .paragraph("Plain **bold** text"))
    }

    func testInlineMarkdownKeepsTheWordsAndDropsTheMarkers() {
        let rendered = MarkdownParser.inline("**bold** and *italic*")

        XCTAssertEqual(String(rendered.characters), "bold and italic")
    }

    func testListSummaryStripsMarkdownAndTruncates() {
        let summary = NoteText.snippet("# Heading\n- item **bold** [link](https://example.com)")

        XCTAssertEqual(summary, "Heading item bold link")

        let long = String(repeating: "word ", count: 60)
        let truncated = NoteText.snippet(long, maxLength: 20)
        XCTAssertTrue(truncated.hasSuffix("…"))
        XCTAssertLessThanOrEqual(truncated.count, 21)
    }

    func testHashtagsAreNotMistakenForHeadings() {
        let blocks = MarkdownParser.parse("#hashtag stays text")

        XCTAssertEqual(blocks, [.paragraph("#hashtag stays text")])
    }

    // MARK: - Trash

    func testSoftDeleteMovesTheNoteToTrashAndClearsItsPin() throws {
        let note = try XCTUnwrap(store.addNote(title: "Pinned", body: "x", isPinned: true))

        store.softDeleteNote(note)

        XCTAssertTrue(note.isTrashed)
        XCTAssertFalse(note.isPinned, "a trashed note must not keep polluting the pinned filter")
        XCTAssertTrue(store.activeNotes.isEmpty)
        XCTAssertEqual(store.trashedNotes.map(\.id), [note.id])
    }

    func testRestoreReturnsTheNoteToItsOriginalList() throws {
        let list = try makeList("Work")
        let note = try XCTUnwrap(
            store.addNote(title: "Spec", body: "x", projectID: list.id)
        )
        store.softDeleteNote(note)

        store.restoreNote(note)

        XCTAssertFalse(note.isTrashed)
        XCTAssertEqual(note.projectID, list.id)
        XCTAssertEqual(store.notes(inProject: list.id).map(\.id), [note.id])
    }

    func testPermanentlyDeleteRemovesTheRow() throws {
        let note = try XCTUnwrap(store.addNote(title: "Gone", body: "x"))
        store.softDeleteNote(note)

        store.permanentlyDeleteNote(note)

        XCTAssertNil(store.note(withID: note.id))
        XCTAssertTrue(store.notes.isEmpty)
    }

    func testEmptyTrashRemovesEveryTrashedNote() throws {
        let first = try XCTUnwrap(store.addNote(title: "A", body: "1"))
        let second = try XCTUnwrap(store.addNote(title: "B", body: "2"))
        store.softDeleteNote(first)
        store.softDeleteNote(second)

        store.emptyTrash()

        XCTAssertTrue(store.trashedNotes.isEmpty)
        XCTAssertTrue(store.notes.isEmpty)
    }

    // MARK: - Search

    func testSearchMatchesTitleBodyAndTags() throws {
        let byTitle = try XCTUnwrap(store.addNote(title: "Roadmap", body: "x"))
        let byBody = try XCTUnwrap(store.addNote(title: "Untitled", body: "quarterly roadmap review"))
        let byTag = try XCTUnwrap(store.addNote(title: "Other", body: "y", tags: ["roadmap"]))
        _ = try XCTUnwrap(store.addNote(title: "Unrelated", body: "z"))

        let hits = Set(store.searchNotes("roadmap").map(\.id))

        XCTAssertEqual(hits, [byTitle.id, byBody.id, byTag.id])
    }

    func testEmptySearchReturnsEveryActiveNote() throws {
        let first = try XCTUnwrap(store.addNote(title: "A", body: "1"))
        let second = try XCTUnwrap(store.addNote(title: "B", body: "2"))
        store.softDeleteNote(second)

        XCTAssertEqual(store.searchNotes("   ").map(\.id), [first.id])
    }

    // MARK: - Task ↔ note

    func testATaskWithSubtasksCannotBecomeANote() throws {
        model.addTask(title: "Has subtasks", notes: "body")
        let task = try XCTUnwrap(model.tasks.first { $0.title == "Has subtasks" })
        model.addChecklistItem(to: task, title: "step")

        XCTAssertFalse(model.canConvertTaskToNote(task))
        XCTAssertNil(model.createNote(from: task))
        XCTAssertFalse(task.isTrashed, "the source task must survive a rejected conversion")
        XCTAssertTrue(store.notes.isEmpty)
    }

    func testConvertingATaskCarriesTitleBodyTagsAndListAndTrashesTheTask() throws {
        let list = try makeList("Work")
        model.addTask(
            title: "Spec",
            notes: "## Body",
            projectID: list.id,
            tags: ["product"]
        )
        let task = try XCTUnwrap(model.tasks.first { $0.title == "Spec" })

        let note = try XCTUnwrap(model.createNote(from: task))

        XCTAssertEqual(note.title, "Spec")
        XCTAssertEqual(note.body, "## Body")
        XCTAssertEqual(note.projectID, list.id)
        XCTAssertEqual(note.tags, ["product"])
        XCTAssertTrue(task.isTrashed)
        XCTAssertTrue(model.filteredTasks.isEmpty)
    }
}
