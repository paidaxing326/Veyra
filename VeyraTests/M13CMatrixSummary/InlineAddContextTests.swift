import XCTest
@testable import Veyra

/// M1.3-C Task List inline "Add task" row.
///
/// The row must create into the surface the user is looking at. These tests pin the
/// context derivation (project / tag / today / tomorrow / upcoming / inbox) and the
/// surfaces where the row must not appear.
@MainActor
final class InlineAddContextTests: XCTestCase {

    private var model: AppModel!

    override func setUp() async throws {
        model = AppModel(inMemory: true)
    }

    override func tearDown() async throws {
        model = nil
    }

    func testProjectContextCreatesInTheSelectedList() throws {
        model.addProject(name: "Work")
        let project = try XCTUnwrap(model.projects.first)
        model.selection = .project(project.id)

        let context = InlineAddContext.resolve(in: model)

        XCTAssertEqual(context.projectID, project.id)
        XCTAssertEqual(context.label, "Work")
        XCTAssertEqual(context.tags, [])
        XCTAssertNil(context.dueDate)
    }

    func testTagContextAppliesTheSelectedTag() throws {
        model.addTag(name: "urgent")
        let tag = try XCTUnwrap(model.tags.first)
        model.selection = .tag(tag.id)

        let context = InlineAddContext.resolve(in: model)

        XCTAssertEqual(context.tags, ["urgent"])
        XCTAssertEqual(context.label, "#urgent")
        XCTAssertNil(context.projectID)
        XCTAssertNil(context.dueDate)
    }

    func testTodayContextIsDueToday() throws {
        model.selection = .today

        let context = InlineAddContext.resolve(in: model)
        let due = try XCTUnwrap(context.dueDate)

        XCTAssertTrue(Calendar.current.isDate(due, inSameDayAs: .now))
        XCTAssertFalse(context.isAllDay)
        XCTAssertNil(context.projectID)
    }

    func testTomorrowAndUpcomingContextsAreDueTomorrow() throws {
        let tomorrow = try XCTUnwrap(Calendar.current.date(byAdding: .day, value: 1, to: .now))

        model.selection = .tomorrow
        let tomorrowContext = InlineAddContext.resolve(in: model)
        let tomorrowDue = try XCTUnwrap(tomorrowContext.dueDate)
        XCTAssertTrue(Calendar.current.isDate(tomorrowDue, inSameDayAs: tomorrow))

        model.selection = .upcoming
        let upcomingContext = InlineAddContext.resolve(in: model)
        let upcomingDue = try XCTUnwrap(upcomingContext.dueDate)
        XCTAssertTrue(Calendar.current.isDate(upcomingDue, inSameDayAs: tomorrow))
    }

    func testInboxAndFilterContextsCreateInInbox() {
        model.selection = .inbox
        var context = InlineAddContext.resolve(in: model)
        XCTAssertNil(context.projectID)
        XCTAssertNil(context.dueDate)
        XCTAssertFalse(context.label.isEmpty)

        model.selection = .filter(UUID())
        context = InlineAddContext.resolve(in: model)
        XCTAssertNil(context.projectID)
        XCTAssertNil(context.dueDate)
        XCTAssertFalse(context.label.isEmpty)
    }

    func testInlineRowIsAvailableOnListSurfacesButNotArchives() {
        XCTAssertTrue(InlineAddContext.isAvailable(for: .inbox))
        XCTAssertTrue(InlineAddContext.isAvailable(for: .today))
        XCTAssertTrue(InlineAddContext.isAvailable(for: .project(UUID())))
        XCTAssertTrue(InlineAddContext.isAvailable(for: .tag(UUID())))
        XCTAssertTrue(InlineAddContext.isAvailable(for: .filter(UUID())))

        XCTAssertFalse(InlineAddContext.isAvailable(for: .completed))
        XCTAssertFalse(InlineAddContext.isAvailable(for: .wontDo))
        XCTAssertFalse(InlineAddContext.isAvailable(for: .archivedProjects))
        XCTAssertFalse(InlineAddContext.isAvailable(for: .summary))
        XCTAssertFalse(InlineAddContext.isAvailable(for: .matrix))
    }

    func testCreatedTaskCarriesTheResolvedContext() throws {
        model.addProject(name: "Work")
        model.addTag(name: "urgent")
        let project = try XCTUnwrap(model.projects.first)
        let tag = try XCTUnwrap(model.tags.first)
        model.selection = .project(project.id)

        let context = InlineAddContext.resolve(in: model)
        model.addTask(
            title: "Inline task",
            dueDate: context.dueDate,
            projectID: context.projectID,
            tags: context.tags
        )

        let task = try XCTUnwrap(model.tasks.first { $0.title == "Inline task" })
        XCTAssertEqual(task.projectID, project.id)

        model.selection = .tag(tag.id)
        let tagContext = InlineAddContext.resolve(in: model)
        model.addTask(title: "Tagged inline", tags: tagContext.tags)
        let tagged = try XCTUnwrap(model.tasks.first { $0.title == "Tagged inline" })
        XCTAssertEqual(tagged.tags, ["urgent"])
    }
}
