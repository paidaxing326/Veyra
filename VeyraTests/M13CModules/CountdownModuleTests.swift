import XCTest
@testable import Veyra

/// M1.3-C Workstream F: countdown CRUD and date arithmetic.
@MainActor
final class CountdownModuleTests: XCTestCase {
    private var calendar: Calendar { Calendar.current }

    private func makeStore() -> ModuleStore {
        AppModel(inMemory: true).moduleStore
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }

    func testAddingACountdownPutsItInTheActiveList() {
        let store = makeStore()
        let target = calendar.date(byAdding: .day, value: 30, to: .now)!

        let countdown = store.addCountdown(name: "Launch", targetDate: target, repeatYearly: true, icon: "rocket")

        XCTAssertEqual(store.activeCountdowns.count, 1)
        XCTAssertEqual(store.activeCountdowns.first?.id, countdown.id)
        XCTAssertEqual(store.activeCountdowns.first?.icon, "rocket")
        XCTAssertTrue(store.activeCountdowns.first?.repeatYearly ?? false)
    }

    func testArchivingMovesTheCountdownBetweenLists() {
        let store = makeStore()
        let countdown = store.addCountdown(name: "Exam", targetDate: .now)

        store.setArchived(true, for: countdown)

        XCTAssertTrue(store.activeCountdowns.isEmpty)
        XCTAssertEqual(store.archivedCountdowns.count, 1)
    }

    func testDeletingHidesTheCountdown() {
        let store = makeStore()
        let countdown = store.addCountdown(name: "Trip", targetDate: .now)

        store.deleteCountdown(countdown)

        XCTAssertTrue(store.countdowns.isEmpty)
    }

    func testDaysUntilAFutureDate() {
        let store = makeStore()
        let target = calendar.date(byAdding: .day, value: 10, to: calendar.startOfDay(for: .now))!
        let countdown = store.addCountdown(name: "Launch", targetDate: target)

        XCTAssertEqual(countdown.daysUntil(), 10)
    }

    func testDaysSinceAPastNonRepeatingDateIsNegative() {
        let store = makeStore()
        let target = calendar.date(byAdding: .day, value: -5, to: calendar.startOfDay(for: .now))!
        let countdown = store.addCountdown(name: "Launch", targetDate: target)

        XCTAssertEqual(countdown.daysUntil(), -5)
    }

    func testYearlyCountdownRollsForwardAfterTheAnniversary() {
        let store = makeStore()
        let target = calendar.date(byAdding: .day, value: -5, to: calendar.startOfDay(for: .now))!
        let countdown = store.addCountdown(name: "Birthday", targetDate: target, repeatYearly: true)

        let days = countdown.daysUntil()
        XCTAssertEqual(Double(days), 360, accuracy: 2, "next anniversary is ~365 days out, not a negative number")
        XCTAssertGreaterThan(countdown.effectiveTargetDate(), .now)
    }

    func testYearlyCountdownOnTheSameDayIsToday() {
        let store = makeStore()
        let countdown = store.addCountdown(
            name: "Birthday",
            targetDate: calendar.startOfDay(for: .now),
            repeatYearly: true
        )

        XCTAssertEqual(countdown.daysUntil(), 0)
    }

    func testLeapDayAnniversarySkipsNonLeapYears() {
        let store = makeStore()
        let countdown = store.addCountdown(name: "Leap day", targetDate: date(2024, 2, 29), repeatYearly: true)

        let next = countdown.effectiveTargetDate()
        XCTAssertEqual(calendar.component(.month, from: next), 2)
        XCTAssertEqual(calendar.component(.day, from: next), 29)
        XCTAssertGreaterThanOrEqual(next, calendar.startOfDay(for: .now))
    }

    /// Regression: with `now` after the 2024 leap day, the next valid February 29
    /// is 2028 — four candidate years out, not three.
    func testLeapDayRollsForwardFromTheYearAfterTheLeapDay() {
        let store = makeStore()
        let countdown = store.addCountdown(
            name: "Leap day",
            targetDate: date(2024, 2, 29),
            repeatYearly: true
        )

        let effective = countdown.effectiveTargetDate(from: date(2025, 3, 1), calendar: calendar)

        XCTAssertEqual(calendar.component(.year, from: effective), 2028)
        XCTAssertEqual(calendar.component(.month, from: effective), 2)
        XCTAssertEqual(calendar.component(.day, from: effective), 29)
    }

    /// A February 29 target still has to clear the 2100 century rule: 2100 is not
    /// a leap year, so the next valid date after 2096 is 2104.
    func testLeapDayClearsTheNonLeapCenturyYear() {
        let store = makeStore()
        let countdown = store.addCountdown(
            name: "Century leap day",
            targetDate: date(2096, 2, 29),
            repeatYearly: true
        )

        let effective = countdown.effectiveTargetDate(from: date(2096, 3, 1), calendar: calendar)

        XCTAssertEqual(calendar.component(.year, from: effective), 2104)
        XCTAssertEqual(calendar.component(.month, from: effective), 2)
        XCTAssertEqual(calendar.component(.day, from: effective), 29)
    }

    func testBlankNamesAreTrimmed() {
        let store = makeStore()
        let countdown = store.addCountdown(name: "  Launch  ", targetDate: .now)
        XCTAssertEqual(countdown.name, "Launch")
    }

    func testCountdownsSurviveAStoreReload() {
        let model = AppModel(inMemory: true)
        let store = ModuleStore(container: model.container)
        store.addCountdown(name: "Persisted", targetDate: .now)

        let reloaded = ModuleStore(container: model.container)

        XCTAssertTrue(reloaded.countdowns.contains { $0.name == "Persisted" })
    }
}
