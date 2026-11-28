import XCTest
@testable import Veyra

/// M1.3-C Workstream F: habit CRUD, streak arithmetic and the skip rule.
@MainActor
final class HabitModuleTests: XCTestCase {
    private var calendar: Calendar { Calendar.current }

    private func makeStore() -> ModuleStore {
        AppModel(inMemory: true).moduleStore
    }

    private func day(_ offset: Int, from date: Date = .now) -> Date {
        calendar.date(byAdding: .day, value: offset, to: date) ?? date
    }

    // MARK: - CRUD

    func testAddingAHabitPutsItInTheActiveList() {
        let store = makeStore()

        let habit = store.addHabit(name: "Read 20 minutes", emoji: "📚", targetCount: 2)

        XCTAssertEqual(store.activeHabits.count, 1)
        XCTAssertEqual(store.activeHabits.first?.id, habit.id)
        XCTAssertEqual(store.activeHabits.first?.targetCount, 2)
        XCTAssertEqual(store.activeHabits.first?.emoji, "📚")
    }

    func testArchivingAHabitMovesItBetweenLists() throws {
        let store = makeStore()
        let habit = store.addHabit(name: "Stretch")

        store.setArchived(true, for: habit)

        XCTAssertTrue(store.activeHabits.isEmpty)
        XCTAssertEqual(store.archivedHabits.count, 1)
    }

    func testDeletingAHabitHidesItButKeepsCheckInHistory() {
        let store = makeStore()
        let habit = store.addHabit(name: "Meditate")
        store.checkIn(habit)

        store.deleteHabit(habit)

        XCTAssertTrue(store.habits.isEmpty)
        XCTAssertEqual(store.checkins(for: habit).count, 1, "history is retained for a future Trash restore")
    }

    func testBlankNamesAreTrimmedAndStored() {
        let store = makeStore()
        let habit = store.addHabit(name: "  Journal  ")
        XCTAssertEqual(habit.name, "Journal")
    }

    // MARK: - Check-ins

    func testCheckInCreatesARecordForTheLocalCalendarDay() {
        let store = makeStore()
        let habit = store.addHabit(name: "Drink water", targetCount: 2)

        store.checkIn(habit, value: 1)
        store.checkIn(habit, value: 1, note: "with lunch")

        let records = store.checkins(for: habit)
        XCTAssertEqual(records.count, 2)
        XCTAssertEqual(HabitMath.totalValue(habit, checkins: records), 2)
        XCTAssertEqual(records.first { !$0.note.isEmpty }?.note, "with lunch")
        XCTAssertTrue(HabitMath.isCompleted(habit, checkins: records, on: .now))
    }

    func testUndoCheckInRemovesOnlyTheNewestRecord() {
        let store = makeStore()
        let habit = store.addHabit(name: "Push-ups", targetCount: 3)
        store.checkIn(habit, value: 1)
        store.checkIn(habit, value: 1)
        store.checkIn(habit, value: 1)

        store.undoCheckIn(for: habit)

        XCTAssertEqual(store.checkins(for: habit).count, 2)
        XCTAssertEqual(HabitMath.totalValue(habit, checkins: store.checkins(for: habit)), 2)
    }

    func testSkipSatisfiesTheDayWithoutAddingValue() {
        let store = makeStore()
        let habit = store.addHabit(name: "Run")

        store.skip(habit)

        XCTAssertTrue(HabitMath.isCompleted(habit, checkins: store.checkins(for: habit), on: .now))
        XCTAssertEqual(HabitMath.totalValue(habit, checkins: store.checkins(for: habit)), 0)
    }

    func testDeletingARecordRemovesItFromHistory() {
        let store = makeStore()
        let habit = store.addHabit(name: "Read")
        let record = store.checkIn(habit)

        store.deleteCheckIn(record)

        XCTAssertTrue(store.checkins(for: habit).isEmpty)
    }

    func testBackfillOlderThanNinetyDaysIsStillRecorded() {
        let store = makeStore()
        let start = day(-120)
        let habit = store.addHabit(name: "Old habit", startDate: start)
        let target = day(-60)

        store.checkIn(habit, on: target)

        XCTAssertTrue(HabitMath.isCompleted(habit, checkins: store.checkins(for: habit), on: target))
    }

    // MARK: - Streaks

    func testCurrentStreakCountsConsecutiveDaysIncludingToday() {
        let store = makeStore()
        let habit = store.addHabit(name: "Read", startDate: day(-10))
        for offset in [-3, -2, -1, 0] {
            store.checkIn(habit, on: day(offset))
        }

        XCTAssertEqual(HabitMath.currentStreak(habit, checkins: store.checkins(for: habit), asOf: .now), 4)
    }

    func testTodayIncompleteIsAGraceDay() {
        let store = makeStore()
        let habit = store.addHabit(name: "Read", startDate: day(-10))
        for offset in [-3, -2, -1] {
            store.checkIn(habit, on: day(offset))
        }

        XCTAssertEqual(HabitMath.currentStreak(habit, checkins: store.checkins(for: habit), asOf: .now), 3)
    }

    func testAMissedDayBreaksTheStreak() {
        let store = makeStore()
        let habit = store.addHabit(name: "Read", startDate: day(-10))
        for offset in [-4, -3, -1, 0] {
            store.checkIn(habit, on: day(offset))
        }

        XCTAssertEqual(HabitMath.currentStreak(habit, checkins: store.checkins(for: habit), asOf: .now), 2)
    }

    func testSkipKeepsTheStreakAlive() {
        let store = makeStore()
        let habit = store.addHabit(name: "Read", startDate: day(-10))
        store.checkIn(habit, on: day(-3))
        store.checkIn(habit, on: day(-2))
        store.skip(habit, on: day(-1))
        store.checkIn(habit, on: day(0))

        XCTAssertEqual(HabitMath.currentStreak(habit, checkins: store.checkins(for: habit), asOf: .now), 4)
    }

    func testWeeklyStreakCountsWeeksNotDays() {
        let store = makeStore()
        let habit = store.addHabit(name: "Gym", frequency: .weekly, startDate: day(-40))
        for offset in [-14, -7, 0] {
            store.checkIn(habit, on: day(offset))
        }

        XCTAssertEqual(HabitMath.currentStreak(habit, checkins: store.checkins(for: habit), asOf: .now), 3)
    }

    func testWeeklyTargetNeedsThreeCheckInsInTheSameWeek() {
        let store = makeStore()
        let habit = store.addHabit(name: "Gym", frequency: .weekly, targetCount: 3, startDate: day(-14))
        store.checkIn(habit, on: day(0))
        store.checkIn(habit, on: day(0))

        XCTAssertFalse(HabitMath.isCompleted(habit, checkins: store.checkins(for: habit), on: .now))

        store.checkIn(habit, on: day(0))
        XCTAssertTrue(HabitMath.isCompleted(habit, checkins: store.checkins(for: habit), on: .now))
    }

    func testBestStreakIsTheLongestRun() {
        let store = makeStore()
        let habit = store.addHabit(name: "Read", startDate: day(-20))
        for offset in [-15, -14, -13, -12, -11, -5, -4] {
            store.checkIn(habit, on: day(offset))
        }

        XCTAssertEqual(HabitMath.bestStreak(habit, checkins: store.checkins(for: habit), asOf: .now), 5)
    }

    // MARK: - Schedule

    func testEveryNDaysHonoursTheIntervalAnchor() {
        let store = makeStore()
        let start = day(-10)
        let habit = store.addHabit(
            name: "Water plants",
            frequency: .everyNDays,
            interval: 3,
            startDate: start
        )

        XCTAssertTrue(HabitMath.isDue(habit, on: start))
        XCTAssertFalse(HabitMath.isDue(habit, on: day(-9)))
        XCTAssertTrue(HabitMath.isDue(habit, on: day(-7)))
        XCTAssertTrue(HabitMath.isDue(habit, on: day(-4)))
        XCTAssertFalse(HabitMath.isDue(habit, on: day(-3)))
    }

    func testWeeklyHabitOnlyFallsOnChosenWeekdays() {
        let store = makeStore()
        let anchor = day(-1)
        let weekday = calendar.component(.weekday, from: anchor)
        let other = (0..<7)
            .map { calendar.date(byAdding: .day, value: $0, to: anchor) ?? anchor }
            .first { calendar.component(.weekday, from: $0) != weekday } ?? anchor
        let habit = store.addHabit(name: "Yoga", frequency: .weekly, daysOfWeek: [weekday], startDate: day(-7))

        XCTAssertTrue(HabitMath.isDue(habit, on: anchor))
        XCTAssertFalse(HabitMath.isDue(habit, on: other))
    }

    func testCompletionRateCountsOnlyDueDays() {
        let store = makeStore()
        let start = day(-29)
        let habit = store.addHabit(name: "Read", startDate: start)
        for offset in stride(from: -29, through: 0, by: 2) {
            store.checkIn(habit, on: day(offset))
        }

        let rate = HabitMath.completionRate(habit, checkins: store.checkins(for: habit), days: 30, asOf: .now)
        // 15 of the 30 due days are satisfied (offsets -29, -27, ... , -1).
        XCTAssertEqual(rate, 0.5, accuracy: 0.001)
    }

    // MARK: - Week strip

    func testHabitWeekStartsOnTheFirstWeekday() {
        let calendar = Calendar.current
        let start = HabitWeek.startOfWeek(containing: .now, calendar: calendar)
        XCTAssertEqual(calendar.component(.weekday, from: start), calendar.firstWeekday)
    }

    func testHabitWeekReturnsSevenConsecutiveDays() {
        let calendar = Calendar.current
        let days = HabitWeek.days(containing: .now, calendar: calendar)

        XCTAssertEqual(days.count, 7)
        for (previous, next) in zip(days, days.dropFirst()) {
            XCTAssertEqual(calendar.dateComponents([.day], from: previous, to: next).day, 1)
        }
    }

    func testShiftingAWeekMovesSevenDays() {
        let calendar = Calendar.current
        let anchor = HabitWeek.startOfWeek(containing: .now, calendar: calendar)
        let next = HabitWeek.shift(anchor, by: 1, calendar: calendar)

        XCTAssertEqual(calendar.dateComponents([.day], from: anchor, to: next).day, 7)
    }

    func testUndoCheckInOnAPastDayRemovesOnlyThatDay() {
        let store = makeStore()
        let habit = store.addHabit(name: "Read", startDate: day(-10))
        store.checkIn(habit, on: day(-2))
        store.checkIn(habit, on: day(-1))

        store.undoCheckIn(for: habit, on: day(-2))

        XCTAssertFalse(HabitMath.isCompleted(habit, checkins: store.checkins(for: habit), on: day(-2)))
        XCTAssertTrue(HabitMath.isCompleted(habit, checkins: store.checkins(for: habit), on: day(-1)))
    }

    // MARK: - Persistence

    func testASecondStoreOverTheSameContainerSeesSavedHabits() {
        let model = AppModel(inMemory: true)
        let first = ModuleStore(container: model.container)
        first.addHabit(name: "Persisted")

        let second = ModuleStore(container: model.container)

        XCTAssertTrue(second.habits.contains { $0.name == "Persisted" })
    }
}
