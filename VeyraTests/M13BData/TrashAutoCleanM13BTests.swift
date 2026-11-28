import Foundation
import SwiftData
import XCTest
@testable import Veyra

/// M1.3-B D2.3: Trash auto-clean.
///
/// REQ-TASK-008: the Trash keeps deleted tasks for 30 days, then purges them. The
/// sweep runs during launch, before the first frame, so it cannot stall the UI.
@MainActor
final class TrashAutoCleanM13BTests: XCTestCase {
    private let day: TimeInterval = 24 * 60 * 60

    func testDefaultRetentionIsThirtyDays() {
        XCTAssertEqual(AppModel.trashRetention, 30 * day)
    }

    func testPurgeRemovesOnlyTasksOlderThanTheRetention() throws {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Ancient")
        model.addTask(title: "Recent")
        let ancient = try XCTUnwrap(model.tasks.first { $0.title == "Ancient" })
        let recent = try XCTUnwrap(model.tasks.first { $0.title == "Recent" })
        model.softDeleteTask(ancient)
        model.softDeleteTask(recent)
        ancient.deletedAt = .now.addingTimeInterval(-31 * day)

        let purged = model.purgeTrash(olderThan: 30 * day)

        XCTAssertEqual(purged, 1)
        XCTAssertEqual(model.trashedTasks.map(\.title), ["Recent"])
        XCTAssertFalse(model.tasks.contains { $0.id == ancient.id })
    }

    func testPurgeKeepsTasksExactlyAtTheBoundary() throws {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Boundary")
        let task = try XCTUnwrap(model.tasks.first { $0.title == "Boundary" })
        model.softDeleteTask(task)
        // Exactly 30 days old, measured against the same clock the sweep uses.
        let now = Date.now
        task.deletedAt = now.addingTimeInterval(-30 * day)

        XCTAssertEqual(model.purgeTrash(olderThan: 30 * day, now: now), 0)
        XCTAssertEqual(model.trashCount, 1)
    }

    func testPurgeNeverTouchesActiveTasks() throws {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Active")
        model.addTask(title: "Ancient")
        let ancient = try XCTUnwrap(model.tasks.first { $0.title == "Ancient" })
        model.softDeleteTask(ancient)
        ancient.deletedAt = .now.addingTimeInterval(-90 * day)

        model.purgeTrash(olderThan: 30 * day)

        XCTAssertEqual(model.filteredTasks.map(\.title), ["Active"])
        XCTAssertEqual(model.trashCount, 0)
    }

    func testPurgeIsIdempotent() throws {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Ancient")
        let task = try XCTUnwrap(model.tasks.first { $0.title == "Ancient" })
        model.softDeleteTask(task)
        task.deletedAt = .now.addingTimeInterval(-60 * day)

        XCTAssertEqual(model.purgeTrash(olderThan: 30 * day), 1)
        XCTAssertEqual(model.purgeTrash(olderThan: 30 * day), 0)
        XCTAssertEqual(model.trashCount, 0)
    }

    func testPurgeWithAnEmptyTrashIsANoOp() {
        let model = AppModel(inMemory: true)
        XCTAssertEqual(model.purgeTrash(olderThan: 30 * day), 0)
    }

    func testPurgeRemovesTheJoinRowsOfPurgedTasks() throws {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Ancient", tags: ["gone"])
        let task = try XCTUnwrap(model.tasks.first { $0.title == "Ancient" })
        model.softDeleteTask(task)
        task.deletedAt = .now.addingTimeInterval(-60 * day)
        let id = task.id

        model.purgeTrash(olderThan: 30 * day)

        XCTAssertTrue(model.tagNames(for: id).isEmpty)
        XCTAssertTrue(model.taskTagPairs.isEmpty)
    }

    func testPurgedTasksCannotBeRestored() throws {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Ancient")
        let task = try XCTUnwrap(model.tasks.first { $0.title == "Ancient" })
        model.softDeleteTask(task)
        task.deletedAt = .now.addingTimeInterval(-60 * day)

        model.purgeTrash(olderThan: 30 * day)

        // The row is gone, so a restore has nothing to act on.
        model.restoreTask(task)
        XCTAssertTrue(model.tasks.isEmpty)
    }

    // MARK: - Launch

    /// A store that already contains an expired trashed task is swept when the model
    /// opens it — no user action, no UI stall.
    func testLaunchPurgesExpiredTrash() throws {
        let storeURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("veyra-m13b-trash-\(UUID().uuidString).sqlite")
        defer { try? FileManager.default.removeItem(at: storeURL) }

        let schema = Schema(VeyraSchema.entities)
        let configuration = ModelConfiguration("Veyra", schema: schema, url: storeURL)
        let container = try ModelContainer(for: schema, configurations: [configuration])
        let context = ModelContext(container)
        context.insert(TaskItem(title: "Ancient", deletedAt: .now.addingTimeInterval(-40 * day)))
        context.insert(TaskItem(title: "Recent", deletedAt: .now.addingTimeInterval(-1 * day)))
        try context.save()

        let model = AppModel(inMemory: false, storeURL: storeURL)

        XCTAssertEqual(model.trashedTasks.map(\.title), ["Recent"])
        XCTAssertFalse(model.tasks.contains { $0.title == "Ancient" })
    }

    func testLaunchKeepsTrashThatIsStillInsideTheWindow() throws {
        let storeURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("veyra-m13b-trash-keep-\(UUID().uuidString).sqlite")
        defer { try? FileManager.default.removeItem(at: storeURL) }

        let schema = Schema(VeyraSchema.entities)
        let configuration = ModelConfiguration("Veyra", schema: schema, url: storeURL)
        let container = try ModelContainer(for: schema, configurations: [configuration])
        let context = ModelContext(container)
        context.insert(TaskItem(title: "Recent", deletedAt: .now.addingTimeInterval(-2 * day)))
        try context.save()

        let model = AppModel(inMemory: false, storeURL: storeURL)

        XCTAssertEqual(model.trashedTasks.map(\.title), ["Recent"])
    }

    func testLaunchSweepCanBeDisabled() throws {
        let storeURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("veyra-m13b-trash-off-\(UUID().uuidString).sqlite")
        defer { try? FileManager.default.removeItem(at: storeURL) }

        let schema = Schema(VeyraSchema.entities)
        let configuration = ModelConfiguration("Veyra", schema: schema, url: storeURL)
        let container = try ModelContainer(for: schema, configurations: [configuration])
        let context = ModelContext(container)
        context.insert(TaskItem(title: "Ancient", deletedAt: .now.addingTimeInterval(-40 * day)))
        try context.save()

        let model = AppModel(inMemory: false, storeURL: storeURL, autoPurgeTrash: false)

        XCTAssertEqual(model.trashedTasks.map(\.title), ["Ancient"])
    }
}
