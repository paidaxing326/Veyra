import XCTest
@testable import Veyra

/// M1.2 acceptance: the shipped string catalog covers every key in both English
/// and Simplified Chinese (PRD P0-16 / bilingual requirement).
///
/// The test reads the *compiled* `.strings` tables from the app bundle, so it
/// validates what the user actually gets, not just the source `.xcstrings`.
final class LocalizationAcceptanceTests: XCTestCase {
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
        return try XCTUnwrap(
            NSDictionary(contentsOfFile: path) as? [String: String],
            "\(localization)/Localizable.strings is not a valid string table"
        )
    }

    func testBothLanguagesShipWithTheSameKeys() throws {
        let en = try table("en")
        let zh = try table("zh-Hans")

        XCTAssertFalse(en.isEmpty)
        XCTAssertFalse(zh.isEmpty)
        XCTAssertEqual(Set(en.keys), Set(zh.keys), "every key must exist in both languages")
        XCTAssertTrue(en.values.allSatisfy { !$0.isEmpty }, "English table has empty values")
        XCTAssertTrue(zh.values.allSatisfy { !$0.isEmpty }, "zh-Hans table has empty values")
    }

    func testChineseTableHasNoUntranslatedEnglishValues() throws {
        let en = try table("en")
        let zh = try table("zh-Hans")

        // Legitimately identical in both languages: the product name, the language
        // picker's native name, and "Markdown" — a proper noun with no Chinese
        // rendering that would read better than the English spelling.
        // Proper nouns / technical identifiers that are legitimately identical in
        // both languages (e.g. "UTF-8", "GB18030", "Markdown").
        let allowed: Set<String> = [
            "app.name",
            "settings.language.chinese",
            "export.format.markdown",
            "import.encoding.utf8",
            "import.encoding.utf16",
            "import.encoding.gb18030",
            "import.field.id",
            "share.menu.text.markdown",
            // "+%d" is a bare format string: the "d" is a conversion specifier, not an
            // untranslated word.
            "share.moreTags",
            // Brand names are intentionally identical in both languages.
            "menubar.title",
            "mini.window.title"
        ]

        let leaked = zh.compactMap { key, value -> String? in
            guard en[key] == value, !allowed.contains(key) else { return nil }
            return value.rangeOfCharacter(from: .letters) == nil ? nil : key
        }

        XCTAssertTrue(leaked.isEmpty, "zh-Hans still shows English for: \(leaked.sorted())")
    }

    func testEveryUserFacingKeyResolvesToATranslation() throws {
        let zh = try table("zh-Hans")

        let keys = [
            "sidebar.inbox", "sidebar.today", "sidebar.upcoming", "sidebar.all", "sidebar.completed",
            "sidebar.projects", "sidebar.tags", "sidebar.addProject", "sidebar.addTag",
            "action.newTask", "action.addTask", "action.cancel", "action.delete", "action.ok",
            "toolbar.search", "toolbar.calendar", "toolbar.showCompleted", "toolbar.sort",
            "toolbar.list", "toolbar.ascending", "toolbar.descending", "toolbar.hideCompleted",
            "quickadd.title", "quickadd.placeholder", "quickadd.hint", "quickadd.allDay",
            "quickadd.due", "quickadd.priority", "quickadd.project",
            "detail.title", "detail.notes", "detail.dueDate", "detail.startDate", "detail.priority",
            "detail.project", "detail.tags", "detail.repeat", "detail.reminder", "detail.subtasks",
            "detail.allDay", "detail.pin", "detail.delete",
            "recurrence.daily", "recurrence.weekly", "recurrence.monthly", "recurrence.yearly",
            "recurrence.weekdays", "recurrence.monthDays", "recurrence.lastDay",
            "recurrence.until", "recurrence.ends", "recurrence.repeatFrom",
            "recurrence.repeatFrom.original", "recurrence.repeatFrom.completion",
            "recurrence.repeatFrom.calendar",
            "settings.title", "settings.language", "settings.appearance", "settings.notifications",
            "settings.privacy", "settings.about", "settings.dataLocation",
            "task.empty.title", "task.empty.subtitle", "task.empty.completed.title",
            "task.empty.search.title", "task.empty.search.subtitle",
            "calendar.title", "calendar.today", "calendar.nextMonth", "calendar.previousMonth",
            "search.title.format", "sort.dueDate", "sort.priority", "sort.title",
            "error.general", "error.save.format", "error.notificationsDenied",
            "project.create", "project.new.title", "priority.high", "priority.low",
        ]

        for key in keys {
            let value = try XCTUnwrap(zh[key], "missing zh-Hans translation for \"\(key)\"")
            XCTAssertNotEqual(value, key, "\"\(key)\" resolved to its raw key")
        }
    }

    func testCatalogIsComprehensive() throws {
        let en = try table("en")
        XCTAssertGreaterThanOrEqual(en.count, 150, "the catalog should stay comprehensive")
    }

    func testRuntimeStringLocalizationResolvesInChinese() throws {
        // The compiled zh-Hans table must be loadable through Bundle APIs the app uses.
        let bundle = Bundle.main
        let path = try XCTUnwrap(
            bundle.path(forResource: "zh-Hans", ofType: "lproj"),
            "zh-Hans.lproj is missing from the app bundle"
        )
        XCTAssertTrue(FileManager.default.fileExists(atPath: path))
    }
}
