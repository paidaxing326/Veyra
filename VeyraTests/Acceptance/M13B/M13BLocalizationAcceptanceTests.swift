import XCTest
@testable import Veyra

/// M1.3-B localization acceptance: the new filter editor, Won't Do and calendar mode
/// strings must ship in both English and Simplified Chinese.
final class M13BLocalizationAcceptanceTests: XCTestCase {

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

    func testCalendarModeTitlesResolveForYearAndMultiWeek() {
        for mode in [CalendarMode.year, .multiWeek] {
            XCTAssertFalse(mode.title.isEmpty)
            XCTAssertFalse(mode.title.contains("calendar.mode."))
        }
    }

    func testFilterEditorKeysExistInBothLanguages() throws {
        let en = try table("en")
        let zh = try table("zh-Hans")
        let keys = [
            "filter.new.title", "filter.edit.title", "filter.name.placeholder",
            "filter.match.all", "filter.match.any", "filter.conditions",
            "filter.addCondition", "filter.preview", "filter.save",
            "filter.saveChanges", "filter.delete", "filter.error.duplicateName",
            "filter.error.nameRequired", "filter.error.incomplete.format",
            "filter.locked.title", "filter.unreadable.title"
        ]
        for key in keys {
            XCTAssertNotNil(en[key], "missing en/\(key)")
            XCTAssertNotNil(zh[key], "missing zh-Hans/\(key)")
            XCTAssertNotEqual(en[key], zh[key], "\(key) is identical in both languages")
        }
    }

    func testWontDoKeysExistInBothLanguages() throws {
        let en = try table("en")
        let zh = try table("zh-Hans")
        let keys = ["task.wontDo", "task.wontDo.reopen"]
        for key in keys {
            XCTAssertNotNil(en[key], "missing en/\(key)")
            XCTAssertNotNil(zh[key], "missing zh-Hans/\(key)")
            XCTAssertNotEqual(en[key], zh[key], "\(key) is identical in both languages")
        }
    }

    /// The year / multi-week / week-count strings currently resolve through the
    /// `VeyraL10n` fallback. The design rule is 100% String Catalog coverage, so this
    /// is a catalog-coverage gap even though the visible text is bilingual.
    func testCalendarModeAndWeekCountKeysExistInBothLanguages() throws {
        let en = try table("en")
        let zh = try table("zh-Hans")
        let keys = [
            "calendar.mode.year", "calendar.mode.multiWeek",
            "calendar.weeks", "calendar.weeks.2", "calendar.weeks.3", "calendar.weeks.4"
        ]
        for key in keys {
            XCTAssertNotNil(en[key], "missing en/\(key)")
            XCTAssertNotNil(zh[key], "missing zh-Hans/\(key)")
        }
    }

    func testChineseTableHasNoEnglishLeakageForTheNewKeys() throws {
        let en = try table("en")
        let zh = try table("zh-Hans")
        let keys = [
            "filter.new.title", "filter.edit.title", "filter.name.placeholder",
            "filter.match.all", "filter.match.any", "filter.addCondition",
            "filter.preview", "filter.save", "filter.saveChanges", "filter.delete",
            "task.wontDo", "task.wontDo.reopen"
        ]
        for key in keys {
            guard let english = en[key], let chinese = zh[key] else { continue }
            XCTAssertNotEqual(english, chinese, "\(key) still shows English in zh-Hans: \(chinese)")
        }
    }
}
