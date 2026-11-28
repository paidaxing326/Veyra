import XCTest
@testable import Veyra

/// M1.4-K — Navigation entries for the Notes and Templates modules.
///
/// The modules themselves are delivered by Workstream I; these tests pin the shell
/// contract: the selection exists, is hashable, degrades to "All Tasks" in the task
/// filter, and never crashes the task pipeline.
@MainActor
final class NavigationTests: XCTestCase {

    private func makeModel() -> AppModel { AppModel(inMemory: true) }

    // MARK: - Selection identity

    func testNotesAndTemplatesAreDistinctSelections() {
        XCTAssertNotEqual(SidebarSelection.notes, SidebarSelection.templates)
        XCTAssertEqual(SidebarSelection.notes, SidebarSelection.notes)
        XCTAssertEqual(SidebarSelection.templates, SidebarSelection.templates)
    }

    func testNotesAndTemplatesAreHashable() {
        let set: Set<SidebarSelection> = [.notes, .templates, .notes, .all]
        XCTAssertEqual(set.count, 3)
        XCTAssertTrue(set.contains(.notes))
        XCTAssertTrue(set.contains(.templates))
    }

    func testNotesAndTemplatesAreNotTaskSurfaces() {
        // They must not be mistaken for a list/tag/filter, which carry a UUID.
        if case .project = SidebarSelection.notes { XCTFail("notes is not a list") }
        if case .tag = SidebarSelection.templates { XCTFail("templates is not a tag") }
        if case .filter = SidebarSelection.notes { XCTFail("notes is not a filter") }
    }

    // MARK: - Filter fallback

    func testSelectingNotesFallsBackToTheAllTasksFilter() {
        let model = makeModel()
        model.selection = .notes
        XCTAssertEqual(model.currentFilter, .all)
    }

    func testSelectingTemplatesFallsBackToTheAllTasksFilter() {
        let model = makeModel()
        model.selection = .templates
        XCTAssertEqual(model.currentFilter, .all)
    }

    func testSelectingAModuleKeepsTheTaskPipelineAlive() throws {
        let model = makeModel()
        model.addProject(name: "Work")
        let project = try XCTUnwrap(model.projects.first)
        model.addTask(title: "Ship it", projectID: project.id)
        // Compare against the All Tasks surface, not the default Inbox selection.
        model.selection = .all
        let allTasks = model.filteredTasks

        model.selection = .notes
        XCTAssertEqual(model.filteredTasks.map(\.id), allTasks.map(\.id))

        model.selection = .templates
        XCTAssertEqual(model.filteredTasks.map(\.id), allTasks.map(\.id))
    }

    func testSelectingAModulePrunesAStaleTaskSelection() throws {
        let model = makeModel()
        model.addProject(name: "Work")
        let project = try XCTUnwrap(model.projects.first)
        model.addTask(title: "Ship it", projectID: project.id)
        let task = try XCTUnwrap(model.tasks.first)

        model.selectedTaskID = task.id
        model.selection = .notes
        model.pruneSelection()

        // `.all` still contains the task, so the selection survives — the shell is
        // what hides the inspector on a module surface.
        XCTAssertEqual(model.selectedTaskID, task.id)
    }

    // MARK: - Counts stay intact

    func testModuleSelectionsDoNotDisturbSidebarCounts() throws {
        let model = makeModel()
        model.addProject(name: "Work")
        let project = try XCTUnwrap(model.projects.first)
        model.addTask(title: "Ship it", projectID: project.id)
        let before = (all: model.allCount, inbox: model.inboxCount, project: model.projectCount(project.id))

        model.selection = .notes
        model.selection = .templates
        model.selection = .all

        XCTAssertEqual(model.allCount, before.all)
        XCTAssertEqual(model.inboxCount, before.inbox)
        XCTAssertEqual(model.projectCount(project.id), before.project)
    }

    // MARK: - Switching away from a module restores task navigation

    func testLeavingAModuleReturnsToAListSelection() {
        let model = makeModel()
        model.selection = .notes

        model.selection = .inbox
        XCTAssertEqual(model.currentFilter, .inbox)

        model.selection = .templates
        model.selection = .today
        XCTAssertEqual(model.currentFilter, .today)
    }
}
