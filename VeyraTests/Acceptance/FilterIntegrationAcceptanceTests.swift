import XCTest
@testable import Veyra

/// Acceptance: the sidebar selection drives `AppModel.filteredTasks` end to end.
/// These tests use real "now" because `AppModel` filters against `Date.now`.
@MainActor
final class FilterIntegrationAcceptanceTests: XCTestCase {
    private func dayOffset(_ days: Int, hour: Int = 12) -> Date {
        let base = Calendar.current.startOfDay(for: .now)
        let day = Calendar.current.date(byAdding: .day, value: days, to: base)!
        return Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: day)!
    }

    func testTodaySelectionIncludesOverdueTasks() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Overdue", dueDate: dayOffset(-1))
        model.addTask(title: "Today", dueDate: dayOffset(0))
        model.addTask(title: "Tomorrow", dueDate: dayOffset(1))

        model.selection = .today

        XCTAssertEqual(Set(model.filteredTasks.map(\.title)), ["Overdue", "Today"])
    }

    func testUpcomingSelectionExcludesTodayAndOverdue() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Overdue", dueDate: dayOffset(-1))
        model.addTask(title: "Today", dueDate: dayOffset(0))
        model.addTask(title: "Tomorrow", dueDate: dayOffset(1))
        model.addTask(title: "Next week", dueDate: dayOffset(8))

        model.selection = .upcoming

        XCTAssertEqual(Set(model.filteredTasks.map(\.title)), ["Tomorrow"])
    }

    func testSearchTextOverridesTheSidebarSelection() {
        let model = AppModel(inMemory: true)
        model.addProject(name: "Work")
        let project = model.projects[0]
        model.addTask(title: "Quarterly report", notes: "attach slides", projectID: project.id)
        model.addTask(title: "Buy milk", notes: "report back later")
        model.addTask(title: "Unrelated", tags: ["report"])

        model.selection = .project(project.id)
        model.searchText = "report"

        XCTAssertEqual(
            Set(model.filteredTasks.map(\.title)),
            ["Quarterly report", "Buy milk", "Unrelated"]
        )
    }

    func testSearchExcludesCompletedTasks() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Report open", notes: "report")
        model.addTask(title: "Report done", notes: "report")

        let done = model.tasks.first { $0.title == "Report done" }!
        model.toggleCompletion(done)

        model.searchText = "report"

        XCTAssertEqual(model.filteredTasks.map(\.title), ["Report open"])
    }

    func testClearingSearchRestoresTheSidebarFilter() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Inbox task")

        model.searchText = "nothing matches"
        XCTAssertTrue(model.filteredTasks.isEmpty)

        model.searchText = ""
        XCTAssertEqual(model.filteredTasks.map(\.title), ["Inbox task"])
    }
}
