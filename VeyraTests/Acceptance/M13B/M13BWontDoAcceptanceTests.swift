import UserNotifications
import XCTest
@testable import Veyra

/// M1.3-B Workstream C acceptance: Won't Do is a first-class terminal state.
///
/// REQ-TASK-007: hidden from normal lists, shown in Completed, reopenable, no next
/// occurrence, and — the part that must hold across launches — no reminders.
@MainActor
final class M13BWontDoAcceptanceTests: XCTestCase {

    override func tearDown() async throws {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
    }

    func testMarkWontDoHidesFromNormalListsAndShowsInCompleted() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Dropped", dueDate: .now)
        let task = model.tasks[0]

        model.setWontDo(true, for: task)

        XCTAssertEqual(task.status, .wontDo)
        XCTAssertNil(task.completedAt, "Won't Do must not masquerade as completed")
        XCTAssertNotNil(task.wontDoAt)

        for selection in [SidebarSelection.inbox, .today, .upcoming, .all] {
            model.selection = selection
            XCTAssertFalse(model.filteredTasks.contains { $0.id == task.id }, "\(selection)")
        }

        model.selection = .completed
        XCTAssertTrue(model.filteredTasks.contains { $0.id == task.id })
        XCTAssertEqual(model.completedCount, 1)
    }

    func testReopenFromWontDoRestoresTheTaskToNormalLists() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Dropped")
        let task = model.tasks[0]
        model.setWontDo(true, for: task)
        model.selection = .completed

        model.setWontDo(false, for: task)

        XCTAssertEqual(task.status, .normal)
        XCTAssertNil(task.wontDoAt)
        XCTAssertFalse(model.filteredTasks.contains { $0.id == task.id })
        model.selection = .inbox
        XCTAssertTrue(model.filteredTasks.contains { $0.id == task.id })
    }

    func testWontDoDoesNotGenerateTheNextOccurrence() {
        let model = AppModel(inMemory: true)
        model.addTask(
            title: "Daily",
            dueDate: .now,
            recurrence: RecurrenceRule(frequency: .daily)
        )
        let task = model.tasks[0]

        model.setWontDo(true, for: task)

        XCTAssertEqual(model.tasks.count, 1, "Won't Do must not spawn the next occurrence")
    }

    func testCompletedListSortsWontDoByItsOwnTimestamp() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "First")
        model.addTask(title: "Second")
        let first = model.tasks[0]
        let second = model.tasks[1]

        first.wontDoAt = .now.addingTimeInterval(-60)
        second.wontDoAt = .now
        model.selection = .completed

        XCTAssertEqual(model.filteredTasks.count, 2)
        guard let newest = model.filteredTasks.first?.wontDoAt,
              let oldest = model.filteredTasks.last?.wontDoAt else {
            return XCTFail("both Won't Do tasks must carry a timestamp")
        }
        XCTAssertGreaterThan(newest, oldest, "the most recently abandoned task must come first")
    }

    func testWontDoTaskDoesNotMatchTodayOrAllFilters() {
        let snapshot = TaskSnapshot(
            title: "Dropped",
            dueDate: .now,
            wontDoAt: .now
        )

        XCTAssertFalse(TaskFilterEngine.matches(snapshot, filter: .today))
        XCTAssertFalse(TaskFilterEngine.matches(snapshot, filter: .all))
        XCTAssertTrue(TaskFilterEngine.matches(snapshot, filter: .completed))
    }
}
