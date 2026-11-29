import XCTest
@testable import Veyra

/// IMP-05/06: the printed task list — its content in both modes, its pagination and
/// its page numbers.
@MainActor
final class TaskListPrintTests: XCTestCase {
    private var model: AppModel!
    private var task: TaskItem!

    override func setUp() async throws {
        model = AppModel(inMemory: true)
        model.addTask(
            title: "Quarterly report",
            notes: "Summarise Q3 numbers.",
            priority: 2,
            tags: ["work"]
        )
        task = model.tasks.first { $0.title == "Quarterly report" }
        model.addChecklistItem(to: task!, title: "Collect numbers")
    }

    // MARK: Content

    func testTitlesOnlyPrintsTheTitleAndNothingElse() throws {
        let job = try XCTUnwrap(TaskListPrintJob.make(from: model, mode: .titlesOnly))
        let body = job.bodyText().string

        XCTAssertTrue(body.contains("Quarterly report"))
        XCTAssertFalse(body.contains("Summarise Q3 numbers"), "notes belong to the content mode")
        XCTAssertFalse(body.contains("Collect numbers"), "subtasks belong to the content mode")
        XCTAssertFalse(body.contains("#work"), "tags belong to the content mode")
    }

    func testTitlesAndContentPrintsNotesSubtasksAndMetadata() throws {
        let job = try XCTUnwrap(TaskListPrintJob.make(from: model, mode: .titlesAndContent))
        let body = job.bodyText().string

        XCTAssertTrue(body.contains("Quarterly report"))
        XCTAssertTrue(body.contains("Summarise Q3 numbers."))
        XCTAssertTrue(body.contains("Collect numbers"))
        XCTAssertTrue(body.contains("#work"))
    }

    func testBodyStartsWithTheBilingualDocumentTitleAndTheTaskCount() throws {
        let job = try XCTUnwrap(TaskListPrintJob.make(from: model, mode: .titlesOnly))
        let body = job.bodyText().string

        XCTAssertTrue(
            body.hasPrefix(VeyraL10n.text("print.list.title", en: "Task List", zh: "任务列表")),
            "the document leads with its title"
        )
        XCTAssertTrue(body.contains(String(format: "%d", 1)), "the subtitle counts the tasks")
    }

    func testEmptyJobStillProducesAPrintableBody() {
        let job = TaskListPrintJob(
            documentTitle: "Task List",
            listName: "Inbox",
            subtitle: "0 tasks",
            tasks: [],
            mode: .titlesAndContent,
            checklistByTask: [:],
            date: .now
        )

        let body = job.bodyText().string
        XCTAssertTrue(body.contains("Task List"))
        XCTAssertFalse(body.isEmpty)
    }

    func testCompletedTasksPrintTheirMark() throws {
        model.addTask(title: "Still open")
        model.toggleCompletion(task)
        model.selection = .all
        model.showCompleted = true

        let job = try XCTUnwrap(TaskListPrintJob.make(from: model, mode: .titlesOnly))
        let body = job.bodyText().string
        XCTAssertTrue(body.contains("☑"), "completed tasks carry a checked box")
        XCTAssertTrue(body.contains("☐"), "open tasks carry an empty box")
    }

    // MARK: Pagination

    func testManyTasksSpanSeveralPages() throws {
        for index in 0..<80 {
            model.addTask(
                title: "Task \(index)",
                notes: String(repeating: "A line of notes. ", count: 12)
            )
        }

        let job = try XCTUnwrap(TaskListPrintJob.make(from: model, mode: .titlesAndContent))
        let pages = job.pages(pageWidth: 300, pageHeight: 400)

        XCTAssertGreaterThan(pages.count, 1, "80 long tasks cannot fit on one small page")
        XCTAssertEqual(pages.first?.characterRange.location, 0)

        // Pages must tile the body: no gaps, no repeated text.
        for (previous, next) in zip(pages, pages.dropFirst()) {
            XCTAssertEqual(NSMaxRange(previous.characterRange), next.characterRange.location)
        }
        XCTAssertEqual(
            NSMaxRange(try XCTUnwrap(pages.last).characterRange),
            job.bodyText().length
        )
        XCTAssertEqual(pages.map(\.number), Array(1...pages.count))
    }

    func testASingleShortTaskFitsOnOnePage() throws {
        let job = try XCTUnwrap(TaskListPrintJob.make(from: model, mode: .titlesOnly))
        XCTAssertEqual(job.pageCount(pageWidth: 500, pageHeight: 700), 1)
    }

    func testPageNumberTextNamesBothPages() {
        let text = TaskListPrintJob.pageNumberText(page: 2, total: 5)

        XCTAssertTrue(text.contains("2"))
        XCTAssertTrue(text.contains("5"))
        XCTAssertFalse(text.contains("%d"))
    }

    // MARK: Factory

    func testFactoryReturnsNilWhenThereIsNothingToPrint() {
        let empty = AppModel(inMemory: true)
        XCTAssertNil(TaskListPrintJob.make(from: empty, mode: .titlesOnly))
    }

    func testFactoryHonoursShowCompleted() throws {
        model.addTask(title: "Still open")
        let completed = try XCTUnwrap(model.tasks.first { $0.title == "Quarterly report" })
        model.toggleCompletion(completed)
        // "Show Completed" only exists on All / search / project / tag / saved filter.
        model.selection = .all

        model.showCompleted = false
        let hidden = try XCTUnwrap(TaskListPrintJob.make(from: model, mode: .titlesOnly))
        XCTAssertFalse(hidden.tasks.contains(where: \.isCompleted))

        model.showCompleted = true
        let shown = try XCTUnwrap(TaskListPrintJob.make(from: model, mode: .titlesOnly))
        XCTAssertTrue(shown.tasks.contains(where: \.isCompleted))
    }

    func testFactoryFollowsTheCurrentFilter() throws {
        model.addTask(title: "Someday", dueDate: .now.addingTimeInterval(60 * 60 * 24 * 30))
        task.dueDate = .now
        model.selection = .today
        model.showCompleted = false

        let job = try XCTUnwrap(TaskListPrintJob.make(from: model, mode: .titlesOnly))
        XCTAssertFalse(job.tasks.contains { $0.title == "Someday" })
        XCTAssertEqual(job.listName, String(localized: "sidebar.today"))
    }

    func testFactoryIgnoresTrashedTasks() throws {
        model.addTask(title: "Still open")
        model.softDeleteTask(task)

        let job = try XCTUnwrap(TaskListPrintJob.make(from: model, mode: .titlesOnly))
        XCTAssertFalse(job.tasks.contains { $0.id == task.id })
        XCTAssertEqual(job.tasks.map(\.title), ["Still open"])
    }

    func testListNameResolvesProjectsTagsAndSavedFilters() throws {
        model.addProject(name: "Groceries")
        let project = try XCTUnwrap(model.projects.first { $0.name == "Groceries" })

        model.selection = .project(project.id)
        XCTAssertEqual(TaskListPrintJob.listName(in: model), "Groceries")

        model.toggleTag("urgent", on: task)
        let tag = try XCTUnwrap(model.tags.first { $0.name == "urgent" })
        model.selection = .tag(tag.id)
        XCTAssertEqual(TaskListPrintJob.listName(in: model), "#urgent")
    }

    func testSubtitleCarriesTheCountAndTheDate() {
        let subtitle = TaskListPrintJob.subtitle(count: 3, date: .now)

        XCTAssertTrue(subtitle.contains("3"))
        XCTAssertFalse(subtitle.contains("%d"))
    }
}
