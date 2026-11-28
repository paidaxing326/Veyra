import XCTest
@testable import Veyra

final class TaskFilterTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(
            from: DateComponents(year: year, month: month, day: day, hour: 12)
        )!
    }

    private func task(
        _ title: String,
        due: Date? = nil,
        project: UUID? = nil,
        tags: [String] = [],
        priority: Int = 0
    ) -> TaskSnapshot {
        TaskSnapshot(
            title: title,
            dueDate: due,
            priority: priority,
            projectID: project,
            tags: tags
        )
    }

    func testTodayIncludesOverdue() {
        let now = date(2026, 1, 10)
        let overdue = task("Overdue", due: date(2026, 1, 8))
        let today = task("Today", due: date(2026, 1, 10))
        let tomorrow = task("Tomorrow", due: date(2026, 1, 11))

        XCTAssertTrue(TaskFilterEngine.matches(overdue, filter: .today, now: now, calendar: calendar))
        XCTAssertTrue(TaskFilterEngine.matches(today, filter: .today, now: now, calendar: calendar))
        XCTAssertFalse(TaskFilterEngine.matches(tomorrow, filter: .today, now: now, calendar: calendar))
    }

    func testProjectFilter() {
        let projectID = UUID()
        let inProject = task("In project", project: projectID)
        let inbox = task("Inbox")

        XCTAssertTrue(TaskFilterEngine.matches(inProject, filter: .project(projectID), calendar: calendar))
        XCTAssertFalse(TaskFilterEngine.matches(inbox, filter: .project(projectID), calendar: calendar))
    }

    func testTagFilterIsCaseInsensitive() {
        let tagged = task("Tagged", tags: ["Work"])

        XCTAssertTrue(TaskFilterEngine.matches(tagged, filter: .tag("work"), calendar: calendar))
    }

    func testSearchMatchesTitleNotesAndTags() {
        let task = TaskSnapshot(title: "Report", notes: "Quarterly", tags: ["urgent"])

        XCTAssertTrue(TaskFilterEngine.matches(task, filter: .search("report"), calendar: calendar))
        XCTAssertTrue(TaskFilterEngine.matches(task, filter: .search("quarterly"), calendar: calendar))
        XCTAssertTrue(TaskFilterEngine.matches(task, filter: .search("urgent"), calendar: calendar))
        XCTAssertFalse(TaskFilterEngine.matches(task, filter: .search("missing"), calendar: calendar))
    }

    func testCompletedTasksAreExcluded() {
        var completed = task("Done")
        completed.isCompleted = true

        XCTAssertFalse(TaskFilterEngine.matches(completed, filter: .all, calendar: calendar))
    }
}
