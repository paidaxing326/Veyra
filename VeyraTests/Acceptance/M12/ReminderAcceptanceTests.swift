import SwiftData
import UserNotifications
import XCTest
@testable import Veyra

/// M1.2 acceptance: `reminderMinutesBefore` persists and drives the local
/// notification schedule (PRD P0-12).
///
/// These tests exercise the scheduling decision and the stable request identifier.
/// They do not require notification authorization: `UNUserNotificationCenter.add`
/// stores a pending request even when the user has not granted permission yet.
@MainActor
final class ReminderAcceptanceTests: XCTestCase {
    private func identifier(_ id: UUID, _ index: Int) -> String {
        "task.\(id.uuidString).\(index)"
    }

    private func pending() async -> [UNNotificationRequest] {
        await UNUserNotificationCenter.current().pendingNotificationRequests()
    }

    override func tearDown() async throws {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
    }

    func testReminderMinutesPersistAcrossStore() throws {
        let model = AppModel(inMemory: true)
        model.addTask(
            title: "Dentist",
            dueDate: .now.addingTimeInterval(7_200),
            reminderMinutesBefore: 30
        )

        XCTAssertEqual(model.tasks.first?.reminderMinutesBefore, 30)

        let context = ModelContext(model.container)
        let fetched = try context.fetch(FetchDescriptor<TaskItem>())
        XCTAssertEqual(fetched.first?.reminderMinutesBefore, 30, "reminder offset must reach the store")
    }

    func testNoReminderByDefault() throws {
        let model = AppModel(inMemory: true)
        model.addTask(title: "No reminder")

        XCTAssertNil(model.tasks.first?.reminderMinutesBefore)
    }

    func testClearingReminderRemovesTheOffset() {
        let model = AppModel(inMemory: true)
        model.addTask(
            title: "Reminded",
            dueDate: .now.addingTimeInterval(7_200),
            reminderMinutesBefore: 15
        )
        let task = model.tasks[0]

        model.setReminder(nil, for: task)

        XCTAssertNil(task.reminderMinutesBefore, "clearing a reminder must clear the stored offset")
        XCTAssertNotNil(task.modifiedAt)
    }

    func testIdentifierIsStablePerTaskAndOccurrence() async throws {
        let taskID = UUID()
        // Due in 3h with a 30 minute reminder -> fires in 2h30m (in the future).
        let due = Date.now.addingTimeInterval(3 * 3_600)

        await ReminderService.shared.schedule(
            taskID: taskID, title: "Standup", dueDate: due,
            minutesBefore: 30, isAllDay: false, occurrenceIndex: 0
        )

        var requests = await pending()
        XCTAssertEqual(
            requests.filter { $0.identifier == identifier(taskID, 0) }.count,
            1,
            "one pending request per task + occurrence"
        )

        // Re-scheduling the same occurrence must overwrite, not duplicate.
        await ReminderService.shared.schedule(
            taskID: taskID, title: "Standup", dueDate: due,
            minutesBefore: 10, isAllDay: false, occurrenceIndex: 0
        )
        requests = await pending()
        XCTAssertEqual(
            requests.filter { $0.identifier.hasPrefix("task.\(taskID.uuidString).") }.count,
            1,
            "re-scheduling the same occurrence replaces the previous request"
        )

        // A different occurrence is a different request.
        await ReminderService.shared.schedule(
            taskID: taskID, title: "Standup", dueDate: due,
            minutesBefore: 10, isAllDay: false, occurrenceIndex: 1
        )
        requests = await pending()
        XCTAssertEqual(
            requests.filter { $0.identifier.hasPrefix("task.\(taskID.uuidString).") }.count,
            2,
            "each occurrence owns its own identifier"
        )

        ReminderService.shared.cancel(taskID: taskID, occurrenceIndex: 0)
        requests = await pending()
        XCTAssertFalse(requests.contains { $0.identifier == identifier(taskID, 0) })
        XCTAssertTrue(requests.contains { $0.identifier == identifier(taskID, 1) })
    }

    func testReminderInThePastIsNotScheduled() async throws {
        let taskID = UUID()

        await ReminderService.shared.schedule(
            taskID: taskID, title: "Past", dueDate: Date.now.addingTimeInterval(-3_600),
            minutesBefore: 0, isAllDay: false, occurrenceIndex: 0
        )

        let requests = await pending()
        XCTAssertFalse(
            requests.contains { $0.identifier == identifier(taskID, 0) },
            "a fire date in the past must not create a pending request"
        )
    }

    func testCancelAllClearsEveryOccurrence() async throws {
        let taskID = UUID()
        let due = Date.now.addingTimeInterval(3 * 3_600)

        for index in 0..<3 {
            await ReminderService.shared.schedule(
                taskID: taskID, title: "T", dueDate: due,
                minutesBefore: 10, isAllDay: false, occurrenceIndex: index
            )
        }
        var requests = await pending()
        XCTAssertEqual(requests.filter { $0.identifier.hasPrefix("task.\(taskID.uuidString).") }.count, 3)

        await ReminderService.shared.cancelAll(taskID: taskID)

        requests = await pending()
        XCTAssertTrue(requests.allSatisfy { !$0.identifier.hasPrefix("task.\(taskID.uuidString).") })
    }

    func testNegativeOffsetIsRejected() async throws {
        let taskID = UUID()

        await ReminderService.shared.schedule(
            taskID: taskID, title: "Bad", dueDate: .now.addingTimeInterval(3_600),
            minutesBefore: -5, isAllDay: false, occurrenceIndex: 0
        )

        let requests = await pending()
        XCTAssertFalse(requests.contains { $0.identifier == identifier(taskID, 0) })
    }
}
