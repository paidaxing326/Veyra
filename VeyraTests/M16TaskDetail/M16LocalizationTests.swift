import XCTest
@testable import Veyra

/// M1.6-C: every new user-visible string ships in `en` and `zh-Hans`.
final class M16LocalizationTests: XCTestCase {
    /// Keys added by the task-detail parity workstream.
    private let newKeys: [String] = [
        // Task detail `…` menu
        "detail.menu.addSubtask",
        "detail.menu.addTags",
        "detail.menu.uploadAttachment",
        "detail.menu.startFocus",
        "detail.menu.exportAsText",
        "detail.menu.copyLink",
        "detail.menu.print",
        // Attachment context menu
        "attachment.rename",
        "attachment.rename.title",
        "attachment.rename.message",
        "attachment.rename.placeholder",
        "attachment.quickLook",
        "attachment.saveCopy",
        "attachment.saveCopy.message",
        "attachment.error.emptyName",
        "attachment.error.renameDuplicate",
        // Tag picker
        "tags.picker.subtitle",
        "tags.picker.done",
        "tags.picker.search",
        "tags.picker.row.accessibility.format",
        "tags.picker.selected",
        "tags.picker.unselected",
        "tags.picker.empty.title",
        "tags.picker.empty.search",
        "tags.picker.empty.hint",
        "tags.picker.new",
        "action.add",
        // Export / print
        "export.title",
        "export.subtitle.format",
        "export.format",
        "export.format.markdown",
        "export.format.plainText",
        "export.preview.accessibility",
        "export.share",
        "export.save",
        "export.error.write.format",
        "export.due",
        "export.tags",
        "export.priority",
        "export.subtasks"
    ]

    /// Legitimately identical in both languages.
    private let sharedSpellingKeys: Set<String> = ["export.format.markdown"]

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
}
