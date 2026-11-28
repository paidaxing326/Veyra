import XCTest
@testable import Veyra

/// M1.2 acceptance: the Completed smart list and the "Show Completed" toggle.
///
/// PRD P0-09: completed tasks appear only in Completed, or in the views where
/// Show Completed is supported (All / search / project / tag) when it is on.
@MainActor
final class CompletedListAcceptanceTests: XCTestCase {
    private func makeModel() -> AppModel { AppModel(inMemory: true) }

    private func addCompleted(_ model: AppModel, title: String) -> TaskItem {
        model.addTask(title: title)
        let task = model.tasks[0]
        model.toggleCompletion(task)
        return task
    }

    func testCompletedTaskIsHiddenFromActiveLists() {
        let model = makeModel()
        let done = addCompleted(model, title: "Done")

        for selection in [SidebarSelection.inbox, .today, .upcoming, .all] {
            model.selection = selection
            XCTAssertFalse(
                model.filteredTasks.contains { $0.id == done.id },
                "completed task must not appear in \(selection)"
            )
        }
    }

    func testCompletedListShowsOnlyCompletedTasksNewestFirst() {
        let model = makeModel()
        model.addTask(title: "Still open")
        let first = addCompleted(model, title: "Done first")
        let second = addCompleted(model, title: "Done second")

        model.selection = .completed
        let titles = model.filteredTasks.map(\.title)

        XCTAssertEqual(titles, ["Done second", "Done first"], "Completed sorts by completion time, newest first")
        XCTAssertFalse(titles.contains("Still open"))
        XCTAssertEqual(model.completedCount, 2)
    }

    func testShowCompletedAppendsCompletedTasksToAllList() {
        let model = makeModel()
        model.addTask(title: "Open")
        let done = addCompleted(model, title: "Done")
        model.selection = .all

        model.showCompleted = false
        XCTAssertEqual(model.filteredTasks.map(\.title), ["Open"])

        model.showCompleted = true
        XCTAssertEqual(
            model.filteredTasks.map(\.title),
            ["Open", "Done"],
            "completed tasks are appended at the end of the list"
        )
        XCTAssertTrue(model.filteredTasks.last?.id == done.id)
    }

    func testShowCompletedIsIgnoredInTodayAndUpcoming() {
        let model = makeModel()
        model.addTask(title: "Open", dueDate: .now.addingTimeInterval(3600))
        let done = addCompleted(model, title: "Done")
        model.showCompleted = true

        model.selection = .today
        XCTAssertFalse(model.filteredTasks.contains { $0.id == done.id })
        model.selection = .upcoming
        XCTAssertFalse(model.filteredTasks.contains { $0.id == done.id })
    }

    func testShowCompletedAppliesToProjectTagAndSearch() {
        let model = makeModel()
        model.addProject(name: "Work")
        let project = model.projects[0]
        model.addTag(name: "urgent")
        model.addTask(title: "Open", projectID: project.id, tags: ["urgent"])
        let done = addCompleted(model, title: "Done")
        done.projectID = project.id
        done.tags = ["urgent"]
        model.touch(done)

        model.showCompleted = false
        model.selection = .project(project.id)
        XCTAssertFalse(model.filteredTasks.contains { $0.id == done.id })

        model.showCompleted = true
        XCTAssertTrue(model.filteredTasks.contains { $0.id == done.id }, "project view honours Show Completed")

        model.selection = .tag(model.tags[0].id)
        XCTAssertTrue(model.filteredTasks.contains { $0.id == done.id }, "tag view honours Show Completed")

        model.searchText = "done"
        XCTAssertTrue(model.filteredTasks.contains { $0.id == done.id }, "search honours Show Completed")
    }

    func testFilterEngineCompletedCases() {
        var open = TaskSnapshot(title: "Open")
        var done = TaskSnapshot(title: "Done")
        done.isCompleted = true
        done.completedAt = .now

        XCTAssertFalse(TaskFilterEngine.matches(open, filter: .completed))
        XCTAssertTrue(TaskFilterEngine.matches(done, filter: .completed))
        XCTAssertFalse(TaskFilterEngine.matches(done, filter: .all))
        XCTAssertTrue(TaskFilterEngine.matches(done, filter: .all, includeCompleted: true))
        XCTAssertFalse(TaskFilterEngine.matches(done, filter: .today, includeCompleted: true),
                       "Today must never show completed tasks")
        open.isCompleted = false
    }
}
