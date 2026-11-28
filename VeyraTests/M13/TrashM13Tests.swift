import SwiftData
import UserNotifications
import XCTest
@testable import Veyra

/// M1.3-A A3: soft delete, restore, permanent delete and emptying the Trash.
@MainActor
final class TrashM13Tests: XCTestCase {
    func testSoftDeleteMovesTaskToTrash() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Tax return")
        let task = model.tasks[0]

        model.softDeleteTask(task)

        XCTAssertEqual(model.trashedTasks.map(\.title), ["Tax return"])
        XCTAssertTrue(model.filteredTasks.isEmpty)
        XCTAssertNotNil(model.tasks[0].deletedAt)
        XCTAssertTrue(model.tasks[0].isTrashed)
    }

    func testSoftDeleteIsIdempotent() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Tax return")
        let task = model.tasks[0]

        model.softDeleteTask(task)
        let first = task.deletedAt
        model.softDeleteTask(task)

        XCTAssertEqual(task.deletedAt, first, "deleting an already trashed task must not move the timestamp")
    }

    func testRestoreReturnsTaskToItsList() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Tax return")
        let task = model.tasks[0]
        model.softDeleteTask(task)

        model.restoreTask(task)

        XCTAssertNil(task.deletedAt)
        XCTAssertFalse(task.isTrashed)
        XCTAssertTrue(model.filteredTasks.contains { $0.id == task.id })
        XCTAssertEqual(model.trashCount, 0)
    }

    func testRestoreKeepsTheOriginalListAndFields() {
        let model = AppModel(inMemory: true)
        model.addProject(name: "Money")
        let projectID = model.projects[0].id
        model.addTask(title: "Tax return", priority: 3, projectID: projectID, tags: ["urgent"])
        let task = model.tasks[0]

        model.softDeleteTask(task)
        model.restoreTask(task)

        XCTAssertEqual(task.projectID, projectID)
        XCTAssertEqual(task.priority, 3)
        XCTAssertEqual(task.tags, ["urgent"])
    }

    func testSoftDeleteCancelsTheReminder() async {
        let model = AppModel(inMemory: true)
        model.addTask(
            title: "Dentist",
            dueDate: .now.addingTimeInterval(7_200),
            reminderOffsets: [30]
        )
        let task = model.tasks[0]
        await ReminderService.shared.schedule(
            taskID: task.id,
            title: task.title,
            dueDate: task.dueDate!,
            offsets: [30],
            isAllDay: false,
            occurrenceIndex: 0
        )

        model.softDeleteTask(task)

        let requests = await UNUserNotificationCenter.current().pendingNotificationRequests()
        XCTAssertFalse(requests.contains { $0.identifier.hasPrefix("task.\(task.id.uuidString).") })
    }

    func testPermanentlyDeleteRemovesTheRow() throws {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Tax return")
        let task = model.tasks[0]
        model.softDeleteTask(task)

        model.permanentlyDeleteTask(task)

        let context = ModelContext(model.container)
        XCTAssertTrue(try context.fetch(FetchDescriptor<TaskItem>()).isEmpty)
        XCTAssertEqual(model.trashCount, 0)
    }

    func testPermanentlyDeleteRefusesTasksOutsideTheTrash() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Still open")
        let task = model.tasks[0]

        model.permanentlyDeleteTask(task)

        XCTAssertEqual(model.tasks.count, 1, "permanent delete is only reachable from the Trash")
    }

    func testEmptyTrashRemovesEveryTrashedTaskOnly() throws {
        let model = AppModel(inMemory: true)
        model.addTask(title: "A")
        model.addTask(title: "B")
        model.addTask(title: "Keep")
        let trashed = model.tasks.filter { $0.title != "Keep" }
        for task in trashed { model.softDeleteTask(task) }

        model.emptyTrash()

        let context = ModelContext(model.container)
        let remaining = try context.fetch(FetchDescriptor<TaskItem>())
        XCTAssertEqual(remaining.map(\.title), ["Keep"])
        XCTAssertEqual(model.trashCount, 0)
    }

    func testEmptyTrashOnAnEmptyTrashIsANoOp() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "A")

        model.emptyTrash()

        XCTAssertEqual(model.tasks.count, 1)
    }

    func testTrashListsNewestDeletionFirst() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Old")
        model.addTask(title: "New")
        let old = model.tasks.first { $0.title == "Old" }!
        let new = model.tasks.first { $0.title == "New" }!

        old.deletedAt = Date.now.addingTimeInterval(-600)
        model.softDeleteTask(new)

        XCTAssertEqual(model.trashedTasks.first?.title, "New")
    }

    func testDeleteTaskStillHardDeletesForLegacyCallSites() throws {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Legacy")
        model.deleteTask(model.tasks[0])

        let context = ModelContext(model.container)
        XCTAssertTrue(try context.fetch(FetchDescriptor<TaskItem>()).isEmpty)
    }
}
