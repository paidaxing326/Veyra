import SwiftData
import UserNotifications
import XCTest
@testable import Veyra

/// M1.3-A A6 acceptance: multiple reminders behave like a product feature.
/// REQ-REM-001 / REQ-REM-002.
@MainActor
final class M13ReminderAcceptanceTests: XCTestCase {

    private func pending() async -> [UNNotificationRequest] {
        await UNUserNotificationCenter.current().pendingNotificationRequests()
    }

    private func mine(_ id: UUID) async -> [UNNotificationRequest] {
        await pending().filter { $0.identifier.hasPrefix("task.\(id.uuidString).") }
    }

    override func tearDown() async throws {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
    }

    // MARK: - Fire-date math

    func testAllDayReminderAnchorsToLocalNineAM() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        let due = calendar.date(from: DateComponents(year: 2026, month: 12, day: 25))!

        let onTime = try XCTUnwrap(
            ReminderService.fireDate(
                dueDate: due, minutesBefore: 0, isAllDay: true,
                now: .distantPast, calendar: calendar
            )
        )
        XCTAssertEqual(calendar.component(.hour, from: onTime), 9)
        XCTAssertEqual(calendar.component(.minute, from: onTime), 0)

        let dayBefore = try XCTUnwrap(
            ReminderService.fireDate(
                dueDate: due, minutesBefore: 1_440, isAllDay: true,
                now: .distantPast, calendar: calendar
            )
        )
        XCTAssertEqual(calendar.component(.hour, from: dayBefore), 9)
        XCTAssertEqual(calendar.component(.day, from: dayBefore), 24)
    }

    // MARK: - One request per offset

    func testOneRequestPerOffsetWithStableIdentifiers() async {
        let id = UUID()
        let due = Date.now.addingTimeInterval(48 * 3_600)

        await ReminderService.shared.schedule(
            taskID: id, title: "Standup", dueDate: due,
            offsets: [0, 30, 1_440], isAllDay: false, occurrenceIndex: 0
        )

        let requests = await mine(id)
        XCTAssertEqual(requests.count, 3, "REQ-REM-002 AC-1: every offset must produce a request")
        XCTAssertTrue(requests.contains { $0.identifier == "task.\(id.uuidString).0.r0" })
        XCTAssertTrue(requests.contains { $0.identifier == "task.\(id.uuidString).0.r30" })
        XCTAssertTrue(requests.contains { $0.identifier == "task.\(id.uuidString).0.r1440" })
    }

    func testPastOffsetsAreSkippedWithoutLosingTheRest() async {
        let id = UUID()
        let due = Date.now.addingTimeInterval(3_600)

        await ReminderService.shared.schedule(
            taskID: id, title: "Soon", dueDate: due,
            offsets: [0, 30, 120], isAllDay: false, occurrenceIndex: 0
        )

        let requests = await mine(id)
        XCTAssertEqual(requests.count, 2, "the already-past offset must be dropped")
        XCTAssertTrue(requests.contains { $0.identifier == "task.\(id.uuidString).0.r0" })
        XCTAssertTrue(requests.contains { $0.identifier == "task.\(id.uuidString).0.r30" })
        XCTAssertFalse(requests.contains { $0.identifier == "task.\(id.uuidString).0.r120" })
    }

    func testReschedulingReplacesThePreviousSet() async {
        let id = UUID()
        let due = Date.now.addingTimeInterval(24 * 3_600)

        await ReminderService.shared.schedule(
            taskID: id, title: "T", dueDate: due,
            offsets: [0, 30], isAllDay: false, occurrenceIndex: 0
        )
        await ReminderService.shared.schedule(
            taskID: id, title: "T", dueDate: due,
            offsets: [60], isAllDay: false, occurrenceIndex: 0
        )

        let requests = await mine(id)
        XCTAssertEqual(requests.map(\.identifier), ["task.\(id.uuidString).0.r60"])
    }

    func testCancelAllClearsEveryOccurrenceAndOffset() async {
        let id = UUID()
        let due = Date.now.addingTimeInterval(24 * 3_600)
        for occurrence in 0..<3 {
            await ReminderService.shared.schedule(
                taskID: id, title: "T", dueDate: due,
                offsets: [0, 30], isAllDay: false, occurrenceIndex: occurrence
            )
        }
        let beforeCancel = await mine(id)
        XCTAssertEqual(beforeCancel.count, 6)

        await ReminderService.shared.cancelAll(taskID: id)

        let afterCancel = await mine(id)
        XCTAssertTrue(afterCancel.isEmpty)
    }

    // MARK: - Through the model

    func testSetReminderOffsetsNormalizesAndPersists() async throws {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Dentist", dueDate: .now.addingTimeInterval(24 * 3_600))
        let task = model.tasks[0]

        model.setReminderOffsets([1_440, 60, 10, 60, -5], for: task)

        XCTAssertEqual(task.reminderOffsets, [10, 60, 1_440], "sorted, unique, negatives dropped")
        XCTAssertEqual(task.reminderMinutesBefore, 10)

        let context = ModelContext(model.container)
        let stored = try XCTUnwrap(context.fetch(FetchDescriptor<TaskItem>()).first)
        XCTAssertEqual(stored.reminderOffsets, [10, 60, 1_440])
    }

    func testCompletingTheTaskCancelsAllItsReminders() async {
        let model = AppModel(inMemory: true)
        model.addTask(
            title: "Dentist",
            dueDate: .now.addingTimeInterval(24 * 3_600),
            reminderOffsets: [0, 30]
        )
        let task = model.tasks[0]
        await ReminderService.shared.schedule(
            taskID: task.id, title: task.title, dueDate: task.dueDate!,
            offsets: [0, 30], isAllDay: false, occurrenceIndex: 0
        )

        model.toggleCompletion(task)

        let remaining = await mine(task.id)
        XCTAssertTrue(remaining.isEmpty, "REQ-REM-001: completing must clear the reminders")
    }

    func testSoftDeleteCancelsTheTaskReminders() async {
        let model = AppModel(inMemory: true)
        model.addTask(
            title: "Dentist",
            dueDate: .now.addingTimeInterval(24 * 3_600),
            reminderOffsets: [0, 30]
        )
        let task = model.tasks[0]
        await ReminderService.shared.schedule(
            taskID: task.id, title: task.title, dueDate: task.dueDate!,
            offsets: [0, 30], isAllDay: false, occurrenceIndex: 0
        )

        model.softDeleteTask(task)

        let remaining = await mine(task.id)
        XCTAssertTrue(remaining.isEmpty, "a trashed task must not keep reminders")
    }
}
