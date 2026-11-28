import XCTest
@testable import Veyra

/// M1.3-A B2/B3 + bilingual requirement.
///
/// Workstream B could not edit `Localizable.xcstrings`, so its new strings go through
/// `VeyraL10n`. These tests pin that every bridged key resolves to readable copy and
/// that the keys which *are* in the catalog ship in both languages.
final class M13LocalizationAcceptanceTests: XCTestCase {

    /// Every `VeyraL10n.text` call site introduced by Workstream B.
    private let bridgedKeys: [String] = [
        "task.batch.delete.confirm.title",
        "task.batch.selected",
        "task.batch.complete",
        "task.batch.move",
        "task.batch.clear",
        "task.moveTo",
        "task.duplicate",
        "task.unpin",
        "sidebar.rename",
        "sidebar.changeColor",
        "sidebar.renameProject",
        "sidebar.renameTag",
        "detail.moreActions",
        "calendar.mode.month",
        "calendar.mode.week",
        "calendar.mode.threeDay",
        "calendar.mode.day",
        "calendar.mode.agenda",
        "calendar.viewMode",
        "calendar.newTask",
        "calendar.allDay",
        "calendar.addCell",
        "calendar.addCell.hint",
        "calendar.agenda.empty",
        "calendar.newTask.title"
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

    func testEveryBridgedKeyResolvesToReadableCopy() {
        for key in bridgedKeys {
            let resolved = VeyraL10n.text(key, en: "English \(key)", zh: "中文\(key)")
            XCTAssertFalse(resolved.isEmpty, "\(key) resolved to an empty string")
            XCTAssertNotEqual(resolved, key, "\(key) leaked the raw localization key")
        }
    }

    func testCatalogShipsTheNewSharedKeysInBothLanguages() throws {
        let en = try table("en")
        let zh = try table("zh-Hans")

        let keys = [
            "calendar.title", "calendar.today", "calendar.nextMonth", "calendar.previousMonth",
            "calendar.empty.title", "calendar.empty.subtitle",
            "calendar.moreTasks.format", "calendar.day.accessibility.format",
            "task.batch.selected.format", "task.batch.delete.confirm.message",
            "task.due.today", "task.due.tomorrow",
            "sidebar.deleteProject", "sidebar.deleteTag",
            "sidebar.deleteProject.confirm.title", "sidebar.deleteProject.confirm.message",
            "sidebar.deleteTag.confirm.title", "sidebar.deleteTag.confirm.message",
            "action.delete", "action.cancel", "action.newTask"
        ]

        for key in keys {
            XCTAssertNotNil(en[key], "missing en/\(key)")
            XCTAssertNotNil(zh[key], "missing zh-Hans/\(key)")
            XCTAssertNotEqual(en[key], zh[key], "\(key) is identical in both languages")
        }
    }

    func testChineseTableHasNoEnglishLeakageForTheNewKeys() throws {
        let en = try table("en")
        let zh = try table("zh-Hans")

        let keys = [
            "calendar.title", "calendar.today", "calendar.nextMonth", "calendar.previousMonth",
            "calendar.empty.title", "calendar.empty.subtitle",
            "task.batch.selected.format", "task.batch.delete.confirm.message",
            "task.due.today", "task.due.tomorrow",
            "sidebar.deleteProject", "sidebar.deleteTag"
        ]

        for key in keys {
            guard let english = en[key], let chinese = zh[key] else { continue }
            XCTAssertNotEqual(
                english, chinese,
                "\(key) still shows English in zh-Hans: \(chinese)"
            )
        }
    }
}
