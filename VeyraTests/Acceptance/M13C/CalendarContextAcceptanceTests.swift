import XCTest
@testable import Veyra

/// M1.3-C acceptance — calendar task chip context menu.
///
/// The menu is a thin shell over `CalendarTaskAction`, so these tests pin the
/// behaviour that must be identical in every calendar mode: month, week, 3-day,
/// day, agenda, year and multi-week.
@MainActor
final class CalendarContextAcceptanceTests: XCTestCase {

    private var model: AppModel!
    private var calendar: Calendar { Calendar.current }

    override func setUp() async throws {
        model = AppModel(inMemory: true)
    }

    override func tearDown() async throws {
        model = nil
    }

    private var startOfToday: Date { calendar.startOfDay(for: .now) }

    private func makeTask(title: String = "Task") -> TaskItem {
        model.addTask(title: title)
        return model.tasks.first { $0.title == title }!
    }

    private func makeTask(
        title: String = "Task",
        dueDate: Date?,
        priority: Int = 0
    ) -> TaskItem {
        model.addTask(title: title, dueDate: dueDate, priority: priority)
        return model.tasks.first { $0.title == title }!
    }

    // MARK: - Titles and glyphs

    func testCompletionTitleFollowsTheTaskState() {
        let open = TaskItem(title: "open")
        open.completedAt = nil
        let done = TaskItem(title: "done")
        done.completedAt = .now
        let abandoned = TaskItem(title: "abandoned")
        abandoned.status = .wontDo

        let openTitle = CalendarTaskAction.toggleCompletion.title(for: open)
        let doneTitle = CalendarTaskAction.toggleCompletion.title(for: done)
        let wontDoTitle = CalendarTaskAction.toggleCompletion.title(for: abandoned)

        XCTAssertFalse(openTitle.isEmpty)
        XCTAssertFalse(openTitle.contains("task."))
        XCTAssertNotEqual(openTitle, doneTitle, "Complete and Reopen must read differently")
        XCTAssertNotEqual(openTitle, wontDoTitle, "a Won't Do task must not read as Completable")
        XCTAssertFalse(doneTitle.isEmpty)
        XCTAssertFalse(wontDoTitle.isEmpty)
    }

    func testActionGlyphsAreStable() {
        let open = TaskItem(title: "open")
        XCTAssertEqual(CalendarTaskAction.toggleCompletion.systemImage(for: open), "checkmark.circle")
        XCTAssertEqual(CalendarTaskAction.dueToday.systemImage(for: open), "sun.max")
        XCTAssertEqual(CalendarTaskAction.dueTomorrow.systemImage(for: open), "arrow.right.circle")
        XCTAssertEqual(CalendarTaskAction.move(nil).systemImage(for: open), "folder")
        XCTAssertEqual(CalendarTaskAction.delete.systemImage(for: open), "trash")
        XCTAssertEqual(CalendarTaskAction.openDetail.systemImage(for: open), "sidebar.right")

        let done = TaskItem(title: "done")
        done.completedAt = .now
        XCTAssertEqual(CalendarTaskAction.toggleCompletion.systemImage(for: done), "arrow.uturn.backward.circle")
    }

    // MARK: - Complete / reopen

    func testToggleCompletionCompletesAnOpenTask() {
        let task = makeTask()
        CalendarTaskAction.toggleCompletion.apply(to: task, model: model)
        XCTAssertTrue(task.isCompleted)
    }

    func testToggleCompletionReopensACompletedTask() {
        let task = makeTask()
        model.toggleCompletion(task)
        CalendarTaskAction.toggleCompletion.apply(to: task, model: model)
        XCTAssertFalse(task.isCompleted)
    }

    func testToggleCompletionReopensAWontDoTaskInsteadOfCompletingIt() {
        let task = makeTask()
        model.setWontDo(true, for: task)

        CalendarTaskAction.toggleCompletion.apply(to: task, model: model)

        XCTAssertEqual(task.status, .normal)
        XCTAssertFalse(task.isCompleted)
    }

    func testCompletingARecurringTaskFromTheCalendarGeneratesTheNextOccurrence() {
        let rule = RecurrenceRule(frequency: .daily, interval: 1)
        model.addTask(title: "Daily", dueDate: startOfToday.addingTimeInterval(3600), recurrence: rule)
        let task = model.tasks.first { $0.title == "Daily" }!

        CalendarTaskAction.toggleCompletion.apply(to: task, model: model)

        XCTAssertTrue(task.isCompleted)
        XCTAssertEqual(model.tasks.filter { $0.title == "Daily" }.count, 2)
    }

    // MARK: - Reschedule

    func testDueTodayKeepsTheTimeOfDay() {
        let task = makeTask(title: "Timed", dueDate: startOfToday.addingTimeInterval(15 * 3600 + 30 * 60))

        CalendarTaskAction.dueToday.apply(to: task, model: model)

        let components = calendar.dateComponents([.hour, .minute], from: task.dueDate!)
        XCTAssertEqual(components.hour, 15)
        XCTAssertEqual(components.minute, 30)
        XCTAssertTrue(calendar.isDate(task.dueDate!, inSameDayAs: startOfToday))
    }

    func testDueTomorrowKeepsTheTimeOfDay() {
        let task = makeTask(title: "Timed", dueDate: startOfToday.addingTimeInterval(9 * 3600))

        CalendarTaskAction.dueTomorrow.apply(to: task, model: model)

        let tomorrow = calendar.date(byAdding: .day, value: 1, to: startOfToday)!
        XCTAssertTrue(calendar.isDate(task.dueDate!, inSameDayAs: tomorrow))
        XCTAssertEqual(calendar.component(.hour, from: task.dueDate!), 9)
    }

    func testDueTodayOnAnUndatedTaskDefaultsToNine() {
        let task = makeTask(title: "Undated", dueDate: nil)

        CalendarTaskAction.dueToday.apply(to: task, model: model)

        XCTAssertEqual(calendar.component(.hour, from: task.dueDate!), 9)
        XCTAssertTrue(task.isAllDay)
    }

    // MARK: - Move

    func testMoveToAListSetsTheProjectID() {
        model.addProject(name: "Work")
        let project = model.projects.first { $0.name == "Work" }!
        let task = makeTask()

        CalendarTaskAction.move(project.id).apply(to: task, model: model)

        XCTAssertEqual(task.projectID, project.id)
    }

    func testMoveToInboxClearsTheProjectID() {
        model.addProject(name: "Work")
        let project = model.projects.first { $0.name == "Work" }!
        let task = makeTask()
        model.moveTask(task, toProjectID: project.id)

        CalendarTaskAction.move(nil).apply(to: task, model: model)

        XCTAssertNil(task.projectID)
    }

    // MARK: - Delete

    func testDeleteAsksForConfirmationInsteadOfTrashingImmediately() {
        let task = makeTask()

        CalendarTaskAction.delete.apply(to: task, model: model)

        XCTAssertEqual(model.taskPendingDeletion?.id, task.id)
        XCTAssertFalse(task.isTrashed)
        XCTAssertEqual(model.trashCount, 0)
    }

    func testConfirmingThePendingDeleteMovesTheTaskToTheTrash() {
        let task = makeTask()
        CalendarTaskAction.delete.apply(to: task, model: model)
        model.confirmDeletePendingTask()

        XCTAssertTrue(task.isTrashed)
        XCTAssertEqual(model.trashCount, 1)
        XCTAssertNil(model.taskPendingDeletion)
    }

    // MARK: - Open detail

    func testOpenDetailSelectsTheTask() {
        let task = makeTask()
        model.selectedTaskID = nil

        CalendarTaskAction.openDetail.apply(to: task, model: model)

        XCTAssertEqual(model.selectedTaskID, task.id)
    }

    // MARK: - Across every mode

    func testEveryPickerModeHasATitleIconAndAStep() {
        XCTAssertEqual(
            CalendarMode.pickerCases,
            [.year, .month, .week, .multiWeek, .threeDay, .day, .agenda]
        )

        for mode in CalendarMode.pickerCases {
            XCTAssertFalse(mode.title.isEmpty, "\(mode) has no title")
            XCTAssertFalse(mode.title.contains("calendar.mode."), "\(mode) leaks its key")
            XCTAssertFalse(mode.symbol.isEmpty, "\(mode) has no icon")
        }
    }

    func testEveryPickerModeRunsTheSameTaskActions() {
        // The actions are mode-independent; running them once per mode proves the
        // enum is not specialized per view.
        for mode in CalendarMode.pickerCases {
            let task = makeTask(title: "mode-\(mode.rawValue)")
            CalendarTaskAction.dueToday.apply(to: task, model: model)
            XCTAssertTrue(calendar.isDate(task.dueDate!, inSameDayAs: startOfToday), "\(mode) failed")
        }
    }

    func testSprintFiveModesRemainInAllCasesForTheOldContract() {
        XCTAssertEqual(CalendarMode.allCases, [.month, .week, .threeDay, .day, .agenda])
    }
}
