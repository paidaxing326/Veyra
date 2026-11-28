import SwiftData
import XCTest
@testable import Veyra

/// M1.3-B D2.1: `TaskTag` join table.
///
/// `TaskItem.tags` stays authoritative; the join table is the queryable index. Every
/// mutation path must keep the two in agreement, and a store written before the table
/// existed must be backfilled on launch.
@MainActor
final class TaskTagJoinM13BTests: XCTestCase {
    private func normalized(_ names: [String]) -> [String] {
        names.map { $0.lowercased() }.sorted()
    }

    // MARK: - Write paths

    func testAddTaskIndexesItsTags() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Ship", tags: ["urgent", "home"])
        let task = model.tasks[0]

        XCTAssertEqual(model.tagNames(for: task.id), ["urgent", "home"])
        XCTAssertEqual(model.taskTagPairs.count, 2)
    }

    func testSetTagsReplacesThePreviousJoinRows() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Ship", tags: ["a"])
        let task = model.tasks[0]

        model.setTags(["b", "c"], for: task)
        XCTAssertEqual(Set(model.tagNames(for: task.id)), ["b", "c"])

        model.setTags(["d"], for: task)
        XCTAssertEqual(model.tagNames(for: task.id), ["d"])
        XCTAssertEqual(model.taskTagPairs.count, 1, "the dropped tags must not leave rows behind")
    }

    func testJoinRowsAreUniquePerCaseInsensitiveTag() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Ship", tags: ["URGENT"])
        let task = model.tasks[0]

        model.setTags(["urgent"], for: task)

        XCTAssertEqual(model.tagNames(for: task.id).count, 1, "URGENT and urgent are one tag")
        XCTAssertEqual(task.tags, ["urgent"])
    }

    func testTagRowSpellingFollowsTheTask() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Ship", tags: ["URGENT"])
        let task = model.tasks[0]

        model.setTags(["Urgent"], for: task)

        XCTAssertEqual(model.tagNames(for: task.id), ["Urgent"])
        XCTAssertEqual(model.taskTagPairs.count, 1)
    }

    func testDuplicateSpellingsOnANewTaskCollapseToOneRow() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Ship", tags: ["urgent", "URGENT", "urgent"])

        XCTAssertEqual(model.taskTagPairs.count, 1)
    }

    func testAddAndRemoveTagKeepTheIndexInStep() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Ship")
        let task = model.tasks[0]

        model.addTag("urgent", to: task)
        XCTAssertEqual(model.tagNames(for: task.id), ["urgent"])

        model.removeTag("URGENT", from: task)
        XCTAssertTrue(model.tagNames(for: task.id).isEmpty)
        XCTAssertTrue(task.tags.isEmpty)
    }

    func testAddTagIsIdempotent() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Ship", tags: ["urgent"])
        let task = model.tasks[0]

        model.addTag("URGENT", to: task)

        XCTAssertEqual(model.tagNames(for: task.id).count, 1)
        XCTAssertEqual(task.tags, ["urgent"])
    }

    func testDeletingATagRemovesItsJoinRowsEverywhere() throws {
        let model = AppModel(inMemory: true)
        model.addTask(title: "One")
        model.addTask(title: "Two")
        let one = try XCTUnwrap(model.tasks.first { $0.title == "One" })
        let two = try XCTUnwrap(model.tasks.first { $0.title == "Two" })
        model.setTags(["urgent"], for: one)
        model.setTags(["urgent", "home"], for: two)
        let tag = try XCTUnwrap(model.tags.first { $0.name == "urgent" })

        model.deleteTag(tag)

        XCTAssertTrue(model.tagNames(for: one.id).isEmpty)
        XCTAssertEqual(model.tagNames(for: two.id), ["home"], "only the deleted tag loses its row")
        XCTAssertEqual(model.taskTagPairs.count, 1)
        XCTAssertEqual(one.tags, [])
        XCTAssertEqual(two.tags, ["home"])
    }

    // MARK: - Delete paths

    func testSoftDeleteKeepsJoinRowsSoRestoreKeepsTheTags() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Ship", tags: ["urgent"])
        let task = model.tasks[0]

        model.softDeleteTask(task)
        XCTAssertEqual(model.tagNames(for: task.id), ["urgent"], "trash is restorable")

        model.restoreTask(task)
        XCTAssertEqual(task.tags, ["urgent"])
        XCTAssertEqual(model.tagNames(for: task.id), ["urgent"])
    }

    func testPermanentDeleteRemovesJoinRows() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Ship", tags: ["urgent"])
        let task = model.tasks[0]
        model.softDeleteTask(task)
        let id = task.id

        model.permanentlyDeleteTask(task)

        XCTAssertTrue(model.tagNames(for: id).isEmpty)
        XCTAssertTrue(model.taskTagPairs.isEmpty)
    }

    func testEmptyTrashRemovesJoinRows() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Ship", tags: ["urgent"])
        model.softDeleteTask(model.tasks[0])

        model.emptyTrash()

        XCTAssertTrue(model.taskTagPairs.isEmpty)
    }

    // MARK: - Migration

    /// A store written before the join table existed has tags only on the task.
    func testReconcileBackfillsRowsFromStringTags() throws {
        let model = AppModel(inMemory: true)
        let legacy = TaskItem(title: "Legacy", tags: ["legacy", "old"])
        let context = ModelContext(model.container)
        context.insert(legacy)
        try context.save()

        model.refresh()
        XCTAssertTrue(model.tagNames(for: legacy.id).isEmpty, "nothing is indexed before the backfill")

        model.reconcileTaskTagJoins()

        XCTAssertEqual(Set(model.tagNames(for: legacy.id)), ["legacy", "old"])
    }

    func testReconcileDropsOrphanRows() throws {
        let model = AppModel(inMemory: true)
        let context = ModelContext(model.container)
        context.insert(TaskTag(taskID: UUID(), tagName: "ghost"))
        try context.save()

        model.reconcileTaskTagJoins()

        XCTAssertTrue(model.taskTagPairs.isEmpty)
    }

    func testReconcileIsIdempotent() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Ship", tags: ["a", "b"])

        model.reconcileTaskTagJoins()
        model.reconcileTaskTagJoins()

        XCTAssertEqual(model.taskTagPairs.count, 2)
    }

    func testRepeatingTaskCopiesJoinRowsToTheNextOccurrence() {
        let model = AppModel(inMemory: true)
        let rule = RecurrenceRule(frequency: .daily)
        model.addTask(title: "Standup", dueDate: .now, tags: ["work"], recurrence: rule)
        let task = model.tasks[0]

        model.toggleCompletion(task)

        let next = model.tasks.first { $0.id != task.id }
        XCTAssertNotNil(next)
        XCTAssertEqual(model.tagNames(for: next!.id), ["work"])
    }

    // MARK: - Undo

    func testUndoRestoresBothTagsAndJoinRows() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Ship", tags: ["a"])
        let task = model.tasks[0]
        let id = task.id

        model.setTags(["b"], for: task)
        XCTAssertEqual(model.tagNames(for: id), ["b"])

        model.undo()

        XCTAssertEqual(task.tags, ["a"])
        XCTAssertEqual(model.tagNames(for: id), ["a"])
    }
}
