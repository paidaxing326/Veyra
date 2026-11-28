import XCTest
@testable import Veyra

/// M1.3-B UI/UX gate §2.1 / §2.7: the sidebar's new entries must be backed by real
/// state, not just extra rows. These pin the archive toggle and the "Completed must
/// not double count Won't Do" rule.
@MainActor
final class SidebarArchivingTests: XCTestCase {

    private func makeModel() -> AppModel { AppModel(inMemory: true) }

    private func tomorrow() -> Date {
        Calendar.current.date(byAdding: .day, value: 1, to: .now)!
    }

    // MARK: - Archiving

    func testArchivingMovesAListOutOfTheActiveSection() throws {
        let model = makeModel()
        model.addProject(name: "Work")
        let project = try XCTUnwrap(model.projects.first)

        XCTAssertTrue(model.activeProjects.contains { $0.id == project.id })
        XCTAssertTrue(model.archivedProjects.isEmpty)

        model.setArchived(true, for: project)

        XCTAssertFalse(model.activeProjects.contains { $0.id == project.id })
        XCTAssertTrue(model.archivedProjects.contains { $0.id == project.id })
    }

    func testArchivingTheSelectedListFallsBackToAllTasks() throws {
        let model = makeModel()
        model.addProject(name: "Work")
        let project = try XCTUnwrap(model.projects.first)
        model.selection = .project(project.id)

        model.setArchived(true, for: project)

        XCTAssertEqual(model.selection, .all)
    }

    func testArchivingAnotherListKeepsTheSelection() throws {
        let model = makeModel()
        model.addProject(name: "Work")
        model.addProject(name: "Home")
        let work = try XCTUnwrap(model.projects.first { $0.name == "Work" })
        let home = try XCTUnwrap(model.projects.first { $0.name == "Home" })
        model.selection = .project(work.id)

        model.setArchived(true, for: home)

        XCTAssertEqual(model.selection, .project(work.id))
    }

    func testUnarchivingRestoresTheList() throws {
        let model = makeModel()
        model.addProject(name: "Work")
        let project = try XCTUnwrap(model.projects.first)
        model.setArchived(true, for: project)

        model.setArchived(false, for: project)

        XCTAssertTrue(model.activeProjects.contains { $0.id == project.id })
        XCTAssertTrue(model.archivedProjects.isEmpty)
    }

    func testArchivingIsIdempotent() throws {
        let model = makeModel()
        model.addProject(name: "Work")
        let project = try XCTUnwrap(model.projects.first)

        model.setArchived(true, for: project)
        model.setArchived(true, for: project)

        XCTAssertEqual(model.archivedProjects.count, 1)
    }

    // MARK: - Counts

    func testCompletedCountExcludesWonDo() throws {
        let model = makeModel()
        model.addTask(title: "Done")
        model.toggleCompletion(try XCTUnwrap(model.tasks.first))
        model.addTask(title: "Abandoned")
        model.setWontDo(true, for: try XCTUnwrap(model.tasks.first { $0.title == "Abandoned" }))

        XCTAssertEqual(model.completedOnlyCount, 1)
        XCTAssertEqual(model.wontDoCount, 1)
    }

    func testWonDoCountIgnoresCompletedTasks() throws {
        let model = makeModel()
        model.addTask(title: "Done")
        model.toggleCompletion(try XCTUnwrap(model.tasks.first))

        XCTAssertEqual(model.wontDoCount, 0)
    }

    func testTomorrowCountExcludesTerminalStates() throws {
        let model = makeModel()
        model.addTask(title: "Tomorrow", dueDate: tomorrow())
        model.addTask(title: "Tomorrow done", dueDate: tomorrow())
        model.addTask(title: "Tomorrow abandoned", dueDate: tomorrow())

        model.toggleCompletion(try XCTUnwrap(model.tasks.first { $0.title == "Tomorrow done" }))
        model.setWontDo(
            true,
            for: try XCTUnwrap(model.tasks.first { $0.title == "Tomorrow abandoned" })
        )

        XCTAssertEqual(model.tomorrowCount, 1)
    }

    func testTomorrowSelectionShowsOnlyTomorrowsTasks() throws {
        let model = makeModel()
        model.addTask(title: "Tomorrow", dueDate: tomorrow())
        model.addTask(title: "Later", dueDate: .now.addingTimeInterval(3 * 86_400))

        model.selection = .tomorrow

        XCTAssertEqual(model.filteredTasks.map(\.title), ["Tomorrow"])
    }
}
