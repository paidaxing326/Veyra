import XCTest
@testable import Veyra

/// REQ-UX-001 / Sprint M1.6-D §3.5.2: today includes overdue, open counts every
/// active task, none is zero, and the badge caps at `99+`.
@MainActor
final class M16ShellDockBadgeTests: XCTestCase {
    private var calendar: Calendar { Calendar.current }

    private func day(_ offset: Int) -> Date {
        calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: .now))!
    }

    func testTodayIncludesOverdueAndExcludesTomorrow() {
        let overdue = TaskItem(title: "overdue", dueDate: day(-1))
        let today = TaskItem(title: "today", dueDate: day(0))
        let tomorrow = TaskItem(title: "tomorrow", dueDate: day(1))

        XCTAssertEqual(DockBadge.count(tasks: [overdue, today, tomorrow], source: .today), 2)
    }

    func testOpenCountsEveryActiveTask() {
        let dated = TaskItem(title: "dated", dueDate: day(0))
        let undated = TaskItem(title: "undated")
        let overdue = TaskItem(title: "overdue", dueDate: day(-2))

        XCTAssertEqual(DockBadge.count(tasks: [dated, undated, overdue], source: .open), 3)
        XCTAssertEqual(DockBadge.count(tasks: [dated, undated, overdue], source: .today), 2)
    }

    func testNoneIsZero() {
        let task = TaskItem(title: "task", dueDate: day(0))
        XCTAssertEqual(DockBadge.count(tasks: [task], source: .none), 0)
    }

    func testCompletedTrashedAndWontDoAreExcluded() {
        let completed = TaskItem(title: "completed", completedAt: .now, dueDate: day(0))
        let trashed = TaskItem(title: "trashed", dueDate: day(0), deletedAt: .now)
        let wontDo = TaskItem(title: "wont do", dueDate: day(0), wontDoAt: .now)
        let active = TaskItem(title: "active", dueDate: day(0))

        XCTAssertEqual(DockBadge.count(tasks: [completed, trashed, wontDo, active], source: .today), 1)
        XCTAssertEqual(DockBadge.count(tasks: [completed, trashed, wontDo, active], source: .open), 1)
    }

    func testBadgeLabelCapsAtNinetyNinePlus() {
        XCTAssertEqual(DockBadge.label(for: 1), "1")
        XCTAssertEqual(DockBadge.label(for: 99), "99")
        XCTAssertEqual(DockBadge.label(for: 100), "99+")
        XCTAssertEqual(DockBadge.label(for: 1_000), "99+")
    }

    func testBadgeLabelIsNilAtZero() {
        XCTAssertNil(DockBadge.label(for: 0))
        XCTAssertNil(DockBadge.label(for: -1))
    }

    func testHundredTasksProduceNinetyNinePlus() {
        let tasks = (0..<100).map { TaskItem(title: "task \($0)", dueDate: day(0)) }
        XCTAssertEqual(DockBadge.label(for: DockBadge.count(tasks: tasks, source: .today)), "99+")
    }
}
