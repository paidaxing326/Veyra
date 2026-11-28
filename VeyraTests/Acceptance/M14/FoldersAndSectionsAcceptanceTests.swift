import XCTest
@testable import Veyra

/// M1.4 acceptance — Folders (ProjectGroup) and sections / board columns.
///
/// Product contract under test:
///   * a folder is navigation only — dissolving it can never delete a list or task;
///   * collapse state survives a relaunch;
///   * a section is a list section *and* a kanban column (same entity, same order);
///   * deleting a column keeps its tasks and is undoable.
@MainActor
final class FoldersAndSectionsAcceptanceTests: XCTestCase {
    private var model: AppModel!

    override func setUp() async throws {
        model = AppModel(inMemory: true)
    }

    private func makeList(_ name: String) throws -> ProjectItem {
        model.addProject(name: name)
        return try XCTUnwrap(model.projects.first { $0.name == name })
    }

    private func addTask(_ title: String, project: ProjectItem? = nil, section: SectionItem? = nil) throws -> TaskItem {
        model.addTask(title: title, projectID: project?.id, sectionID: section?.id)
        return try XCTUnwrap(model.tasks.first { $0.title == title })
    }

    // MARK: - Folders

    func testFolderCanBeCreatedRenamedAndDissolvedWithoutTouchingTasks() throws {
        let list = try makeList("Deep work")
        let task = try addTask("Ship it", project: list)
        let group = try XCTUnwrap(model.addProjectGroup(name: "  Work  "))
        model.moveProject(list, toGroup: group)

        model.renameProjectGroup(group, to: "  Focus  ")
        XCTAssertEqual(group.name, "Focus")

        model.dissolveProjectGroup(group)

        XCTAssertTrue(model.groups.isEmpty)
        XCTAssertNil(list.groupID, "dissolving must return the list to the top level")
        XCTAssertEqual(model.ungroupedProjects.map(\.id), [list.id])
        XCTAssertEqual(task.projectID, list.id)
        XCTAssertFalse(task.isTrashed)
    }

    func testMovingAListIntoAFolderRemovesItFromTheTopLevel() throws {
        let list = try makeList("Deep work")
        let group = try XCTUnwrap(model.addProjectGroup(name: "Work"))

        model.moveProject(list, toGroup: group)

        XCTAssertEqual(list.groupID, group.id)
        XCTAssertEqual(model.projects(in: group).map(\.id), [list.id])
        XCTAssertTrue(model.ungroupedProjects.isEmpty)
    }

    func testMovingAListOutOfAFolderRestoresItToTheTopLevel() throws {
        let list = try makeList("Deep work")
        let group = try XCTUnwrap(model.addProjectGroup(name: "Work"))
        model.moveProject(list, toGroup: group)

        model.moveProject(list, toGroup: nil)

        XCTAssertNil(list.groupID)
        XCTAssertEqual(model.ungroupedProjects.map(\.id), [list.id])
        XCTAssertTrue(model.projects(in: group).isEmpty)
    }

    func testCollapseStateSurvivesARelaunch() async throws {
        let storeURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("veyra-m14-folder-\(UUID().uuidString).store")
        defer { try? FileManager.default.removeItem(at: storeURL) }

        let first = AppModel(inMemory: false, storeURL: storeURL, autoPurgeTrash: false)
        let group = try XCTUnwrap(first.addProjectGroup(name: "Work"))
        first.setGroupCollapsed(true, for: group)

        let second = AppModel(inMemory: false, storeURL: storeURL, autoPurgeTrash: false)
        let reloaded = try XCTUnwrap(second.groups.first)

        XCTAssertEqual(reloaded.id, group.id)
        XCTAssertTrue(reloaded.isCollapsed, "a collapsed folder must still be collapsed after relaunch")
    }

    func testDissolvingAFolderKeepsEveryListAndTask() throws {
        let first = try makeList("One")
        let second = try makeList("Two")
        let group = try XCTUnwrap(model.addProjectGroup(name: "Work"))
        model.moveProject(first, toGroup: group)
        model.moveProject(second, toGroup: group)
        let task = try addTask("Keep me", project: first)

        model.dissolveProjectGroup(group)

        XCTAssertEqual(Set(model.ungroupedProjects.map(\.id)), [first.id, second.id])
        XCTAssertFalse(task.isTrashed)
        XCTAssertEqual(model.tasks.count, 1)
    }

    func testArchivingAListKeepsItsFolderMembership() throws {
        let list = try makeList("Deep work")
        let group = try XCTUnwrap(model.addProjectGroup(name: "Work"))
        model.moveProject(list, toGroup: group)

        list.isArchived = true
        model.save()
        model.refresh()

        XCTAssertEqual(list.groupID, group.id)
        XCTAssertEqual(model.projects(in: group).map(\.id), [list.id])
    }

    func testFolderNamesAreTrimmedAndBlankNamesRejected() throws {
        XCTAssertNil(model.addProjectGroup(name: "   "))
        XCTAssertTrue(model.groups.isEmpty)

        let group = try XCTUnwrap(model.addProjectGroup(name: "  Work  "))
        XCTAssertEqual(group.name, "Work")
    }

    // MARK: - Sections

    func testSectionsKeepTheirCreationOrder() throws {
        let list = try makeList("Work")

        let a = try XCTUnwrap(model.addSection(name: "To Do", to: list.id))
        let b = try XCTUnwrap(model.addSection(name: "Doing", to: list.id))
        let c = try XCTUnwrap(model.addSection(name: "Done", to: list.id))

        XCTAssertEqual(model.sections(for: list.id).map(\.id), [a.id, b.id, c.id])
        XCTAssertEqual(model.sections(for: list.id).map(\.sortOrder), [0, 1, 2])
    }

    func testAddingAColumnAppendsItAfterTheExistingOnes() throws {
        let list = try makeList("Work")
        _ = try XCTUnwrap(model.addSection(name: "A", to: list.id))
        _ = try XCTUnwrap(model.addSection(name: "B", to: list.id))

        let c = try XCTUnwrap(model.addSection(name: "C", to: list.id, kind: .kanbanColumn))

        XCTAssertEqual(model.sections(for: list.id).map(\.id).last, c.id)
        XCTAssertEqual(c.sortOrder, 2)
        XCTAssertEqual(c.kind, .kanbanColumn)
    }

    func testRenamingAColumnIsImmediate() throws {
        let list = try makeList("Work")
        let section = try XCTUnwrap(model.addSection(name: "Doing", to: list.id))

        section.name = "In review"
        section.modifiedAt = .now
        model.save()
        model.refresh()

        XCTAssertEqual(model.sections(for: list.id).first?.name, "In review")
    }

    func testDeletingAColumnMovesItsTasksToNoSectionAndIsUndoable() throws {
        let list = try makeList("Work")
        let column = try XCTUnwrap(model.addSection(name: "Doing", to: list.id))
        let task = try addTask("Ship it", project: list, section: column)

        model.deleteSection(column)

        XCTAssertNil(task.sectionID, "deleting a column must never delete its tasks")
        XCTAssertFalse(task.isTrashed)
        XCTAssertTrue(model.sections(for: list.id).isEmpty)

        model.undo()

        XCTAssertEqual(model.sections(for: list.id).map(\.id), [column.id])
        XCTAssertEqual(task.sectionID, column.id)
    }

    func testReorderingColumnsRewritesSortOrder() throws {
        let list = try makeList("Work")
        let a = try XCTUnwrap(model.addSection(name: "A", to: list.id))
        let b = try XCTUnwrap(model.addSection(name: "B", to: list.id))
        let c = try XCTUnwrap(model.addSection(name: "C", to: list.id))

        BoardColumnActions.reorder(c, toIndex: 0, in: list.id, model: model)

        let ordered = model.sections(for: list.id)
        XCTAssertEqual(ordered.map(\.id), [c.id, a.id, b.id])
        XCTAssertEqual(ordered.map(\.sortOrder), [0, 1, 2])
    }

    func testMovingACardBetweenColumnsUpdatesSectionID() throws {
        let list = try makeList("Work")
        let todo = try XCTUnwrap(model.addSection(name: "To Do", to: list.id))
        let done = try XCTUnwrap(model.addSection(name: "Done", to: list.id))
        let task = try addTask("Ship it", project: list, section: todo)

        BoardColumnActions.move(task, toSection: done.id, model: model)

        XCTAssertEqual(task.sectionID, done.id)
        XCTAssertEqual(model.tasks.first?.sectionID, done.id)
    }

    func testBoardDragPayloadRoundTripsTasksAndColumns() {
        let taskID = UUID()
        let columnID = UUID()

        let taskPayload = BoardDragPayload.parse(BoardDragPayload.task(taskID))
        XCTAssertEqual(taskPayload, BoardDragPayload.Parsed(task: taskID, column: nil))

        let columnPayload = BoardDragPayload.parse(BoardDragPayload.column(columnID))
        XCTAssertEqual(columnPayload, BoardDragPayload.Parsed(task: nil, column: columnID))
    }

    func testBoardDragPayloadRejectsForeignNamespaces() {
        XCTAssertEqual(
            BoardDragPayload.parse("task"),
            BoardDragPayload.Parsed(task: nil, column: nil)
        )
        XCTAssertEqual(
            BoardDragPayload.parse("task:not-a-uuid"),
            BoardDragPayload.Parsed(task: nil, column: nil)
        )
    }

    func testColumnKindIsPreservedForKanban() throws {
        let list = try makeList("Work")
        let section = try XCTUnwrap(model.addSection(name: "Backlog", to: list.id, kind: .kanbanColumn))

        XCTAssertEqual(section.kind, .kanbanColumn)
        XCTAssertEqual(section.kindRaw, SectionKind.kanbanColumn.rawValue)
    }
}
