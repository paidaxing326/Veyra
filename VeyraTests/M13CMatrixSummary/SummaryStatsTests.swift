import XCTest
import SwiftData
@testable import Veyra

/// M1.3-C Workstream E — Summary + weekly review statistics.
///
/// The numbers are the product: every card must agree with the list queries. These
/// tests pin the day/week boundaries, the completion rate and the reflection store.
@MainActor
final class SummaryStatsTests: XCTestCase {

    private var model: AppModel!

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

    private func task(_ title: String) -> TaskItem? {
        model.tasks.first { $0.title == title }
    }

    private var startOfToday: Date {
        Calendar.current.startOfDay(for: .now)
    }

    private var tomorrow: Date {
        Calendar.current.date(byAdding: .day, value: 1, to: startOfToday)!
    }

    private var yesterday: Date {
        Calendar.current.date(byAdding: .day, value: -1, to: startOfToday)!
    }

    private var inEightDays: Date {
        Calendar.current.date(byAdding: .day, value: 8, to: startOfToday)!
    }

    // MARK: - Today

    func testSummaryStatsCountTodayCreatedCompletedOverdueAndOpen() throws {
        model.addTask(title: "done-today")
        model.addTask(title: "open-today", dueDate: startOfToday.addingTimeInterval(3600))
        model.addTask(title: "overdue", dueDate: yesterday)
        model.addTask(title: "future", dueDate: inEightDays)

        let done = try XCTUnwrap(task("done-today"))
        model.toggleCompletion(done)

        let stats = model.summaryStats()

        XCTAssertEqual(stats.completedToday, 1)
        XCTAssertEqual(stats.createdToday, 4)
        XCTAssertEqual(stats.overdue, 1)
        XCTAssertEqual(stats.open, 3)
        XCTAssertEqual(stats.openDueToday, 2) // open-today + overdue
        XCTAssertEqual(stats.completionRateToday, 1.0 / 3.0, accuracy: 0.0001)
    }

    func testCompletionRateIsZeroWhenNothingWasCompletedOrDue() {
        model.addTask(title: "someday")

        let stats = model.summaryStats()

        XCTAssertEqual(stats.completedToday, 0)
        XCTAssertEqual(stats.openDueToday, 0)
        XCTAssertEqual(stats.completionRateToday, 0)
    }

    func testWontDoTasksAreExcludedFromOpenAndOverdue() throws {
        model.addTask(title: "abandoned", dueDate: yesterday)
        let abandoned = try XCTUnwrap(task("abandoned"))
        model.setWontDo(true, for: abandoned)

        let stats = model.summaryStats()

        XCTAssertEqual(stats.open, 0)
        XCTAssertEqual(stats.overdue, 0)
        XCTAssertEqual(stats.openDueToday, 0)
    }

    // MARK: - Week

    func testWeekStatsUseTheLocalWeekBoundary() throws {
        model.addTask(title: "week-task")
        let task = try XCTUnwrap(task("week-task"))
        model.toggleCompletion(task)

        model.addTask(title: "week-open", dueDate: startOfToday.addingTimeInterval(7200))

        let stats = model.summaryStats()

        XCTAssertEqual(stats.completedThisWeek, 1)
        XCTAssertEqual(stats.createdThisWeek, 2)
        XCTAssertEqual(stats.openDueThisWeek, 1)
        XCTAssertEqual(stats.completionRateWeek, 0.5, accuracy: 0.0001)
    }

    // MARK: - Recent + Plan My Day

    func testRecentlyCompletedIsNewestFirstAndLimited() throws {
        model.addTask(title: "first")
        model.addTask(title: "second")
        model.toggleCompletion(try XCTUnwrap(task("first")))
        model.toggleCompletion(try XCTUnwrap(task("second")))

        let recent = model.recentlyCompletedTasks(limit: 2)

        XCTAssertEqual(recent.count, 2)
        XCTAssertEqual(recent.first?.title, "second")
        XCTAssertEqual(recent.last?.title, "first")
    }

    func testPlanMyDayIncludesOverdueAndTodayButNotTomorrow() {
        model.addTask(title: "overdue", dueDate: yesterday)
        model.addTask(title: "today", dueDate: startOfToday.addingTimeInterval(3600))
        model.addTask(title: "tomorrow", dueDate: tomorrow)
        model.addTask(title: "someday")

        let titles = Set(model.planMyDayTasks().map(\.title))

        XCTAssertEqual(titles, ["overdue", "today"])
    }

    // MARK: - Weekly review

    func testWeeklyReviewListsCompletedOverdueAndUpcoming() throws {
        let weekStart = Calendar.current.dateInterval(of: .weekOfYear, for: .now)!.start

        model.addTask(title: "done")
        model.toggleCompletion(try XCTUnwrap(task("done")))

        model.addTask(title: "late", dueDate: yesterday, priority: 3)
        model.addTask(title: "soon", dueDate: startOfToday.addingTimeInterval(7200), priority: 0)

        let stats = model.weeklyReviewStats(weekStart: weekStart)

        XCTAssertEqual(stats.completed, 1)
        XCTAssertEqual(stats.overdue, 1)
        XCTAssertEqual(stats.upcomingTasks.map(\.title), ["soon"])
        XCTAssertEqual(stats.overdueTasks.map(\.title), ["late"])
        XCTAssertEqual(stats.completionRate, 0.5, accuracy: 0.0001)
        // Overdue tasks are suggested for next week.
        XCTAssertEqual(stats.suggestions.map(\.title), ["late"])
    }

    func testWeeklyReviewCompletionRateIsZeroWithoutData() {
        let weekStart = Calendar.current.dateInterval(of: .weekOfYear, for: .now)!.start
        let stats = model.weeklyReviewStats(weekStart: weekStart)

        XCTAssertEqual(stats.completed, 0)
        XCTAssertEqual(stats.completionRate, 0)
        XCTAssertTrue(stats.suggestions.isEmpty)
    }

    // MARK: - Reflection

    func testWeeklyReflectionRoundTripsAndClears() {
        let weekStart = Calendar.current.dateInterval(of: .weekOfYear, for: .now)!.start

        var reflection = WeeklyReflection()
        reflection.fulfilling = "Shipped the matrix"
        reflection.obstacles = "Too many meetings"

        model.setWeeklyReflection(reflection, weekStart: weekStart)

        XCTAssertEqual(model.weeklyReflection(weekStart: weekStart), reflection)

        model.clearWeeklyReflection(weekStart: weekStart)

        XCTAssertTrue(model.weeklyReflection(weekStart: weekStart).isEmpty)
    }

    func testEmptyReflectionIsNotPersisted() {
        let weekStart = Calendar.current.dateInterval(of: .weekOfYear, for: .now)!.start
        model.setWeeklyReflection(WeeklyReflection(), weekStart: weekStart)

        XCTAssertTrue(model.weeklyReflection(weekStart: weekStart).isEmpty)
    }

    func testSaveWeeklyReflectionAsNoteCreatesANote() throws {
        let weekStart = Calendar.current.dateInterval(of: .weekOfYear, for: .now)!.start
        var reflection = WeeklyReflection()
        reflection.fulfilling = "Shipped the matrix"
        reflection.takeaways = "Smaller scope ships faster"
        model.setWeeklyReflection(reflection, weekStart: weekStart)

        let noteID = try XCTUnwrap(model.saveWeeklyReflectionAsNote(weekStart: weekStart))

        let context = model.container.mainContext
        let descriptor = FetchDescriptor<NoteItem>()
        let notes = try context.fetch(descriptor)

        XCTAssertEqual(notes.count, 1)
        XCTAssertEqual(notes.first?.id, noteID)
        XCTAssertTrue(notes.first?.body.contains("Shipped the matrix") == true)
        XCTAssertTrue(notes.first?.body.contains("Smaller scope ships faster") == true)
    }

    func testSaveWeeklyReflectionRefusesAnEmptyReflection() {
        let weekStart = Calendar.current.dateInterval(of: .weekOfYear, for: .now)!.start

        XCTAssertNil(model.saveWeeklyReflectionAsNote(weekStart: weekStart))
    }
}
