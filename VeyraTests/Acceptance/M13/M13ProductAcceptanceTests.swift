import SwiftData
import UserNotifications
import XCTest
@testable import Veyra

/// M1.3-A product acceptance.
///
/// These tests deliberately exercise the *user-facing* code paths (the same calls the
/// views make), not only the domain helpers. A domain API that exists but is never
/// reached from the UI is a product defect, which is exactly what this suite is for.
///
/// Requirement references:
/// - REQ-TASK-008 删除、垃圾桶与永久删除
/// - REQ-TASK-013 全局撤销 / 重做
/// - REQ-TASK-007 Won't Do 终态
/// - REQ-DAT-002 软删除、完整性与迁移
@MainActor
final class M13ProductAcceptanceTests: XCTestCase {

    // MARK: - REQ-TASK-008 / A3: delete must go through the Trash

    /// The detail pane and the row menu both call `requestDelete` +
    /// `confirmDeletePendingTask`. REQ-TASK-008 AC-1: 删除后可从垃圾桶恢复。
    func testUserDeleteMovesTaskToTrashAndCanBeRestored() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Tax return")
        let task = model.tasks[0]

        model.requestDelete(task)
        model.confirmDeletePendingTask()

        XCTAssertEqual(model.trashCount, 1, "REQ-TASK-008 AC-1: delete must move the task to the Trash")
        XCTAssertTrue(model.trashedTasks.contains { $0.id == task.id })
        XCTAssertTrue(model.filteredTasks.isEmpty)

        model.restoreTask(task)
        XCTAssertFalse(task.isTrashed)
        XCTAssertTrue(model.filteredTasks.contains { $0.id == task.id })
        XCTAssertEqual(model.trashCount, 0)
    }

    /// `bulkSoftDelete` is the domain API the batch bar should use.
    func testBulkSoftDeleteIsOneUndoableChangeAndRestoresEverything() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "A")
        model.addTask(title: "B")
        model.addTask(title: "C")
        let tasks = model.tasks

        model.bulkSoftDelete(tasks)

        XCTAssertEqual(model.trashCount, 3)
        XCTAssertTrue(model.filteredTasks.isEmpty)

        model.undo()

        XCTAssertEqual(model.trashCount, 0, "REQ-TASK-013 AC-2: one undo must restore the whole batch")
        XCTAssertEqual(Set(model.filteredTasks.map(\.title)), ["A", "B", "C"])
    }

    func testTrashedTaskIsExcludedFromEveryNormalListAndCount() {
        let model = AppModel(inMemory: true)
        model.addProject(name: "Work")
        let projectID = model.projects[0].id
        model.addTask(title: "Hidden", dueDate: .now, projectID: projectID)
        let task = model.tasks[0]

        model.softDeleteTask(task)

        for selection in [SidebarSelection.inbox, .today, .upcoming, .all, .project(projectID)] {
            model.selection = selection
            XCTAssertFalse(model.filteredTasks.contains { $0.id == task.id }, "\(selection)")
        }
        XCTAssertEqual(model.inboxCount, 0)
        XCTAssertEqual(model.todayCount, 0)
        XCTAssertEqual(model.upcomingCount, 0)
        XCTAssertEqual(model.allCount, 0)
        XCTAssertEqual(model.projectCount(projectID), 0)
        XCTAssertEqual(model.completedCount, 0)
    }

    func testPermanentDeleteRequiresTrashAndCannotBeUndone() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Gone")
        let task = model.tasks[0]

        // Not in the Trash yet: the irreversible API must refuse.
        model.permanentlyDeleteTask(task)
        XCTAssertTrue(model.tasks.contains { $0.id == task.id })

        model.softDeleteTask(task)
        let undoCountBefore = model.undoStack.undoCount
        model.permanentlyDeleteTask(task)

        XCTAssertFalse(model.tasks.contains { $0.id == task.id })
        XCTAssertEqual(
            model.undoStack.undoCount, undoCountBefore,
            "REQ-TASK-013: permanent deletion must not enter the undo stack"
        )
    }

    func testEmptyTrashRemovesEveryTrashedTask() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "A")
        model.addTask(title: "B")
        model.softDeleteTask(model.tasks[0])
        model.softDeleteTask(model.tasks[1])

        model.emptyTrash()

        XCTAssertTrue(model.trashedTasks.isEmpty)
        XCTAssertTrue(model.tasks.isEmpty)
    }

    // MARK: - REQ-TASK-013 / A4: undo must cover the UI paths

    func testDomainDeleteRestoreMoveCompleteReopenAreUndoable() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "A")
        let task = model.tasks[0]
        let originalTitle = task.title
        model.undoStack.clear() // drop the "Add task" entry so each assertion is about the next action

        model.updateTask(task) { $0.title = "B" }
        XCTAssertTrue(model.canUndo)
        model.undo()
        XCTAssertEqual(task.title, originalTitle)

        model.addProject(name: "Work")
        model.moveTask(task, toProjectID: model.projects[0].id)
        XCTAssertEqual(task.projectID, model.projects[0].id)
        model.undo()
        XCTAssertNil(task.projectID)

        model.toggleCompletion(task)
        XCTAssertTrue(task.isCompleted)
        model.undo()
        XCTAssertFalse(task.isCompleted)

        model.softDeleteTask(task)
        model.undo()
        XCTAssertFalse(task.isTrashed)
    }

    func testUndoStackLimitIsFiftyAndDropsTheOldest() {
        let stack = UndoStack(limit: 50)
        for index in 0..<60 {
            stack.register(UndoableChange(name: "op\(index)", undo: {}, redo: {}))
        }

        XCTAssertEqual(stack.undoCount, 50, "REQ-TASK-013 AC-3")
        XCTAssertEqual(stack.nextUndoName, "op59")
        XCTAssertEqual(stack.undoNames.first, "op10", "the oldest ten entries must be evicted")
    }

    /// The batch bar calls `TaskActions.complete`, which loops `toggleCompletion`.
    /// REQ-TASK-013 AC-2 requires one undo to restore the whole batch.
    func testBatchCompleteFromTheBatchBarIsASingleUndoStep() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "A")
        model.addTask(title: "B")
        let tasks = model.tasks

        let before = model.undoStack.undoCount
        TaskActions.complete(tasks, model: model)

        XCTAssertTrue(tasks.allSatisfy(\.isCompleted))
        XCTAssertEqual(model.undoStack.undoCount - before, 1, "a batch action must be one command")

        model.undo()

        XCTAssertTrue(
            tasks.allSatisfy { !$0.isCompleted },
            "REQ-TASK-013 AC-2: one undo must reopen every task in the batch"
        )
    }

    /// The row hover bar, the context menu and the detail menu all call
    /// `TaskActions.move`. REQ-TASK-013 AC-1 lists 移动 as undoable.
    func testMoveFromTheContextMenuIsUndoable() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "A")
        let task = model.tasks[0]
        model.addProject(name: "Work")
        let projectID = model.projects[0].id
        model.undoStack.clear() // drop the "Add task" entry

        TaskActions.move(task, toProject: projectID, model: model)

        XCTAssertEqual(task.projectID, projectID)
        XCTAssertTrue(model.canUndo, "REQ-TASK-013 AC-1: moving a task must be undoable")
        guard model.canUndo else { return }

        model.undo()
        XCTAssertNil(task.projectID)
    }

    /// `TaskDetailView` binds the title directly and calls `touch` on blur.
    func testDetailTitleEditIsUndoable() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "A")
        let task = model.tasks[0]
        model.undoStack.clear() // drop the "Add task" entry

        task.title = "B"
        model.touch(task)

        XCTAssertTrue(model.canUndo, "REQ-TASK-013 AC-1: editing a task must be undoable")
    }

    /// `TaskDetailView` toggles `isPinned` directly and calls `touch`.
    func testDetailPinEditIsUndoable() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "A")
        let task = model.tasks[0]
        model.undoStack.clear() // drop the "Add task" entry

        task.isPinned.toggle()
        model.touch(task)

        XCTAssertTrue(model.canUndo, "REQ-TASK-013 AC-1: pinning must be undoable")
    }

    /// The hover bar's "due today" / "due tomorrow" actions call `TaskActions.setDue`.
    func testHoverSetDueIsUndoable() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "A")
        let task = model.tasks[0]
        model.undoStack.clear() // drop the "Add task" entry

        TaskActions.setDue(task, to: .now, model: model)

        XCTAssertTrue(model.canUndo, "REQ-TASK-013 AC-1: changing the due date must be undoable")
    }

    // MARK: - REQ-TASK-007: Won't Do

    func testWonDoTaskIsHiddenFromNormalListsAndCounts() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Dropped", dueDate: .now)
        let task = model.tasks[0]

        model.setWontDo(true, for: task)

        XCTAssertEqual(task.status, .wontDo)
        for selection in [SidebarSelection.inbox, .today, .upcoming, .all] {
            model.selection = selection
            XCTAssertFalse(model.filteredTasks.contains { $0.id == task.id }, "\(selection)")
        }
        XCTAssertEqual(model.inboxCount, 0)
        XCTAssertEqual(model.todayCount, 0)
        XCTAssertEqual(model.allCount, 0)
        XCTAssertEqual(model.completedCount, 1, "Won't Do is archived in the Completed view")
    }

    func testWonDoTaskAppearsInCompletedListAndCanBeReopened() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Dropped")
        let task = model.tasks[0]
        model.setWontDo(true, for: task)

        model.selection = .completed
        XCTAssertTrue(model.filteredTasks.contains { $0.id == task.id })

        model.setWontDo(false, for: task)
        XCTAssertEqual(task.status, .normal)
        XCTAssertFalse(model.filteredTasks.contains { $0.id == task.id })
    }

    func testWonDoTaskDoesNotGenerateTheNextOccurrence() {
        let model = AppModel(inMemory: true)
        let rule = RecurrenceRule(frequency: .daily, interval: 1)
        model.addTask(title: "Daily", dueDate: .now, recurrence: rule)
        let task = model.tasks[0]

        model.setWontDo(true, for: task)

        XCTAssertEqual(model.tasks.count, 1, "Won't Do must not spawn the next occurrence")
    }

    /// REQ-TASK-007: Won't Do 任务不触发提醒. A reminder already scheduled for the
    /// task must be cancelled when it becomes Won't Do.
    func testWonDoCancelsThePendingReminder() async {
        let model = AppModel(inMemory: true)
        model.addTask(
            title: "Dropped",
            dueDate: .now.addingTimeInterval(24 * 3_600),
            reminderOffsets: [0]
        )
        let task = model.tasks[0]
        await ReminderService.shared.schedule(
            taskID: task.id,
            title: task.title,
            dueDate: task.dueDate!,
            offsets: [0],
            isAllDay: false,
            occurrenceIndex: 0
        )

        model.setWontDo(true, for: task)

        let requests = await UNUserNotificationCenter.current().pendingNotificationRequests()
        XCTAssertTrue(
            requests.allSatisfy { !$0.identifier.hasPrefix("task.\(task.id.uuidString).") },
            "REQ-TASK-007: a Won't Do task must not keep a pending reminder"
        )
    }

    // MARK: - REQ-DAT-002 / REQ-TASK-008: deleting a list

    /// REQ-TASK-008: 删除清单/文件夹时，其任务一并进入垃圾桶（保留原归属字段）。
    func testDeletingAProjectMovesItsTasksToTrashAndKeepsOwnership() {
        let model = AppModel(inMemory: true)
        model.addProject(name: "Work")
        let project = model.projects[0]
        model.addTask(title: "Task in Work", projectID: project.id)
        let task = model.tasks[0]

        model.deleteProject(project)

        XCTAssertEqual(model.trashCount, 1, "REQ-TASK-008: the list's tasks must enter the Trash")
        XCTAssertEqual(model.trashedTasks.first?.id, task.id)
        XCTAssertEqual(model.trashedTasks.first?.projectID, project.id, "original ownership must be preserved")
    }

    // MARK: - Task semantics

    func testStatusSetterKeepsCompletedAndWontDoExclusive() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "A")
        let task = model.tasks[0]

        task.status = .wontDo
        XCTAssertEqual(task.status, .wontDo)
        XCTAssertNil(task.completedAt)
        XCTAssertNotNil(task.wontDoAt)

        task.status = .completed
        XCTAssertEqual(task.status, .completed)
        XCTAssertNotNil(task.completedAt)
        XCTAssertNil(task.wontDoAt)

        task.status = .normal
        XCTAssertEqual(task.status, .normal)
        XCTAssertNil(task.completedAt)
        XCTAssertNil(task.wontDoAt)
    }

    func testIsCompletedStillWorksForLegacyRows() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Legacy")
        let task = model.tasks[0]
        task.createdAt = .now.addingTimeInterval(-86_400)

        XCTAssertFalse(task.isCompleted)
        task.completedAt = .now
        XCTAssertTrue(task.isCompleted)
        XCTAssertEqual(task.status, .completed)
    }
}
