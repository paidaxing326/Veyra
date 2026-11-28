import SwiftData
import XCTest
@testable import Veyra

/// M1.2 acceptance: completing a repeating task advances the series and carries
/// the unfinished checklist over (PRD P0-03 AC2/AC3/AC9).
@MainActor
final class RecurrenceSeriesAcceptanceTests: XCTestCase {
    private func makeModel() -> AppModel { AppModel(inMemory: true) }

    private func addRecurring(
        _ model: AppModel,
        title: String = "Weekly report",
        interval: Int = 1
    ) -> TaskItem {
        model.addTask(
            title: title,
            notes: "attach slides",
            dueDate: .now.addingTimeInterval(86_400),
            priority: 2,
            tags: ["work"],
            recurrence: RecurrenceRule(frequency: .daily, interval: interval)
        )
        return model.tasks[0]
    }

    func testCompletingRecurringTaskCopiesIncompleteSubtasksAndAdvancesSeries() throws {
        let model = makeModel()
        let original = addRecurring(model)
        let seriesID = try XCTUnwrap(original.seriesID, "a recurring task must belong to a series")
        XCTAssertEqual(original.occurrenceIndex, 0)

        model.addChecklistItem(to: original, title: "step 1")
        model.addChecklistItem(to: original, title: "step 2")
        model.addChecklistItem(to: original, title: "step 3")
        let step2 = try XCTUnwrap(model.checklistItems.first { $0.title == "step 2" })
        model.toggleChecklistItem(step2)

        model.toggleCompletion(original)

        XCTAssertEqual(model.tasks.count, 2, "completion must create the next occurrence")
        XCTAssertTrue(original.isCompleted, "the completed occurrence is kept")

        let next = try XCTUnwrap(model.tasks.first { $0.id != original.id })
        XCTAssertEqual(next.seriesID, seriesID, "seriesID is preserved across occurrences")
        XCTAssertEqual(next.occurrenceIndex, 1, "occurrenceIndex increments")
        XCTAssertEqual(next.title, "Weekly report")
        XCTAssertEqual(next.notes, "attach slides")
        XCTAssertEqual(next.priority, 2)
        XCTAssertEqual(next.tags, ["work"])
        XCTAssertEqual(next.recurrenceRule, original.recurrenceRule)
        XCTAssertFalse(next.isCompleted)

        let carried = model.checklistItems.filter { $0.taskID == next.id }
        XCTAssertEqual(Set(carried.map(\.title)), ["step 1", "step 3"], "only unfinished subtasks are copied")
        XCTAssertTrue(carried.allSatisfy { !$0.isCompleted }, "copied subtasks reset to incomplete")
        XCTAssertEqual(carried.map(\.sortOrder).sorted(), [0, 1])

        let originalItems = model.checklistItems.filter { $0.taskID == original.id }
        XCTAssertEqual(originalItems.count, 3, "the completed occurrence keeps its own checklist")
        XCTAssertEqual(originalItems.filter(\.isCompleted).count, 1)
    }

    func testSeriesKeepsAdvancing() throws {
        let model = makeModel()
        let original = addRecurring(model)
        let seriesID = try XCTUnwrap(original.seriesID)

        model.toggleCompletion(original)
        let second = try XCTUnwrap(model.tasks.first { !$0.isCompleted })
        XCTAssertEqual(second.occurrenceIndex, 1)

        model.toggleCompletion(second)
        let third = try XCTUnwrap(model.tasks.first { !$0.isCompleted })
        XCTAssertEqual(third.occurrenceIndex, 2)
        XCTAssertEqual(third.seriesID, seriesID)
        XCTAssertEqual(model.tasks.count, 3)
    }

    func testNonRecurringTaskHasNoSeries() throws {
        let model = makeModel()
        model.addTask(title: "One-off")
        let task = try XCTUnwrap(model.tasks.first)

        XCTAssertNil(task.seriesID)
        XCTAssertEqual(task.occurrenceIndex, 0)

        model.toggleCompletion(task)
        XCTAssertEqual(model.tasks.count, 1, "non-recurring tasks must not spawn a next occurrence")
    }

    func testRemovingRecurrenceClearsSeriesMetadata() throws {
        let model = makeModel()
        let original = addRecurring(model)
        XCTAssertNotNil(original.seriesID)

        model.setRecurrence(nil, for: original)

        XCTAssertNil(original.recurrenceRule)
        XCTAssertNil(original.seriesID)
        XCTAssertEqual(original.occurrenceIndex, 0)
    }

    func testSeriesMetadataPersistsAcrossStore() throws {
        let model = makeModel()
        let original = addRecurring(model)
        let seriesID = try XCTUnwrap(original.seriesID)
        model.toggleCompletion(original)

        let context = ModelContext(model.container)
        let fetched = try context.fetch(FetchDescriptor<TaskItem>())

        XCTAssertEqual(fetched.count, 2)
        XCTAssertEqual(Set(fetched.compactMap(\.seriesID)), [seriesID])
        XCTAssertEqual(Set(fetched.map(\.occurrenceIndex)), [0, 1])
    }
}
