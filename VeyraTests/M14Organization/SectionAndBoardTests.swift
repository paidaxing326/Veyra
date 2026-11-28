import XCTest
@testable import Veyra

/// M1.4-K — Sections / board columns.
///
/// A `SectionItem` is both a list section and a kanban column, so the ordering rules
/// have to hold for the board and for the grouped list view alike.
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

    // MARK: - List view grouping (M1.4 fix round)

    private func groupedProject() throws -> (AppModel, ProjectItem, SectionItem, SectionItem) {
        let model = makeModel()
        let project = try makeProject(model)
        let todo = try XCTUnwrap(model.addSection(name: "To Do", to: project.id, kind: .listSection))
        let doing = try XCTUnwrap(model.addSection(name: "Doing", to: project.id, kind: .listSection))
        // `filteredTasks` is scoped by the sidebar selection, exactly like the view.
        model.selection = .project(project.id)
        return (model, project, todo, doing)
    }

    func testListGroupsFollowSectionOrderAndAppendUngrouped() throws {
        let (model, project, todo, doing) = try groupedProject()
        model.addTask(title: "First", projectID: project.id, sectionID: doing.id)
        model.addTask(title: "Second", projectID: project.id, sectionID: todo.id)
        model.addTask(title: "Loose", projectID: project.id)

        let groups = TaskListSectioning.groups(
            for: model.filteredTasks,
            sections: model.sections(for: project.id)
        )

        let ungrouped = String(localized: "board.noSection")
        XCTAssertEqual(groups.map(\.title), ["To Do", "Doing", ungrouped])
        XCTAssertEqual(groups.map(\.sectionID), [todo.id, doing.id, nil])
        XCTAssertEqual(groups.map(\.count), [1, 1, 1])
        XCTAssertEqual(try XCTUnwrap(groups.first).tasks.map(\.title), ["Second"])
        XCTAssertEqual(try XCTUnwrap(groups.dropFirst().first).tasks.map(\.title), ["First"])
        XCTAssertEqual(try XCTUnwrap(groups.last).tasks.map(\.title), ["Loose"])
    }

    func testListGroupsKeepTheDisplayOrderInsideASection() throws {
        let (model, project, todo, _) = try groupedProject()
        model.addTask(title: "A", projectID: project.id, sectionID: todo.id)
        model.addTask(title: "B", projectID: project.id, sectionID: todo.id)
        model.addTask(title: "C", projectID: project.id, sectionID: todo.id)

        let ordered = model.filteredTasks
        let groups = TaskListSectioning.groups(
            for: ordered,
            sections: model.sections(for: project.id)
        )

        XCTAssertEqual(groups.first?.tasks.map(\.id), ordered.map(\.id))
    }

    func testAnEmptySectionStillProducesItsHeader() throws {
        let (model, project, _, _) = try groupedProject()
        model.addTask(title: "Only ungrouped", projectID: project.id)

        let groups = TaskListSectioning.groups(
            for: model.filteredTasks,
            sections: model.sections(for: project.id)
        )

        let ungrouped = String(localized: "board.noSection")
        XCTAssertEqual(groups.map(\.title), ["To Do", "Doing", ungrouped])
        let first = try XCTUnwrap(groups.first)
        XCTAssertTrue(first.tasks.isEmpty)
        XCTAssertEqual(first.count, 0)
    }

    func testNoUngroupedBucketWhenEveryTaskHasASection() throws {
        let (model, project, todo, doing) = try groupedProject()
        model.addTask(title: "A", projectID: project.id, sectionID: todo.id)

        let groups = TaskListSectioning.groups(
            for: model.filteredTasks,
            sections: model.sections(for: project.id)
        )

        XCTAssertEqual(groups.map(\.sectionID), [todo.id, doing.id])
        XCTAssertFalse(groups.contains { $0.sectionID == nil })
    }

    func testGroupsWithoutSectionsProduceOnlyUngrouped() throws {
        let model = makeModel()
        let project = try makeProject(model)
        model.selection = .project(project.id)
        model.addTask(title: "A", projectID: project.id)
        model.addTask(title: "B", projectID: project.id)

        let groups = TaskListSectioning.groups(
            for: model.filteredTasks,
            sections: model.sections(for: project.id)
        )

        XCTAssertEqual(groups.count, 1)
        let only = try XCTUnwrap(groups.first)
        XCTAssertNil(only.sectionID)
        XCTAssertEqual(only.count, 2)
    }

    func testCollapseStateComesFromTheSectionModel() throws {
        let (model, project, todo, doing) = try groupedProject()
        todo.isCollapsed = true

        let groups = TaskListSectioning.groups(
            for: model.filteredTasks,
            sections: model.sections(for: project.id)
        )

        XCTAssertEqual(groups.count, 2)
        XCTAssertTrue(try XCTUnwrap(groups.first).isCollapsed)
        XCTAssertFalse(try XCTUnwrap(groups.last).isCollapsed)
        _ = doing
    }

    func testMovingATaskBetweenSectionsRegroupsIt() throws {
        let (model, project, todo, doing) = try groupedProject()
        model.addTask(title: "A", projectID: project.id, sectionID: todo.id)
        let task = try XCTUnwrap(model.filteredTasks.first)

        model.setSection(doing.id, for: task)

        let groups = TaskListSectioning.groups(
            for: model.filteredTasks,
            sections: model.sections(for: project.id)
        )
        // The task left Ungrouped when it moved, so only the two sections remain.
        XCTAssertEqual(groups.count, 2)
        XCTAssertEqual(try XCTUnwrap(groups.first).count, 0)
        XCTAssertEqual(try XCTUnwrap(groups.dropFirst().first).tasks.map(\.id), [task.id])
    }

    func testMovingATaskBackToUngroupedRestoresTheBucket() throws {
        let (model, project, todo, _) = try groupedProject()
        model.addTask(title: "A", projectID: project.id, sectionID: todo.id)
        let task = try XCTUnwrap(model.filteredTasks.first)

        model.setSection(nil, for: task)

        let groups = TaskListSectioning.groups(
            for: model.filteredTasks,
            sections: model.sections(for: project.id)
        )
        XCTAssertNil(groups.last?.sectionID)
        XCTAssertEqual(groups.last?.tasks.map(\.id), [task.id])
    }

    func testCompletedTasksStayInTheirSectionWhenShown() throws {
        let (model, project, todo, _) = try groupedProject()
        model.addTask(title: "A", projectID: project.id, sectionID: todo.id)
        let task = try XCTUnwrap(model.filteredTasks.first)
        model.toggleCompletion(task)
        model.showCompleted = true
        model.selection = .project(project.id)

        let groups = TaskListSectioning.groups(
            for: model.filteredTasks,
            sections: model.sections(for: project.id)
        )
        XCTAssertEqual(groups.first?.tasks.map(\.id), [task.id])
    }

    func testUngroupedCollapseRoundTripsThroughDefaults() throws {
        let suite = "M14K2.sectionCollapse.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let projectID = UUID()

        XCTAssertFalse(TaskListSectionCollapseStore.isUngroupedCollapsed(projectID: projectID, defaults: defaults))

        TaskListSectionCollapseStore.setUngroupedCollapsed(true, projectID: projectID, defaults: defaults)
        XCTAssertTrue(TaskListSectionCollapseStore.isUngroupedCollapsed(projectID: projectID, defaults: defaults))

        TaskListSectionCollapseStore.setUngroupedCollapsed(false, projectID: projectID, defaults: defaults)
        XCTAssertFalse(TaskListSectionCollapseStore.isUngroupedCollapsed(projectID: projectID, defaults: defaults))
    }

    func testUngroupedCollapseIsScopedToOneList() throws {
        let suite = "M14K2.sectionCollapse.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let first = UUID()
        let second = UUID()

        TaskListSectionCollapseStore.setUngroupedCollapsed(true, projectID: first, defaults: defaults)

        XCTAssertTrue(TaskListSectionCollapseStore.isUngroupedCollapsed(projectID: first, defaults: defaults))
        XCTAssertFalse(TaskListSectionCollapseStore.isUngroupedCollapsed(projectID: second, defaults: defaults))
    }

    func testMoveTargetsRequireTheTaskToBelongToTheSelectedList() throws {
        let model = makeModel()
        let work = try makeProject(model)
        model.addProject(name: "Home")
        let home = try XCTUnwrap(model.projects.first { $0.id != work.id })
        let section = try XCTUnwrap(model.addSection(name: "To Do", to: work.id, kind: .listSection))

        model.selection = .project(work.id)
        let ownTask = TaskItem(title: "Own", projectID: work.id)
        let foreignTask = TaskItem(title: "Foreign", projectID: home.id)

        XCTAssertEqual(
            TaskListSectionMove.targets(for: ownTask, selection: .project(work.id), sections: [section]).map(\.id),
            [section.id]
        )
        XCTAssertTrue(
            TaskListSectionMove.targets(for: foreignTask, selection: .project(work.id), sections: [section]).isEmpty
        )
    }

    func testMoveTargetsAreEmptyOutsideAList() throws {
        let model = makeModel()
        let work = try makeProject(model)
        let section = try XCTUnwrap(model.addSection(name: "To Do", to: work.id, kind: .listSection))
        let task = TaskItem(title: "Own", projectID: work.id)

        XCTAssertTrue(TaskListSectionMove.targets(for: task, selection: .today, sections: [section]).isEmpty)
        XCTAssertTrue(TaskListSectionMove.targets(for: task, selection: .all, sections: [section]).isEmpty)
        XCTAssertTrue(TaskListSectionMove.targets(for: task, selection: .inbox, sections: [section]).isEmpty)
    }
}
