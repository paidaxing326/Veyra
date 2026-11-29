import XCTest
@testable import Veyra

/// SPRINT_M16 §4.3.8: the import copy ships in both languages with the exact
/// wording the spec prescribes, and every key used by the code resolves.
final class ImportLocalizationTests: XCTestCase {
    private let sharedSpellingKeys: Set<String> = [
        "import.encoding.utf8",
        "import.encoding.gb18030",
        "import.encoding.utf16",
        "import.field.id",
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

    /// §4.3.8, verbatim.
    private let specKeys: [(key: String, en: String, zh: String)] = [
        ("import.csv.title", "Import CSV", "导入 CSV"),
        ("import.ical.title", "Import iCal", "导入 iCal"),
        ("import.step.file", "Choose File", "选择文件"),
        ("import.step.mapping", "Map Fields", "映射字段"),
        ("import.step.confirm", "Confirm", "确认"),
        ("import.required", "Required", "必填"),
        ("import.conflict.skip", "Skip duplicates", "跳过重复"),
        ("import.conflict.overwrite", "Overwrite existing", "覆盖现有"),
        ("import.conflict.create", "Always create new", "总是新建"),
        ("import.skipErrors", "Skip invalid rows and continue", "跳过错误行并继续"),
        ("import.report.success", "Imported %d", "已导入 %d 条"),
        ("import.report.skipped", "Skipped %d", "跳过 %d 条"),
        ("import.report.errors", "Errors %d", "错误 %d 条"),
        ("import.report.warnings", "Warnings %d", "警告 %d 条"),
        ("import.report.export", "Export Error Report…", "导出错误报告…"),
        (
            "import.error.encoding",
            "Unable to detect the file encoding. Save it as UTF-8 and try again.",
            "无法识别文件编码，请另存为 UTF-8 后重试。"
        ),
        ("import.error.row", "Row %d: %@", "第 %d 行：%@"),
        (
            "import.error.circular",
            "Row %d: a task cannot be its own subtask.",
            "第 %d 行：任务不能是自己的子任务。"
        ),
    ]

    /// Every other key the wizard, service and settings entry point use.
    private let supportingKeys: [String] = [
        "action.back",
        "action.next",
        "import.confirm.button",
        "import.confirm.overwriteAcknowledge",
        "import.confirm.overwriteWarning",
        "import.conflict.create",
        "import.conflict.create.detail",
        "import.conflict.overwrite",
        "import.conflict.overwrite.detail",
        "import.conflict.skip",
        "import.conflict.skip.detail",
        "import.conflict.title",
        "import.csv.title",
        "import.dateOrder",
        "import.dateOrder.dayFirst",
        "import.dateOrder.monthFirst",
        "import.delimiter.comma",
        "import.delimiter.semicolon",
        "import.delimiter.tab",
        "import.drop.hint",
        "import.drop.title",
        "import.encoding.gb18030",
        "import.encoding.utf16",
        "import.encoding.utf8",
        "import.encoding.utf8BOM",
        "import.error.cancelled",
        "import.error.circular",
        "import.error.delimiter",
        "import.error.duplicateID",
        "import.error.emptyFile",
        "import.error.encoding",
        "import.error.header",
        "import.error.invalidBool",
        "import.error.invalidDate",
        "import.error.invalidID",
        "import.error.invalidPriority",
        "import.error.invalidStatus",
        "import.error.missingParent",
        "import.error.missingTitle",
        "import.error.missingTitleColumn",
        "import.error.noEvents",
        "import.error.row",
        "import.error.snapshot",
        "import.error.tooLarge",
        "import.error.validationBlocked",
        "import.error.write",
        "import.field.allDay",
        "import.field.checklist",
        "import.field.completedAt",
        "import.field.createdAt",
        "import.field.dueDate",
        "import.field.id",
        "import.field.modifiedAt",
        "import.field.notes",
        "import.field.parentID",
        "import.field.priority",
        "import.field.project",
        "import.field.recurrence",
        "import.field.section",
        "import.field.startDate",
        "import.field.status",
        "import.field.tags",
        "import.field.title",
        "import.file.delimiter",
        "import.file.encoding",
        "import.file.hint",
        "import.ical.downgraded",
        "import.ical.events",
        "import.ical.parsed",
        "import.ical.title",
        "import.mapping.ignore",
        "import.mapping.title",
        "import.mapping.unnamedColumn",
        "import.preview.due",
        "import.preview.error",
        "import.preview.priority",
        "import.preview.project",
        "import.preview.row",
        "import.preview.status",
        "import.preview.title",
        "import.progress",
        "import.progress.hint",
        "import.progress.rows",
        "import.report.column.column",
        "import.report.column.rawValue",
        "import.report.column.reason",
        "import.report.column.row",
        "import.report.createdProjects",
        "import.report.createdTags",
        "import.report.errors",
        "import.report.errors.short",
        "import.report.export",
        "import.report.issueList",
        "import.report.skipped",
        "import.report.success",
        "import.report.title",
        "import.report.warnings",
        "import.report.warnings.short",
        "import.required",
        "import.skipErrors",
        "import.status.completed",
        "import.status.normal",
        "import.status.trashed",
        "import.status.wontDo",
        "import.step.confirm",
        "import.step.file",
        "import.step.mapping",
        "import.step.preview",
        "import.summary.conflicts",
        "import.summary.invalid",
        "import.summary.rows",
        "import.summary.warnings",
        "import.untitled",
        "import.warning.missingTimezone",
        "import.warning.recurrenceDowngraded",
        "import.warning.untitled",
        "settings.data.importCSV",
        "settings.data.importICal",
    ]

    func testSpecKeysShipThePrescribedCopy() throws {
        let en = try table("en")
        let zh = try table("zh-Hans")

        for (key, english, chinese) in specKeys {
            XCTAssertEqual(en[key], english, "en/\(key)")
            XCTAssertEqual(zh[key], chinese, "zh-Hans/\(key)")
        }
    }

    func testEverySupportingKeyShipsInBothLanguages() throws {
        let en = try table("en")
        let zh = try table("zh-Hans")

        for key in supportingKeys {
            let english = try XCTUnwrap(en[key], "missing en/\(key)")
            let chinese = try XCTUnwrap(zh[key], "missing zh-Hans/\(key)")
            XCTAssertFalse(english.trimmingCharacters(in: .whitespaces).isEmpty, "\(key) en is empty")
            XCTAssertFalse(chinese.trimmingCharacters(in: .whitespaces).isEmpty, "\(key) zh-Hans is empty")
        }
    }

    func testChineseCopyIsNotEnglishCopy() throws {
        let en = try table("en")
        let zh = try table("zh-Hans")

        for key in supportingKeys where !sharedSpellingKeys.contains(key) {
            guard let english = en[key], let chinese = zh[key] else { continue }
            XCTAssertNotEqual(english, chinese, "\(key) still shows English in zh-Hans")
        }
    }

    func testFormatArgumentsSurviveBothLanguages() throws {
        let en = try table("en")
        let zh = try table("zh-Hans")

        let countKeys = [
            "import.report.success",
            "import.report.skipped",
            "import.report.errors",
            "import.report.warnings",
            "import.error.row",
            "import.error.circular",
            "import.summary.rows",
        "import.summary.warnings",
            "import.summary.conflicts",
            "import.summary.invalid",
            "import.confirm.overwriteWarning",
            "import.progress.rows",
        ]
        for key in countKeys {
            let english = try XCTUnwrap(en[key])
            let chinese = try XCTUnwrap(zh[key])
            XCTAssertEqual(
                english.components(separatedBy: "%").count,
                chinese.components(separatedBy: "%").count,
                "\(key) must keep the same number of format arguments in both languages"
            )
        }
    }

    func testSettingsImportEntriesAreLocalized() throws {
        let en = try table("en")
        let zh = try table("zh-Hans")

        XCTAssertEqual(en["settings.data.importCSV"], "Import CSV…")
        XCTAssertEqual(zh["settings.data.importCSV"], "导入 CSV…")
        XCTAssertEqual(en["settings.data.importICal"], "Import iCal…")
        XCTAssertEqual(zh["settings.data.importICal"], "导入 iCal…")
    }
}
