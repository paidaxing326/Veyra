import XCTest
@testable import Veyra

/// M1.3-A B1 acceptance at the unit-testable layer.
///
/// Rendering, the time grid, the current-time line and double-click creation are
/// verified in the manual UI audit (see docs/acceptance/TEST_REPORT_M13.md) because they are
/// SwiftUI view state and are not reachable from a unit test without ViewInspector.
final class M13CalendarAcceptanceTests: XCTestCase {

    /// The sprint scope is month / week / 3-day / day / agenda. Year and multi-week
    /// are REQ-CAL-001 P0 but are deliberately deferred past M1.3-A.
    func testCalendarExposesTheFiveSprintModesInPickerOrder() {
        XCTAssertEqual(
            CalendarMode.allCases,
            [.month, .week, .threeDay, .day, .agenda]
        )
        XCTAssertEqual(CalendarMode.month.id, "month")
        XCTAssertEqual(CalendarMode.week.id, "week")
        XCTAssertEqual(CalendarMode.threeDay.id, "threeDay")
        XCTAssertEqual(CalendarMode.day.id, "day")
        XCTAssertEqual(CalendarMode.agenda.id, "agenda")
    }

    func testTimeBasedModesDeclareTheirDayCounts() {
        XCTAssertEqual(CalendarMode.day.dayCount, 1)
        XCTAssertEqual(CalendarMode.threeDay.dayCount, 3)
        XCTAssertEqual(CalendarMode.week.dayCount, 7)
        XCTAssertEqual(CalendarMode.month.dayCount, 0)
        XCTAssertEqual(CalendarMode.agenda.dayCount, 0)
    }

    func testEveryModeHasAVisibleTitleAndSymbol() {
        for mode in CalendarMode.allCases {
            XCTAssertFalse(mode.title.isEmpty, "\(mode) needs a visible title")
            XCTAssertFalse(mode.symbol.isEmpty, "\(mode) needs a symbol")
        }
        XCTAssertEqual(Set(CalendarMode.allCases.map(\.title)).count, CalendarMode.allCases.count)
    }

    /// Titles go through `VeyraL10n`, so a missing catalog entry must fall back to
    /// readable English/Chinese instead of leaking the raw key.
    func testModeTitlesNeverLeakTheRawLocalizationKey() {
        for mode in CalendarMode.allCases {
            XCTAssertNotEqual(mode.title, "calendar.mode.\(mode.rawValue)")
            XCTAssertFalse(mode.title.hasPrefix("calendar.mode."))
        }
    }

    /// The view-mode picker is the only new string that is not bridged and not in the
    /// catalog. It is `.labelsHidden()`, so it is not visible, but the accessibility
    /// label still resolves through the bridge. This pins that the bridge wins.
    func testCalendarViewModeAccessibilityLabelResolves() {
        let label = VeyraL10n.text("calendar.viewMode", en: "Calendar view", zh: "日历视图")
        XCTAssertFalse(label.isEmpty)
        XCTAssertNotEqual(label, "calendar.viewMode")
    }
}
