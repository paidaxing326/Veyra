import XCTest
import AppKit
@testable import Veyra

/// M1.6-C: the model-level half of the new task-detail actions — subtasks, tags,
/// focus, text export and the print document.
@MainActor
final class TaskDetailActionsTests: XCTestCase {
    private var model: AppModel!
    private var task: TaskItem!

    override func setUp() async throws {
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
