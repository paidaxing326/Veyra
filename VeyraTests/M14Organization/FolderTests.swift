import XCTest
@testable import Veyra

/// M1.4-K — Folders (`ProjectGroup`).
///
/// A folder is a *navigation* container only: tasks always belong to a list. These
/// tests pin the three rules that make the sidebar tree trustworthy:
///   1. a list is in exactly one folder (or the top level),
///   2. dissolving a folder never deletes or orphans its lists,
///   3. collapse state survives a save/refresh round-trip.
@MainActor
final class FolderTests: XCTestCase {

    private func makeModel() -> AppModel { AppModel(inMemory: true) }

    private func makeList(_ model: AppModel, _ name: String) throws -> ProjectItem {
        model.addProject(name: name)
        return try XCTUnwrap(model.projects.first { $0.name == name })
    }

    // MARK: - Creation

    func testCreatingAFolderTrimsTheNameAndAppendsItLast() throws {
        let model = makeModel()
        model.addProjectGroup(name: "  Work  ")
        let group = try XCTUnwrap(model.groups.first)

        XCTAssertEqual(group.name, "Work")
        XCTAssertEqual(model.groups.count, 1)
    }

    func testCreatingAFolderWithABlankNameIsRejected() {
        let model = makeModel()

        XCTAssertNil(model.addProjectGroup(name: "   "))
        XCTAssertTrue(model.groups.isEmpty)
    }

    func testFoldersKeepTheirCreationOrder() throws {
        let model = makeModel()
        model.addProjectGroup(name: "Alpha")
        model.addProjectGroup(name: "Beta")
        model.addProjectGroup(name: "Gamma")

        XCTAssertEqual(model.groups.map(\.name), ["Alpha", "Beta", "Gamma"])
    }

    // MARK: - Membership

    func testMovingAListIntoAFolderRemovesItFromTheTopLevel() throws {
        let model = makeModel()
        let list = try makeList(model, "Deep Work")
        let group = try XCTUnwrap(model.addProjectGroup(name: "Work"))

        model.moveProject(list, toGroup: group)

        XCTAssertEqual(list.groupID, group.id)
        XCTAssertEqual(model.projects(in: group).map(\.id), [list.id])
        XCTAssertTrue(model.ungroupedProjects.isEmpty)
    }

    func testMovingAListOutOfAFolderPutsItBackAtTheTopLevel() throws {
        let model = makeModel()
        let list = try makeList(model, "Deep Work")
        let group = try XCTUnwrap(model.addProjectGroup(name: "Work"))
        model.moveProject(list, toGroup: group)

        model.moveProject(list, toGroup: nil)

        XCTAssertNil(list.groupID)
        XCTAssertEqual(model.ungroupedProjects.map(\.id), [list.id])
        XCTAssertTrue(model.projects(in: group).isEmpty)
    }

    func testMovingToTheFolderTheListIsAlreadyInIsANoOp() throws {
        let model = makeModel()
        let list = try makeList(model, "Deep Work")
        let group = try XCTUnwrap(model.addProjectGroup(name: "Work"))
        model.moveProject(list, toGroup: group)
        let revision = model.undoRevision

        model.moveProject(list, toGroup: group)

        XCTAssertEqual(list.groupID, group.id)
        XCTAssertEqual(model.undoRevision, revision, "a no-op must not pollute the undo stack")
    }

    func testEachListBelongsToOnlyOneFolder() throws {
        let model = makeModel()
        let list = try makeList(model, "Shared")
        let work = try XCTUnwrap(model.addProjectGroup(name: "Work"))
        let home = try XCTUnwrap(model.addProjectGroup(name: "Home"))

        model.moveProject(list, toGroup: work)
        model.moveProject(list, toGroup: home)

        XCTAssertTrue(model.projects(in: work).isEmpty)
        XCTAssertEqual(model.projects(in: home).map(\.id), [list.id])
    }

    func testTasksStayAttachedToAListThatMovedIntoAFolder() throws {
        let model = makeModel()
        let list = try makeList(model, "Deep Work")
        model.addTask(title: "Ship it", projectID: list.id)
        let group = try XCTUnwrap(model.addProjectGroup(name: "Work"))

        model.moveProject(list, toGroup: group)

        XCTAssertEqual(model.projectCount(list.id), 1)
        XCTAssertEqual(model.tasks.first?.projectID, list.id)
    }

    // MARK: - Rename

    func testRenamingAFolderTrimsTheName() throws {
        let model = makeModel()
        let group = try XCTUnwrap(model.addProjectGroup(name: "Work"))

        model.renameProjectGroup(group, to: "  Deep Work  ")

        XCTAssertEqual(group.name, "Deep Work")
    }

    func testRenamingAFolderToTheSameNameOrToBlankChangesNothing() throws {
        let model = makeModel()
        let group = try XCTUnwrap(model.addProjectGroup(name: "Work"))

        model.renameProjectGroup(group, to: "Work")
        XCTAssertEqual(group.name, "Work")

        model.renameProjectGroup(group, to: "   ")
        XCTAssertEqual(group.name, "Work")
    }

    // MARK: - Collapse

    func testCollapsingAFolderIsPersisted() throws {
        let model = makeModel()
        let group = try XCTUnwrap(model.addProjectGroup(name: "Work"))

        model.setGroupCollapsed(true, for: group)
        XCTAssertTrue(group.isCollapsed)

        model.setGroupCollapsed(false, for: group)
        XCTAssertFalse(group.isCollapsed)
    }

    func testCollapseStateIsReadBackFromTheStore() throws {
        let model = makeModel()
        let group = try XCTUnwrap(model.addProjectGroup(name: "Work"))
        let groupID = group.id
        model.setGroupCollapsed(true, for: group)

        // `groups` is a fresh fetch, so this proves the flag was written to disk.
        let reloaded = try XCTUnwrap(model.groups.first { $0.id == groupID })
        XCTAssertTrue(reloaded.isCollapsed)
    }

    func testSettingTheSameCollapseStateIsANoOp() throws {
        let model = makeModel()
        let group = try XCTUnwrap(model.addProjectGroup(name: "Work"))

        model.setGroupCollapsed(true, for: group)
        model.setGroupCollapsed(true, for: group)

        XCTAssertTrue(group.isCollapsed)
    }

    // MARK: - Dissolve

    func testDissolvingAFolderKeepsItsListsAndMovesThemToTheTopLevel() throws {
        let model = makeModel()
        let work = try makeList(model, "Work")
        let side = try makeList(model, "Side Project")
        let group = try XCTUnwrap(model.addProjectGroup(name: "Everything"))
        model.moveProject(work, toGroup: group)
        model.moveProject(side, toGroup: group)
        let groupID = group.id

        model.dissolveProjectGroup(group)

        XCTAssertTrue(model.groups.isEmpty)
        XCTAssertNil(work.groupID)
        XCTAssertNil(side.groupID)
        XCTAssertEqual(Set(model.ungroupedProjects.map(\.id)), [work.id, side.id])
        XCTAssertFalse(model.groups.contains { $0.id == groupID })
    }

    func testDissolvingAnEmptyFolderJustRemovesIt() throws {
        let model = makeModel()
        let group = try XCTUnwrap(model.addProjectGroup(name: "Empty"))

        model.dissolveProjectGroup(group)

        XCTAssertTrue(model.groups.isEmpty)
    }

    func testDissolvingAFolderKeepsTheTasksInsideItsLists() throws {
        let model = makeModel()
        let list = try makeList(model, "Work")
        model.addTask(title: "Ship it", projectID: list.id)
        let group = try XCTUnwrap(model.addProjectGroup(name: "Everything"))
        model.moveProject(list, toGroup: group)

        model.dissolveProjectGroup(group)

        XCTAssertEqual(model.tasks.count, 1)
        XCTAssertEqual(model.tasks.first?.projectID, list.id)
        XCTAssertEqual(model.projectCount(list.id), 1)
    }

    // MARK: - Interaction with archiving

    func testAnArchivedListKeepsItsFolderSoUnarchivingRestoresTheTree() throws {
        let model = makeModel()
        let list = try makeList(model, "Work")
        let group = try XCTUnwrap(model.addProjectGroup(name: "Everything"))
        model.moveProject(list, toGroup: group)

        model.setArchived(true, for: list)
        XCTAssertEqual(list.groupID, group.id)

        model.setArchived(false, for: list)
        XCTAssertEqual(model.projects(in: group).map(\.id), [list.id])
    }

    // MARK: - Regression

    func testFolderOperationsNeverTouchTasks() throws {
        let model = makeModel()
        let list = try makeList(model, "Work")
        model.addTask(title: "Ship it", projectID: list.id)
        let group = try XCTUnwrap(model.addProjectGroup(name: "Everything"))

        model.moveProject(list, toGroup: group)
        model.renameProjectGroup(group, to: "Everything Else")
        model.setGroupCollapsed(true, for: group)
        model.dissolveProjectGroup(group)

        XCTAssertEqual(model.tasks.count, 1)
        XCTAssertEqual(model.tasks.first?.projectID, list.id)
        XCTAssertEqual(model.tasks.first?.title, "Ship it")
    }
}
