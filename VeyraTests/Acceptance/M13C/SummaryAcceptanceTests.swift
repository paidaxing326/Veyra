import XCTest
import SwiftData
@testable import Veyra

/// M1.3-C acceptance — Summary page and Weekly Review.
@MainActor
final class SummaryAcceptanceTests: XCTestCase {

    private var model: AppModel!
    private var calendar: Calendar { Calendar.current }

    override func setUp() async throws {
        model = AppModel(inMemory: true)
    }

    override func tearDown() async throws {
        let defaults = UserDefaults.standard
        for key in defaults.dictionaryRepresentation().keys
        where key.hasPrefix("weeklyreview.reflection.") {
            defaults.removeObject(forKey: key)
        }
        model = nil
    }

    private var startOfToday: Date { calendar.startOfDay(for: .now) }
    private func day(_ offset: Int) -> Date {
        calendar.date(byAdding: .day, value: offset, to: startOfToday)!
    }

    private func task(_ title: String) -> TaskItem? {
        model.tasks.first { $0.title == title }
    }

    private func notes() -> [NoteItem] {
        let descriptor = FetchDescriptor<NoteItem>()
        return (try? model.container.mainContext.fetch(descriptor)) ?? []
    }

    // MARK: - Today / week stats

    func testSummaryStatsCountTodayCompletedCreatedOverdueAndOpen() throws {
        model.addTask(title: "done", dueDate: day(0))
        model.addTask(title: "open-today", dueDate: day(0))
        model.addTask(title: "overdue", dueDate: day(-1))
        model.addTask(title: "future", dueDate: day(9))
        model.toggleCompletion(try XCTUnwrap(task("done")))

        let stats = model.summaryStats()

        XCTAssertEqual(stats.completedToday, 1)
        XCTAssertEqual(stats.createdToday, 4)
        XCTAssertEqual(stats.overdue, 1)
        XCTAssertEqual(stats.open, 3)
        XCTAssertEqual(stats.openDueToday, 2)
        XCTAssertEqual(stats.completionRateToday, 1.0 / 3.0, accuracy: 0.0001)
    }

    func testWeekStatsUseTheCalendarWeekBoundary() throws {
        model.addTask(title: "done-recently", dueDate: day(0))
        model.toggleCompletion(try XCTUnwrap(task("done-recently")))

        let stats = model.summaryStats()

        XCTAssertEqual(stats.createdThisWeek, 1)
        XCTAssertEqual(stats.completedThisWeek, 1)
        XCTAssertGreaterThanOrEqual(stats.openDueThisWeek, 0)
    }

    func testCompletionRateIsZeroWhenThereIsNoDenominator() {
        model.addTask(title: "someday", dueDate: nil)
        let stats = model.summaryStats()
        XCTAssertEqual(stats.completionRateToday, 0)
        XCTAssertEqual(stats.completionRateWeek, 0)
    }

    func testWontDoTasksAreExcludedFromOpenOverdueAndRates() throws {
        model.addTask(title: "abandoned", dueDate: day(-1))
        model.setWontDo(true, for: try XCTUnwrap(task("abandoned")))

        let stats = model.summaryStats()

        XCTAssertEqual(stats.open, 0)
        XCTAssertEqual(stats.overdue, 0)
        XCTAssertEqual(stats.openDueToday, 0)
    }

    // MARK: - Plan My Day

    func testPlanMyDayIncludesOverdueAndDueTodayOnly() {
        model.addTask(title: "overdue", dueDate: day(-2))
        model.addTask(title: "today", dueDate: day(0))
        model.addTask(title: "tomorrow", dueDate: day(1))
        model.addTask(title: "undated", dueDate: nil)

        let titles = Set(model.planMyDayTasks().map(\.title))

        XCTAssertEqual(titles, ["overdue", "today"])
    }

    func testPlanMyDayExcludesCompletedAndWontDo() throws {
        model.addTask(title: "done", dueDate: day(0))
        model.addTask(title: "abandoned", dueDate: day(0))
        model.toggleCompletion(try XCTUnwrap(task("done")))
        model.setWontDo(true, for: try XCTUnwrap(task("abandoned")))

        XCTAssertTrue(model.planMyDayTasks().isEmpty)
    }

    func testPlanMyDaySortsOverdueBeforeToday() {
        model.addTask(title: "today", dueDate: day(0))
        model.addTask(title: "overdue", dueDate: day(-3))

        XCTAssertEqual(model.planMyDayTasks().map(\.title), ["overdue", "today"])
    }

    // MARK: - Recently completed

    func testRecentlyCompletedIsNewestFirstAndRespectsTheLimit() async throws {
        model.addTask(title: "first")
        model.addTask(title: "second")
        model.toggleCompletion(try XCTUnwrap(task("first")))
        try await Task.sleep(for: .milliseconds(10))
        model.toggleCompletion(try XCTUnwrap(task("second")))

        let titles = model.recentlyCompletedTasks(limit: 1).map(\.title)
        XCTAssertEqual(titles, ["second"])
        XCTAssertEqual(model.recentlyCompletedTasks(limit: 10).count, 2)
    }

    func testRecentlyCompletedIgnoresOpenTasks() {
        model.addTask(title: "open")
        XCTAssertTrue(model.recentlyCompletedTasks().isEmpty)
    }

    // MARK: - Weekly review

    func testWeeklyReviewSplitsCompletedOverdueAndUpcoming() throws {
        let weekStart = calendar.dateInterval(of: .weekOfYear, for: .now)!.start
        model.addTask(title: "done", dueDate: day(0))
        model.addTask(title: "late", dueDate: day(-1))
        model.addTask(title: "soon", dueDate: day(0))
        model.toggleCompletion(try XCTUnwrap(task("done")))

        let stats = model.weeklyReviewStats(weekStart: weekStart)

        XCTAssertEqual(stats.completed, 1)
        XCTAssertEqual(stats.overdue, 1)
        XCTAssertEqual(stats.openDueThisWeek, 1)
        XCTAssertEqual(stats.completedTasks.map(\.title), ["done"])
        XCTAssertEqual(stats.overdueTasks.map(\.title), ["late"])
        XCTAssertEqual(stats.upcomingTasks.map(\.title), ["soon"])
    }

    func testWeeklyReviewCompletionRateUsesCompletedPlusOpenDue() throws {
        let weekStart = calendar.dateInterval(of: .weekOfYear, for: .now)!.start
        model.addTask(title: "a", dueDate: day(0))
        model.addTask(title: "b", dueDate: day(0))
        model.addTask(title: "c", dueDate: day(0))
        model.toggleCompletion(try XCTUnwrap(task("a")))

        let stats = model.weeklyReviewStats(weekStart: weekStart)
        XCTAssertEqual(stats.completionRate, 1.0 / 3.0, accuracy: 0.0001)
    }

    func testWeeklyReviewSuggestionsFavourOverdueAndHighPriority() throws {
        let weekStart = calendar.dateInterval(of: .weekOfYear, for: .now)!.start
        model.addTask(title: "low", dueDate: day(0), priority: 0)
        model.addTask(title: "high", dueDate: day(0), priority: 3)
        model.addTask(title: "late", dueDate: day(-1), priority: 0)

        let stats = model.weeklyReviewStats(weekStart: weekStart)
        let titles = Set(stats.suggestions.map(\.title))

        XCTAssertTrue(titles.contains("high"))
        XCTAssertTrue(titles.contains("late"))
        XCTAssertFalse(titles.contains("low"))
    }

    // MARK: - Reflection

    func testReflectionRoundTripsAndClears() {
        let weekStart = calendar.dateInterval(of: .weekOfYear, for: .now)!.start
        XCTAssertTrue(model.weeklyReflection(weekStart: weekStart).isEmpty)

        var reflection = WeeklyReflection()
        reflection.fulfilling = "Shipped the matrix"
        reflection.obstacles = "Too many meetings"
        model.setWeeklyReflection(reflection, weekStart: weekStart)

        let loaded = model.weeklyReflection(weekStart: weekStart)
        XCTAssertEqual(loaded.fulfilling, "Shipped the matrix")
        XCTAssertEqual(loaded.obstacles, "Too many meetings")
        XCTAssertFalse(loaded.isEmpty)

        model.clearWeeklyReflection(weekStart: weekStart)
        XCTAssertTrue(model.weeklyReflection(weekStart: weekStart).isEmpty)
    }

    func testReflectionsAreIsolatedPerWeek() {
        let weekStart = calendar.dateInterval(of: .weekOfYear, for: .now)!.start
        let nextWeek = calendar.date(byAdding: .day, value: 7, to: weekStart)!

        var reflection = WeeklyReflection()
        reflection.takeaways = "Keep it small"
        model.setWeeklyReflection(reflection, weekStart: weekStart)

        XCTAssertEqual(model.weeklyReflection(weekStart: nextWeek).takeaways, "")
        XCTAssertEqual(model.weeklyReflection(weekStart: weekStart).takeaways, "Keep it small")
    }

    func testSettingAnEmptyReflectionRemovesTheStoredValue() {
        let weekStart = calendar.dateInterval(of: .weekOfYear, for: .now)!.start
        var reflection = WeeklyReflection()
        reflection.milestones = "x"
        model.setWeeklyReflection(reflection, weekStart: weekStart)

        model.setWeeklyReflection(WeeklyReflection(), weekStart: weekStart)

        XCTAssertTrue(model.weeklyReflection(weekStart: weekStart).isEmpty)
    }

    func testSaveAsNoteWritesANoteWithTheReflectionBody() throws {
        let weekStart = calendar.dateInterval(of: .weekOfYear, for: .now)!.start
        var reflection = WeeklyReflection()
        reflection.fulfilling = "Deep work"
        reflection.obstacles = "Slack"
        model.setWeeklyReflection(reflection, weekStart: weekStart)

        let noteID = try XCTUnwrap(model.saveWeeklyReflectionAsNote(weekStart: weekStart))
        let note = try XCTUnwrap(notes().first { $0.id == noteID })

        XCTAssertFalse(note.title.isEmpty)
        XCTAssertTrue(note.body.contains("Deep work"))
        XCTAssertTrue(note.body.contains("Slack"))
        XCTAssertEqual(note.tags, ["Weekly Review"])
    }

    func testSaveAsNoteReturnsNilForAnEmptyReflection() {
        let weekStart = calendar.dateInterval(of: .weekOfYear, for: .now)!.start
        XCTAssertNil(model.saveWeeklyReflectionAsNote(weekStart: weekStart))
    }
}
