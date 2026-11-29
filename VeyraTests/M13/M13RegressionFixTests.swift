import SwiftData
import UserNotifications
import XCTest
@testable import Veyra

/// Regression tests for the M1.3-A rejection report (`docs/acceptance/TEST_REPORT_M13.md`).
///
/// Each test maps to a P0 in that report and exercises the same user-facing path the
/// acceptance suite uses, so a future refactor cannot quietly reintroduce the defect.
@MainActor
final class M13RegressionFixTests: XCTestCase {
    override func tearDown() async throws {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
    }

    // MARK: - P0-1: the user delete path goes to the Trash

    func testConfirmDeleteMovesTheTaskToTrashInsteadOfHardDeleting() throws {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Tax return")
        let task = model.tasks[0]

        model.requestDelete(task)
        model.confirmDeletePendingTask()

        XCTAssertEqual(model.trashCount, 1)
        XCTAssertTrue(model.trashedTasks.contains { $0.id == task.id })
        XCTAssertTrue(model.filteredTasks.isEmpty)

        // The row is still in the store, so it can be restored.
        let context = ModelContext(model.container)
        XCTAssertEqual(try context.fetch(FetchDescriptor<TaskItem>()).count, 1)

        model.restoreTask(task)
        XCTAssertEqual(model.trashCount, 0)
        XCTAssertTrue(model.filteredTasks.contains { $0.id == task.id })
    }

    func testConfirmDeleteIsUndoable() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Tax return")
        let task = model.tasks[0]
        model.undoStack.clear()

        model.requestDelete(task)
        model.confirmDeletePendingTask()
        XCTAssertEqual(model.trashCount, 1)

        model.undo()
        XCTAssertEqual(model.trashCount, 0)
        XCTAssertTrue(model.filteredTasks.contains { $0.id == task.id })
    }

    func testHardDeleteTaskStaysAvailableForInternalUse() throws {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Ephemeral")
        model.deleteTask(model.tasks[0])

        let context = ModelContext(model.container)
        XCTAssertTrue(try context.fetch(FetchDescriptor<TaskItem>()).isEmpty)
    }

    // MARK: - P0-2: deleting a list trashes its tasks and is undoable

    func testDeletingAListMovesItsTasksToTrashAndKeepsOwnership() {
        let model = AppModel(inMemory: true)
        model.addProject(name: "Work")
        let project = model.projects[0]
        model.addTask(title: "Task in Work", projectID: project.id)
        let task = model.tasks[0]

        model.deleteProject(project)

        XCTAssertEqual(model.trashCount, 1)
        XCTAssertEqual(model.trashedTasks.first?.id, task.id)
        XCTAssertEqual(model.trashedTasks.first?.projectID, project.id, "ownership is preserved")
        XCTAssertTrue(model.projects.isEmpty)
    }

    func testDeletingAListIsUndoableAndRestoresTheListSectionsAndTasks() {
        let model = AppModel(inMemory: true)
        model.addProject(name: "Work")
        let project = model.projects[0]
        let projectID = project.id
        let section = model.addSection(name: "Doing", to: projectID, kind: .kanbanColumn)!
        model.addTask(title: "Card", projectID: projectID)
        let task = model.tasks[0]
        model.setSection(section.id, for: task)
        model.undoStack.clear()

        model.deleteProject(project)
        XCTAssertTrue(model.projects.isEmpty)
        XCTAssertEqual(model.trashCount, 1)

        model.undo()

        XCTAssertEqual(model.projects.first?.id, projectID)
        XCTAssertEqual(model.sections(for: projectID).map(\.name), ["Doing"])
        let restored = model.tasks.first { $0.id == task.id }
        XCTAssertNotNil(restored)
        XCTAssertFalse(restored?.isTrashed ?? true)
        XCTAssertEqual(restored?.projectID, projectID)
        XCTAssertEqual(restored?.sectionID, section.id)
    }

    func testDeletingAListRemindsTheUserNothingWasLost() {
        let model = AppModel(inMemory: true)
        model.addProject(name: "Work")
        let project = model.projects[0]
        model.addTask(title: "A", projectID: project.id)
        model.addTask(title: "B", projectID: project.id)
        model.undoStack.clear()

        model.deleteProject(project)

        XCTAssertEqual(model.trashCount, 2)
        model.undo()
        XCTAssertEqual(model.trashCount, 0)

        // The tasks still belong to the restored list, so look at "All", not the Inbox.
        model.selection = .all
        XCTAssertEqual(Set(model.filteredTasks.map(\.title)), ["A", "B"])
    }

    // MARK: - P0-3: foreign mutations are undoable

    func testForeignEditThroughSaveAndRefreshIsUndoable() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "A")
        let task = model.tasks[0]
        model.undoStack.clear()

        task.title = "B"
        task.notes = "edited"
        model.save()
        model.refresh()

        XCTAssertTrue(model.canUndo, "a direct @Model write + save must be undoable")
        model.undo()

        XCTAssertEqual(task.title, "A")
        XCTAssertEqual(task.notes, "")
    }

    func testForeignEditThroughTouchIsUndoable() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "A")
        let task = model.tasks[0]
        model.undoStack.clear()

        task.isPinned.toggle()
        model.touch(task)

        XCTAssertTrue(model.canUndo)
        model.undo()
        XCTAssertFalse(task.isPinned)
    }

    func testForeignMoveThroughTaskActionsIsUndoable() {
        let model = AppModel(inMemory: true)
        model.addProject(name: "Work")
        let projectID = model.projects[0].id
        model.addTask(title: "A")
        let task = model.tasks[0]
        model.undoStack.clear()

        TaskActions.move(task, toProject: projectID, model: model)

        XCTAssertEqual(task.projectID, projectID)
        XCTAssertTrue(model.canUndo)
        model.undo()
        XCTAssertNil(task.projectID)
    }

    func testForeignSetDueThroughTaskActionsIsUndoable() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "A")
        let task = model.tasks[0]
        model.undoStack.clear()

        let due = Date.now.addingTimeInterval(86_400)
        TaskActions.setDue(task, to: due, model: model)
        XCTAssertEqual(task.dueDate, due)

        XCTAssertTrue(model.canUndo)
        model.undo()
        XCTAssertNil(task.dueDate)
    }

    func testForeignPinThroughTaskActionsIsUndoable() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "A")
        let task = model.tasks[0]
        model.undoStack.clear()

        TaskActions.togglePin(task, model: model)
        XCTAssertTrue(task.isPinned)

        XCTAssertTrue(model.canUndo)
        model.undo()
        XCTAssertFalse(task.isPinned)
    }

    func testBulkMoveThroughTaskActionsIsASingleUndoStep() {
        let model = AppModel(inMemory: true)
        model.addProject(name: "Work")
        let projectID = model.projects[0].id
        model.addTask(title: "A")
        model.addTask(title: "B")
        let tasks = model.tasks
        model.undoStack.clear()

        TaskActions.move(tasks, toProject: projectID, model: model)

        XCTAssertEqual(model.undoStack.undoCount, 1, "a bulk move is one command")
        model.undo()
        XCTAssertTrue(tasks.allSatisfy { $0.projectID == nil })
    }

    func testRepeatedCompletionsCoalesceIntoOneUndoStep() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "A")
        model.addTask(title: "B")
        let tasks = model.tasks
        model.undoStack.clear()

        TaskActions.complete(tasks, model: model)

        XCTAssertTrue(tasks.allSatisfy(\.isCompleted))
        XCTAssertEqual(model.undoStack.undoCount, 1, "a batch completion must be a single command")

        model.undo()
        XCTAssertTrue(tasks.allSatisfy { !$0.isCompleted })
    }

    func testTwoSeparateCompletionTurnsStayTwoCommands() async {
        let model = AppModel(inMemory: true)
        model.addTask(title: "A")
        model.addTask(title: "B")
        let first = model.tasks[0]
        let second = model.tasks[1]
        model.undoStack.clear()

        model.toggleCompletion(first)
        // Yield to the main actor so the coalescing window closes.
        await Task.yield()
        model.toggleCompletion(second)

        XCTAssertEqual(model.undoStack.undoCount, 2, "separate clicks must remain separate commands")
    }

    // MARK: - P0-4: Won't Do cancels reminders

    func testWonDoCancelsEveryPendingReminderForTheTask() async {
        let model = AppModel(inMemory: true)
        model.addTask(
            title: "Dropped",
            dueDate: .now.addingTimeInterval(48 * 3_600),
            reminderOffsets: [0, 30]
        )
        let task = model.tasks[0]

        await ReminderService.shared.schedule(
            taskID: task.id,
            title: task.title,
            dueDate: task.dueDate!,
            offsets: [0, 30],
            isAllDay: false,
            occurrenceIndex: 0
        )
        var mine = await UNUserNotificationCenter.current()
            .pendingNotificationRequests()
            .filter { $0.identifier.hasPrefix("task.\(task.id.uuidString).") }
        XCTAssertEqual(mine.count, 2)

        model.setWontDo(true, for: task)

        mine = await UNUserNotificationCenter.current()
            .pendingNotificationRequests()
            .filter { $0.identifier.hasPrefix("task.\(task.id.uuidString).") }
        XCTAssertTrue(mine.isEmpty, "REQ-TASK-007: a Won't Do task must not fire reminders")
    }

    func testReopeningFromWonDoRestoresTheTaskToTheList() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Dropped")
        let task = model.tasks[0]

        model.setWontDo(true, for: task)
        XCTAssertTrue(model.filteredTasks.isEmpty)

        model.setWontDo(false, for: task)

        XCTAssertEqual(task.status, .normal)
        XCTAssertNil(task.wontDoAt)
        XCTAssertTrue(model.filteredTasks.contains { $0.id == task.id })
    }

    // MARK: - P0-5: filter names stay unique on rename

    func testRenamingAFilterToAnExistingNameIsRejected() {
        let model = AppModel(inMemory: true)
        let rule = FilterRule.condition(FilterCondition(field: .title, matcher: .isSet))
        model.addFilter(name: "Alpha", rule: rule)
        let beta = model.addFilter(name: "Beta", rule: rule)!

        model.updateFilter(beta, name: "Alpha")

        XCTAssertEqual(model.filters.filter { $0.name.caseInsensitiveCompare("Alpha") == .orderedSame }.count, 1)
        XCTAssertEqual(model.filters.first { $0.id == beta.id }?.name, "Beta", "the rename must be rejected")
    }

    func testRenamingAFilterToItsOwnNameIsAllowed() {
        let model = AppModel(inMemory: true)
        let rule = FilterRule.condition(FilterCondition(field: .title, matcher: .isSet))
        let alpha = model.addFilter(name: "Alpha", rule: rule)!

        model.updateFilter(alpha, name: "alpha")

        XCTAssertEqual(model.filters.first { $0.id == alpha.id }?.name, "alpha")
    }

    func testRenamingAFilterToAFreeNameSucceeds() {
        let model = AppModel(inMemory: true)
        let rule = FilterRule.condition(FilterCondition(field: .title, matcher: .isSet))
        let alpha = model.addFilter(name: "Alpha", rule: rule)!

        model.updateFilter(alpha, name: "Gamma")

        XCTAssertEqual(model.filters.first { $0.id == alpha.id }?.name, "Gamma")
    }

    // MARK: - Tag / section deletion is undoable too

    func testDeletingATagIsUndoable() {
        let model = AppModel(inMemory: true)
        model.addTag(name: "urgent")
        model.addTask(title: "A", tags: ["urgent"])
        model.undoStack.clear()

        model.deleteTag(model.tags[0])

        XCTAssertTrue(model.tags.isEmpty)
        XCTAssertEqual(model.tasks[0].tags, [])

        model.undo()

        XCTAssertEqual(model.tags.first?.name, "urgent")
        XCTAssertEqual(model.tasks[0].tags, ["urgent"])
    }

    func testDeletingASectionIsUndoable() {
        let model = AppModel(inMemory: true)
        model.addProject(name: "Board")
        let projectID = model.projects[0].id
        let section = model.addSection(name: "Doing", to: projectID)!
        model.addTask(title: "Card")
        model.setSection(section.id, for: model.tasks[0])
        model.undoStack.clear()

        model.deleteSection(section)
        XCTAssertNil(model.tasks[0].sectionID)

        model.undo()

        XCTAssertEqual(model.sections(for: projectID).map(\.name), ["Doing"])
        XCTAssertEqual(model.tasks[0].sectionID, section.id)
    }

    // MARK: - Undo stack hygiene

    func testPerKeystrokeSavesDoNotFloodTheUndoStack() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "A")
        let task = model.tasks[0]
        model.undoStack.clear()

        for index in 0..<20 {
            task.notes = "draft \(index)"
            task.modifiedAt = .now
            model.saveOnly()
        }

        XCTAssertEqual(model.undoStack.undoCount, 0, "typing must not create one undo entry per keystroke")
    }

    func testAddTaskStillRegistersExactlyOneUndoEntry() {
        let model = AppModel(inMemory: true)

        model.addTask(title: "A")

        XCTAssertEqual(model.undoStack.undoCount, 1)
        XCTAssertEqual(model.nextUndoName, "Add task")
    }

    func testChecklistEditsDoNotCreateSpuriousUndoEntries() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "A")
        let task = model.tasks[0]
        model.undoStack.clear()

        model.addChecklistItem(to: task, title: "Step")
        model.toggleChecklistItem(model.checklistItems[0])

        XCTAssertEqual(model.undoStack.undoCount, 0, "checklist edits are not task-field edits")
    }
}
