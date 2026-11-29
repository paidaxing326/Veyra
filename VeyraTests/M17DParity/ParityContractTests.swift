import XCTest
@testable import Veyra

/// Parity contracts for the navigation surface.
///
/// These are deliberately **exact-set** assertions, not "contains" assertions. Every
/// earlier audit asked "does the sidebar have a 清单 group?" and passed, while the
/// sidebar carried seven smart rows, a 已归档 row and a 已放弃 row around a
/// one-task library. Presence-checking cannot catch chrome that should not exist;
/// only an equality check against the reference set can.
final class ParityContractTests: XCTestCase {

    // MARK: - Sidebar

    /// TickTick shows exactly three smart rows above 清单: 今天 / 最近 7 天 / 收件箱.
    func testSmartRowsAreExactlyTickTicksThree() {
        XCTAssertEqual(SidebarStructure.smartRows, [.today, .upcoming, .inbox])
    }

    /// Capabilities Veyra has but TickTick does not surface as rows must stay out of
    /// the tree. They remain reachable from the rail, ⌘-shortcuts and the palette.
    func testNoCapabilityRowLeaksIntoTheSidebar() {
        for row in SidebarStructure.notInSidebar {
            XCTAssertFalse(
                SidebarStructure.smartRows.contains(row),
                "\(row) is a Veyra capability, not a TickTick sidebar row"
            )
        }
        XCTAssertEqual(SidebarStructure.notInSidebar, [.all, .tomorrow, .summary])
    }

    /// The regression that produced "fifteen rows of chrome around one task": the
    /// declared surface must stay small enough to read at a glance.
    func testFreshLibrarySidebarStaysSmall() {
        let declared = SidebarStructure.smartRows.count + SidebarStructure.terminalRows.count
        XCTAssertLessThanOrEqual(
            declared, 5,
            "a fresh library should not need more than 5 declared sidebar rows"
        )
    }

    /// 笔记 and 已归档的清单 belong to the 清单 tree (TickTick treats notes as a list
    /// type), not to a separate heading above it.
    func testNotesAndArchiveBelongToTheListTree() {
        XCTAssertEqual(SidebarStructure.listTreeTail, [.notes, .archivedProjects])
    }

    // MARK: - Board columns

    func testListWithoutSectionsIsOneColumnNamedAfterTheList() {
        let list = UUID()
        let task = TaskItem(title: "1", projectID: list)
        let columns = BoardColumnBuilder.columns(
            tasks: [task], sections: [], projectName: "1", noSectionTitle: "未分组"
        )

        XCTAssertEqual(columns.count, 1)
        XCTAssertEqual(columns.first?.title, "1", "a sectionless list is one column named after the list")
        XCTAssertEqual(columns.first?.tasks.count, 1)
    }

    func testListWithSectionsLeadsWithUngroupedForLooseTasks() {
        let list = UUID()
        let section = SectionItem(name: "待办", projectID: list, kind: .kanbanColumn)
        let loose = TaskItem(title: "loose", projectID: list)
        let placed = TaskItem(title: "placed", projectID: list, sectionID: section.id)

        let columns = BoardColumnBuilder.columns(
            tasks: [loose, placed], sections: [section], projectName: "工作", noSectionTitle: "未分组"
        )

        XCTAssertEqual(columns.map(\.title), ["未分组", "待办"])
    }

    func testListWithSectionsAndNoLooseTasksHasNoUngroupedColumn() {
        let list = UUID()
        let section = SectionItem(name: "待办", projectID: list, kind: .kanbanColumn)
        let placed = TaskItem(title: "placed", projectID: list, sectionID: section.id)

        let columns = BoardColumnBuilder.columns(
            tasks: [placed], sections: [section], projectName: "工作", noSectionTitle: "未分组"
        )

        XCTAssertEqual(columns.map(\.title), ["待办"])
    }

    // MARK: - Board column internals

    /// TickTick folds a column's completed cards into a trailing `已完成 N` group.
    func testCompletedCardsArePartitionedToTheEndOfAColumn() {
        let open = TaskItem(title: "open")
        let done = TaskItem(title: "done", completedAt: .now)

        let parts = BoardColumnBuilder.partition([done, open])

        XCTAssertEqual(parts.open.map(\.title), ["open"])
        XCTAssertEqual(parts.completed.map(\.title), ["done"])
    }

    /// Long columns show `查看更多` rather than every card at once.
    func testLongColumnsPaginate() {
        let tasks = (0..<25).map { TaskItem(title: "t\($0)") }

        XCTAssertEqual(BoardColumnBuilder.visiblePage(tasks, expanded: false).count, 20)
        XCTAssertEqual(BoardColumnBuilder.visiblePage(tasks, expanded: true).count, 25)
    }
}
