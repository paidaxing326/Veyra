import XCTest
@testable import Veyra

/// IMP-05/06 (§4.3B): content in both modes, the print options, the header/footer and
/// block-aware pagination.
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

    private func job(_ options: TaskListPrintOptions = TaskListPrintOptions()) -> TaskListPrintJob {
        TaskListPrintJob.make(from: model, options: options)
    }

    private func text(of page: TaskListPrintPage) -> String {
        page.paragraphs.map(\.text.string).joined()
    }

    // MARK: Content

    func testTitlesOnlyPrintsTitleAndMetadataButNoNotes() {
        let page = job(TaskListPrintOptions(mode: .titlesOnly)).pages()[0]
        let body = text(of: page)

        XCTAssertTrue(body.contains("Quarterly report"))
        XCTAssertTrue(body.contains(VeyraTheme.priorityTitle(2)), "仅标题 keeps the priority")
        XCTAssertFalse(body.contains("Summarise Q3 numbers"), "notes belong to the content mode")
        XCTAssertFalse(body.contains("Collect numbers"), "subtasks belong to the content mode")
    }

    func testTitlesAndContentPrintsNotesAndSubtasks() {
        let body = text(of: job().pages()[0])

        XCTAssertTrue(body.contains("Summarise Q3 numbers."))
        XCTAssertTrue(body.contains("Collect numbers"))
    }

    func testIncludeChecklistCanBeTurnedOff() {
        var options = TaskListPrintOptions()
        options.includeChecklist = false

        XCTAssertFalse(text(of: job(options).pages()[0]).contains("Collect numbers"))
    }

    func testLongNotesAreTruncatedToEightLines() {
        task.notes = String(repeating: "line of notes\n", count: 40)

        let body = text(of: job().pages()[0])
        let noteLines = body.split(separator: "\n").filter { $0.contains("line of notes") }

        XCTAssertLessThanOrEqual(noteLines.count, 8)
        XCTAssertTrue(body.contains("…"))
    }

    func testMoreThanTenSubtasksAreSummarised() {
        for index in 0..<15 {
            model.addChecklistItem(to: task, title: "Step \(index)")
        }

        let body = text(of: job().pages()[0])
        XCTAssertTrue(body.contains("Step 8"))
        XCTAssertFalse(body.contains("Step 10"))
    }

    // MARK: Scope

    func testIncludeCompletedIsOffByDefaultAndCanTurnOn() {
        model.addTask(title: "Still open")
        model.toggleCompletion(task)
        model.selection = .all
        model.showCompleted = true

        let hidden = job(TaskListPrintOptions(includeCompleted: false))
        XCTAssertFalse(hidden.tasks.contains(where: \.isCompleted))
        XCTAssertTrue(hidden.tasks.contains { $0.title == "Still open" })

        let shown = job(TaskListPrintOptions(includeCompleted: true))
        XCTAssertTrue(shown.tasks.contains(where: \.isCompleted))
    }

    func testPrintCandidatesIgnoreTheGlobalShowCompletedToggle() {
        model.toggleCompletion(task)
        model.selection = .all
        model.showCompleted = false

        XCTAssertTrue(model.printCandidates(includeCompleted: false).isEmpty)
        XCTAssertEqual(model.printCandidates(includeCompleted: true).count, 1)
    }

    func testScopeFollowsTheCurrentFilter() {
        model.addTask(title: "Someday", dueDate: .now.addingTimeInterval(60 * 60 * 24 * 30))
        task.dueDate = .now
        model.selection = .today
        model.showCompleted = false

        let job = job()
        XCTAssertFalse(job.tasks.contains { $0.title == "Someday" })
        XCTAssertEqual(job.scopeDescription, String(localized: "sidebar.today"))
    }

    func testSearchScopeSaysSo() {
        model.searchText = "quarterly"
        XCTAssertEqual(
            job().scopeDescription,
            String(
                format: VeyraL10n.text("print.scope.search.format", en: "Search: %@", zh: "搜索：%@"),
                "quarterly"
            )
        )
    }

    func testEmptyScopeProducesNoTasks() {
        model.tasks.forEach { model.deleteTask($0) }
        XCTAssertTrue(job().tasks.isEmpty)
    }

    func testSubtitleCarriesTheCountAndTheDate() {
        let subtitle = TaskListPrintJob.subtitle(count: 3, date: .now)
        XCTAssertTrue(subtitle.contains("3"))
        XCTAssertFalse(subtitle.contains("%d"))
    }

    // MARK: Page furniture

    func testFooterPrintsTheDateThePageNumberAndLocalData() {
        let job = job()
        let page = job.pages()[0]

        XCTAssertFalse(job.printDateText.isEmpty)
        XCTAssertEqual(
            TaskListPrintJob.pageNumberText(page: page.number, total: job.pageCount()),
            TaskListPrintJob.pageNumberText(page: 1, total: job.pageCount())
        )
        XCTAssertTrue(
            TaskListPrintJob.pageNumberText(page: 2, total: 5).contains("2"),
            "the page number is part of the footer"
        )
    }

    func testPaperAndOrientationChangeThePageSize() {
        var options = TaskListPrintOptions()
        options.paper = .letter
        options.orientation = .landscape
        let landscape = job(options).paperSize

        options.orientation = .portrait
        let portrait = job(options).paperSize

        XCTAssertEqual(landscape.width, portrait.height, accuracy: 0.5)
        XCTAssertEqual(landscape.height, portrait.width, accuracy: 0.5)
    }

    // MARK: Pagination

    func testOneShortTaskFitsOnOnePage() {
        XCTAssertEqual(job().pageCount(), 1)
    }

    func testManyTasksSpanSeveralPages() {
        for index in 0..<120 {
            model.addTask(title: "Task \(index)", notes: "Notes for task \(index).")
        }

        let pages = job().pages()
        XCTAssertGreaterThan(pages.count, 1)
        XCTAssertEqual(pages.map(\.number), Array(1...pages.count))
    }

    func testBlocksNeverStraddleAPage() {
        for index in 0..<60 {
            model.addTask(
                title: "Task \(index)",
                notes: "Unique note body \(index)."
            )
        }

        let pages = job().pages()

        for index in 0..<60 {
            let needle = "Unique note body \(index)."
            let pageWithNote = pages.first { text(of: $0).contains(needle) }
            let pageWithTitle = pages.first { text(of: $0).contains("Task \(index)") }
            XCTAssertEqual(
                pageWithTitle?.number,
                pageWithNote?.number,
                "task \(index) was split across pages"
            )
        }
    }

    func testContinuationPageRepeatsTheTaskTitle() {
        // A tiny page forces the "block taller than a page" path.
        let block = job().blocks().last!

        let pages = TaskListPrintJob.paginate([block], pageHeight: 60)

        XCTAssertGreaterThan(pages.count, 1)
        for continuation in pages.dropFirst() {
            XCTAssertTrue(
                text(of: continuation).contains("Quarterly report"),
                "a continued block repeats its title"
            )
        }
    }

    func testPaginationCoversEveryParagraph() {
        let blocks = job().blocks()
        let pages = TaskListPrintJob.paginate(blocks, pageHeight: 140)
        let total = pages.map(\.paragraphs.count).reduce(0, +)
        let expected = blocks.map(\.paragraphs.count).reduce(0, +)

        XCTAssertEqual(total, expected)
    }

    func testPageEstimateGrowsWithTheScope() {
        let before = job().pageCount()
        for index in 0..<150 {
            model.addTask(title: "Extra \(index)", notes: "Notes \(index)")
        }
        XCTAssertGreaterThan(job().pageCount(), before)
    }

    func testJobKeepsTheChecklistPerTask() {
        let job = job()
        XCTAssertEqual(job.checklistByTask[task.id]?.map(\.title), ["Collect numbers"])
    }
}
