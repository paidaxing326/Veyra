import SwiftData
import XCTest
@testable import Veyra

/// Acceptance: a user can create, edit, complete, reopen and delete a task,
/// and every step survives a round trip through the store.
@MainActor
final class TaskLifecycleAcceptanceTests: XCTestCase {
    private func makeModel() -> AppModel { AppModel(inMemory: true) }

    /// Reads through a brand new `ModelContext` on the same container. This proves the
    /// write reached the store instead of only living in `AppModel`'s context.
    private func fetchPersistedTasks(from model: AppModel) throws -> [TaskItem] {
        let context = ModelContext(model.container)
        return try context.fetch(FetchDescriptor<TaskItem>())
    }

    func testCreateEditCompleteAndDeleteRoundTrip() throws {
        let model = makeModel()
        let due = Date.now.addingTimeInterval(3_600)

        model.addTask(
            title: "  Ship acceptance report  ",
            notes: "first draft",
            dueDate: due,
            priority: 2,
            tags: ["qa"]
        )

        XCTAssertEqual(model.tasks.count, 1)
        let task = try XCTUnwrap(model.tasks.first)
        XCTAssertEqual(task.title, "Ship acceptance report", "title must be trimmed on create")
        XCTAssertEqual(task.notes, "first draft")
        XCTAssertEqual(task.priority, 2)
        XCTAssertEqual(task.tags, ["qa"])
        XCTAssertEqual(task.dueDate, due)
        XCTAssertFalse(task.isCompleted)

        // --- edit ---
        task.title = "Ship acceptance report v2"
        task.notes = "reviewed"
        task.priority = 3
        task.isPinned = true
        model.touch(task)

        let edited = try fetchPersistedTasks(from: model)
        XCTAssertEqual(edited.count, 1)
        XCTAssertEqual(edited.first?.title, "Ship acceptance report v2")
        XCTAssertEqual(edited.first?.notes, "reviewed")
        XCTAssertEqual(edited.first?.priority, 3)
        XCTAssertEqual(edited.first?.isPinned, true)

        // --- complete ---
        model.toggleCompletion(task)
        XCTAssertTrue(task.isCompleted)
        XCTAssertNotNil(task.completedAt)
        XCTAssertFalse(model.filteredTasks.contains { $0.id == task.id }, "completed task must leave the list")

        // --- reopen ---
        model.toggleCompletion(task)
        XCTAssertNil(task.completedAt)
        XCTAssertTrue(model.filteredTasks.contains { $0.id == task.id }, "reopened task must return to the list")

        // --- delete ---
        let deletedID = task.id
        model.deleteTask(task)
        XCTAssertFalse(model.tasks.contains { $0.id == deletedID })
        XCTAssertTrue(try fetchPersistedTasks(from: model).isEmpty, "delete must reach the store")
    }

    func testCreateIgnoresBlankTitle() {
        let model = makeModel()

        model.addTask(title: "   ")
        model.addTask(title: "\n\t")

        XCTAssertTrue(model.tasks.isEmpty)
    }

    func testEditingDueDatePersists() throws {
        let model = makeModel()
        model.addTask(title: "Dentist")

        let task = try XCTUnwrap(model.tasks.first)
        let due = AcceptanceDates.date(2026, 2, 3, hour: 14, minute: 30)
        task.dueDate = due
        model.touch(task)

        let persisted = try XCTUnwrap(fetchPersistedTasks(from: model).first)
        XCTAssertEqual(persisted.dueDate, due)
    }

    func testChecklistItemsPersistAndComplete() throws {
        let model = makeModel()
        model.addTask(title: "Parent")
        let task = try XCTUnwrap(model.tasks.first)

        model.addChecklistItem(to: task, title: "Child")
        XCTAssertEqual(model.checklistItems.count, 1)

        let item = try XCTUnwrap(model.checklistItems.first)
        model.toggleChecklistItem(item)
        XCTAssertTrue(item.isCompleted)

        let context = ModelContext(model.container)
        let persisted = try context.fetch(FetchDescriptor<ChecklistItem>())
        XCTAssertEqual(persisted.count, 1)
        XCTAssertEqual(persisted.first?.title, "Child")
        XCTAssertEqual(persisted.first?.isCompleted, true)
    }
}

extension TaskLifecycleAcceptanceTests {
    /// PRD P0-03 AC2/AC3: completing a repeating task must schedule the next occurrence.
    func testCompletingARecurringTaskSchedulesTheNextOccurrence() throws {
        let model = AppModel(inMemory: true)
        let calendar = Calendar.current
        let due = calendar.date(
            bySettingHour: 9, minute: 0, second: 0,
            of: calendar.startOfDay(for: .now)
        )!

        model.addTask(
            title: "Standup",
            notes: "team sync",
            dueDate: due,
            priority: 2,
            tags: ["work"],
            recurrence: RecurrenceRule(frequency: .daily, interval: 1)
        )
        let original = try XCTUnwrap(model.tasks.first)

        model.toggleCompletion(original)

        XCTAssertEqual(model.tasks.count, 2, "completing a repeating task must create the next occurrence")
        XCTAssertTrue(original.isCompleted, "the completed occurrence must be kept")

        let next = try XCTUnwrap(model.tasks.first { !$0.isCompleted })
        XCTAssertEqual(next.title, "Standup")
        XCTAssertEqual(next.notes, "team sync")
        XCTAssertEqual(next.priority, 2)
        XCTAssertEqual(next.tags, ["work"])
        XCTAssertEqual(
            next.dueDate,
            calendar.date(byAdding: .day, value: 1, to: due),
            "the next occurrence must be one day later at the same time"
        )
        XCTAssertEqual(next.recurrenceRule, RecurrenceRule(frequency: .daily, interval: 1))
    }
}
