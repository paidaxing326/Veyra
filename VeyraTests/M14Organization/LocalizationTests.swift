import XCTest
@testable import Veyra

/// M1.4-K — bilingual coverage for the folder / board / navigation surface.
///
/// `docs/engineering/TESTING.md` L-01 makes full `en` + `zh-Hans` String Catalog coverage a P0
/// gate: a key that only resolves through the `VeyraL10n` fallback is still a
/// regression, because the catalog is what the app ships.
final class M14OrganizationLocalizationTests: XCTestCase {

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

    /// Every key this workstream introduced.
    private let keys = [
        "sidebar.newList",
        "sidebar.newFolder",
        "sidebar.newFolder.title",
        "sidebar.createFolder",
        "sidebar.renameFolder",
        "sidebar.renameFolder.title",
        "sidebar.folderNamePlaceholder",
        "sidebar.moveToFolder",
        "sidebar.folder.none",
        "sidebar.newListInFolder",
        "sidebar.dissolveFolder",
        "sidebar.dissolveFolder.confirm.title",
        "sidebar.dissolveFolder.confirm.message",
        "sidebar.folder.empty",
        "sidebar.addListOrFolder",
        "board.column.drag.help",
        "board.column.moveLeft",
        "board.column.moveRight",
        "sidebar.collapseAllFolders",
        "sidebar.expandAllFolders",
        "rail.notes",
        "rail.templates",
        "sidebar.notes",
        "task.moveToSection",
        "section.collapsed",
        "section.expanded",
    ]

    func testEveryOrganizationKeyExistsInBothLanguages() throws {
        let en = try table("en")
        let zh = try table("zh-Hans")

        for key in keys {
            XCTAssertNotNil(en[key], "missing en/\(key)")
            XCTAssertNotNil(zh[key], "missing zh-Hans/\(key)")
            XCTAssertFalse(en[key]?.isEmpty ?? true, "empty en/\(key)")
            XCTAssertFalse(zh[key]?.isEmpty ?? true, "empty zh-Hans/\(key)")
        }
    }

    func testOrganizationCopyIsTranslatedNotDuplicated() throws {
        let en = try table("en")
        let zh = try table("zh-Hans")

        for key in keys {
            XCTAssertNotEqual(
                en[key], zh[key],
                "\(key) is identical in both languages — the catalog entry was not translated"
            )
        }
    }

    func testNoOrganizationKeyLeaksAsRawText() throws {
        let en = try table("en")
        let zh = try table("zh-Hans")

        for key in keys {
            XCTAssertNotEqual(en[key], key, "en/\(key) leaked its own key")
            XCTAssertNotEqual(zh[key], key, "zh-Hans/\(key) leaked its own key")
        }
    }

    func testFolderEmptyStateIsDiscoverableCopy() throws {
        let en = try table("en")
        let zh = try table("zh-Hans")

        XCTAssertTrue(en["sidebar.folder.empty"]?.localizedCaseInsensitiveContains("drag") ?? false)
        XCTAssertTrue(zh["sidebar.folder.empty"]?.contains("拖拽") ?? false)
    }
}
