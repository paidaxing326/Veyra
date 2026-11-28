import UserNotifications
import XCTest
@testable import Veyra

/// M1.3-B P0-1: a Won't Do task must never hold a pending reminder.
///
/// REQ-TASK-007: abandoning a task is a terminal state. It must not fire on the mark,
/// on the next launch (`syncReminders`), or on any later refresh. The gate lives in
/// `AppModel.canScheduleReminders(for:)` so the rule is encoded once.
@MainActor
final class WontDoReminderM13BTests: XCTestCase {
    override func tearDown() async throws {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
    }

    private func pendingIdentifiers(for taskID: UUID) async -> [String] {
        let prefix = "task.\(taskID.uuidString)."
        return await UNUserNotificationCenter.current()
            .pendingNotificationRequests()
            .map(\.identifier)
            .filter { $0.hasPrefix(prefix) }
    }

    // MARK: - The gate

    func testGateAcceptsAnOpenTask() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Open", dueDate: .now, reminderOffsets: [0])
        XCTAssertTrue(model.canScheduleReminders(for: model.tasks[0]))
    }

    func testGateRejectsAWontDoTask() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Dropped", dueDate: .now, reminderOffsets: [0])
        let task = model.tasks[0]
        model.setWontDo(true, for: task)

        XCTAssertFalse(model.canScheduleReminders(for: task))
    }

    func testGateRejectsATrashedTask() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Deleted", dueDate: .now, reminderOffsets: [0])
        let task = model.tasks[0]
        model.softDeleteTask(task)

        XCTAssertFalse(model.canScheduleReminders(for: task))
    }

    func testGateRejectsACompletedTask() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Done", dueDate: .now, reminderOffsets: [0])
        let task = model.tasks[0]
        model.toggleCompletion(task)

        XCTAssertFalse(model.canScheduleReminders(for: task))
    }

    // MARK: - Marking

    func testSetWontDoCancelsEveryPendingReminder() async throws {
        let model = AppModel(inMemory: true)
        model.addTask(
            title: "Dropped",
            dueDate: .now.addingTimeInterval(3_600),
            reminderOffsets: [30, 0]
        )
        let task = model.tasks[0]
        // Schedule directly so the test does not race the model's async scheduling Task.
        await ReminderService.shared.schedule(
            taskID: task.id,
            title: task.title,
            dueDate: task.dueDate!,
            offsets: [30, 0],
            isAllDay: false,
            occurrenceIndex: task.occurrenceIndex
        )
        let before = await pendingIdentifiers(for: task.id)
        XCTAssertFalse(before.isEmpty, "control: the reminder must exist first")

        model.setWontDo(true, for: task)

        // `cancel` removes known identifiers synchronously; the sweep is async.
        try await Task.sleep(for: .milliseconds(200))
        let after = await pendingIdentifiers(for: task.id)
        XCTAssertTrue(after.isEmpty, "REQ-TASK-007: no reminder may survive")
    }

    func testMarkingWontDoCancelsAStaleOccurrenceIndex() async throws {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Dropped", dueDate: .now.addingTimeInterval(3_600), reminderOffsets: [0])
        let task = model.tasks[0]
        // Simulate a request scheduled under an older occurrence index.
        await ReminderService.shared.schedule(
            taskID: task.id,
            title: task.title,
            dueDate: task.dueDate!,
            offsets: [0],
            isAllDay: false,
            occurrenceIndex: 7
        )

        model.setWontDo(true, for: task)

        try await Task.sleep(for: .milliseconds(200))
        let after = await pendingIdentifiers(for: task.id)
        XCTAssertTrue(after.isEmpty, "every occurrence must be swept")
    }

    // MARK: - Scheduling paths

    func testScheduleReminderIfNeededIgnoresAWontDoTask() async throws {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Dropped", dueDate: .now.addingTimeInterval(3_600), reminderOffsets: [0])
        let task = model.tasks[0]
        model.setWontDo(true, for: task)

        model.scheduleReminderIfNeeded(for: task)
        try await Task.sleep(for: .milliseconds(200))

        let identifiers = await pendingIdentifiers(for: task.id)
        XCTAssertTrue(identifiers.isEmpty)
    }

    func testSyncRemindersIgnoresAWontDoTask() async throws {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Dropped", dueDate: .now.addingTimeInterval(3_600), reminderOffsets: [0])
        let task = model.tasks[0]
        model.setWontDo(true, for: task)

        await model.syncReminders()
        try await Task.sleep(for: .milliseconds(200))

        let identifiers = await pendingIdentifiers(for: task.id)
        XCTAssertTrue(identifiers.isEmpty)
    }

    func testSyncRemindersIgnoresATrashedTask() async throws {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Deleted", dueDate: .now.addingTimeInterval(3_600), reminderOffsets: [0])
        let task = model.tasks[0]
        model.softDeleteTask(task)

        await model.syncReminders()
        try await Task.sleep(for: .milliseconds(200))

        let identifiers = await pendingIdentifiers(for: task.id)
        XCTAssertTrue(identifiers.isEmpty)
    }

    // MARK: - Reopening

    func testReopenReschedulesTheReminder() async throws {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Dropped", dueDate: .now.addingTimeInterval(3_600), reminderOffsets: [0])
        let task = model.tasks[0]
        model.setWontDo(true, for: task)
        try await Task.sleep(for: .milliseconds(100))

        model.setWontDo(false, for: task)
        try await Task.sleep(for: .milliseconds(300))

        XCTAssertTrue(model.canScheduleReminders(for: task))
        let restored = await pendingIdentifiers(for: task.id)
        XCTAssertFalse(
            restored.isEmpty,
            "reopening must put the reminder back (REQ-TASK-007 reopen path)"
        )
    }

    func testReopenWithoutADueDateDoesNotCrash() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "No date")
        let task = model.tasks[0]
        model.setWontDo(true, for: task)

        model.setWontDo(false, for: task)

        XCTAssertEqual(task.status, .normal)
    }

    // MARK: - Repeat

    func testSkipOccurrenceCancelsTheReminderOfTheOldOccurrence() async throws {
        let model = AppModel(inMemory: true)
        model.addTask(
            title: "Daily",
            dueDate: .now.addingTimeInterval(3_600),
            recurrence: RecurrenceRule(frequency: .daily),
            reminderOffsets: [0]
        )
        let task = model.tasks[0]
        await ReminderService.shared.schedule(
            taskID: task.id,
            title: task.title,
            dueDate: task.dueDate!,
            offsets: [0],
            isAllDay: false,
            occurrenceIndex: task.occurrenceIndex
        )
        let oldIndex = task.occurrenceIndex

        XCTAssertTrue(model.skipOccurrence(of: task))
        try await Task.sleep(for: .milliseconds(200))

        let stale = ReminderService.baseIdentifier(taskID: task.id, occurrenceIndex: oldIndex)
        let identifiers = await UNUserNotificationCenter.current()
            .pendingNotificationRequests()
            .map(\.identifier)
        XCTAssertFalse(identifiers.contains(stale), "the skipped occurrence must not keep firing")
    }
}
