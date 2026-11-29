import XCTest
@testable import Veyra

/// M1.6-B2: every string added for sharing, printing and the URL scheme ships in `en`
/// and `zh-Hans`, and resolves through `VeyraL10n`.
final class M16SharePrintLocalizationTests: XCTestCase {
    /// The §4.3A.5 / §4.3B.6 key tables, plus the keys this workstream added.
    private let newKeys: [String] = [
        // Share (§4.3A.5)
        "share.task",
        "share.subtitle.format",
        "share.text",
        "share.image",
        "share.includeLink",
        "share.preview",
        "share.action",
        "share.image.error",
        "share.temp.error",
        "share.taskMissing",
        "share.moreChecklist",
        "share.moreTags",
        "share.footer.local",
        "share.menu",
        "share.menu.text.markdown",
        // Print (§4.3B.6)
        "print.title",
        "print.mode",
        "print.mode.titleOnly",
        "print.mode.titleAndContent",
        "print.includeCompleted",
        "print.includeChecklist",
        "print.paper",
        "print.orientation",
        "print.portrait",
        "print.landscape",
        "print.continue",
        "print.empty",
        "print.pageEstimate",
        "print.tooMany",
        "print.header.local",
        "print.page",
        "print.scope",
        "print.scope.search.format",
        "print.moreChecklist",
        "print.list.title",
        "print.list.action",
        "print.list.count.format",
        "print.task",
        // URL scheme (§4.3C.3)
        "url.task.notFound",
        "url.warning.listMissing.format",
        "url.error.notVeyra",
        "url.error.unsupported",
        "url.error.missingTitle",
        "url.error.invalidTaskID",
        "url.error.tooLong",
        "url.error.tooManyParameters",
        "url.error.duplicateParameter.format",
        "url.error.invalidCharacters",
        "url.error.titleTooLong",
        "url.error.notesTooLong",
        "url.error.listTooLong",
        "url.error.tooManyTags",
        "url.error.invalidDue",
        "url.error.invalidAllDay",
        "url.error.invalidPriority",
        // Shared rows
        "detail.menu.share",
        "export.list"
    ]

    /// Legitimately identical in both languages.
    private let sharedSpellingKeys: Set<String> = ["share.menu.text.markdown", "share.moreTags"]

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
            XCTAssertNotEqual(english, chinese, "\(key) still shows English in zh-Hans: \(chinese)")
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

        XCTAssertTrue(en["print.page"]?.contains("%d") ?? false)
        XCTAssertTrue(en["print.pageEstimate"]?.contains("%d") ?? false)
        XCTAssertTrue(en["print.tooMany"]?.contains("%d") ?? false)
        XCTAssertTrue(en["print.scope.search.format"]?.contains("%@") ?? false)
        XCTAssertTrue(en["share.moreChecklist"]?.contains("%d") ?? false)
        XCTAssertTrue(en["share.moreTags"]?.contains("%d") ?? false)
        XCTAssertTrue(en["url.error.duplicateParameter.format"]?.contains("%@") ?? false)
    }
}
