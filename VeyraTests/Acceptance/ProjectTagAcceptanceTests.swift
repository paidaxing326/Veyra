import XCTest
@testable import Veyra

/// Acceptance: projects and tags can be created and used to filter the task list.
@MainActor
final class ProjectTagAcceptanceTests: XCTestCase {
    func testProjectCreationAndFiltering() throws {
        let model = AppModel(inMemory: true)

        model.addProject(name: "  Work  ")
        let project = try XCTUnwrap(model.projects.first)
        XCTAssertEqual(project.name, "Work", "project name must be trimmed")
        XCTAssertFalse(project.isArchived)

        model.addTask(title: "In project", projectID: project.id)
        model.addTask(title: "In inbox")

        model.selection = .project(project.id)
        XCTAssertEqual(model.filteredTasks.map(\.title), ["In project"])

        model.selection = .inbox
        XCTAssertEqual(model.filteredTasks.map(\.title), ["In inbox"])

        model.selection = .all
        XCTAssertEqual(Set(model.filteredTasks.map(\.title)), ["In project", "In inbox"])
    }

    func testTagFilterIsCaseInsensitive() throws {
        let model = AppModel(inMemory: true)

        model.addTag(name: "URGENT")
        let tag = try XCTUnwrap(model.tags.first)
        XCTAssertEqual(tag.name, "urgent", "tag names are normalized on create")

        model.addTask(title: "Tagged", tags: ["UrGeNt"])
        model.addTask(title: "Untagged")

        model.selection = .tag(tag.id)
        XCTAssertEqual(model.filteredTasks.map(\.title), ["Tagged"])

        let snapshot = TaskSnapshot(title: "Any", tags: ["URGENT"])
        XCTAssertTrue(TaskFilterEngine.matches(snapshot, filter: .tag("urgent")))
        XCTAssertTrue(TaskFilterEngine.matches(snapshot, filter: .tag("URGENT")))
        XCTAssertTrue(TaskFilterEngine.matches(snapshot, filter: .tag("UrGeNt")))
        XCTAssertFalse(TaskFilterEngine.matches(snapshot, filter: .tag("home")))
    }

    func testDuplicateTagNamesAreRejectedCaseInsensitively() {
        let model = AppModel(inMemory: true)

        model.addTag(name: "Work")
        model.addTag(name: "work")
        model.addTag(name: "  WORK ")

        XCTAssertEqual(model.tags.count, 1)
    }

    func testDeletingProjectMovesItsTasksToTrash() throws {
        let model = AppModel(inMemory: true)
        model.addProject(name: "Work")
        let project = try XCTUnwrap(model.projects.first)
        model.addTask(title: "Kept", projectID: project.id)

        model.deleteProject(project)

        XCTAssertTrue(model.projects.isEmpty)
        XCTAssertEqual(model.trashCount, 1, "deleting a project moves its tasks to the Trash")
        XCTAssertEqual(model.trashedTasks.first?.projectID, project.id, "ownership is preserved")
        XCTAssertTrue(model.filteredTasks.isEmpty, "trashed tasks leave normal lists")
    }

    func testDeletingTagRemovesItFromTasks() throws {
        let model = AppModel(inMemory: true)
        model.addTag(name: "urgent")
        let tag = try XCTUnwrap(model.tags.first)
        model.addTask(title: "Tagged", tags: ["URGENT", "home"])

        model.deleteTag(tag)

        XCTAssertTrue(model.tags.isEmpty)
        XCTAssertEqual(model.tasks.first?.tags, ["home"], "the deleted tag must be removed from tasks")
    }
}
