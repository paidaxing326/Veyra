import XCTest
@testable import Veyra

/// M1.7-C1: which panels each surface gets (Rubric v2, gate G1).
final class SurfaceChromeTests: XCTestCase {

    func testMatrixIsFullBleed() {
        XCTAssertEqual(SidebarSelection.matrix.chrome, .fullBleed)
    }

    func testModulePagesAreFullBleed() {
        let modules: [SidebarSelection] = [
            .habit, .focus, .countdown, .summary, .notes, .templates, .archivedProjects
        ]
        for module in modules {
            XCTAssertEqual(module.chrome, .fullBleed, "\(module) should be full-bleed")
        }
    }

    func testListSurfacesKeepFourPanes() {
        let lists: [SidebarSelection] = [.inbox, .today, .upcoming, .all, .completed, .wontDo]
        for list in lists {
            XCTAssertEqual(list.chrome, .fourPane, "\(list) should keep four panes")
        }
    }

    func testTagAndFilterAndProjectKeepFourPanes() {
        let id = UUID()
        XCTAssertEqual(SidebarSelection.tag(UUID()).chrome, .fourPane)
        XCTAssertEqual(SidebarSelection.filter(id).chrome, .fourPane)
        XCTAssertEqual(SidebarSelection.project(id).chrome, .fourPane)
    }

    func testFullBleedHidesSidebarAndInspector() {
        let composition = ChromeComposition.resolve(
            selection: .matrix,
            showingTrash: false,
            showingCalendar: false,
            boardVisible: false,
            listCollapsed: false
        )
        XCTAssertTrue(composition.showsRail)
        XCTAssertFalse(composition.showsSidebar)
        XCTAssertFalse(composition.showsInspector)
    }

    func testBoardIsFullBleedEvenForAProject() {
        let composition = ChromeComposition.resolve(
            selection: .project(UUID()),
            showingTrash: false,
            showingCalendar: false,
            boardVisible: true,
            listCollapsed: false
        )
        XCTAssertFalse(composition.showsSidebar)
        XCTAssertFalse(composition.showsInspector)
    }

    func testListKeepsSidebarAndInspector() {
        let composition = ChromeComposition.resolve(
            selection: .today,
            showingTrash: false,
            showingCalendar: false,
            boardVisible: false,
            listCollapsed: false
        )
        XCTAssertTrue(composition.showsSidebar)
        XCTAssertTrue(composition.showsInspector)
        XCTAssertTrue(composition.showsRail)
    }

    func testManualCollapseStillHidesTheTreeOnListSurfaces() {
        let composition = ChromeComposition.resolve(
            selection: .today,
            showingTrash: false,
            showingCalendar: false,
            boardVisible: false,
            listCollapsed: true
        )
        XCTAssertFalse(composition.showsSidebar)
        XCTAssertTrue(composition.showsInspector)
    }

    func testTrashKeepsFourPanes() {
        let trash = ChromeComposition.resolve(
            selection: .matrix, showingTrash: true, showingCalendar: false,
            boardVisible: false, listCollapsed: false
        )
        XCTAssertTrue(trash.showsSidebar)
        XCTAssertTrue(trash.showsInspector)
        XCTAssertTrue(trash.showsRail)
    }

    /// The calendar carries its own mini-month + list-filter column, so the list tree
    /// and the inspector must not stack on top of it (TickTick parity).
    func testCalendarIsFullBleed() {
        let calendar = ChromeComposition.resolve(
            selection: .matrix, showingTrash: false, showingCalendar: true,
            boardVisible: false, listCollapsed: false
        )
        XCTAssertFalse(calendar.showsSidebar)
        XCTAssertFalse(calendar.showsInspector)
        XCTAssertTrue(calendar.showsRail)
    }

    func testModulePageTitleMetricsMatchTickTickDensity() {
        XCTAssertEqual(ModulePageMetrics.titleSize, 20)
        XCTAssertEqual(ModulePageMetrics.subtitleSize, 11)
    }
}
