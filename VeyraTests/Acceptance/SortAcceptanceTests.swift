import XCTest
@testable import Veyra

/// Acceptance: sorting keeps pinned tasks on top, undated tasks last,
/// and orders by the selected key.
final class SortAcceptanceTests: XCTestCase {
    private func task(
        _ title: String,
        due: Date? = nil,
        priority: Int = 0,
        createdHour: Int,
        pinned: Bool = false
    ) -> TaskSnapshot {
        TaskSnapshot(
            title: title,
            dueDate: due,
            priority: priority,
            createdAt: AcceptanceDates.date(2026, 1, 1, hour: createdHour),
            modifiedAt: AcceptanceDates.date(2026, 1, 1, hour: createdHour),
            isPinned: pinned
        )
    }

    func testPinnedTasksComeFirst() {
        let pinned = task("Pinned", due: AcceptanceDates.date(2026, 2, 1), createdHour: 9, pinned: true)
        let normal = task("Normal", due: AcceptanceDates.date(2026, 1, 1), createdHour: 10)
        let sort = TaskSort(option: .dueDate)

        let sorted = [normal, pinned].sorted { sort.compare($0, $1) }

        XCTAssertEqual(sorted.map(\.title), ["Pinned", "Normal"])
    }

    func testDueDateSortPutsUndatedTasksLast() {
        let early = task("Early", due: AcceptanceDates.date(2026, 1, 5), createdHour: 9)
        let late = task("Late", due: AcceptanceDates.date(2026, 3, 5), createdHour: 10)
        let undated = task("Undated", createdHour: 8)

        let sorted = [undated, late, early].sorted { TaskSort(option: .dueDate).compare($0, $1) }

        XCTAssertEqual(sorted.map(\.title), ["Early", "Late", "Undated"])
    }

    func testPrioritySortPutsHighPriorityFirst() {
        let low = task("Low", priority: 1, createdHour: 9)
        let high = task("High", priority: 3, createdHour: 10)
        let medium = task("Medium", priority: 2, createdHour: 11)
        let none = task("None", priority: 0, createdHour: 12)

        let sorted = [low, none, high, medium].sorted { TaskSort(option: .priority).compare($0, $1) }

        XCTAssertEqual(sorted.map(\.title), ["High", "Medium", "Low", "None"])
    }

    func testTitleSortIsCaseInsensitive() {
        let banana = task("Banana", createdHour: 9)
        let apple = task("apple", createdHour: 10)
        let cherry = task("Cherry", createdHour: 11)

        let sorted = [banana, cherry, apple].sorted { TaskSort(option: .title).compare($0, $1) }

        XCTAssertEqual(sorted.map(\.title), ["apple", "Banana", "Cherry"])
    }

    func testDescendingDirectionKeepsPinnedTasksFirst() {
        // Pinning is a manual override that sits above the sort key. Reversing the
        // sort key must not push pinned tasks to the bottom of the list.
        let pinned = task("Pinned", due: AcceptanceDates.date(2026, 2, 1), createdHour: 9, pinned: true)
        let normal = task("Normal", due: AcceptanceDates.date(2026, 1, 1), createdHour: 10)
        let sort = TaskSort(option: .dueDate, direction: .descending)

        let sorted = [normal, pinned].sorted { sort.compare($0, $1) }

        XCTAssertEqual(sorted.map(\.title), ["Pinned", "Normal"])
    }

    func testDescendingDirectionKeepsUndatedTasksLast() {
        // "No due date" is a bucket, not a sortable value: it stays last either way.
        let early = task("Early", due: AcceptanceDates.date(2026, 1, 5), createdHour: 9)
        let late = task("Late", due: AcceptanceDates.date(2026, 3, 5), createdHour: 10)
        let undated = task("Undated", createdHour: 8)
        let sort = TaskSort(option: .dueDate, direction: .descending)

        let sorted = [undated, early, late].sorted { sort.compare($0, $1) }

        XCTAssertEqual(sorted.map(\.title), ["Late", "Early", "Undated"])
    }
}

extension SortAcceptanceTests {
    /// PRD P0-10 AC8: sorting must stay stable and never violate strict weak ordering.
    /// Two tasks with identical sort keys are equivalent: neither may sort before the other.
    func testEqualKeysAreEquivalentInBothDirections() {
        let due = AcceptanceDates.date(2026, 1, 5)
        let first = task("A", due: due, createdHour: 9)
        let second = task("B", due: due, createdHour: 9)

        for sort in [
            TaskSort(option: .dueDate, direction: .ascending),
            TaskSort(option: .dueDate, direction: .descending)
        ] {
            XCTAssertFalse(sort.compare(first, second), "\(sort) must treat equal due dates as equivalent")
            XCTAssertFalse(sort.compare(second, first), "\(sort) must treat equal due dates as equivalent")
        }

        // Same title, different due dates: a title sort treats them as equivalent too.
        let sameA = task("Same", due: AcceptanceDates.date(2026, 1, 1), createdHour: 9)
        let sameB = task("Same", due: AcceptanceDates.date(2026, 1, 2), createdHour: 10)

        for sort in [
            TaskSort(option: .title, direction: .ascending),
            TaskSort(option: .title, direction: .descending)
        ] {
            XCTAssertFalse(sort.compare(sameA, sameB), "\(sort) must treat equal titles as equivalent")
            XCTAssertFalse(sort.compare(sameB, sameA), "\(sort) must treat equal titles as equivalent")
        }
    }

    /// PRD P0-10 AC8: ties fall back to `createdAt` so the order is deterministic.
    func testTiesFallBackToCreationTime() {
        let due = AcceptanceDates.date(2026, 1, 5)
        let older = task("Older", due: due, createdHour: 9)
        let newer = task("Newer", due: due, createdHour: 10)

        let ascending = [newer, older].sorted { TaskSort(option: .dueDate).compare($0, $1) }
        XCTAssertEqual(ascending.map(\.title), ["Older", "Newer"])

        let descending = [older, newer].sorted { TaskSort(option: .dueDate, direction: .descending).compare($0, $1) }
        XCTAssertEqual(descending.map(\.title), ["Newer", "Older"])
    }
}
