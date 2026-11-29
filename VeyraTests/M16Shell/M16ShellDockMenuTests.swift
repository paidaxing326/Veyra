import XCTest
@testable import Veyra

/// REQ-UX-001: the Dock menu exposes exactly New Task / Open Today / Quit, in that
/// order, and the app delegate builds the same titles.
@MainActor
final class M16ShellDockMenuTests: XCTestCase {
    func testDockMenuEntriesHaveTheRequiredOrder() {
        XCTAssertEqual(DockMenuEntry.allCases, [.newTask, .openToday, .quit])
        XCTAssertEqual(DockMenuEntry.allCases.count, 3)
    }

    func testDockMenuKeyEquivalents() {
        XCTAssertEqual(DockMenuEntry.newTask.keyEquivalent, "n")
        XCTAssertEqual(DockMenuEntry.openToday.keyEquivalent, "2")
        XCTAssertEqual(DockMenuEntry.quit.keyEquivalent, "q")
    }

    func testDockMenuTitlesAreLocalized() {
        for entry in DockMenuEntry.allCases {
            XCTAssertFalse(entry.title.isEmpty, "\(entry.rawValue) has an empty title")
            XCTAssertNotEqual(entry.title, entry.titleKey, "\(entry.rawValue) title is not localized")
        }
    }

    func testAppDelegateBuildsTheDockMenu() throws {
        let delegate = AppDelegate()
        let menu = try XCTUnwrap(delegate.applicationDockMenu(NSApplication.shared))
        let items = menu.items

        XCTAssertEqual(items.count, 3)
        XCTAssertEqual(items.map(\.title), DockMenuEntry.allCases.map(\.title))
        XCTAssertEqual(items.map(\.keyEquivalent), ["n", "2", "q"])
        XCTAssertTrue(items.allSatisfy { $0.target === delegate })
    }
}
