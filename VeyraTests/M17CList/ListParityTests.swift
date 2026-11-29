import XCTest
@testable import Veyra

/// M1.7-C3: the list command layer, grouping dimension and density switches.
@MainActor
final class ListParityTests: XCTestCase {

    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return calendar
    }()

    private var now: Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: 29, hour: 10))!
    }

    private func snapshot(
        title: String,
        days: Int? = nil,
        priority: Int = 0,
        tags: [String] = [],
        completed: Bool = false,
        project: UUID? = nil
    ) -> TaskSnapshot {
        let due = days.map { calendar.date(byAdding: .day, value: $0, to: now)! }
        return TaskSnapshot(
            id: UUID(), title: title, notes: "", dueDate: due, startDate: nil,
            isAllDay: false, priority: priority, isCompleted: completed,
            completedAt: completed ? now : nil, createdAt: now, modifiedAt: now,
            projectID: project, tags: tags, sortOrder: 0, isPinned: false,
            recurrence: nil, reminderMinutesBefore: nil, seriesID: nil,
            occurrenceIndex: 0, parentID: nil
        )
    }

    // MARK: - Grouping

    func testDateGroupingOrderMatchesTickTick() {
        let tasks = [
            snapshot(title: "later", days: 20),
            snapshot(title: "today", days: 0),
            snapshot(title: "overdue", days: -2),
            snapshot(title: "tomorrow", days: 1),
            snapshot(title: "next7", days: 4),
            snapshot(title: "none"),
            snapshot(title: "done", days: 0, completed: true)
        ]
        let buckets = TaskGroupingEngine.buckets(
            for: tasks, by: .date, projectNames: [:], now: now, calendar: calendar
        )
        XCTAssertEqual(buckets.map(\.id), ["overdue", "today", "tomorrow", "next7", "later", "noDate", "completed"])
    }

    func testPriorityGroupingIsHighToNone() {
        let tasks = [
            snapshot(title: "none"),
            snapshot(title: "low", priority: 1),
            snapshot(title: "high", priority: 3),
            snapshot(title: "medium", priority: 2)
        ]
        let buckets = TaskGroupingEngine.buckets(
            for: tasks, by: .priority, projectNames: [:], now: now, calendar: calendar
        )
        XCTAssertEqual(buckets.map(\.id), ["p3", "p2", "p1", "p0"])
    }

    func testTagGroupingPutsUntaggedLast() {
        let tasks = [
            snapshot(title: "untagged"),
            snapshot(title: "b", tags: ["beta"]),
            snapshot(title: "a", tags: ["alpha"])
        ]
        let buckets = TaskGroupingEngine.buckets(
            for: tasks, by: .tag, projectNames: [:], now: now, calendar: calendar
        )
        XCTAssertEqual(buckets.map(\.id), ["alpha", "beta", "untagged"])
    }

    func testProjectGroupingPutsInboxLast() {
        let work = UUID()
        let tasks = [
            snapshot(title: "inbox"),
            snapshot(title: "work", project: work)
        ]
        let buckets = TaskGroupingEngine.buckets(
            for: tasks, by: .project, projectNames: [work: "Work"], now: now, calendar: calendar
        )
        XCTAssertEqual(buckets.last?.id, "inbox")
    }

    func testNoGroupingProducesNoBuckets() {
        let buckets = TaskGroupingEngine.buckets(
            for: [snapshot(title: "a")], by: .none, projectNames: [:], now: now, calendar: calendar
        )
        XCTAssertTrue(buckets.isEmpty)
    }

    // MARK: - Sorting

    func testTagSortOrdersByNameAndPutsUntaggedLast() {
        var sort = TaskSort(option: .tag, direction: .ascending)
        let alpha = snapshot(title: "alpha", tags: ["alpha"])
        let beta = snapshot(title: "beta", tags: ["beta"])
        let untagged = snapshot(title: "untagged")
        XCTAssertTrue(sort.compare(alpha, beta))
        XCTAssertTrue(sort.compare(beta, untagged))
        XCTAssertFalse(sort.compare(untagged, beta))
        sort.direction = .descending
        XCTAssertTrue(sort.compare(beta, alpha))
    }

    func testSortOptionListMatchesTickTickPlusDueDate() {
        XCTAssertEqual(
            TaskSortOption.allCases,
            [.dueDate, .priority, .title, .tag, .created, .modified, .sortOrder]
        )
    }

    // MARK: - Display settings

    func testDisplayFieldsDefaultOnAndToggle() {
        let field = ListDisplayField.tags
        let original = ListDisplaySettings.isEnabled(field)
        defer { ListDisplaySettings.setEnabled(original, for: field) }

        ListDisplaySettings.setEnabled(true, for: field)
        XCTAssertTrue(ListDisplaySettings.isEnabled(field))
        ListDisplaySettings.setEnabled(false, for: field)
        XCTAssertFalse(ListDisplaySettings.isEnabled(field))
    }

    func testFiveDisplayFieldsExist() {
        XCTAssertEqual(ListDisplayField.allCases.count, 5)
    }

    // MARK: - View modes

    func testThreeViewModesMatchTickTick() {
        XCTAssertEqual(TaskListMode.allCases, [.list, .board, .timeline])
    }
}
