import XCTest
@testable import Veyra

/// M1.3-B D2.2: `RepeatException` engine.
///
/// Three kinds, three behaviours:
/// - `exdate`   — the occurrence disappears, the series grid does not move.
/// - `override` — that one occurrence moves, the grid does not move.
/// - `split`    — the series ends here; the occurrence starts a new series.
@MainActor
final class RepeatExceptionM13BTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        calendar.firstWeekday = 1
        return calendar
    }

    private var engine: RecurrenceEngine {
        RecurrenceEngine(calendar: calendar, timeZone: calendar.timeZone)
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 9) -> Date {
        calendar.date(
            from: DateComponents(year: year, month: month, day: day, hour: hour)
        )!
    }

    private func day(_ offset: Int, hour: Int = 9) -> Date {
        var components = Calendar.current.dateComponents([.year, .month, .day], from: .now)
        components.hour = hour
        components.minute = 0
        components.second = 0
        let today = Calendar.current.date(from: components)!
        return Calendar.current.date(byAdding: .day, value: offset, to: today)!
    }

    private var daily: RecurrenceRule { RecurrenceRule(frequency: .daily) }

    // MARK: - Engine: applying exceptions to an occurrence list

    func testExdateRemovesExactlyOneOccurrence() {
        let dates = (1...5).map { date(2026, 1, $0) }

        let result = engine.applying([.exdate(date(2026, 1, 3))], to: dates)

        XCTAssertEqual(result, [date(2026, 1, 1), date(2026, 1, 2), date(2026, 1, 4), date(2026, 1, 5)])
    }

    func testExdateMatchesTheWholeCalendarDay() {
        let dates = [date(2026, 1, 3, hour: 9), date(2026, 1, 4, hour: 9)]
        let exception = RecurrenceException(kind: .exdate, originalDate: date(2026, 1, 3, hour: 23))

        XCTAssertEqual(engine.applying([exception], to: dates), [date(2026, 1, 4, hour: 9)])
    }

    func testOverrideMovesTheOccurrence() {
        let dates = (1...3).map { date(2026, 1, $0) }
        let moved = date(2026, 1, 10, hour: 14)

        let result = engine.applying(
            [.override(original: date(2026, 1, 2), movedTo: moved)],
            to: dates
        )

        XCTAssertEqual(result, [date(2026, 1, 1), date(2026, 1, 3), moved])
    }

    func testOverrideWithoutANewDateDropsTheOccurrence() {
        let dates = (1...3).map { date(2026, 1, $0) }
        let exception = RecurrenceException(kind: .override, originalDate: date(2026, 1, 2), newDate: nil)

        XCTAssertEqual(engine.applying([exception], to: dates), [date(2026, 1, 1), date(2026, 1, 3)])
    }

    func testSplitTruncatesTheSeriesAtTheSplitDate() {
        let dates = (1...5).map { date(2026, 1, $0) }

        let result = engine.applying([.split(at: date(2026, 1, 3))], to: dates)

        XCTAssertEqual(result, [date(2026, 1, 1), date(2026, 1, 2)], "the split occurrence belongs to the new series")
    }

    func testSplitOnTheFirstOccurrenceEmptiesTheSeries() {
        let dates = (1...3).map { date(2026, 1, $0) }

        XCTAssertTrue(engine.applying([.split(at: date(2026, 1, 1))], to: dates).isEmpty)
    }

    func testNoExceptionsReturnsTheInputUnchanged() {
        let dates = (1...3).map { date(2026, 1, $0) }
        XCTAssertEqual(engine.applying([], to: dates), dates)
    }

    // MARK: - Engine: occurrences() honours exceptions

    func testOccurrencesWithAnExdateStillFillTheRequestedLimit() {
        let result = engine.occurrences(
            start: date(2026, 1, 1),
            rule: daily,
            limit: 4,
            exceptions: [.exdate(date(2026, 1, 2))]
        )

        XCTAssertEqual(result, [date(2026, 1, 1), date(2026, 1, 3), date(2026, 1, 4), date(2026, 1, 5)])
    }

    func testOccurrencesStopAtASplit() {
        let result = engine.occurrences(
            start: date(2026, 1, 1),
            rule: daily,
            limit: 10,
            exceptions: [.split(at: date(2026, 1, 4))]
        )

        XCTAssertEqual(result, [date(2026, 1, 1), date(2026, 1, 2), date(2026, 1, 3)])
    }

    // MARK: - Engine: nextOccurrence() honours exceptions

    func testNextOccurrenceSkipsAnExdate() {
        let next = engine.nextOccurrence(
            after: date(2026, 1, 1),
            rule: daily,
            anchor: date(2026, 1, 1),
            exceptions: [.exdate(date(2026, 1, 2))]
        )

        XCTAssertEqual(next, date(2026, 1, 3))
    }

    func testNextOccurrenceSkipsSeveralConsecutiveExdates() {
        let next = engine.nextOccurrence(
            after: date(2026, 1, 1),
            rule: daily,
            anchor: date(2026, 1, 1),
            exceptions: [.exdate(date(2026, 1, 2)), .exdate(date(2026, 1, 3))]
        )

        XCTAssertEqual(next, date(2026, 1, 4))
    }

    func testNextOccurrenceReturnsNilAtASplit() {
        XCTAssertNil(engine.nextOccurrence(
            after: date(2026, 1, 1),
            rule: daily,
            anchor: date(2026, 1, 1),
            exceptions: [.split(at: date(2026, 1, 2))]
        ))
    }

    func testNextOccurrenceIgnoresOverridesBecauseTheyMoveTheInstanceNotTheGrid() {
        let next = engine.nextOccurrence(
            after: date(2026, 1, 1),
            rule: daily,
            anchor: date(2026, 1, 1),
            exceptions: [.override(original: date(2026, 1, 2), movedTo: date(2026, 1, 20))]
        )

        XCTAssertEqual(next, date(2026, 1, 2))
    }

    func testNextOccurrenceStillWorksWithoutExceptions() {
        XCTAssertEqual(engine.nextOccurrence(after: date(2026, 1, 1), rule: daily, anchor: date(2026, 1, 1)),
                       date(2026, 1, 2))
    }

    // MARK: - Model CRUD

    func testAddAndFetchExceptions() {
        let model = AppModel(inMemory: true)
        let seriesID = UUID()
        let taskID = UUID()

        let exception = model.addRepeatException(
            seriesID: seriesID,
            taskID: taskID,
            originalDate: day(0),
            kind: .exdate
        )

        XCTAssertEqual(model.repeatExceptions(for: seriesID).map(\.id), [exception.id])
        XCTAssertEqual(model.repeatExceptions(for: UUID()), [])
    }

    func testUpdateAndDeleteException() {
        let model = AppModel(inMemory: true)
        let seriesID = UUID()
        let exception = model.addRepeatException(
            seriesID: seriesID,
            taskID: UUID(),
            originalDate: day(0),
            kind: .exdate
        )

        model.updateRepeatException(exception, kind: .override, newDate: day(3))
        XCTAssertEqual(model.repeatExceptions(for: seriesID).first?.kind, .override)
        XCTAssertEqual(model.repeatExceptions(for: seriesID).first?.newDate, day(3))

        model.deleteRepeatException(exception)
        XCTAssertTrue(model.repeatExceptions(for: seriesID).isEmpty)
    }

    // MARK: - Skip / override / split through the model

    func testSkipOccurrenceAdvancesTheTaskAndRecordsAnExdate() {
        let model = AppModel(inMemory: true)
        let start = day(0)
        model.addTask(title: "Standup", dueDate: start, recurrence: daily)
        let task = model.tasks[0]

        XCTAssertTrue(model.skipOccurrence(of: task))

        XCTAssertEqual(task.dueDate, day(1))
        XCTAssertEqual(task.occurrenceIndex, 1)
        XCTAssertEqual(
            model.repeatExceptions(for: task.seriesID!).map(\.kind),
            [.exdate]
        )
    }

    func testSkippingDoesNotRecreateTheSkippedOccurrenceOnCompletion() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Standup", dueDate: day(0), recurrence: daily)
        let task = model.tasks[0]
        model.skipOccurrence(of: task)

        model.toggleCompletion(task)

        XCTAssertEqual(model.tasks.count, 2)
        XCTAssertEqual(model.tasks.first { $0.id != task.id }?.dueDate, day(2))
    }

    func testSkipReturnsFalseForANonRepeatingTask() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Once", dueDate: day(0))
        let task = model.tasks[0]

        XCTAssertFalse(model.skipOccurrence(of: task))
    }

    func testSkipShiftsTheStartDateWithTheDueDate() {
        let model = AppModel(inMemory: true)
        model.addTask(
            title: "Standup",
            dueDate: day(0, hour: 10),
            startDate: day(0, hour: 9),
            recurrence: daily
        )
        let task = model.tasks[0]

        model.skipOccurrence(of: task)

        XCTAssertEqual(
            Calendar.current.dateComponents([.hour], from: task.startDate!).hour,
            9,
            "the start time must keep its wall-clock time"
        )
    }

    func testOverrideMovesTheOccurrenceButKeepsTheSeriesGrid() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Standup", dueDate: day(0), recurrence: daily)
        let task = model.tasks[0]
        let moved = day(5)

        let exception = model.overrideOccurrence(of: task, to: moved)

        XCTAssertNotNil(exception)
        XCTAssertEqual(task.dueDate, moved)
        XCTAssertEqual(model.repeatExceptions(for: task.seriesID!).first?.kind, .override)

        model.toggleCompletion(task)

        XCTAssertEqual(model.tasks.first { $0.id != task.id }?.dueDate, day(1))
    }

    func testSplitStartsANewSeriesAndCarriesTheRemainingCount() {
        let model = AppModel(inMemory: true)
        let rule = RecurrenceRule(frequency: .daily, count: 5)
        model.addTask(title: "Standup", dueDate: day(2), recurrence: rule)
        let task = model.tasks[0]
        let oldSeriesID = task.seriesID!
        task.occurrenceIndex = 2

        let newSeriesID = model.splitSeries(at: task)

        XCTAssertNotEqual(newSeriesID, oldSeriesID)
        XCTAssertEqual(task.seriesID, newSeriesID)
        XCTAssertEqual(task.occurrenceIndex, 0)
        XCTAssertEqual(task.recurrenceRule?.count, 3, "5 occurrences minus the 3 already produced")
        XCTAssertEqual(model.repeatExceptions(for: oldSeriesID).first?.kind, .split)

        // The new series advances on its own: the next completion is d3, not d0.
        model.toggleCompletion(task)
        XCTAssertEqual(model.tasks.first { $0.id != task.id }?.dueDate, day(3))
    }

    func testSplitKeepsUntilUnchanged() {
        let model = AppModel(inMemory: true)
        let until = day(20)
        let rule = RecurrenceRule(frequency: .daily, until: until)
        model.addTask(title: "Standup", dueDate: day(0), recurrence: rule)
        let task = model.tasks[0]

        _ = model.splitSeries(at: task)

        XCTAssertEqual(task.recurrenceRule?.until, until)
    }

    func testSplitReturnsNilForANonRepeatingTask() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Once", dueDate: day(0))
        let task = model.tasks[0]

        XCTAssertNil(model.splitSeries(at: task))
    }

    func testSplittingAnExhaustedSeriesEndsTheRepeat() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Standup", dueDate: day(0), recurrence: RecurrenceRule(frequency: .daily, count: 2))
        let task = model.tasks[0]
        task.occurrenceIndex = 2

        XCTAssertNil(model.splitSeries(at: task))
        XCTAssertNil(task.recurrenceRule)
    }
}
