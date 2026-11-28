import XCTest
@testable import Veyra

/// M1.3-A A4: a 50-step undo/redo stack with state restoration.
@MainActor
final class UndoRedoM13Tests: XCTestCase {
    // MARK: - Stack mechanics

    func testStackLimitDropsTheOldestEntry() {
        let stack = UndoStack(limit: 3)
        for index in 0..<5 {
            stack.register(UndoableChange(name: "op\(index)", undo: {}, redo: {}))
        }

        XCTAssertEqual(stack.undoCount, 3)
        XCTAssertEqual(stack.undoNames, ["op2", "op3", "op4"], "the oldest entries must be evicted")
    }

    func testUndoPopsNewestFirst() {
        let stack = UndoStack(limit: 50)
        for index in 0..<3 {
            stack.register(UndoableChange(name: "op\(index)", undo: {}, redo: {}))
        }

        XCTAssertEqual(stack.nextUndoName, "op2")
        XCTAssertTrue(stack.undo())
        XCTAssertEqual(stack.nextUndoName, "op1")
        XCTAssertTrue(stack.undo())
        XCTAssertEqual(stack.nextUndoName, "op0")
    }

    func testUndoAndRedoAreSymmetrical() {
        let log: NSMutableArray = []
        let stack = UndoStack(limit: 50)
        stack.register(
            UndoableChange(
                name: "toggle",
                undo: { log.add("undo") },
                redo: { log.add("redo") }
            )
        )

        XCTAssertTrue(stack.undo())
        XCTAssertTrue(stack.canRedo)
        XCTAssertTrue(stack.redo())
        XCTAssertEqual(log as! [String], ["undo", "redo"])
        XCTAssertTrue(stack.canUndo)
        XCTAssertFalse(stack.canRedo)
    }

    func testEmptyStacksDoNothing() {
        let stack = UndoStack(limit: 50)

        XCTAssertFalse(stack.undo())
        XCTAssertFalse(stack.redo())
        XCTAssertFalse(stack.canUndo)
        XCTAssertFalse(stack.canRedo)
        XCTAssertNil(stack.nextUndoName)
    }

    func testNewActionDiscardsTheRedoBranch() {
        let stack = UndoStack(limit: 50)
        stack.register(UndoableChange(name: "a", undo: {}, redo: {}))
        stack.undo()
        XCTAssertTrue(stack.canRedo)

        stack.register(UndoableChange(name: "b", undo: {}, redo: {}))

        XCTAssertFalse(stack.canRedo, "a fresh edit must invalidate the redo branch")
        XCTAssertEqual(stack.undoCount, 1)
    }

    func testClearEmptiesBothStacks() {
        let stack = UndoStack(limit: 50)
        stack.register(UndoableChange(name: "a", undo: {}, redo: {}))
        stack.undo()

        stack.clear()

        XCTAssertFalse(stack.canUndo)
        XCTAssertFalse(stack.canRedo)
    }

    // MARK: - Create

    func testUndoCreateRemovesTheTaskAndRedoRestoresIt() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Write tests")
        let id = model.tasks[0].id

        XCTAssertTrue(model.canUndo)
        XCTAssertEqual(model.nextUndoName, "Add task")

        model.undo()

        XCTAssertTrue(model.tasks.isEmpty)
        XCTAssertTrue(model.canRedo)

        model.redo()

        XCTAssertEqual(model.tasks.first?.id, id, "redo must resurrect the task with its original identifier")
        XCTAssertEqual(model.tasks.first?.title, "Write tests")
    }

    // MARK: - Update

    func testUndoUpdateRestoresEveryField() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Original", notes: "body", priority: 0)
        let task = model.tasks[0]

        model.updateTask(task) { edited in
            edited.title = "Changed"
            edited.notes = "other body"
            edited.priority = 3
            edited.isPinned = true
        }

        XCTAssertEqual(model.tasks[0].title, "Changed")
        XCTAssertEqual(model.tasks[0].priority, 3)

        model.undo()

        XCTAssertEqual(model.tasks[0].title, "Original")
        XCTAssertEqual(model.tasks[0].notes, "body")
        XCTAssertEqual(model.tasks[0].priority, 0)
        XCTAssertFalse(model.tasks[0].isPinned)

        model.redo()

        XCTAssertEqual(model.tasks[0].title, "Changed")
        XCTAssertEqual(model.tasks[0].priority, 3)
        XCTAssertTrue(model.tasks[0].isPinned)
    }

    func testUndoEditDoesNotResurrectADeletedTask() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Doomed")
        let task = model.tasks[0]
        model.updateTask(task) { $0.title = "Still doomed" }
        model.deleteTask(task)

        model.undo() // undo the delete
        XCTAssertEqual(model.tasks.first?.title, "Still doomed")
        model.undo() // undo the edit
        XCTAssertEqual(model.tasks.first?.title, "Doomed")
    }

    // MARK: - Complete / reopen

    func testUndoCompleteRevertsTheCheckbox() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Read")
        let id = model.tasks[0].id

        model.toggleCompletion(model.tasks[0])
        XCTAssertTrue(model.tasks.first { $0.id == id }!.isCompleted)

        model.undo()

        let restored = model.tasks.first { $0.id == id }!
        XCTAssertFalse(restored.isCompleted)
        XCTAssertNil(restored.completedAt)
        XCTAssertTrue(model.filteredTasks.contains { $0.id == id })

        model.redo()

        XCTAssertTrue(model.tasks.first { $0.id == id }!.isCompleted)
    }

    func testUndoReopenRestoresCompletion() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Read")
        let id = model.tasks[0].id

        model.toggleCompletion(model.tasks.first { $0.id == id }!)
        model.toggleCompletion(model.tasks.first { $0.id == id }!) // reopen
        XCTAssertFalse(model.tasks.first { $0.id == id }!.isCompleted)

        model.undo()

        XCTAssertTrue(model.tasks.first { $0.id == id }!.isCompleted)
    }

    func testUndoCompletingARecurringTaskAlsoRemovesTheNextOccurrence() {
        let model = AppModel(inMemory: true)
        model.addTask(
            title: "Daily standup",
            dueDate: AcceptanceDates.date(2026, 1, 10, hour: 9),
            recurrence: RecurrenceRule(frequency: .daily)
        )

        model.toggleCompletion(model.tasks[0])
        XCTAssertEqual(model.tasks.count, 2, "completion materializes the next occurrence")

        model.undo()

        XCTAssertEqual(model.tasks.count, 1, "undo must remove the generated occurrence")
        XCTAssertFalse(model.tasks[0].isCompleted)

        model.redo()

        XCTAssertEqual(model.tasks.count, 2)
        XCTAssertTrue(model.tasks.contains { $0.title == "Daily standup" && $0.isCompleted })
    }

    // MARK: - Delete / restore

    func testUndoSoftDeleteRestoresFromTrash() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Tax return")
        let task = model.tasks[0]

        model.softDeleteTask(task)
        XCTAssertEqual(model.trashCount, 1)

        model.undo()

        XCTAssertEqual(model.trashCount, 0)
        XCTAssertTrue(model.filteredTasks.contains { $0.id == task.id })

        model.redo()

        XCTAssertEqual(model.trashCount, 1)
    }

    func testUndoRestorePutsTheTaskBackInTrash() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Tax return")
        let task = model.tasks[0]
        model.softDeleteTask(task)

        model.restoreTask(task)
        XCTAssertEqual(model.trashCount, 0)

        model.undo()

        XCTAssertEqual(model.trashCount, 1)
    }

    func testUndoHardDeleteResurrectsTheRow() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Ephemeral")
        let id = model.tasks[0].id

        model.deleteTask(model.tasks[0])
        XCTAssertTrue(model.tasks.isEmpty)

        model.undo()

        XCTAssertEqual(model.tasks.first?.id, id)
        XCTAssertEqual(model.tasks.first?.title, "Ephemeral")
    }

    // MARK: - Move

    func testUndoMoveRestoresTheOriginalList() {
        let model = AppModel(inMemory: true)
        model.addProject(name: "Work")
        let projectID = model.projects[0].id
        model.addTask(title: "Report")
        let task = model.tasks[0]

        model.moveTask(task, toProjectID: projectID)
        XCTAssertEqual(model.tasks[0].projectID, projectID)

        model.undo()
        XCTAssertNil(model.tasks[0].projectID)

        model.redo()
        XCTAssertEqual(model.tasks[0].projectID, projectID)
    }

    func testUndoSectionMoveRestoresTheColumn() {
        let model = AppModel(inMemory: true)
        model.addProject(name: "Board")
        let projectID = model.projects[0].id
        let section = model.addSection(name: "Doing", to: projectID, kind: .kanbanColumn)!
        model.addTask(title: "Card")
        let task = model.tasks[0]

        model.setSection(section.id, for: task)
        XCTAssertEqual(model.tasks[0].sectionID, section.id)

        model.undo()
        XCTAssertNil(model.tasks[0].sectionID)
    }

    // MARK: - Bulk

    func testBulkMoveIsASingleUndoStep() {
        let model = AppModel(inMemory: true)
        model.addProject(name: "Work")
        let projectID = model.projects[0].id
        model.addTask(title: "A")
        model.addTask(title: "B")
        model.addTask(title: "C")

        model.bulkMove(model.tasks, toProjectID: projectID)
        XCTAssertTrue(model.tasks.allSatisfy { $0.projectID == projectID })
        let depth = model.undoStack.undoCount

        model.undo()

        XCTAssertTrue(model.tasks.allSatisfy { $0.projectID == nil })
        XCTAssertEqual(model.undoStack.undoCount, depth - 1, "bulk move must count as one step")
    }

    func testBulkCompleteIsASingleUndoStep() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "A")
        model.addTask(title: "B")

        model.bulkSetCompleted(model.tasks, completed: true)
        XCTAssertTrue(model.tasks.allSatisfy(\.isCompleted))

        model.undo()

        XCTAssertTrue(model.tasks.allSatisfy { !$0.isCompleted })
    }

    func testBulkSoftDeleteIsASingleUndoStep() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "A")
        model.addTask(title: "B")

        model.bulkSoftDelete(model.tasks)
        XCTAssertEqual(model.trashCount, 2)

        model.undo()

        XCTAssertEqual(model.trashCount, 0)
        XCTAssertEqual(model.filteredTasks.count, 2)
    }

    // MARK: - Boundaries

    func testUndoStackIsEmptyOnLaunch() {
        let model = AppModel(inMemory: true)

        XCTAssertFalse(model.canUndo)
        XCTAssertFalse(model.canRedo)
        XCTAssertEqual(model.undoStack.undoCount, 0)
        XCTAssertEqual(model.undoStack.limit, 50, "the stack holds 50 steps by default")
    }

    func testUndoRevisionAdvancesSoSwiftUIRefreshes() {
        let model = AppModel(inMemory: true)
        let before = model.undoRevision

        model.addTask(title: "A")
        XCTAssertGreaterThan(model.undoRevision, before)

        let afterAdd = model.undoRevision
        model.undo()
        XCTAssertGreaterThan(model.undoRevision, afterAdd)
    }

    func testPermanentlyDeleteAndEmptyTrashAreNotUndoable() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "A")
        model.softDeleteTask(model.tasks[0])
        model.undoStack.clear()

        model.emptyTrash()

        XCTAssertFalse(model.canUndo, "irreversible actions must not register an undo entry")
    }
}
