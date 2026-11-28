import SwiftData
import XCTest
@testable import Veyra

/// M1.3-A A1: task status, trash fields, task kind and multiple reminders on `TaskItem`.
@MainActor
final class TaskSemanticsM13Tests: XCTestCase {
    func testStatusStartsNormal() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Read")

        let task = model.tasks[0]
        XCTAssertEqual(task.status, .normal)
        XCTAssertEqual(task.statusRaw, 0)
        XCTAssertNil(task.completedAt)
        XCTAssertNil(task.wontDoAt)
        XCTAssertFalse(task.isCompleted)
    }

    func testStatusCompletionWritesCompletedAt() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Read")
        let task = model.tasks[0]

        task.status = .completed

        XCTAssertEqual(task.status, .completed)
        XCTAssertEqual(task.statusRaw, 2)
        XCTAssertNotNil(task.completedAt)
        XCTAssertTrue(task.isCompleted)
        XCTAssertNil(task.wontDoAt)
    }

    func testStatusWontDoIsSeparateFromCompletion() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Read")
        let task = model.tasks[0]

        task.status = .wontDo

        XCTAssertEqual(task.status, .wontDo)
        XCTAssertEqual(task.statusRaw, -1)
        XCTAssertNotNil(task.wontDoAt)
        XCTAssertNil(task.completedAt)
        XCTAssertFalse(task.isCompleted, "Won't Do must not masquerade as completed")
    }

    func testSettingNormalClearsBothTerminalStates() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Read")
        let task = model.tasks[0]

        task.status = .wontDo
        task.status = .normal

        XCTAssertEqual(task.status, .normal)
        XCTAssertNil(task.completedAt)
        XCTAssertNil(task.wontDoAt)
    }

    func testCompletedWinsOverWontDo() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Read")
        let task = model.tasks[0]

        task.wontDoAt = .now
        task.completedAt = .now

        XCTAssertEqual(task.status, .completed, "a completed task is completed even if it was once abandoned")
    }

    func testWontDoIsHiddenFromNormalListsButVisibleInCompleted() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Read")
        model.setWontDo(true, for: model.tasks[0])

        XCTAssertTrue(model.filteredTasks.isEmpty, "Won't Do must leave the normal list")
        XCTAssertEqual(model.completedCount, 1)

        model.selection = .completed
        XCTAssertEqual(model.filteredTasks.count, 1, "Won't Do belongs in the Completed view")
    }

    func testWontDoDoesNotInflateOpenCounts() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Read")
        model.setWontDo(true, for: model.tasks[0])

        XCTAssertEqual(model.inboxCount, 0)
        XCTAssertEqual(model.allCount, 0)
        XCTAssertEqual(model.todayCount, 0)
    }

    func testNewFieldsRoundTripThroughTheStore() throws {
        let model = AppModel(inMemory: true)
        let section = UUID()
        let end = Date.now.addingTimeInterval(3_600)

        model.addTask(
            title: "Spanning task",
            dueDate: end,
            startDate: .now,
            sectionID: section,
            kind: .note,
            reminderOffsets: [10, 1440]
        )

        let context = ModelContext(model.container)
        let stored = try XCTUnwrap(context.fetch(FetchDescriptor<TaskItem>()).first)

        XCTAssertEqual(stored.sectionID, section)
        XCTAssertEqual(stored.kind, .note)
        XCTAssertEqual(stored.kindRaw, "note")
        XCTAssertEqual(stored.reminderOffsets, [10, 1440])
        XCTAssertEqual(stored.effectiveReminderOffsets, [10, 1440])
        XCTAssertNil(stored.deletedAt)
        XCTAssertNil(stored.endDate, "endDate is optional and untouched by this path")
    }

    func testLegacySingleReminderStillSchedules() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Legacy", reminderMinutesBefore: 30)

        let task = model.tasks[0]
        XCTAssertEqual(task.effectiveReminderOffsets, [30])
        XCTAssertEqual(task.reminderOffsets, [30], "the v2 array mirrors the legacy column on insert")
    }

    func testTaskKindDefaultsToText() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Plain")

        XCTAssertEqual(model.tasks[0].kind, .text)
    }

    func testAllTaskKindsRoundTrip() throws {
        let model = AppModel(inMemory: true)
        for kind in TaskKind.allCases {
            model.addTask(title: "kind-\(kind.rawValue)", kind: kind)
        }

        let context = ModelContext(model.container)
        let stored = try context.fetch(FetchDescriptor<TaskItem>())
        XCTAssertEqual(Set(stored.map(\.kind)), Set(TaskKind.allCases))
    }

    func testDeletedTaskIsExcludedFromEveryList() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Trash me")
        model.addTask(title: "Keep me")
        let doomed = model.tasks.first { $0.title == "Trash me" }!

        model.softDeleteTask(doomed)

        XCTAssertEqual(model.filteredTasks.map(\.title), ["Keep me"])
        XCTAssertEqual(model.allCount, 1)
        XCTAssertEqual(model.inboxCount, 1)
        XCTAssertEqual(model.trashCount, 1)
    }

    func testFilterEngineNeverMatchesTrashedTask() {
        let snapshot = TaskSnapshot(title: "Gone", deletedAt: .now)
        for filter in [TaskFilter.all, .inbox, .today, .upcoming(7), .completed, .search("Gone")] {
            XCTAssertFalse(
                TaskFilterEngine.matches(snapshot, filter: filter, includeCompleted: true),
                "\(filter) must not surface a trashed task"
            )
        }
    }
}
