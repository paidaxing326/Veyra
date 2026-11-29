import XCTest
@testable import Veyra

/// SPRINT_M16D: every user-visible palette/mini-window string ships in en + zh-Hans.
@MainActor
final class M16PaletteLocalizationTests: XCTestCase {
    /// Keys that are legitimately identical in both languages.
    private let sharedSpellingKeys: Set<String> = ["mini.window.title"]

    private var keys: [String] {
        var result = CommandCatalog.items.map(\.titleKey)
        result.append(contentsOf: CommandPaletteGroup.allCases.map(\.titleKey))
        result.append(contentsOf: CommandCatalog.items.compactMap(\.disabledReasonKey))
        result.append(contentsOf: [
            "palette.title",
            "palette.search.placeholder",
            "palette.search.clear",
            "palette.empty.title",
            "palette.empty.hint",
            "palette.footer.hint",
            "palette.footer.count",
            "shortcut.global.commandPalette",
            "mini.window.title",
            "mini.title",
            "mini.header.remaining",
            "mini.pin",
            "mini.unpin",
            "mini.close",
            "mini.quickAdd.placeholder",
            "mini.quickAdd.submit",
            "mini.empty.title",
            "mini.empty.hint",
            "mini.section.overdue",
            "mini.section.allDay",
            "mini.section.timed",
            "mini.task.complete",
            "mini.task.uncomplete",
            "mini.openMainWindow"
        ])
        return result
    }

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

    func testEveryPaletteKeyShipsInBothLanguages() throws {
        let en = try table("en")
        let zh = try table("zh-Hans")

        for key in Set(keys) {
            let english = try XCTUnwrap(en[key], "missing en/\(key)")
            let chinese = try XCTUnwrap(zh[key], "missing zh-Hans/\(key)")
            XCTAssertFalse(english.trimmingCharacters(in: .whitespaces).isEmpty, "\(key) en is empty")
            XCTAssertFalse(chinese.trimmingCharacters(in: .whitespaces).isEmpty, "\(key) zh-Hans is empty")
        }
    }

    func testChineseCopyIsNotEnglishCopy() throws {
        let en = try table("en")
        let zh = try table("zh-Hans")

        for key in Set(keys) where !sharedSpellingKeys.contains(key) {
            guard let english = en[key], let chinese = zh[key] else { continue }
            XCTAssertNotEqual(english, chinese, "\(key) still shows English in zh-Hans: \(chinese)")
        }
    }

    func testPaletteKeysResolveThroughTheL10nBridge() {
        for key in Set(keys) {
            let resolved = VeyraL10n.text(key, en: "English \(key)", zh: "中文\(key)")
            XCTAssertNotEqual(resolved, "English \(key)", "\(key) was not resolved from the catalog")
        }
    }
}
