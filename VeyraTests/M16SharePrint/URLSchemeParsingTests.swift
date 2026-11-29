import XCTest
@testable import Veyra

/// §4.3C: `veyra://add` and `veyra://task/<uuid>` are parsed with `URLComponents`, and
/// anything the spec calls invalid is rejected rather than silently dropped.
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

    func testAddParsesTitleProjectAndDueDate() throws {
        let route = try parse("veyra://add?title=Buy%20milk&project=Groceries&due=2026-11-29")

        guard case .add(let draft) = route else { return XCTFail("expected an add route") }
        XCTAssertEqual(draft.title, "Buy milk")
        XCTAssertEqual(draft.listName, "Groceries")
        XCTAssertTrue(draft.isAllDay, "a date without a time is an all-day due date")
        XCTAssertEqual(
            draft.dueDate,
            Calendar.current.startOfDay(for: date(year: 2026, month: 11, day: 29))
        )
    }

    func testListIsAcceptedAsAnAliasOfProject() throws {
        for name in ["list", "LIST", "Project", "PROJECT"] {
            let route = try parse("veyra://add?title=Ping&\(name)=Work")
            guard case .add(let draft) = route else { return XCTFail("expected an add route") }
            XCTAssertEqual(draft.listName, "Work", "\(name) should behave like project")
        }
    }

    func testAllDayParameterIsParsed() throws {
        let on = try parse("veyra://add?title=Ping&due=2026-11-29T09%3A00%3A00Z&allDay=true")
        guard case .add(let onDraft) = on else { return XCTFail("expected an add route") }
        XCTAssertTrue(onDraft.isAllDay)

        let off = try parse("veyra://add?title=Ping&due=2026-11-29&allDay=false")
        guard case .add(let offDraft) = off else { return XCTFail("expected an add route") }
        XCTAssertFalse(offDraft.isAllDay, "an explicit allDay beats the date-only default")
    }

    func testInvalidAllDayIsRejected() {
        XCTAssertEqual(failure("veyra://add?title=Ping&allDay=maybe"), .invalidAllDay)
    }

    func testAddDecodesReservedAndNonLatinCharacters() throws {
        let route = try parse("veyra://add?title=R%26D%20%E9%A1%B9%E7%9B%AE%20%231&notes=a%26b%3Dc")

        guard case .add(let draft) = route else { return XCTFail("expected an add route") }
        XCTAssertEqual(draft.title, "R&D 项目 #1")
        XCTAssertEqual(draft.notes, "a&b=c")
    }

    func testPlusIsALiteralPlusNotASpace() throws {
        let route = try parse("veyra://add?title=1%2B2%20%3D%203")

        guard case .add(let draft) = route else { return XCTFail("expected an add route") }
        XCTAssertEqual(draft.title, "1+2 = 3")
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

    func testPriorityAcceptsNumbersAndWords() throws {
        for (raw, expected) in [("none", 0), ("low", 1), ("2", 2), ("high", 3)] {
            let route = try parse("veyra://add?title=Ship&priority=\(raw)")
            guard case .add(let draft) = route else { return XCTFail("expected an add route") }
            XCTAssertEqual(draft.priority, expected, raw)
        }
    }

    func testTagsAreSplitAndDeduplicatedByPosition() throws {
        let route = try parse("veyra://add?title=Ship&tags=work%2C%20home")

        guard case .add(let draft) = route else { return XCTFail("expected an add route") }
        XCTAssertEqual(draft.tags, ["work", "home"])
    }

    func testAddTreatsInboxAsNoList() throws {
        let route = try parse("veyra://add?title=Ping&project=inbox")

        guard case .add(let draft) = route else { return XCTFail("expected an add route") }
        XCTAssertNil(draft.listName)
    }

    func testAddWithoutATitleFails() {
        XCTAssertEqual(failure("veyra://add"), .missingTitle)
        XCTAssertEqual(failure("veyra://add?project=Work"), .missingTitle)
        XCTAssertEqual(failure("veyra://add?title=%20%20"), .missingTitle)
    }

    // MARK: Rejections (§4.3C.2 / §4.3C.6)

    func testInvalidDueIsRejected() {
        XCTAssertEqual(failure("veyra://add?title=Ship&due=garbage"), .invalidDue)
        XCTAssertEqual(failure("veyra://add?title=Ship&due=2026-13-45"), .invalidDue)
    }

    func testInvalidPriorityIsRejected() {
        XCTAssertEqual(failure("veyra://add?title=Ship&priority=abc"), .invalidPriority)
        XCTAssertEqual(failure("veyra://add?title=Ship&priority=9"), .invalidPriority)
        XCTAssertEqual(failure("veyra://add?title=Ship&priority=-1"), .invalidPriority)
    }

    func testDuplicateParametersAreRejected() {
        XCTAssertEqual(failure("veyra://add?title=a&title=b"), .duplicateParameter("title"))
        XCTAssertEqual(failure("veyra://add?title=a&project=x&project=y"), .duplicateParameter("project"))
        XCTAssertEqual(failure("veyra://add?title=a&PROJECT=x&project=y"), .duplicateParameter("project"))
    }

    func testOverlongURLIsRejected() {
        let padding = String(repeating: "a", count: 9_000)
        XCTAssertEqual(failure("veyra://add?title=x&notes=\(padding)"), .urlTooLong)
    }

    func testTooManyParametersAreRejected() {
        let query = (0..<21).map { "p\($0)=1" }.joined(separator: "&")
        XCTAssertEqual(failure("veyra://add?title=x&\(query)"), .tooManyParameters)
    }

    func testNULAndControlCharactersAreRejected() {
        XCTAssertEqual(failure("veyra://add?title=bad%00title"), .invalidCharacters)
        XCTAssertEqual(failure("veyra://add?title=bad%01title"), .invalidCharacters)
    }

    func testNewlinesAreStillAllowedInNotes() throws {
        let route = try parse("veyra://add?title=Ship&notes=line%201%0Aline%202")

        guard case .add(let draft) = route else { return XCTFail("expected an add route") }
        XCTAssertEqual(draft.notes, "line 1\nline 2")
    }

    func testOverlongFieldsAreRejected() {
        XCTAssertEqual(
            failure("veyra://add?title=\(String(repeating: "a", count: 501))"),
            .titleTooLong
        )
        XCTAssertEqual(failure("veyra://add?title=x&notes=\(String(repeating: "a", count: 4_001))"), .notesTooLong)
        XCTAssertEqual(
            failure("veyra://add?title=x&project=\(String(repeating: "a", count: 201))"),
            .listTooLong
        )
        let tags = (0..<11).map { "t\($0)" }.joined(separator: ",")
        XCTAssertEqual(failure("veyra://add?title=x&tags=\(tags)"), .tooManyTags)
    }

    // MARK: task

    func testTaskParsesAUUID() throws {
        let id = UUID()
        XCTAssertEqual(try parse("veyra://task/\(id.uuidString)"), .task(id))
    }

    func testTaskAcceptsAQueryIdentifier() throws {
        let id = UUID()
        XCTAssertEqual(try parse("veyra://task?id=\(id.uuidString)"), .task(id))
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

    func testUnknownPathUnderAddIsRejected() {
        XCTAssertEqual(failure("veyra://add/foo?title=x"), .unsupported)
        XCTAssertEqual(failure("veyra://add/foo/bar?title=x"), .unsupported)
    }

    func testAliasesCannotBeCombined() {
        XCTAssertEqual(
            failure("veyra://add?title=a&list=Work&project=Home"),
            .duplicateParameter("project")
        )
        XCTAssertEqual(
            failure("veyra://add?title=a&name=b"),
            .duplicateParameter("name")
        )
        // One alias alone is fine.
        XCTAssertNoThrow(try parse("veyra://add?title=a&list=Work"))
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
        XCTAssertEqual(try? VeyraURLScheme.parse(VeyraURLScheme.taskURL(for: id)).get(), .task(id))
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

/// §4.3C: the model-level half of URL handling — a link opens Quick Add or selects a
/// task, and a broken link produces a bilingual alert without creating anything.
@MainActor
final class URLSchemeRoutingTests: XCTestCase {
    private var model: AppModel!

    override func setUp() async throws {
        // The mailbox is a static, so a draft left by an earlier test would leak.
        QuickAddPrefill.pending = nil
        model = AppModel(inMemory: true)
        model.addTask(title: "Quarterly report")
    }

    override func tearDown() async throws {
        QuickAddPrefill.pending = nil
    }

    func testAddLinkQueuesAPrefillAndOpensQuickAdd() throws {
        model.addProject(name: "Work")
        let url = try XCTUnwrap(
            URL(string: "veyra://add?title=Write%20the%20release%20notes&project=Work&due=today&allDay=false")
        )

        XCTAssertTrue(model.handle(url: url))
        XCTAssertTrue(model.showingNewTask)
        let draft = try XCTUnwrap(QuickAddPrefill.pending)
        XCTAssertEqual(draft.title, "Write the release notes")
        XCTAssertEqual(draft.listName, "Work")
        XCTAssertNotNil(draft.dueDate)
        XCTAssertFalse(draft.isAllDay)
    }

    func testUnknownProjectFallsBackToInboxWithAWarning() throws {
        let url = try XCTUnwrap(URL(string: "veyra://add?title=Ping&project=NoSuchList"))

        XCTAssertTrue(model.handle(url: url))
        let draft = try XCTUnwrap(QuickAddPrefill.pending)
        XCTAssertNil(draft.listName, "the task lands in Inbox")
        XCTAssertEqual(draft.warnings.count, 1)
        XCTAssertFalse(draft.warnings[0].isEmpty)
    }

    func testInvalidDueIsRejectedWithoutOpeningQuickAdd() throws {
        let url = try XCTUnwrap(URL(string: "veyra://add?title=Ship&due=garbage"))

        XCTAssertFalse(model.handle(url: url))
        XCTAssertFalse(model.showingNewTask, "no half-created task")
        XCTAssertNil(QuickAddPrefill.pending)
        XCTAssertNotNil(model.errorMessage)
    }

    func testInvalidPriorityIsRejectedWithoutOpeningQuickAdd() throws {
        let url = try XCTUnwrap(URL(string: "veyra://add?title=Ship&priority=9"))

        XCTAssertFalse(model.handle(url: url))
        XCTAssertFalse(model.showingNewTask)
        XCTAssertNil(QuickAddPrefill.pending)
    }

    func testDuplicateParameterIsRejected() throws {
        let url = try XCTUnwrap(URL(string: "veyra://add?title=a&title=b"))

        XCTAssertFalse(model.handle(url: url))
        XCTAssertFalse(model.showingNewTask)
    }

    func testTaskLinkSelectsTheTask() throws {
        let task = try XCTUnwrap(model.tasks.first)

        XCTAssertTrue(model.handle(url: VeyraURLScheme.taskURL(for: task.id)))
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
        XCTAssertTrue(model.showCompleted)
        XCTAssertEqual(model.selectedTaskID, task.id)
    }

    func testMissingTaskShowsABilingualError() throws {
        let selected = try XCTUnwrap(model.selectedTaskID)

        XCTAssertFalse(model.handle(url: VeyraURLScheme.taskURL(for: UUID())))

        XCTAssertNotNil(model.errorMessage)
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
