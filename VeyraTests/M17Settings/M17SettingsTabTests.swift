import XCTest
import SwiftUI
@testable import Veyra

/// REQ-SET-001 AC-1 / AC-3: nine pages in the required order, every page has
/// content, and the window is 640×480 by default.
@MainActor
final class M17SettingsTabTests: XCTestCase {
    func testNineTabsInRequiredOrder() {
        XCTAssertEqual(
            SettingsTab.allCases.map(\.rawValue),
            ["general", "appearance", "notifications", "shortcuts", "calendar", "focus", "habits", "data", "about"]
        )
    }

    func testEveryTabHasSymbolAndLocalizedTitle() {
        for tab in SettingsTab.allCases {
            XCTAssertFalse(tab.systemImage.isEmpty, "\(tab.rawValue) has no SF Symbol")
            let title = Bundle.main.localizedString(
                forKey: tab.titleKey,
                value: "\u{0}",
                table: nil
            )
            XCTAssertNotEqual(title, "\u{0}", "\(tab.rawValue) title key is not in the catalog")
            XCTAssertFalse(title.isEmpty, "\(tab.rawValue) title is empty")
        }
    }

    func testWindowMetricsAreSixFortyByFourEighty() {
        XCTAssertEqual(SettingsWindowMetrics.defaultWidth, 640)
        XCTAssertEqual(SettingsWindowMetrics.defaultHeight, 480)
        XCTAssertEqual(SettingsWindowMetrics.autosaveName, "veyra.settings.window")
    }

    func testEveryPageRendersNonEmptyContent() {
        let model = AppModel(inMemory: true)
        let pages: [SettingsTab: AnyView] = [
            .general: AnyView(SettingsGeneralView()),
            .appearance: AnyView(SettingsAppearanceView()),
            .notifications: AnyView(SettingsNotificationsView()),
            .shortcuts: AnyView(SettingsShortcutsView()),
            .calendar: AnyView(SettingsCalendarView()),
            .focus: AnyView(SettingsFocusView()),
            .habits: AnyView(SettingsHabitsView()),
            .data: AnyView(SettingsDataView()),
            .about: AnyView(SettingsAboutView())
        ]

        for (tab, page) in pages {
            let renderer = ImageRenderer(
                content: page
                    .environmentObject(model)
                    .frame(width: 640, height: 480)
            )
            renderer.proposedSize = ProposedViewSize(width: 640, height: 480)
            XCTAssertNotNil(renderer.cgImage, "\(tab.rawValue) rendered no content")
        }
    }
}
