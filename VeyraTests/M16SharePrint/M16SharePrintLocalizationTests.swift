import XCTest
@testable import Veyra

/// M1.6-B: every string added for sharing, printing and the URL scheme ships in `en`
/// and `zh-Hans`, and resolves through `VeyraL10n`.
final class M16SharePrintLocalizationTests: XCTestCase {
    private let newKeys: [String] = [
        // Share (IMP-11)
        "share.title",
        "share.subtitle.format",
        "share.kind.text",
        "share.kind.image",
        "share.text",
        "share.image",
        "share.image.preview",
        "share.card.more.format",
        "share.menu",
        "share.menu.text.markdown",
        "share.menu.text.plain",
        "share.menu.image",
        "share.error.render",
        "share.error.unavailable",
        // Print task list (IMP-05/06)
        "print.list.title",
        "print.list.action",
        "print.list.options.title",
        "print.list.options.subtitle.format",
        "print.list.mode",
        "print.list.mode.titlesOnly",
        "print.list.mode.titlesAndContent",
        "print.list.button",
        "print.list.count.format",
        "print.list.page.format",
        "print.list.empty",
        // URL scheme
        "url.task.notFound",
        "url.error.notVeyra",
        "url.error.unsupported",
        "url.error.missingTitle",
        "url.error.invalidTaskID",
        "detail.menu.share",
        "print.task"
    ]

    /// Legitimately identical in both languages.
    private let sharedSpellingKeys: Set<String> = ["share.menu.text.markdown"]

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

    func testEveryNewKeyShipsInBothLanguages() throws {
        let en = try table("en")
        let zh = try table("zh-Hans")

        for key in newKeys {
            let english = try XCTUnwrap(en[key], "missing en/\(key)")
            let chinese = try XCTUnwrap(zh[key], "missing zh-Hans/\(key)")
            XCTAssertFalse(english.trimmingCharacters(in: .whitespaces).isEmpty, "\(key) en is empty")
            XCTAssertFalse(chinese.trimmingCharacters(in: .whitespaces).isEmpty, "\(key) zh-Hans is empty")
        }
    }

    func testChineseCopyIsNotEnglishCopy() throws {
        let en = try table("en")
        let zh = try table("zh-Hans")

        for key in newKeys where !sharedSpellingKeys.contains(key) {
            guard let english = en[key], let chinese = zh[key] else { continue }
            XCTAssertNotEqual(
                english,
                chinese,
                "\(key) still shows English in zh-Hans: \(chinese)"
            )
        }
    }

    func testNewKeysResolveThroughTheL10nBridge() {
        for key in newKeys {
            let resolved = VeyraL10n.text(key, en: "English \(key)", zh: "中文\(key)")
            XCTAssertNotEqual(resolved, "English \(key)", "\(key) was not resolved from the catalog")
        }
    }

    func testFormatKeysKeepTheirPlaceholders() throws {
        let en = try table("en")

        XCTAssertEqual(en["print.list.page.format"]?.contains("%d"), true)
        XCTAssertEqual(en["print.list.options.subtitle.format"]?.contains("%@"), true)
        XCTAssertEqual(en["share.card.more.format"]?.contains("%d"), true)
    }
}
