import SwiftData
import UserNotifications
import XCTest
@testable import Veyra

/// M1.3-A A6: one notification per reminder offset, with stable identifiers.
@MainActor
final class MultipleReminderM13Tests: XCTestCase {
    private func pending() async -> [UNNotificationRequest] {
        await UNUserNotificationCenter.current().pendingNotificationRequests()
    }

    private func offsetID(_ id: UUID, occurrence: Int = 0, offset: Int) -> String {
        "task.\(id.uuidString).\(occurrence).r\(offset)"
    }

    override func tearDown() async throws {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
    }

    // MARK: - Fire date math

    func testAllDayReminderAnchorsToNineAM() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        let due = calendar.date(from: DateComponents(year: 2026, month: 12, day: 25))!

        let onTime = try XCTUnwrap(
            ReminderService.fireDate(dueDate: due, minutesBefore: 0, isAllDay: true, now: .distantPast, calendar: calendar)
        )
        XCTAssertEqual(calendar.component(.hour, from: onTime), 9)
        XCTAssertEqual(calendar.component(.minute, from: onTime), 0)

        let oneHourBefore = try XCTUnwrap(
            ReminderService.fireDate(dueDate: due, minutesBefore: 60, isAllDay: true, now: .distantPast, calendar: calendar)
        )
        XCTAssertEqual(calendar.component(.hour, from: oneHourBefore), 8)
    }

    func testTimedReminderAnchorsToTheDueDate() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        let due = calendar.date(from: DateComponents(year: 2026, month: 12, day: 25, hour: 14, minute: 30))!

        let fire = try XCTUnwrap(
            ReminderService.fireDate(dueDate: due, minutesBefore: 30, isAllDay: false, now: .distantPast, calendar: calendar)
        )
        XCTAssertEqual(calendar.component(.hour, from: fire), 14)
        XCTAssertEqual(calendar.component(.minute, from: fire), 0)
    }

    func testNegativeOffsetProducesNoFireDate() {
        XCTAssertNil(
            ReminderService.fireDate(dueDate: .now, minutesBefore: -1, isAllDay: false, now: .distantPast)
        )
    }

    func testPastFireDateIsRejected() {
        XCTAssertNil(
            ReminderService.fireDate(
                dueDate: .now.addingTimeInterval(-3_600),
                minutesBefore: 0,
                isAllDay: false,
                now: .now
            )
        )
    }

    // MARK: - Identifier stability

    func testIdentifierIncludesTaskOccurrenceAndOffset() {
        let id = UUID()

        XCTAssertEqual(ReminderService.baseIdentifier(taskID: id, occurrenceIndex: 0), "task.\(id.uuidString).0")
        XCTAssertEqual(
            ReminderService.offsetIdentifier(taskID: id, occurrenceIndex: 2, offset: 30),
            "task.\(id.uuidString).2.r30"
        )
        XCTAssertEqual(
            ReminderService.offsetIdentifier(taskID: id, occurrenceIndex: 2, offset: 30),
            ReminderService.offsetIdentifier(taskID: id, occurrenceIndex: 2, offset: 30),
            "identifiers must be stable for the same input"
        )
    }

    func testOneRequestPerOffset() async {
        let id = UUID()
        // 48h out so the 1440-minute offset is comfortably in the future.
        let due = Date.now.addingTimeInterval(48 * 3_600)

        await ReminderService.shared.schedule(
            taskID: id, title: "Standup", dueDate: due,
            offsets: [0, 30, 1440], isAllDay: false, occurrenceIndex: 0
        )

        let requests = await pending()
        let mine = requests.filter { $0.identifier.hasPrefix("task.\(id.uuidString).") }
        XCTAssertEqual(mine.count, 3, "one pending request per offset")
        XCTAssertTrue(mine.contains { $0.identifier == offsetID(id, offset: 0) })
        XCTAssertTrue(mine.contains { $0.identifier == offsetID(id, offset: 30) })
        XCTAssertTrue(mine.contains { $0.identifier == offsetID(id, offset: 1440) })
    }

    func testPastOffsetsAreSkippedWithoutLosingTheRest() async {
        let id = UUID()
        // Due in 1 hour: the 120-minute reminder is already in the past.
        let due = Date.now.addingTimeInterval(3_600)

        await ReminderService.shared.schedule(
            taskID: id, title: "Soon", dueDate: due,
            offsets: [0, 30, 120], isAllDay: false, occurrenceIndex: 0
        )

        let requests = await pending()
        let mine = requests.filter { $0.identifier.hasPrefix("task.\(id.uuidString).") }
        XCTAssertEqual(mine.count, 2, "only the two future offsets are scheduled")
        XCTAssertTrue(mine.contains { $0.identifier == offsetID(id, offset: 0) })
        XCTAssertTrue(mine.contains { $0.identifier == offsetID(id, offset: 30) })
        XCTAssertFalse(mine.contains { $0.identifier == offsetID(id, offset: 120) })
    }

    func testDuplicateAndNegativeOffsetsCollapse() async {
        let id = UUID()
        let due = Date.now.addingTimeInterval(24 * 3_600)

        await ReminderService.shared.schedule(
            taskID: id, title: "Dedupe", dueDate: due,
            offsets: [10, 10, 30, -5], isAllDay: false, occurrenceIndex: 0
        )

        let mine = await pending().filter { $0.identifier.hasPrefix("task.\(id.uuidString).") }
        XCTAssertEqual(mine.count, 2, "duplicates and negatives must not create extra requests")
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

        let mine = await pending().filter { $0.identifier.hasPrefix("task.\(id.uuidString).") }
        XCTAssertEqual(mine.map(\.identifier), [offsetID(id, offset: 60)])
    }

    func testCancelOccurrenceClearsEveryOffset() async {
        let id = UUID()
        let due = Date.now.addingTimeInterval(24 * 3_600)

        await ReminderService.shared.schedule(
            taskID: id, title: "T", dueDate: due,
            offsets: [0, 30, 60], isAllDay: false, occurrenceIndex: 0
        )
        await ReminderService.shared.schedule(
            taskID: id, title: "T", dueDate: due,
            offsets: [15], isAllDay: false, occurrenceIndex: 1
        )

        ReminderService.shared.cancel(taskID: id, occurrenceIndex: 0)

        let requests = await pending()
        XCTAssertTrue(requests.allSatisfy { $0.identifier != offsetID(id, offset: 0) })
        XCTAssertTrue(requests.allSatisfy { $0.identifier != offsetID(id, offset: 30) })
        XCTAssertTrue(requests.allSatisfy { $0.identifier != offsetID(id, offset: 60) })
        XCTAssertTrue(
            requests.contains { $0.identifier == offsetID(id, occurrence: 1, offset: 15) },
            "cancelling occurrence 0 must not touch occurrence 1"
        )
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
        var mine = await pending().filter { $0.identifier.hasPrefix("task.\(id.uuidString).") }
        XCTAssertEqual(mine.count, 6)

        await ReminderService.shared.cancelAll(taskID: id)

        mine = await pending().filter { $0.identifier.hasPrefix("task.\(id.uuidString).") }
        XCTAssertTrue(mine.isEmpty)
    }

    func testLegacySingleReminderStillUsesTheBaseIdentifier() async {
        let id = UUID()
        let due = Date.now.addingTimeInterval(24 * 3_600)

        await ReminderService.shared.schedule(
            taskID: id, title: "Legacy", dueDate: due,
            minutesBefore: 30, isAllDay: false, occurrenceIndex: 0
        )

        let requests = await pending()
        XCTAssertTrue(requests.contains { $0.identifier == "task.\(id.uuidString).0" })
        XCTAssertFalse(requests.contains { $0.identifier == offsetID(id, offset: 30) })
    }

    // MARK: - Through AppModel

    func testSetReminderOffsetsPersistsAndSchedules() async throws {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Dentist", dueDate: .now.addingTimeInterval(24 * 3_600))
        let task = model.tasks[0]

        model.setReminderOffsets([1440, 60, 10], for: task)

        XCTAssertEqual(task.reminderOffsets, [10, 60, 1440], "offsets are sorted")
        XCTAssertEqual(task.reminderMinutesBefore, 10, "the legacy column mirrors the earliest reminder")

        let context = ModelContext(model.container)
        let stored = try XCTUnwrap(context.fetch(FetchDescriptor<TaskItem>()).first)
        XCTAssertEqual(stored.reminderOffsets, [10, 60, 1440])
    }

    func testClearingAllReminderOffsetsRemovesEveryRequest() async {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Dentist", dueDate: .now.addingTimeInterval(24 * 3_600))
        let task = model.tasks[0]

        await ReminderService.shared.schedule(
            taskID: task.id, title: task.title, dueDate: task.dueDate!,
            offsets: [0, 30], isAllDay: false, occurrenceIndex: 0
        )
        model.setReminderOffsets([], for: task)

        XCTAssertTrue(task.reminderOffsets.isEmpty)
        XCTAssertNil(task.reminderMinutesBefore)

        let requests = await pending()
        XCTAssertTrue(requests.allSatisfy { !$0.identifier.hasPrefix("task.\(task.id.uuidString).") })
    }

    func testCompletingTheTaskCancelsAllItsReminders() async {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Dentist", dueDate: .now.addingTimeInterval(24 * 3_600), reminderOffsets: [0, 30])
        let task = model.tasks[0]

        await ReminderService.shared.schedule(
            taskID: task.id, title: task.title, dueDate: task.dueDate!,
            offsets: [0, 30], isAllDay: false, occurrenceIndex: 0
        )
        model.toggleCompletion(task)

        let requests = await pending()
        XCTAssertTrue(requests.allSatisfy { !$0.identifier.hasPrefix("task.\(task.id.uuidString).") })
    }
}
