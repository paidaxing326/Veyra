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

    /// Synchronous layout: the tests care about the break rules, not the threading.
    private func layout(
        _ options: TaskListPrintOptions = TaskListPrintOptions()
    ) -> TaskListPrintLayout {
        job(options).layoutNow()
    }

    private func text(of page: TaskListPrintPage) -> String {
        page.paragraphs.map(\.text.string).joined()
    }

    // MARK: Content

    func testTitlesOnlyPrintsTitleAndMetadataButNoNotes() {
        let page = layout(TaskListPrintOptions(mode: .titlesOnly)).pages[0]
        let body = text(of: page)

        XCTAssertTrue(body.contains("Quarterly report"))
        XCTAssertTrue(body.contains(VeyraTheme.priorityTitle(2)), "仅标题 keeps the priority")
        XCTAssertFalse(body.contains("Summarise Q3 numbers"), "notes belong to the content mode")
        XCTAssertFalse(body.contains("Collect numbers"), "subtasks belong to the content mode")
    }

    func testTitlesAndContentPrintsNotesAndSubtasks() {
        let body = text(of: layout().pages[0])

        XCTAssertTrue(body.contains("Summarise Q3 numbers."))
        XCTAssertTrue(body.contains("Collect numbers"))
    }

    func testIncludeChecklistCanBeTurnedOff() {
        var options = TaskListPrintOptions()
        options.includeChecklist = false

        XCTAssertFalse(text(of: layout(options).pages[0]).contains("Collect numbers"))
    }

    func testLongNotesAreTruncatedToEightLines() {
        task.notes = String(repeating: "line of notes\n", count: 40)

        let body = text(of: layout().pages[0])
        let noteLines = body.split(separator: "\n").filter { $0.contains("line of notes") }

        XCTAssertLessThanOrEqual(noteLines.count, 8)
        XCTAssertTrue(body.contains("…"))
    }

    func testMoreThanTenSubtasksAreSummarised() {
        for index in 0..<15 {
            model.addChecklistItem(to: task, title: "Step \(index)")
        }

        let body = text(of: layout().pages[0])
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
        let layout = layout()
        let page = layout.pages[0]

        XCTAssertFalse(layout.printDateText.isEmpty)
        XCTAssertEqual(
            TaskListPrintJob.pageNumberText(page: page.number, total: layout.pageCount),
            TaskListPrintJob.pageNumberText(page: 1, total: layout.pageCount)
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
        XCTAssertEqual(layout().pageCount, 1)
    }

    func testManyTasksSpanSeveralPages() {
        for index in 0..<120 {
            model.addTask(title: "Task \(index)", notes: "Notes for task \(index).")
        }

        let pages = layout().pages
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

        let pages = layout().pages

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
        let block = try! XCTUnwrap(layout().blocks.last)

        let pages = TaskListPrintLayout.paginate([block], pageHeight: 60)

        XCTAssertGreaterThan(pages.count, 1)
        for continuation in pages.dropFirst() {
            XCTAssertTrue(
                text(of: continuation).contains("Quarterly report"),
                "a continued block repeats its title"
            )
        }
    }

    func testPaginationCoversEveryParagraph() {
        let blocks = layout().blocks
        // Tall enough that no block needs splitting, so every paragraph lands exactly once.
        let pages = TaskListPrintLayout.paginate(blocks, pageHeight: 4_000)
        let total = pages.map(\.paragraphs.count).reduce(0, +)
        let expected = blocks.map(\.paragraphs.count).reduce(0, +)

        XCTAssertEqual(total, expected)
    }

    func testPageEstimateGrowsWithTheScope() {
        let before = layout().pageCount
        for index in 0..<150 {
            model.addTask(title: "Extra \(index)", notes: "Notes \(index)")
        }
        XCTAssertGreaterThan(layout().pageCount, before)
    }

    func testJobKeepsTheChecklistPerTask() {
        let job = job()
        let printed = job.tasks.first { $0.id == task.id }
        XCTAssertEqual(printed?.subtasks.map(\.title), ["Collect numbers"])
    }
}


// MARK: - Background layout (AC-PR-08)

/// The layout tests build `TaskListPrintSource` directly instead of inserting thousands of
/// rows through SwiftData: the store writes are what is slow, and they are not what these
/// tests are about.
@MainActor
final class TaskListPrintLayoutTests: XCTestCase {
    private func source(count: Int, notes: String = "Notes for this task.") -> TaskListPrintSource {
        TaskListPrintSource(
            documentTitle: "Task List",
            subtitle: "\(count) tasks",
            listName: "Inbox",
            scopeDescription: "Inbox",
            printDateText: "Nov 29, 2026",
            tasks: (0..<count).map { index in
                TaskListPrintSource.Task(
                    id: UUID(),
                    title: "Task \(index)",
                    isCompleted: index % 7 == 0,
                    metaLine: "",
                    notes: notes,
                    subtasks: []
                )
            },
            options: TaskListPrintOptions()
        )
    }

    private func job(count: Int, notes: String = "Notes for this task.") -> TaskListPrintJob {
        TaskListPrintJob(source: source(count: count, notes: notes))
    }

    func testTenThousandTasksLayOutOffTheMainActor() async throws {
        let job = job(count: 10_000)
        let started = Date()

        let layout = await job.layout { _, _ in }

        let elapsed = Date().timeIntervalSince(started)
        XCTAssertGreaterThan(try XCTUnwrap(layout).pageCount, 100, "10k tasks span many pages")
        XCTAssertLessThan(elapsed, 30, "10k tasks must not hang the app (took \(elapsed)s)")
    }

    func testProgressIsReportedWhileLayingOut() async throws {
        let job = job(count: 1_000)
        let reports = ProgressCollector()

        let layout = await job.layout { pages, total in
            reports.record((pages, total))
        }

        XCTAssertGreaterThan(try XCTUnwrap(layout).pageCount, 1)
        XCTAssertGreaterThan(reports.values.count, 1, "progress is reported while laying out")
        XCTAssertTrue(reports.values.allSatisfy { $0.total >= 1 })
        XCTAssertEqual(
            reports.values.map(\.pages),
            reports.values.map(\.pages).sorted(),
            "the page counter never goes backwards"
        )
    }

    func testCancelledLayoutProducesNothing() async throws {
        let job = job(count: 10_000)

        let task = Task { await job.layout { _, _ in } }
        task.cancel()

        let layout = await task.value
        XCTAssertNil(layout, "a cancelled layout leaves nothing to print")
    }

    func testLayoutMatchesTheSynchronousResult() async throws {
        let job = job(count: 300)
        let synchronous = job.layoutNow()

        let background = await job.layout { _, _ in }

        XCTAssertEqual(background?.pageCount, synchronous.pageCount)
    }

    func testOptionsChangeTheLayout() {
        var options = TaskListPrintOptions()
        options.mode = .titlesOnly
        let titlesOnly = TaskListPrintJob(
            source: TaskListPrintSource(
                documentTitle: "Task List",
                subtitle: "1 task",
                listName: "Inbox",
                scopeDescription: "Inbox",
                printDateText: "Nov 29, 2026",
                tasks: source(count: 1).tasks,
                options: options
            )
        ).layoutNow()

        let content = job(count: 1).layoutNow()
        XCTAssertLessThan(titlesOnly.pages[0].usedHeight, content.pages[0].usedHeight)
    }
}

// MARK: - Print routing (AC-PR-01 / AC-PR-04)

final class PrintRoutingTests: XCTestCase {
    func testListScopePrintsTheList() {
        XCTAssertEqual(
            PrintRouting.target(scope: .list, hasTask: { _ in true }),
            .list
        )
    }

    func testTaskScopePrintsThatTask() {
        let id = UUID()
        XCTAssertEqual(
            PrintRouting.target(scope: .task(id), hasTask: { _ in true }),
            .task(id)
        )
    }

    func testTaskScopeFallsBackToTheListWhenTheTaskIsGone() {
        let id = UUID()
        XCTAssertEqual(
            PrintRouting.target(scope: .task(id), hasTask: { _ in false }),
            .list
        )
    }
}


/// Thread-safe collector for the progress callbacks fired from the layout task.
private final class ProgressCollector: @unchecked Sendable {
    private let lock = NSLock()
    private var storage: [(pages: Int, total: Int)] = []

    var values: [(pages: Int, total: Int)] {
        lock.lock()
        defer { lock.unlock() }
        return storage
    }

    func record(_ value: (pages: Int, total: Int)) {
        lock.lock()
        storage.append(value)
        lock.unlock()
    }
}

private final class PageCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var storage: [Int] = []

    var values: [Int] {
        lock.lock()
        defer { lock.unlock() }
        return storage
    }

    func record(_ value: Int) {
        lock.lock()
        storage.append(value)
        lock.unlock()
    }
}
