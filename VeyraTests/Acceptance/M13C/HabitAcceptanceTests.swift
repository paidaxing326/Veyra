import XCTest
@testable import Veyra

/// M1.3-C acceptance — Habit module.
@MainActor
final class HabitAcceptanceTests: XCTestCase {

    private var model: AppModel!
    private var store: ModuleStore!
    private var calendar: Calendar { Calendar.current }

    override func setUp() async throws {
        model = AppModel(inMemory: true)
        store = model.moduleStore
    }

    override func tearDown() async throws {
        model = nil
        store = nil
    }

    private var startOfToday: Date { calendar.startOfDay(for: .now) }
    private func day(_ offset: Int) -> Date {
        calendar.date(byAdding: .day, value: offset, to: startOfToday)!
    }

    private func habit(_ name: String) -> HabitItem? {
        store.habits.first { $0.name == name }
    }

    // MARK: - CRUD

    func testAddHabitAppearsInTheActiveListWithAscendingSortOrder() {
        let first = store.addHabit(name: "  Read  ", emoji: "📚", colorHex: "#FF0000")
        let second = store.addHabit(name: "Walk")

        XCTAssertEqual(first.name, "Read")
        XCTAssertEqual(first.emoji, "📚")
        XCTAssertEqual(first.colorHex, "#FF0000")
        XCTAssertEqual(first.frequency, .daily)
        XCTAssertEqual(store.activeHabits.map(\.name), ["Read", "Walk"])
        XCTAssertEqual(second.sortOrder, first.sortOrder + 1)
    }

    func testEditingAHabitPersistsThroughSaveHabit() throws {
        let item = store.addHabit(name: "Read")
        item.name = "Read 20 pages"
        item.targetCount = 2
        store.saveHabit(item)

        let reloaded = try XCTUnwrap(habit("Read 20 pages"))
        XCTAssertEqual(reloaded.targetCount, 2)
    }

    func testArchiveHidesTheHabitButKeepsItsHistory() throws {
        let item = store.addHabit(name: "Read")
        store.checkIn(item, on: day(0), value: 1)
        store.setArchived(true, for: item)

        XCTAssertEqual(store.activeHabits.count, 0)
        XCTAssertEqual(store.archivedHabits.count, 1)
        XCTAssertEqual(store.checkins(for: item).count, 1)

        store.setArchived(false, for: item)
        XCTAssertEqual(store.activeHabits.count, 1)
    }

    func testDeleteIsSoftAndRemovesTheHabitFromEveryList() throws {
        let item = store.addHabit(name: "Read")
        store.deleteHabit(item)

        XCTAssertTrue(item.isTrashed)
        XCTAssertTrue(item.isArchived)
        XCTAssertEqual(store.habits.count, 0)
        XCTAssertEqual(store.activeHabits.count, 0)
        XCTAssertEqual(store.archivedHabits.count, 0)
    }

    // MARK: - Check-in / skip / undo

    func testCheckInRecordsAValueAndANoteForTheDay() throws {
        let item = store.addHabit(name: "Water")
        store.checkIn(item, on: day(0), value: 2, note: "  two glasses  ")

        let record = try XCTUnwrap(store.checkins(for: item).first)
        XCTAssertEqual(record.kind, .checkin)
        XCTAssertEqual(record.value, 2)
        XCTAssertEqual(record.note, "two glasses")
        XCTAssertTrue(calendar.isDate(record.date, inSameDayAs: day(0)))
        XCTAssertEqual(record.date, calendar.startOfDay(for: record.date))
    }

    func testMultipleCheckInsAccumulateOnTheSameDay() {
        let item = store.addHabit(name: "Water", targetCount: 3)
        store.checkIn(item, on: day(0), value: 1)
        store.checkIn(item, on: day(0), value: 1)

        let records = store.checkins(for: item)
        XCTAssertEqual(records.count, 2)
        XCTAssertEqual(HabitMath.totalValue(item, checkins: store.checkins), 2)
        XCTAssertFalse(HabitMath.isCompleted(item, checkins: store.checkins, on: day(0)))

        store.checkIn(item, on: day(0), value: 1)
        XCTAssertTrue(HabitMath.isCompleted(item, checkins: store.checkins, on: day(0)))
    }

    func testSkipSatisfiesTheDayWithoutAddingValue() {
        let item = store.addHabit(name: "Rest day")
        store.skip(item, on: day(0))

        let record = store.checkins(for: item).first
        XCTAssertEqual(record?.kind, .skip)
        XCTAssertEqual(record?.value, 0)
        XCTAssertTrue(HabitMath.isSatisfied(item, checkins: store.checkins, in: calendar.dateInterval(of: .day, for: day(0))!))
        XCTAssertEqual(HabitMath.totalValue(item, checkins: store.checkins), 0)
    }

    func testUndoCheckInRemovesTheNewestRecordForThatDay() {
        let item = store.addHabit(name: "Water")
        store.checkIn(item, on: day(0), value: 1)
        store.checkIn(item, on: day(0), value: 5)
        store.checkIn(item, on: day(-1), value: 9)

        store.undoCheckIn(for: item, on: day(0))

        let todayRecords = store.checkins(for: item).filter { calendar.isDate($0.date, inSameDayAs: day(0)) }
        XCTAssertEqual(todayRecords.count, 1)
        XCTAssertEqual(todayRecords.first?.value, 1, "the newest record is removed, not the oldest")
        XCTAssertEqual(store.checkins(for: item).count, 2)
    }

    func testUndoCheckInOnADayWithoutRecordsIsANoOp() {
        let item = store.addHabit(name: "Water")
        store.undoCheckIn(for: item, on: day(-3))
        XCTAssertTrue(store.checkins(for: item).isEmpty)
    }

    func testDeleteCheckInRemovesTheRecord() throws {
        let item = store.addHabit(name: "Water")
        let record = store.checkIn(item, on: day(0))
        store.deleteCheckIn(record)
        XCTAssertTrue(store.checkins(for: item).isEmpty)
    }

    // MARK: - Streaks

    private func dailyHabit(startOffset: Int, target: Int = 1) -> HabitItem {
        HabitItem(
            name: "Streak",
            frequency: .daily,
            targetCount: target,
            startDate: day(startOffset)
        )
    }

    func testCurrentStreakCountsConsecutiveDaysAndForgivesToday() {
        let habit = dailyHabit(startOffset: -6)
        let checkins = [
            HabitCheckinItem(habitID: habit.id, date: day(-4), value: 1),
            HabitCheckinItem(habitID: habit.id, date: day(-3), value: 1),
            HabitCheckinItem(habitID: habit.id, date: day(-2), value: 1),
            HabitCheckinItem(habitID: habit.id, date: day(-1), value: 1)
        ]

        XCTAssertEqual(HabitMath.currentStreak(habit, checkins: checkins, asOf: .now, calendar: calendar), 4)
    }

    func testCurrentStreakStopsAtTheFirstMissedDay() {
        let habit = dailyHabit(startOffset: -6)
        let checkins = [
            HabitCheckinItem(habitID: habit.id, date: day(-4), value: 1),
            HabitCheckinItem(habitID: habit.id, date: day(-3), value: 1),
            // day -2 missed
            HabitCheckinItem(habitID: habit.id, date: day(-1), value: 1)
        ]

        XCTAssertEqual(HabitMath.currentStreak(habit, checkins: checkins, asOf: .now, calendar: calendar), 1)
    }

    func testASkipKeepsTheStreakAlive() {
        let habit = dailyHabit(startOffset: -6)
        let skip = HabitCheckinItem(habitID: habit.id, date: day(-2), value: 0)
        skip.kind = .skip
        let checkins = [
            HabitCheckinItem(habitID: habit.id, date: day(-3), value: 1),
            skip,
            HabitCheckinItem(habitID: habit.id, date: day(-1), value: 1)
        ]

        XCTAssertEqual(HabitMath.currentStreak(habit, checkins: checkins, asOf: .now, calendar: calendar), 3)
        XCTAssertEqual(HabitMath.bestStreak(habit, checkins: checkins, asOf: .now, calendar: calendar), 3)
    }

    func testCurrentStreakIsZeroWhenNothingIsDone() {
        let habit = dailyHabit(startOffset: -3)
        XCTAssertEqual(HabitMath.currentStreak(habit, checkins: [], asOf: .now, calendar: calendar), 0)
    }

    func testBestStreakSurvivesALaterSlackPeriod() {
        let habit = dailyHabit(startOffset: -10)
        let checkins = [
            HabitCheckinItem(habitID: habit.id, date: day(-9), value: 1),
            HabitCheckinItem(habitID: habit.id, date: day(-8), value: 1),
            HabitCheckinItem(habitID: habit.id, date: day(-7), value: 1),
            HabitCheckinItem(habitID: habit.id, date: day(-1), value: 1)
        ]

        XCTAssertEqual(HabitMath.bestStreak(habit, checkins: checkins, asOf: .now, calendar: calendar), 3)
        XCTAssertEqual(HabitMath.currentStreak(habit, checkins: checkins, asOf: .now, calendar: calendar), 1)
    }

    // MARK: - Goals and detail stats

    func testTargetCountMustBeReachedBeforeTheDayCountsAsDone() {
        let habit = dailyHabit(startOffset: -2, target: 2)
        let one = [HabitCheckinItem(habitID: habit.id, date: day(-1), value: 1)]

        XCTAssertFalse(HabitMath.isCompleted(habit, checkins: one, on: day(-1), calendar: calendar))

        let two = one + [HabitCheckinItem(habitID: habit.id, date: day(-1), value: 1)]
        XCTAssertTrue(HabitMath.isCompleted(habit, checkins: two, on: day(-1), calendar: calendar))
        XCTAssertEqual(HabitMath.intensity(habit, checkins: two, on: day(-1), calendar: calendar), 1.0, accuracy: 0.0001)
    }

    func testIntensityIsClampedToOne() {
        let habit = dailyHabit(startOffset: -2, target: 1)
        let checkins = [HabitCheckinItem(habitID: habit.id, date: day(-1), value: 4)]
        XCTAssertEqual(HabitMath.intensity(habit, checkins: checkins, on: day(-1), calendar: calendar), 1.0, accuracy: 0.0001)
    }

    func testCompletionRateCountsOnlyDuePeriods() {
        let habit = dailyHabit(startOffset: -3, target: 1)
        let checkins = [
            HabitCheckinItem(habitID: habit.id, date: day(-3), value: 1),
            HabitCheckinItem(habitID: habit.id, date: day(-1), value: 1)
        ]

        // Days -3..0 are due; -3 and -1 satisfied, -2 and 0 not.
        XCTAssertEqual(HabitMath.completionRate(habit, checkins: checkins, days: 4, asOf: .now, calendar: calendar), 0.5, accuracy: 0.0001)
    }

    func testTotalValueAndTotalCheckInsExcludeSkips() {
        let habit = dailyHabit(startOffset: -3)
        let skip = HabitCheckinItem(habitID: habit.id, date: day(-1), value: 0)
        skip.kind = .skip
        let checkins = [
            HabitCheckinItem(habitID: habit.id, date: day(-2), value: 2),
            skip
        ]

        XCTAssertEqual(HabitMath.totalValue(habit, checkins: checkins), 2)
        XCTAssertEqual(HabitMath.totalCheckins(habit, checkins: checkins), 1)
    }

    // MARK: - Schedule

    func testWeeklyHabitIsDueOnlyOnTheChosenWeekdays() throws {
        let wednesday = try XCTUnwrap(calendar.date(from: calendar.dateComponents([.year, .month, .day], from: day(0))))
        let weekday = calendar.component(.weekday, from: wednesday)
        let habit = HabitItem(name: "Gym", frequency: .weekly, daysOfWeek: [weekday], startDate: day(-7))

        XCTAssertTrue(HabitMath.isDue(habit, on: wednesday, calendar: calendar))

        let other = try XCTUnwrap(calendar.date(byAdding: .day, value: 1, to: wednesday))
        XCTAssertFalse(HabitMath.isDue(habit, on: other, calendar: calendar))
    }

    func testEveryNDaysHabitUsesTheStartDateAsAnchor() {
        let habit = HabitItem(name: "Every 3", frequency: .everyNDays, interval: 3, startDate: day(0))

        XCTAssertTrue(HabitMath.isDue(habit, on: day(0), calendar: calendar))
        XCTAssertFalse(HabitMath.isDue(habit, on: day(1), calendar: calendar))
        XCTAssertFalse(HabitMath.isDue(habit, on: day(2), calendar: calendar))
        XCTAssertTrue(HabitMath.isDue(habit, on: day(3), calendar: calendar))
    }

    func testAHabitIsNotDueBeforeItsStartDate() {
        let habit = HabitItem(name: "Future", frequency: .daily, startDate: day(2))
        XCTAssertFalse(HabitMath.isDue(habit, on: day(0), calendar: calendar))
        XCTAssertTrue(HabitMath.isDue(habit, on: day(2), calendar: calendar))
    }

    func testMonthlyHabitUsesOnePeriodPerMonth() {
        let habit = HabitItem(name: "Monthly", frequency: .monthly, startDate: day(-40))
        let period = HabitMath.period(for: habit, containing: day(0), calendar: calendar)
        XCTAssertNotNil(period)
        XCTAssertEqual(period?.start, calendar.dateInterval(of: .month, for: day(0))?.start)
    }
}
