import XCTest
@testable import Veyra

final class TaskSortTests: XCTestCase {
    private func task(
        _ title: String,
        due: Date? = nil,
        priority: Int = 0,
        created: Date = .now,
        pinned: Bool = false
    ) -> TaskSnapshot {
        TaskSnapshot(
            title: title,
            dueDate: due,
            priority: priority,
            createdAt: created,
            isPinned: pinned
        )
    }

    func testPinnedTasksComeFirst() {
        let pinned = task("Pinned", pinned: true)
        let normal = task("Normal")
        let sorted = [normal, pinned].sorted { TaskSort(option: .title).compare($0, $1) }

        XCTAssertEqual(sorted.first?.title, "Pinned")
    }

    func testDueDateAscendingWithNilLast() {
        let early = task("Early", due: Date(timeIntervalSince1970: 100))
        let late = task("Late", due: Date(timeIntervalSince1970: 200))
        let noDate = task("No date")
        let sorted = [noDate, late, early].sorted { TaskSort(option: .dueDate).compare($0, $1) }

        XCTAssertEqual(sorted.map(\.title), ["Early", "Late", "No date"])
    }

    func testPriorityHighFirst() {
        let low = task("Low", priority: 1)
        let high = task("High", priority: 3)
        let medium = task("Medium", priority: 2)
        let sorted = [low, medium, high].sorted { TaskSort(option: .priority).compare($0, $1) }

        XCTAssertEqual(sorted.map(\.title), ["High", "Medium", "Low"])
    }

    func testTitleSort() {
        let b = task("Banana")
        let a = task("Apple")
        let sorted = [b, a].sorted { TaskSort(option: .title).compare($0, $1) }

        XCTAssertEqual(sorted.map(\.title), ["Apple", "Banana"])
    }
}
