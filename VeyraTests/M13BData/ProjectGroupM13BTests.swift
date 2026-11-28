import XCTest
@testable import Veyra

/// M1.3-B D2.4: list → folder assignment (`ProjectItem.groupID`).
@MainActor
final class ProjectGroupM13BTests: XCTestCase {
    func testNewProjectsStartUngrouped() {
        let model = AppModel(inMemory: true)
        model.addProject(name: "Inbox zero")

        XCTAssertNil(model.projects[0].groupID)
        XCTAssertEqual(model.ungroupedProjects.map(\.name), ["Inbox zero"])
    }

    func testMoveProjectAssignsTheGroup() throws {
        let model = AppModel(inMemory: true)
        model.addProject(name: "Work")
        let project = model.projects[0]
        let group = try XCTUnwrap(model.addProjectGroup(name: "Clients"))

        model.moveProject(project, toGroup: group)

        XCTAssertEqual(project.groupID, group.id)
        XCTAssertEqual(model.projects(in: group).map(\.id), [project.id])
        XCTAssertEqual(model.projects(inGroup: group.id).map(\.id), [project.id])
        XCTAssertTrue(model.ungroupedProjects.isEmpty)
    }

    func testMoveProjectToNilRemovesTheGroup() throws {
        let model = AppModel(inMemory: true)
        model.addProject(name: "Work")
        let project = model.projects[0]
        let group = try XCTUnwrap(model.addProjectGroup(name: "Clients"))
        model.moveProject(project, toGroup: group)

        model.moveProject(project, toGroup: nil)

        XCTAssertNil(project.groupID)
        XCTAssertEqual(model.ungroupedProjects.map(\.id), [project.id])
        XCTAssertTrue(model.projects(in: group).isEmpty)
    }

    func testMovingToTheSameGroupIsANoOp() throws {
        let model = AppModel(inMemory: true)
        model.addProject(name: "Work")
        let project = model.projects[0]
        let group = try XCTUnwrap(model.addProjectGroup(name: "Clients"))
        model.moveProject(project, toGroup: group)
        let undoCount = model.undoStack.undoCount

        model.moveProject(project, toGroup: group)

        XCTAssertEqual(project.groupID, group.id)
        XCTAssertEqual(model.undoStack.undoCount, undoCount, "a no-op must not pollute the undo stack")
    }

    func testMoveProjectIsUndoable() throws {
        let model = AppModel(inMemory: true)
        model.addProject(name: "Work")
        let project = model.projects[0]
        let group = try XCTUnwrap(model.addProjectGroup(name: "Clients"))
        model.moveProject(project, toGroup: group)

        XCTAssertTrue(model.canUndo)
        model.undo()

        XCTAssertNil(project.groupID)
        XCTAssertTrue(model.projects(in: group).isEmpty)
    }

    func testRedoReappliesTheGroup() throws {
        let model = AppModel(inMemory: true)
        model.addProject(name: "Work")
        let project = model.projects[0]
        let group = try XCTUnwrap(model.addProjectGroup(name: "Clients"))
        model.moveProject(project, toGroup: group)
        model.undo()

        model.redo()

        XCTAssertEqual(project.groupID, group.id)
    }

    func testGroupsAreSortedBySortOrderThenName() {
        let model = AppModel(inMemory: true)
        model.addProjectGroup(name: "Beta")
        model.addProjectGroup(name: "Alpha")

        XCTAssertEqual(model.groups.map(\.name), ["Beta", "Alpha"], "creation order is the sort order")
    }

    func testGroupIDSurvivesADeleteUndoCycle() throws {
        let model = AppModel(inMemory: true)
        model.addProject(name: "Work")
        let project = model.projects[0]
        let group = try XCTUnwrap(model.addProjectGroup(name: "Clients"))
        model.moveProject(project, toGroup: group)

        model.deleteProject(project)
        model.undo()

        let restored = try XCTUnwrap(model.projects.first { $0.id == project.id })
        XCTAssertEqual(restored.groupID, group.id, "the snapshot must carry the folder assignment")
    }

    func testSnapshotRoundTripCarriesTheGroupID() {
        let groupID = UUID()
        let snapshot = ProjectSnapshot(
            id: UUID(),
            name: "Work",
            colorHex: "#0A84FF",
            sortOrder: 0,
            createdAt: .now,
            isArchived: false,
            groupID: groupID
        )

        XCTAssertEqual(ProjectItem(snapshot: snapshot).groupID, groupID)
    }
}
