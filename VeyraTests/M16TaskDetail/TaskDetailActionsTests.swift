import XCTest
import AppKit
import UserNotifications
@testable import Veyra

/// M1.6-C: the model-level half of the new task-detail actions — subtasks, tags,
/// focus, text export and the print document.
@MainActor
final class TaskDetailActionsTests: XCTestCase {
    private var model: AppModel!
    private var task: TaskItem!

    override func setUp() async throws {
        // The suite schedules real local notifications; a backlog makes
        // UNUserNotificationCenter.add block for minutes in a long test run.
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
        model = AppModel(inMemory: true)
        model.addTask(title: "Quarterly report", notes: "Summarise Q3.")
        task = model.tasks.first { $0.title == "Quarterly report" }
    }

    override func tearDown() async throws {
        FocusTimerCenter.shared.reset()
    }

    // MARK: - Subtasks

    func testAddSubtaskCreatesAChecklistRow() throws {
        let task = try XCTUnwrap(task)
        model.addChecklistItem(to: task, title: "  Collect numbers  ")

        let items = model.checklistItems.filter { $0.taskID == task.id }
        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items.first?.title, "Collect numbers", "the title is trimmed")
        XCTAssertEqual(items.first?.sortOrder, 0)
    }

    func testAddSubtaskIgnoresWhitespaceOnlyTitles() throws {
        let task = try XCTUnwrap(task)
        model.addChecklistItem(to: task, title: "   ")

        XCTAssertTrue(model.checklistItems.filter { $0.taskID == task.id }.isEmpty)
    }

    // MARK: - Tags

    func testToggleTagAttachesThenDetaches() throws {
        let task = try XCTUnwrap(task)

        XCTAssertTrue(model.toggleTag("deep-work", on: task))
        XCTAssertEqual(task.tags, ["deep-work"])
        XCTAssertTrue(model.tags.contains { $0.name == "deep-work" }, "the tag index is created")

        XCTAssertFalse(model.toggleTag("deep-work", on: task))
        XCTAssertTrue(task.tags.isEmpty)
    }

    func testToggleTagIgnoresBlankNames() throws {
        let task = try XCTUnwrap(task)

        XCTAssertFalse(model.toggleTag("   ", on: task))
        XCTAssertTrue(task.tags.isEmpty)
    }

    // MARK: - Focus

    func testStartFocusIsEnabledOnlyForOpenTasks() throws {
        let task = try XCTUnwrap(task)
        XCTAssertTrue(TaskDetailActions.canStartFocus(on: task))

        model.toggleCompletion(task)
        XCTAssertFalse(TaskDetailActions.canStartFocus(on: task))

        model.toggleCompletion(task)
        model.setWontDo(true, for: task)
        XCTAssertFalse(TaskDetailActions.canStartFocus(on: task))
    }

    func testStartFocusLinksTheTaskAndStartsTheTimer() throws {
        let task = try XCTUnwrap(task)
        let timer = FocusTimerCenter.shared

        TaskDetailActions.startFocus(on: task, timer: timer)

        XCTAssertEqual(timer.linkedTaskID, task.id)
        XCTAssertEqual(timer.phase, .running)
    }

    func testStartFocusDoesNothingForACompletedTask() throws {
        let task = try XCTUnwrap(task)
        model.toggleCompletion(task)
        let timer = FocusTimerCenter.shared

        TaskDetailActions.startFocus(on: task, timer: timer)

        XCTAssertEqual(timer.phase, .idle)
        XCTAssertNil(timer.linkedTaskID)
    }

    func testStartFocusRelinksARunningSessionInsteadOfRestartingIt() throws {
        let task = try XCTUnwrap(task)
        model.addTask(title: "Second task")
        let other = try XCTUnwrap(model.tasks.first { $0.title == "Second task" })
        let timer = FocusTimerCenter.shared

        TaskDetailActions.startFocus(on: task, timer: timer)
        timer.pause()
        TaskDetailActions.startFocus(on: other, timer: timer)

        XCTAssertEqual(timer.linkedTaskID, other.id, "the live session is retargeted")
        XCTAssertEqual(timer.phase, .paused, "a paused session is not restarted")
    }

    // MARK: - Copy link

    func testLinkURLUsesTheVeyraTaskScheme() throws {
        let task = try XCTUnwrap(task)
        let url = try XCTUnwrap(TaskDetailActions.linkURL(for: task))

        XCTAssertEqual(url.scheme, "veyra")
        XCTAssertEqual(url.host, "task")
        XCTAssertEqual(url.path, "/\(task.id.uuidString)")
        XCTAssertEqual(url.absoluteString, "veyra://task/\(task.id.uuidString)")
    }

    func testLinkURLIsNilForAnUnsavedTask() {
        let draft = TaskItem(title: "Draft")
        XCTAssertNil(TaskDetailActions.linkURL(for: draft))
    }

    func testCopyLinkPutsTheURLOnThePasteboard() throws {
        let task = try XCTUnwrap(task)
        let expected = "veyra://task/\(task.id.uuidString)"

        XCTAssertTrue(TaskDetailActions.copyLink(for: task))
        XCTAssertEqual(NSPasteboard.general.string(forType: .string), expected)
    }

    func testCopyLinkRefusesAnUnsavedTask() {
        let draft = TaskItem(title: "Draft")
        XCTAssertFalse(TaskDetailActions.copyLink(for: draft))
    }

    // MARK: - Print pagination

    func testPrintPaginationSplitsLongContentIntoContiguousPages() throws {
        let text = NSAttributedString(
            string: Array(repeating: "line of text that wraps\n", count: 120).joined(),
            attributes: [.font: NSFont.systemFont(ofSize: 12)]
        )

        let pages = TaskPrintPaginator.pages(for: text, pageWidth: 200, pageHeight: 100)

        XCTAssertGreaterThan(pages.count, 1)
        XCTAssertEqual(pages.first?.number, 1)

        var cursor = 0
        for page in pages {
            XCTAssertEqual(page.characterRange.location, cursor, "pages must not skip text")
            XCTAssertGreaterThan(page.characterRange.length, 0, "a page must not be empty")
            cursor = NSMaxRange(page.characterRange)
        }
        XCTAssertEqual(cursor, text.length, "pages must cover the whole document")

        // Every page but the last ends on a line boundary, so no line is split.
        for page in pages.dropLast() {
            let slice = text.attributedSubstring(from: page.characterRange).string
            XCTAssertTrue(slice.hasSuffix("\n"), "page break landed mid-line")
        }
    }

    func testPrintPaginationKeepsShortContentOnOnePage() {
        let text = NSAttributedString(
            string: "short",
            attributes: [.font: NSFont.systemFont(ofSize: 12)]
        )

        let pages = TaskPrintPaginator.pages(for: text, pageWidth: 200, pageHeight: 100)

        XCTAssertEqual(pages.count, 1)
        XCTAssertEqual(pages.first?.characterRange, NSRange(location: 0, length: 5))
    }

    func testPrintPaginationHandlesDegeneratePageSizes() {
        let text = NSAttributedString(
            string: "x",
            attributes: [.font: NSFont.systemFont(ofSize: 12)]
        )

        let zeroHeight = TaskPrintPaginator.pages(for: text, pageWidth: 200, pageHeight: 0)
        XCTAssertEqual(zeroHeight.count, 1)
        XCTAssertEqual(zeroHeight.first?.characterRange.length, 1)

        let empty = TaskPrintPaginator.pages(
            for: NSAttributedString(string: ""),
            pageWidth: 200,
            pageHeight: 100
        )
        XCTAssertEqual(empty.count, 1)
        XCTAssertEqual(empty.first?.characterRange.length, 0)
    }

    // MARK: - Export

    func testMarkdownExportContainsTitleMetadataNotesAndChecklist() throws {
        let task = try XCTUnwrap(task)
        model.addTag("ops", to: task)
        model.addChecklistItem(to: task, title: "first")
        model.addChecklistItem(to: task, title: "second")
        let checklist = model.checklistItems.filter { $0.taskID == task.id }
        model.toggleChecklistItem(try XCTUnwrap(checklist.first { $0.title == "second" }))

        let text = TaskTextExporter.text(for: task, checklist: checklist, format: .markdown)
        let tagsLabel = VeyraL10n.text("export.tags", en: "Tags", zh: "标签")
        let priorityLabel = VeyraL10n.text("export.priority", en: "Priority", zh: "优先级")
        let subtasksLabel = VeyraL10n.text("export.subtasks", en: "Subtasks", zh: "子任务")

        XCTAssertTrue(text.hasPrefix("# Quarterly report\n"))
        XCTAssertTrue(text.contains("**\(tagsLabel):** #ops"))
        XCTAssertTrue(text.contains("**\(priorityLabel):**"))
        XCTAssertTrue(text.contains("Summarise Q3."))
        XCTAssertTrue(text.contains("## \(subtasksLabel)"))
        XCTAssertTrue(text.contains("- [ ] first"))
        XCTAssertTrue(text.contains("- [x] second"))
    }

    func testPlainTextExportHasNoMarkdownSyntax() throws {
        let task = try XCTUnwrap(task)
        model.addChecklistItem(to: task, title: "only")
        let checklist = model.checklistItems.filter { $0.taskID == task.id }

        let text = TaskTextExporter.text(for: task, checklist: checklist, format: .plainText)

        XCTAssertFalse(text.contains("# "))
        XCTAssertFalse(text.contains("**"))
        XCTAssertTrue(text.hasPrefix("Quarterly report\n"))
        XCTAssertTrue(text.contains("- [ ] only"))
    }

    func testExportOmitsEmptySections() throws {
        let task = try XCTUnwrap(task)
        task.notes = ""
        model.refresh()

        let text = TaskTextExporter.text(for: task, checklist: [], format: .markdown)
        let tagsLabel = VeyraL10n.text("export.tags", en: "Tags", zh: "标签")
        let subtasksLabel = VeyraL10n.text("export.subtasks", en: "Subtasks", zh: "子任务")

        XCTAssertFalse(text.contains("## \(subtasksLabel)"))
        XCTAssertFalse(text.contains("**\(tagsLabel):**"))
    }

    // MARK: - Print

    func testPrintDocumentContainsTheTitleNotesAndChecklist() throws {
        let task = try XCTUnwrap(task)
        model.addChecklistItem(to: task, title: "printed item")
        let checklist = model.checklistItems.filter { $0.taskID == task.id }

        let document = TaskPrintDocument.attributedString(for: task, checklist: checklist)
        let text = document.string

        XCTAssertTrue(text.contains("Quarterly report"))
        XCTAssertTrue(text.contains("Summarise Q3."))
        XCTAssertTrue(text.contains("printed item"))
        XCTAssertTrue(
            text.contains(VeyraL10n.text("export.subtasks", en: "Subtasks", zh: "子任务"))
        )
    }
}
