import XCTest
@testable import Veyra

/// M1.3-C localization gate: every string introduced by the matrix, summary and weekly
/// review surfaces must exist in both English and Simplified Chinese, and must not be
/// a bare key leaking into the UI.
final class MatrixSummaryLocalizationTests: XCTestCase {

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

    private let keys = [
        "matrix.title", "matrix.subtitle", "matrix.view", "matrix.addTask",
        "matrix.defaultProfileName", "matrix.newView", "matrix.renameView",
        "matrix.deleteView", "matrix.deleteView.confirm", "matrix.deleteView.message",
        "matrix.moreActions", "matrix.group.noDate", "matrix.group.completed",
        "matrix.quadrant.empty", "matrix.quadrant.empty.hint", "matrix.moveToQuadrant",
        "matrix.removeFromMatrix", "matrix.openDetail", "matrix.profileName.placeholder",
        "matrix.hidden.title", "matrix.hidden.showAll",
        "matrix.newTask.title", "matrix.newTask.placeholder",
        "matrix.quadrant.urgentImportant", "matrix.quadrant.notUrgentImportant",
        "matrix.quadrant.urgentNotImportant", "matrix.quadrant.notUrgentNotImportant",
        "task.complete", "task.reopen",
        "summary.today.title", "summary.week.title", "summary.scope",
        "summary.scope.today", "summary.scope.week", "summary.weeklyReview",
        "summary.createdToday", "summary.createdThisWeek", "summary.completionRate",
        "summary.dueToday", "summary.dueThisWeek", "summary.planMyDay.title",
        "summary.planMyDay.subtitle", "summary.openToday", "summary.planMyDay.clear",
        "weeklyReview.title", "weeklyReview.previousWeek", "weeklyReview.nextWeek",
        "weeklyReview.thisWeek", "weeklyReview.completed", "weeklyReview.created",
        "weeklyReview.overdue", "weeklyReview.completionRate", "weeklyReview.completed.empty",
        "weeklyReview.overdue.empty", "weeklyReview.upcoming", "weeklyReview.upcoming.empty",
        "weeklyReview.suggestions", "weeklyReview.suggestions.empty", "weeklyReview.clear",
        "weeklyReview.clear.confirm", "weeklyReview.clear.message", "weeklyReview.reflection",
        "weeklyReview.prompt.fulfilling", "weeklyReview.prompt.obstacles",
        "weeklyReview.prompt.milestones", "weeklyReview.prompt.takeaways",
        "weeklyReview.saveAsNote", "weeklyReview.savedAsNote", "weeklyReview.noteTitle",
        "rail.matrix", "rail.habit", "rail.focus", "rail.countdown", "rail.summary",
        "action.done"
    ]

    func testMatrixAndSummaryKeysExistInBothLanguages() throws {
        let en = try table("en")
        let zh = try table("zh-Hans")

        for key in keys {
            XCTAssertNotNil(en[key], "missing en/\(key)")
            XCTAssertNotNil(zh[key], "missing zh-Hans/\(key)")
            XCTAssertNotEqual(en[key], zh[key], "\(key) is identical in both languages")
            XCTAssertFalse(en[key]?.contains(key) == true, "\(key) leaks its key as en value")
            XCTAssertFalse(zh[key]?.contains(key) == true, "\(key) leaks its key as zh value")
        }
    }

    func testNoEmptyTranslations() throws {
        let en = try table("en")
        let zh = try table("zh-Hans")

        for key in keys {
            XCTAssertFalse(en[key]?.trimmingCharacters(in: .whitespaces).isEmpty ?? true, key)
            XCTAssertFalse(zh[key]?.trimmingCharacters(in: .whitespaces).isEmpty ?? true, key)
        }
    }
}
