import XCTest
@testable import Veyra

/// M1.4-K — Sections / board columns.
///
/// A `SectionItem` is both a list section and a kanban column, so the ordering rules
/// have to hold for the board even though the list view does not render headers yet.
@MainActor
final class SectionAndBoardTests: XCTestCase {

    private func makeModel() -> AppModel { AppModel(inMemory: true) }

    private func makeProject(_ model: AppModel) throws -> ProjectItem {
        model.addProject(name: "Work")
        return try XCTUnwrap(model.projects.first)
    }

    @discardableResult
    private func addColumn(
        _ model: AppModel, to projectID: UUID, _ name: String
    ) throws -> SectionItem {
        try XCTUnwrap(model.addSection(name: name, to: projectID, kind: .kanbanColumn))
    }

    // MARK: - CRUD

    func testAddingAColumnAppendsItInOrder() throws {
        let model = makeModel()
        let project = try makeProject(model)

        try addColumn(model, to: project.id, "To Do")
        try addColumn(model, to: project.id, "Doing")
        try addColumn(model, to: project.id, "Done")

        XCTAssertEqual(model.sections(for: project.id).map(\.name), ["To Do", "Doing", "Done"])
        XCTAssertEqual(model.sections(for: project.id).map(\.sortOrder), [0, 1, 2])
    }

    func testAddingAColumnWithABlankNameIsRejected() throws {
        let model = makeModel()
        let project = try makeProject(model)

        XCTAssertNil(model.addSection(name: "  ", to: project.id, kind: .kanbanColumn))
        XCTAssertTrue(model.sections(for: project.id).isEmpty)
    }

    func testColumnsBelongToExactlyOneList() throws {
        let model = makeModel()
        let work = try makeProject(model)
        model.addProject(name: "Home")
        let home = try XCTUnwrap(model.projects.first { $0.id != work.id })

        try addColumn(model, to: work.id, "To Do")

        XCTAssertEqual(model.sections(for: work.id).count, 1)
        XCTAssertTrue(model.sections(for: home.id).isEmpty)
    }

    // MARK: - Reordering

    func testReorderingAColumnToTheFrontMovesItBeforeEverything() throws {
        let model = makeModel()
        let project = try makeProject(model)
        let toDo = try addColumn(model, to: project.id, "To Do")
        let doing = try addColumn(model, to: project.id, "Doing")
        let done = try addColumn(model, to: project.id, "Done")

        BoardColumnActions.reorder(done, toIndex: 0, in: project.id, model: model)

        XCTAssertEqual(
            model.sections(for: project.id).map(\.id),
            [done.id, toDo.id, doing.id]
        )
        XCTAssertEqual(model.sections(for: project.id).map(\.sortOrder), [0, 1, 2])
    }

    func testReorderingForwardMovesTheDraggedColumnAfterTheTarget() throws {
        let model = makeModel()
        let project = try makeProject(model)
        let toDo = try addColumn(model, to: project.id, "To Do")
        let doing = try addColumn(model, to: project.id, "Doing")
        let done = try addColumn(model, to: project.id, "Done")

        BoardColumnActions.reorder(toDo, toIndex: 2, in: project.id, model: model)

        XCTAssertEqual(
            model.sections(for: project.id).map(\.id),
            [doing.id, done.id, toDo.id]
        )
    }

    func testReorderingBackwardMovesTheDraggedColumnBeforeTheTarget() throws {
        let model = makeModel()
        let project = try makeProject(model)
        _ = try addColumn(model, to: project.id, "To Do")
        let doing = try addColumn(model, to: project.id, "Doing")
        _ = try addColumn(model, to: project.id, "Done")

        BoardColumnActions.reorder(doing, toIndex: 2, in: project.id, model: model)

        let order = model.sections(for: project.id).map(\.name)
        XCTAssertEqual(order, ["To Do", "Done", "Doing"])
    }

    func testReorderingToTheSameIndexIsANoOp() throws {
        let model = makeModel()
        let project = try makeProject(model)
        let toDo = try addColumn(model, to: project.id, "To Do")
        let doing = try addColumn(model, to: project.id, "Doing")
        let before = model.sections(for: project.id).map(\.sortOrder)

        BoardColumnActions.reorder(doing, toIndex: 1, in: project.id, model: model)

        XCTAssertEqual(model.sections(for: project.id).map(\.sortOrder), before)
        XCTAssertEqual(model.sections(for: project.id).map(\.id), [toDo.id, doing.id])
    }

    func testReorderingClampsAnOutOfRangeIndex() throws {
        let model = makeModel()
        let project = try makeProject(model)
        let toDo = try addColumn(model, to: project.id, "To Do")
        _ = try addColumn(model, to: project.id, "Doing")

        BoardColumnActions.reorder(toDo, toIndex: 99, in: project.id, model: model)
        XCTAssertEqual(model.sections(for: project.id).map(\.name), ["Doing", "To Do"])

        BoardColumnActions.reorder(toDo, toIndex: -5, in: project.id, model: model)
        XCTAssertEqual(model.sections(for: project.id).map(\.name), ["To Do", "Doing"])
    }

    func testReorderingAnUnknownColumnChangesNothing() throws {
        let model = makeModel()
        let project = try makeProject(model)
        try addColumn(model, to: project.id, "To Do")
        try addColumn(model, to: project.id, "Doing")

        let stranger = SectionItem(name: "Ghost", projectID: UUID(), kind: .kanbanColumn)
        BoardColumnActions.reorder(stranger, toIndex: 0, in: project.id, model: model)

        XCTAssertEqual(model.sections(for: project.id).map(\.name), ["To Do", "Doing"])
    }

    func testSortOrdersStayUniqueAfterSeveralReorders() throws {
        let model = makeModel()
        let project = try makeProject(model)
        let a = try addColumn(model, to: project.id, "A")
        let b = try addColumn(model, to: project.id, "B")
        let c = try addColumn(model, to: project.id, "C")
        let d = try addColumn(model, to: project.id, "D")

        BoardColumnActions.reorder(d, toIndex: 0, in: project.id, model: model)
        BoardColumnActions.reorder(a, toIndex: 3, in: project.id, model: model)
        BoardColumnActions.reorder(b, toIndex: 1, in: project.id, model: model)

        let surviving = Set(model.sections(for: project.id).map(\.id))
        XCTAssertEqual(model.sections(for: project.id).map(\.sortOrder), Array(0..<4))
        XCTAssertEqual(surviving.count, 4)
        for column in [a, b, c, d] {
            XCTAssertTrue(surviving.contains(column.id), "reordering must not drop a column")
        }
    }

    // MARK: - Moving cards

    func testMovingACardBetweenColumnsUpdatesItsSection() throws {
        let model = makeModel()
        let project = try makeProject(model)
        let toDo = try addColumn(model, to: project.id, "To Do")
        let doing = try addColumn(model, to: project.id, "Doing")
        model.addTask(title: "Ship it", projectID: project.id, sectionID: toDo.id)
        let task = try XCTUnwrap(model.tasks.first)

        BoardColumnActions.move(task, toSection: doing.id, model: model)
        XCTAssertEqual(task.sectionID, doing.id)

        BoardColumnActions.move(task, toSection: nil, model: model)
        XCTAssertNil(task.sectionID, "nil means the board's 'No Section' bucket")
    }

    // MARK: - Deleting a column

    func testDeletingAColumnDetachesItsTasksInsteadOfDeletingThem() throws {
        let model = makeModel()
        let project = try makeProject(model)
        let column = try addColumn(model, to: project.id, "To Do")
        model.addTask(title: "Ship it", projectID: project.id, sectionID: column.id)
        let task = try XCTUnwrap(model.tasks.first)

        model.deleteSection(column)

        XCTAssertTrue(model.sections(for: project.id).isEmpty)
        XCTAssertNil(task.sectionID)
        XCTAssertEqual(model.tasks.count, 1)
    }

    // MARK: - Drag payload

    func testDragPayloadRoundTripsTasksAndColumns() {
        let taskID = UUID()
        let columnID = UUID()

        let taskPayload = BoardDragPayload.parse(BoardDragPayload.task(taskID))
        XCTAssertEqual(taskPayload.task, taskID)
        XCTAssertNil(taskPayload.column)

        let columnPayload = BoardDragPayload.parse(BoardDragPayload.column(columnID))
        XCTAssertEqual(columnPayload.column, columnID)
        XCTAssertNil(columnPayload.task)
    }

    func testDragPayloadRejectsUnknownOrMalformedValues() {
        let unknown = BoardDragPayload.parse("task:not-a-uuid")
        XCTAssertNil(unknown.task)
        XCTAssertNil(unknown.column)

        let foreign = BoardDragPayload.parse(UUID().uuidString)
        XCTAssertNil(foreign.task)
        XCTAssertNil(foreign.column)
    }

    func testTaskAndColumnPayloadsNeverCollide() {
        let id = UUID()
        XCTAssertNotEqual(BoardDragPayload.task(id), BoardDragPayload.column(id))
    }
}
