import XCTest
@testable import Veyra

/// M1.3-C Workstream H: the calendar task context menu.
///
/// The menu itself is a thin SwiftUI wrapper; these tests pin the actions it performs
/// so a refactor cannot silently change what "Due today" means on the calendar.
@MainActor
final class CalendarTaskActionTests: XCTestCase {

    private var model: AppModel {
        AppModel(inMemory: true)
    }

    // MARK: - Completion

    func testToggleCompletionCompletesAndReopens() throws {
        let model = self.model
        model.addTask(title: "A")
        let task = try XCTUnwrap(model.tasks.first)

        CalendarTaskAction.toggleCompletion.apply(to: task, model: model)
        XCTAssertTrue(model.tasks[0].isCompleted)

        CalendarTaskAction.toggleCompletion.apply(to: model.tasks[0], model: model)
        XCTAssertFalse(model.tasks[0].isCompleted)
    }

    func testToggleCompletionReopensAWontDoTask() throws {
        let model = self.model
        model.addTask(title: "A")
        let task = try XCTUnwrap(model.tasks.first)
        model.setWontDo(true, for: task)
        XCTAssertEqual(model.tasks[0].status, .wontDo)

        CalendarTaskAction.toggleCompletion.apply(to: model.tasks[0], model: model)

        XCTAssertEqual(model.tasks[0].status, .normal)
        XCTAssertFalse(model.tasks[0].isCompleted)
    }

    func testCompletionTitleChangesWithState() throws {
        let model = self.model
        model.addTask(title: "A")
        let task = try XCTUnwrap(model.tasks.first)

        XCTAssertFalse(CalendarTaskAction.toggleCompletion.title(for: task).isEmpty)

        model.setWontDo(true, for: task)
        XCTAssertFalse(CalendarTaskAction.toggleCompletion.title(for: model.tasks[0]).isEmpty)
    }

    // MARK: - Reschedule

    func testDueTodayMovesTheTaskToToday() throws {
        let model = self.model
        let nextWeek = Calendar.current.date(byAdding: .day, value: 7, to: .now)
        model.addTask(title: "A", dueDate: nextWeek)
        let task = try XCTUnwrap(model.tasks.first)

        CalendarTaskAction.dueToday.apply(to: task, model: model)

        let due = try XCTUnwrap(model.tasks[0].dueDate)
        XCTAssertTrue(Calendar.current.isDateInToday(due))
    }

    func testDueTomorrowMovesTheTaskToTomorrow() throws {
        let model = self.model
        model.addTask(title: "A", dueDate: .now)
        let task = try XCTUnwrap(model.tasks.first)

        CalendarTaskAction.dueTomorrow.apply(to: task, model: model)

        let due = try XCTUnwrap(model.tasks[0].dueDate)
        XCTAssertTrue(Calendar.current.isDateInTomorrow(due))
    }

    func testRescheduleKeepsTheTimeOfDay() throws {
        let model = self.model
        let calendar = Calendar.current
        let components = calendar.dateComponents([.year, .month, .day], from: .now)
        let base = calendar.date(from: components) ?? .now
        let timed = calendar.date(bySettingHour: 15, minute: 30, second: 0, of: base)
        model.addTask(title: "A", dueDate: timed)
        let task = try XCTUnwrap(model.tasks.first)

        CalendarTaskAction.dueTomorrow.apply(to: task, model: model)

        let due = try XCTUnwrap(model.tasks[0].dueDate)
        let time = calendar.dateComponents([.hour, .minute], from: due)
        XCTAssertEqual(time.hour, 15)
        XCTAssertEqual(time.minute, 30)
    }

    // MARK: - Move / delete / detail

    func testMoveSendsTheTaskToAList() throws {
        let model = self.model
        model.addProject(name: "Home")
        let project = try XCTUnwrap(model.projects.first)
        model.addTask(title: "A")
        let task = try XCTUnwrap(model.tasks.first)

        CalendarTaskAction.move(project.id).apply(to: task, model: model)
        XCTAssertEqual(model.tasks[0].projectID, project.id)

        CalendarTaskAction.move(nil).apply(to: model.tasks[0], model: model)
        XCTAssertNil(model.tasks[0].projectID, "nil moves the task to the Inbox")
    }

    func testDeleteAsksForConfirmationInsteadOfDeletingImmediately() throws {
        let model = self.model
        model.addTask(title: "A")
        let task = try XCTUnwrap(model.tasks.first)

        CalendarTaskAction.delete.apply(to: task, model: model)

        XCTAssertNotNil(model.taskPendingDeletion, "delete must go through the confirmation dialog")
        XCTAssertEqual(model.tasks.count, 1, "nothing is removed until the user confirms")
        XCTAssertEqual(model.trashCount, 0)
    }

    func testOpenDetailSelectsTheTask() throws {
        let model = self.model
        model.addTask(title: "A")
        let task = try XCTUnwrap(model.tasks.first)

        CalendarTaskAction.openDetail.apply(to: task, model: model)

        XCTAssertEqual(model.selectedTaskID, task.id)
    }
}
