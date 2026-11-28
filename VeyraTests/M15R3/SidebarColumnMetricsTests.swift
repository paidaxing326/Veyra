import XCTest
@testable import Veyra

/// M1.5 rail parity: collapsing the sidebar must fold only the list column, never the
/// module rail. TickTick keeps the rail on screen when the list column is hidden.
final class SidebarColumnMetricsTests: XCTestCase {

    func testExpandedColumnMatchesTheListTreeWidth() {
        let metrics = SidebarColumnMetrics.expanded
        XCTAssertEqual(metrics.min, 278)
        XCTAssertEqual(metrics.ideal, 318)
        XCTAssertEqual(metrics.max, 398)
    }

    func testCollapsedColumnShrinksToTheRailWidth() {
        let metrics = SidebarColumnMetrics.collapsed
        XCTAssertEqual(metrics.min, SidebarRailView.width)
        XCTAssertEqual(metrics.ideal, SidebarRailView.width)
        XCTAssertEqual(metrics.max, SidebarRailView.width)
    }

    func testCollapsedColumnIsNarrowerThanExpanded() {
        XCTAssertLessThan(SidebarColumnMetrics.collapsed.max, SidebarColumnMetrics.expanded.min)
    }
}
