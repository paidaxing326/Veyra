import XCTest
@testable import Veyra

/// REQ-UX-001 / REQ-SET-004: every menu-bar, Dock and hotkey string ships in both
/// `en` and `zh-Hans`, and the Chinese copy is not a copy of the English copy.
final class M16ShellLocalizationTests: XCTestCase {
    private let keys: [String] = [
        // Menu bar
        "menubar.title",
        "menubar.view.today", "menubar.view.calendar", "menubar.view.focus", "menubar.view.picker",
        "menubar.open", "menubar.quickAdd", "menubar.todayCount",
        "menubar.empty.today.title", "menubar.empty.today.subtitle",
        "menubar.calendar.today",
        "menubar.today.overdue", "menubar.today.allDay", "menubar.today.morning",
        "menubar.today.afternoon", "menubar.today.evening",
        "menubar.focus.start", "menubar.focus.pause", "menubar.focus.resume",
        "menubar.focus.open", "menubar.focus.complete",
        "menubar.unavailable", "menubar.unavailable.hint", "menubar.notificationsDenied",
        // Dock
        "dock.newTask", "dock.openToday", "dock.quit",
        // Global hotkey failures
        "hotkey.registrationFailed", "hotkey.registrationFailed.message",
        "hotkey.error.invalid", "hotkey.retry", "hotkey.systemLevel",
        "hotkey.noAccessibility",
        // Shortcut catalog
        "shortcut.global.quickAdd", "shortcut.global.toggleMainWindow"
    ]
    private func table(_ localization: String) throws -> [String: String] {
        let path = try XCTUnwrap(
            Bundle.main.path(
                forResource: "Localizable",
                ofType: "strings",
                inDirectory: nil,
                forLocalization: localization
            ),
            "the app bundle must ship \(localization)/Localizable.strings"
        )
        return try XCTUnwrap(NSDictionary(contentsOfFile: path) as? [String: String])
    }

    func testEveryKeyShipsInBothLanguages() throws {
        let en = try table("en")
        let zh = try table("zh-Hans")

        for key in keys {
            let english = try XCTUnwrap(en[key], "missing en/\(key)")
            let chinese = try XCTUnwrap(zh[key], "missing zh-Hans/\(key)")
            XCTAssertFalse(english.trimmingCharacters(in: .whitespaces).isEmpty, "\(key) en is empty")
            XCTAssertFalse(chinese.trimmingCharacters(in: .whitespaces).isEmpty, "\(key) zh-Hans is empty")
        }
    }

    func testChineseCopyDiffersFromEnglishCopy() throws {
        let en = try table("en")
        let zh = try table("zh-Hans")

        for key in keys where key != "menubar.title" {
            guard let english = en[key], let chinese = zh[key] else { continue }
            XCTAssertNotEqual(
                english,
                chinese,
                "\(key) has identical English and Chinese copy"
            )
        }
    }

    func testHotkeyFailureFormatKeepsItsPlaceholder() throws {
        let en = try table("en")
        let zh = try table("zh-Hans")

        XCTAssertTrue(en["hotkey.error.invalid"]?.contains("%@") == true, "en format lost %@")
        XCTAssertTrue(zh["hotkey.error.invalid"]?.contains("%@") == true, "zh format lost %@")
        XCTAssertFalse(en["hotkey.registrationFailed.message"]?.isEmpty ?? true)
        XCTAssertFalse(zh["hotkey.registrationFailed.message"]?.isEmpty ?? true)
    }
}
