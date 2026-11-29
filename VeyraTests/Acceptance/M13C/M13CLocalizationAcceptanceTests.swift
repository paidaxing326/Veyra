import XCTest
@testable import Veyra

/// M1.3-C acceptance — bilingual coverage for every surface added in this sprint.
///
/// `docs/engineering/TESTING.md` L-01 makes `en` + `zh-Hans` String Catalog coverage a **P0**
/// gate, and `docs/design/DESIGN.md` L1 forbids user-visible strings that do not come from
/// the catalog. These tests therefore assert catalog membership, not just "the text
/// happens to be readable".
final class M13CLocalizationAcceptanceTests: XCTestCase {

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

    private func assertKeys(_ keys: [String], file: StaticString = #filePath, line: UInt = #line) throws {
        let en = try table("en")
        let zh = try table("zh-Hans")
        for key in keys {
            XCTAssertNotNil(en[key], "missing en/\(key)", file: file, line: line)
            XCTAssertNotNil(zh[key], "missing zh-Hans/\(key)", file: file, line: line)
            XCTAssertFalse(en[key]?.isEmpty ?? true, "empty en/\(key)", file: file, line: line)
            XCTAssertFalse(zh[key]?.isEmpty ?? true, "empty zh-Hans/\(key)", file: file, line: line)
        }
    }

    private func assertDistinct(_ keys: [String], file: StaticString = #filePath, line: UInt = #line) throws {
        let en = try table("en")
        let zh = try table("zh-Hans")
        for key in keys {
            XCTAssertNotEqual(en[key], zh[key], "\(key) is identical in both languages", file: file, line: line)
        }
    }

    // MARK: - Matrix

    func testMatrixKeysExistInBothLanguages() throws {
        try assertKeys([
            "matrix.title", "matrix.subtitle", "matrix.addTask", "matrix.moveToQuadrant",
            "matrix.removeFromMatrix", "matrix.newView", "matrix.renameView", "matrix.deleteView",
            "matrix.quadrant.urgentImportant", "matrix.quadrant.notUrgentImportant",
            "matrix.quadrant.urgentNotImportant", "matrix.quadrant.notUrgentNotImportant",
            "matrix.quadrant.empty", "matrix.group.completed", "matrix.group.noDate",
            "matrix.hidden.title", "matrix.hidden.showAll"
        ])
        try assertDistinct(["matrix.title", "matrix.addTask", "matrix.quadrant.urgentImportant"])
    }

    // MARK: - Summary / weekly review

    func testSummaryAndWeeklyReviewKeysExistInBothLanguages() throws {
        try assertKeys([
            "summary.completedToday", "summary.createdToday", "summary.overdue",
            "summary.open", "summary.completionRate", "summary.planMyDay.title",
            "summary.recent.title", "summary.weeklyReview",
            "weeklyReview.title", "weeklyReview.completed", "weeklyReview.overdue",
            "weeklyReview.upcoming", "weeklyReview.reflection", "weeklyReview.saveAsNote",
            "weeklyReview.prompt.fulfilling", "weeklyReview.prompt.obstacles"
        ])
        try assertDistinct(["summary.completedToday", "weeklyReview.title"])
    }

    // MARK: - Habit

    func testHabitKeysExistInTheStringCatalog() throws {
        try assertKeys([
            "habit.add", "habit.edit", "habit.archive", "habit.delete", "habit.checkIn",
            "habit.empty.title", "habit.filter.active", "habit.frequency.daily",
            "habit.editor.create", "habit.editor.name", "habit.stat.current",
            "habit.stat.best", "habit.stat.rate", "habit.heatmap.title"
        ])
    }

    // MARK: - Focus

    func testFocusKeysExistInTheStringCatalog() throws {
        try assertKeys([
            "focus.title", "focus.start", "focus.pause", "focus.resume", "focus.reset",
            "focus.mode.pomodoro", "focus.mode.stopwatch", "focus.mode.countdown",
            "focus.stat.today", "focus.stat.week", "focus.stat.total", "focus.stat.sessions",
            "focus.history.title", "focus.linkTask", "focus.autoBreak"
        ])
    }

    // MARK: - Countdown

    func testCountdownKeysExistInTheStringCatalog() throws {
        try assertKeys([
            "countdown.title", "countdown.add", "countdown.edit", "countdown.archive",
            "countdown.unarchive", "countdown.delete", "countdown.repeatYearly",
            "countdown.unit.days", "countdown.unit.ago", "countdown.empty.title",
            "countdown.editor.create", "countdown.editor.date", "countdown.pin"
        ])
    }

    // MARK: - Filter editor

    func testFilterEditorNotAndNestedKeysExist() throws {
        try assertKeys([
            "filter.not", "filter.addGroup", "filter.removeGroup", "filter.group.accessibility",
            "filter.error.emptyGroup", "filter.locked.tooDeep"
        ])
        try assertDistinct(["filter.not", "filter.addGroup"])
    }

    // MARK: - Calendar

    func testCalendarContextMenuKeysExist() throws {
        try assertKeys([
            "calendar.task.openDetail", "calendar.task.noTasks",
            "task.due.today", "task.due.tomorrow", "task.moveTo",
            "task.row.complete", "task.row.incomplete", "task.wontDo.reopen"
        ])
        try assertDistinct(["calendar.task.openDetail", "task.due.today"])
    }

    // MARK: - Round 2: calendar + habit reminder keys

    /// Round 1 left the calendar mode titles and the habit reminder body on the
    /// `VeyraL10n` inline fallback. L-01 requires 100% String Catalog coverage, and
    /// these keys are reachable from M1.3-C surfaces (month view, all-day row,
    /// add-cell button, habit reminder).
    func testCalendarModeAndHabitReminderKeysExistInTheStringCatalog() throws {
        try assertKeys([
            "calendar.mode.month", "calendar.mode.week", "calendar.mode.threeDay",
            "calendar.mode.day", "calendar.mode.agenda",
            "calendar.allDay", "calendar.addCell", "calendar.addCell.hint",
            "calendar.newTask", "calendar.newTask.title", "calendar.agenda.empty",
            "habit.reminder.body"
        ])
        try assertDistinct(["calendar.mode.month", "calendar.allDay", "habit.reminder.body"])
    }

    // MARK: - No English leakage

    func testChineseTableHasNoEnglishLeakageForNewKeys() throws {
        let zh = try table("zh-Hans")
        let keys = [
            "matrix.title", "matrix.addTask", "summary.completedToday", "weeklyReview.title",
            "filter.not", "filter.addGroup", "calendar.task.openDetail"
        ]
        for key in keys {
            let value = zh[key] ?? ""
            XCTAssertFalse(
                value.range(of: "[A-Za-z]{4,}", options: .regularExpression) != nil,
                "zh-Hans/\(key) looks untranslated: \(value)"
            )
        }
    }

    /// Every new matrix/summary/filter/calendar key must be non-empty in both tables.
    func testNoNewKeyIsEmpty() throws {
        let en = try table("en")
        let zh = try table("zh-Hans")
        let prefixes = ["matrix.", "summary.", "weeklyReview.", "filter.", "calendar."]
        for (key, value) in en where prefixes.contains(where: { key.hasPrefix($0) }) {
            XCTAssertFalse(value.isEmpty, "empty en/\(key)")
            XCTAssertNotNil(zh[key], "zh-Hans missing \(key)")
        }
    }
}
