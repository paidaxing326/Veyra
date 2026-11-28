import XCTest
@testable import Veyra

/// Acceptance: filters select exactly the tasks the sidebar promises.
final class FilterAcceptanceTests: XCTestCase {
    private var calendar: Calendar { AcceptanceDates.calendar }
    private var now: Date { AcceptanceDates.date(2026, 1, 10, 12) }

    private func task(
        _ title: String,
        due: Date? = nil,
        start: Date? = nil,
        project: UUID? = nil,
        tags: [String] = [],
        priority: Int = 0
    ) -> TaskSnapshot {
        TaskSnapshot(
            title: title,
            dueDate: due,
            startDate: start,
            priority: priority,
            projectID: project,
            tags: tags
        )
    }

    private func matches(
        _ task: TaskSnapshot,
        _ filter: TaskFilter
    ) -> Bool {
        TaskFilterEngine.matches(task, filter: filter, now: now, calendar: calendar)
    }

    func testTodayIncludesOverdueAndTodayOnly() {
        XCTAssertTrue(matches(task("Overdue", due: AcceptanceDates.date(2026, 1, 8)), .today))
        XCTAssertTrue(matches(task("Today", due: AcceptanceDates.date(2026, 1, 10, 23)), .today))
        XCTAssertFalse(matches(task("Tomorrow", due: AcceptanceDates.date(2026, 1, 11)), .today))
        XCTAssertFalse(matches(task("Undated"), .today))
    }

    func testTodayAlsoMatchesStartDate() {
        XCTAssertTrue(matches(task("Starts today", start: AcceptanceDates.date(2026, 1, 10, 18)), .today))
        XCTAssertFalse(matches(task("Starts tomorrow", start: AcceptanceDates.date(2026, 1, 11, 18)), .today))
    }

    func testUpcomingWindowBoundaries() {
        // "Next 7 days" starts tomorrow and excludes today and anything overdue.
        XCTAssertFalse(matches(task("Overdue", due: AcceptanceDates.date(2026, 1, 8)), .upcoming(7)))
        XCTAssertFalse(matches(task("Today", due: AcceptanceDates.date(2026, 1, 10, 23)), .upcoming(7)))
        XCTAssertTrue(matches(task("Tomorrow", due: AcceptanceDates.date(2026, 1, 11, 8)), .upcoming(7)))
        XCTAssertTrue(matches(task("Day seven", due: AcceptanceDates.date(2026, 1, 17, 8)), .upcoming(7)))
        XCTAssertFalse(matches(task("Day eight", due: AcceptanceDates.date(2026, 1, 18, 8)), .upcoming(7)))
    }

    func testProjectFilterMatchesOnlyThatProject() {
        let projectID = UUID()
        XCTAssertTrue(matches(task("In project", project: projectID), .project(projectID)))
        XCTAssertFalse(matches(task("Inbox"), .project(projectID)))
        XCTAssertFalse(matches(task("Other", project: UUID()), .project(projectID)))
    }

    func testTagFilterIsCaseInsensitive() {
        let tagged = task("Tagged", tags: ["Work", "Urgent"])

        XCTAssertTrue(matches(tagged, .tag("work")))
        XCTAssertTrue(matches(tagged, .tag("URGENT")))
        XCTAssertFalse(matches(tagged, .tag("home")))
    }

    func testSearchMatchesTitleNotesAndTags() {
        let task = TaskSnapshot(title: "Quarterly report", notes: "attach the slides", tags: ["urgent"])

        XCTAssertTrue(matches(task, .search("report")))
        XCTAssertTrue(matches(task, .search("quarterly")))
        XCTAssertTrue(matches(task, .search("slides")))
        XCTAssertTrue(matches(task, .search("URGENT")))
        XCTAssertFalse(matches(task, .search("budget")))
    }

    func testCompletedTasksAreExcludedFromEveryFilter() {
        var completed = task("Done", due: AcceptanceDates.date(2026, 1, 8), tags: ["urgent"])
        completed.isCompleted = true
        completed.completedAt = AcceptanceDates.date(2026, 1, 9)

        for filter in [TaskFilter.all, .inbox, .today, .upcoming(7), .tag("urgent"), .search("done")] {
            XCTAssertFalse(matches(completed, filter), "completed task must not match \(filter)")
        }
    }

    func testInboxExcludesTasksThatBelongToAProject() {
        XCTAssertTrue(matches(task("Inbox"), .inbox))
        XCTAssertFalse(matches(task("Project", project: UUID()), .inbox))
    }
}
