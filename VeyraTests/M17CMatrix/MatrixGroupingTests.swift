import XCTest
@testable import Veyra

/// M1.7-C2: the quadrants bucket tasks by date the way TickTick does.
@MainActor
final class MatrixGroupingTests: XCTestCase {

    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return calendar
    }()

    private var now: Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: 29, hour: 10))!
    }

    private func date(daysFromNow days: Int) -> Date {
        calendar.date(byAdding: .day, value: days, to: now)!
    }

    func testBucketsCoverOverdueThroughLater() {
        XCTAssertEqual(MatrixDateGrouping.bucket(for: nil, now: now, calendar: calendar), .noDate)
        XCTAssertEqual(MatrixDateGrouping.bucket(for: date(daysFromNow: -3), now: now, calendar: calendar), .overdue)
        XCTAssertEqual(MatrixDateGrouping.bucket(for: date(daysFromNow: 0), now: now, calendar: calendar), .today)
        XCTAssertEqual(MatrixDateGrouping.bucket(for: date(daysFromNow: 1), now: now, calendar: calendar), .tomorrow)
        XCTAssertEqual(MatrixDateGrouping.bucket(for: date(daysFromNow: 4), now: now, calendar: calendar), .next7)
        XCTAssertEqual(MatrixDateGrouping.bucket(for: date(daysFromNow: 7), now: now, calendar: calendar), .next7)
        XCTAssertEqual(MatrixDateGrouping.bucket(for: date(daysFromNow: 8), now: now, calendar: calendar), .later)
    }

    func testGroupsAreOrderedAndDropEmptyBuckets() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "later", dueDate: date(daysFromNow: 30))
        model.addTask(title: "today", dueDate: date(daysFromNow: 0))
        model.addTask(title: "overdue", dueDate: date(daysFromNow: -2))
        model.addTask(title: "no date")

        let groups = MatrixDateGrouping.groups(model.tasks, now: now, calendar: calendar)
        XCTAssertEqual(groups.map(\.bucket), [.overdue, .today, .later, .noDate])
        XCTAssertEqual(groups.map { $0.tasks.count }, [1, 1, 1, 1])
    }

    func testCompletedTasksAreExcludedFromDateBuckets() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "done", dueDate: date(daysFromNow: 0))
        let task = model.tasks.first { $0.title == "done" }!
        model.toggleCompletion(task)

        let groups = MatrixDateGrouping.groups(model.tasks, now: now, calendar: calendar)
        XCTAssertTrue(groups.isEmpty)
    }

    func testStartDateIsUsedWhenDueDateIsMissing() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "starts tomorrow", startDate: date(daysFromNow: 1))
        let groups = MatrixDateGrouping.groups(model.tasks, now: now, calendar: calendar)
        XCTAssertEqual(groups.first?.bucket, .tomorrow)
    }

    func testQuadrantGeometryMatchesTickTick() {
        XCTAssertEqual(MatrixMetrics.rowHeight, 40)
        XCTAssertEqual(MatrixMetrics.titleSize, 13)
        XCTAssertEqual(MatrixMetrics.metaSize, 11)
        XCTAssertEqual(MatrixMetrics.headerHeight, 45)
        XCTAssertEqual(MatrixMetrics.quadrantRadius, 10)
        XCTAssertEqual(MatrixMetrics.cardTint, 0.03)
    }
}
