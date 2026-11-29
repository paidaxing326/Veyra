import XCTest
@testable import Veyra

/// REQ-IMP-001: `veyra://add` and `veyra://task/<uuid>` are parsed with `URLComponents`,
/// so percent-encoding, missing parameters and malformed identifiers all have one
/// documented outcome.
final class URLSchemeParsingTests: XCTestCase {
    private func parse(_ string: String) throws -> VeyraURLRoute {
        try VeyraURLScheme.parse(XCTUnwrap(URL(string: string), "invalid test URL: \(string)")).get()
    }

    private func failure(_ string: String) -> VeyraURLSchemeError? {
        guard let url = URL(string: string) else { return nil }
        if case .failure(let error) = VeyraURLScheme.parse(url) { return error }
        return nil
    }

    // MARK: add

    func testAddParsesTitleListAndDueDate() throws {
        let route = try parse("veyra://add?title=Buy%20milk&list=Groceries&due=2026-11-29")

        guard case .add(let draft) = route else { return XCTFail("expected an add route") }
        XCTAssertEqual(draft.title, "Buy milk")
        XCTAssertEqual(draft.listName, "Groceries")
        XCTAssertTrue(draft.isAllDay, "a date without a time is an all-day due date")

        let expected = Calendar.current.startOfDay(
            for: date(year: 2026, month: 11, day: 29)
        )
        XCTAssertEqual(draft.dueDate, expected)
    }

    func testAddDecodesReservedAndNonLatinCharacters() throws {
        let route = try parse(
            "veyra://add?title=R%26D%20%E9%A1%B9%E7%9B%AE%20%231&notes=a%26b%3Dc"
        )

        guard case .add(let draft) = route else { return XCTFail("expected an add route") }
        XCTAssertEqual(draft.title, "R&D 项目 #1")
        XCTAssertEqual(draft.notes, "a&b=c")
    }

    func testAddReadsTodayAndTomorrow() throws {
        let today = try parse("veyra://add?title=Standup&due=today")
        guard case .add(let todayDraft) = today else { return XCTFail("expected an add route") }
        XCTAssertEqual(
            Calendar.current.component(.day, from: todayDraft.dueDate ?? .distantPast),
            Calendar.current.component(.day, from: .now)
        )
        XCTAssertFalse(todayDraft.isAllDay)

        let tomorrow = try parse("veyra://add?title=Standup&due=tomorrow")
        guard case .add(let tomorrowDraft) = tomorrow else { return XCTFail("expected an add route") }
        XCTAssertEqual(
            Calendar.current.dateComponents(
                [.day],
                from: Calendar.current.startOfDay(for: .now),
                to: Calendar.current.startOfDay(for: tomorrowDraft.dueDate ?? .distantPast)
            ).day,
            1
        )
    }

    func testAddReadsAnISO8601DueDate() throws {
        let route = try parse("veyra://add?title=Call&due=2026-11-29T09%3A30%3A00Z")

        guard case .add(let draft) = route else { return XCTFail("expected an add route") }
        XCTAssertFalse(draft.isAllDay)
        XCTAssertEqual(
            draft.dueDate,
            ISO8601DateFormatter().date(from: "2026-11-29T09:30:00Z")
        )
    }

    func testAddClampsPriorityAndSplitsTags() throws {
        let route = try parse("veyra://add?title=Ship&priority=9&tags=work%2C%20home")

        guard case .add(let draft) = route else { return XCTFail("expected an add route") }
        XCTAssertEqual(draft.priority, 3, "priority is clamped to the 0…3 range")
        XCTAssertEqual(draft.tags, ["work", "home"])
    }

    func testAddTreatsInboxAsNoList() throws {
        let route = try parse("veyra://add?title=Ping&list=inbox")

        guard case .add(let draft) = route else { return XCTFail("expected an add route") }
        XCTAssertNil(draft.listName)
    }

    func testAddWithoutATitleFails() {
        XCTAssertEqual(failure("veyra://add"), .missingTitle)
        XCTAssertEqual(failure("veyra://add?list=Work"), .missingTitle)
        XCTAssertEqual(failure("veyra://add?title=%20%20"), .missingTitle)
    }

    // MARK: task

    func testTaskParsesAUUID() throws {
        let id = UUID()
        let route = try parse("veyra://task/\(id.uuidString)")

        XCTAssertEqual(route, .task(id))
    }

    func testTaskAcceptsAQueryIdentifier() throws {
        let id = UUID()
        let route = try parse("veyra://task?id=\(id.uuidString)")

        XCTAssertEqual(route, .task(id))
    }

    func testTaskRejectsAMalformedIdentifier() {
        XCTAssertEqual(failure("veyra://task/not-a-uuid"), .invalidTaskID)
        XCTAssertEqual(failure("veyra://task/"), .invalidTaskID)
        XCTAssertEqual(failure("veyra://task"), .invalidTaskID)
    }

    // MARK: scheme

    func testRejectsOtherSchemesAndUnknownHosts() {
        XCTAssertEqual(failure("https://example.com/task/abc"), .notVeyra)
        XCTAssertEqual(failure("veyra://unknown?title=x"), .unsupported)
        XCTAssertEqual(failure("veyra://"), .unsupported)
    }

    func testFirstTitleWins() throws {
        let route = try parse("veyra://add?title=first&title=second")

        guard case .add(let draft) = route else { return XCTFail("expected an add route") }
        XCTAssertEqual(draft.title, "first")
    }

    // MARK: round trip

    func testAddURLRoundTrips() throws {
        let due = Calendar.current.startOfDay(for: date(year: 2026, month: 12, day: 1))
        var draft = QuickAddDraft(title: "R&D 项目 #1")
        draft.listName = "Work"
        draft.notes = "line one"
        draft.dueDate = due
        draft.isAllDay = true
        draft.priority = 2
        draft.tags = ["deep-work"]

        let url = try XCTUnwrap(VeyraURLScheme.addURL(for: draft))
        let parsed = try VeyraURLScheme.parse(url).get()

        guard case .add(let decoded) = parsed else { return XCTFail("expected an add route") }
        XCTAssertEqual(decoded.title, draft.title)
        XCTAssertEqual(decoded.listName, draft.listName)
        XCTAssertEqual(decoded.notes, draft.notes)
        XCTAssertEqual(decoded.priority, draft.priority)
        XCTAssertEqual(decoded.tags, draft.tags)
        XCTAssertEqual(decoded.dueDate, draft.dueDate)
        XCTAssertTrue(decoded.isAllDay)
    }

    func testTaskURLRoundTrips() {
        let id = UUID()
        let route = VeyraURLScheme.parse(VeyraURLScheme.taskURL(for: id))
        XCTAssertEqual(try? route.get(), .task(id))
    }

    // MARK: helpers

    private func date(year: Int, month: Int, day: Int) -> Date {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        components.hour = 9
        return Calendar.current.date(from: components) ?? .distantPast
    }
}

/// REQ-IMP-001: the model-level half of URL handling — a link opens Quick Add or
/// selects a task, and a broken link produces a bilingual alert.
@MainActor
final class URLSchemeRoutingTests: XCTestCase {
    private var model: AppModel!

    override func setUp() async throws {
        model = AppModel(inMemory: true)
        model.addTask(title: "Quarterly report")
    }

    func testAddLinkQueuesAPrefillAndOpensQuickAdd() throws {
        let url = try XCTUnwrap(
            URL(string: "veyra://add?title=Write%20the%20release%20notes&list=Work&due=today")
        )

        XCTAssertTrue(model.handle(url: url))
        XCTAssertTrue(model.showingNewTask)
        let draft = try XCTUnwrap(QuickAddPrefill.pending)
        XCTAssertEqual(draft.title, "Write the release notes")
        XCTAssertEqual(draft.listName, "Work")
        XCTAssertNotNil(draft.dueDate)
    }

    func testTaskLinkSelectsTheTask() throws {
        let task = try XCTUnwrap(model.tasks.first)
        let url = VeyraURLScheme.taskURL(for: task.id)

        XCTAssertTrue(model.handle(url: url))
        XCTAssertEqual(model.selectedTaskID, task.id)
        XCTAssertNil(model.errorMessage)
    }

    func testCompletedTaskLinkTurnsOnShowCompletedAndFallsBackToAllTasks() throws {
        let task = try XCTUnwrap(model.tasks.first)
        model.toggleCompletion(task)
        XCTAssertFalse(model.showCompleted)
        model.selection = .inbox

        XCTAssertTrue(model.handle(url: VeyraURLScheme.taskURL(for: task.id)))

        XCTAssertEqual(model.selection, .all)
        XCTAssertTrue(model.showCompleted, "the row has to be visible to be selected")
        XCTAssertEqual(model.selectedTaskID, task.id)
    }

    func testMissingTaskShowsABilingualError() throws {
        let selected = try XCTUnwrap(model.selectedTaskID)
        let url = VeyraURLScheme.taskURL(for: UUID())

        XCTAssertFalse(model.handle(url: url))
        XCTAssertNotNil(model.errorMessage)
        XCTAssertFalse(model.errorMessage?.isEmpty ?? true)
        XCTAssertEqual(model.selectedTaskID, selected, "a broken link must not move the selection")
    }

    func testBrokenLinkShowsAnErrorInsteadOfOpeningAnything() throws {
        let url = try XCTUnwrap(URL(string: "veyra://task/not-a-uuid"))

        XCTAssertFalse(model.handle(url: url))
        XCTAssertNotNil(model.errorMessage)
        XCTAssertFalse(model.showingNewTask)
    }

    func testTrashedTaskIsTreatedAsMissing() throws {
        let task = try XCTUnwrap(model.tasks.first)
        model.softDeleteTask(task)

        XCTAssertFalse(model.handle(url: VeyraURLScheme.taskURL(for: task.id)))
        XCTAssertNotNil(model.errorMessage)
    }
}
