import XCTest
@testable import Veyra

/// M1.3-C acceptance — Countdown module.
@MainActor
final class CountdownAcceptanceTests: XCTestCase {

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

    private func countdown(_ name: String) -> CountdownItem? {
        store.countdowns.first { $0.name == name }
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    // MARK: - CRUD

    func testAddCountdownTrimsTheNameAndAppendsToTheActiveList() {
        let first = store.addCountdown(name: "  Launch  ", targetDate: day(10), colorHex: "#123456", icon: "rocket")
        let second = store.addCountdown(name: "Birthday", targetDate: day(20))

        XCTAssertEqual(first.name, "Launch")
        XCTAssertEqual(first.colorHex, "#123456")
        XCTAssertEqual(first.icon, "rocket")
        XCTAssertEqual(first.repeatYearly, false)
        XCTAssertEqual(store.activeCountdowns.map(\.name), ["Launch", "Birthday"])
        XCTAssertEqual(second.sortOrder, first.sortOrder + 1)
    }

    func testEditingACountdownPersists() throws {
        let item = store.addCountdown(name: "Launch", targetDate: day(10))
        item.name = "Launch v2"
        item.repeatYearly = true
        store.saveCountdown(item)

        let reloaded = try XCTUnwrap(countdown("Launch v2"))
        XCTAssertTrue(reloaded.repeatYearly)
    }

    func testArchiveHidesACountdownFromTheActiveList() {
        let item = store.addCountdown(name: "Old trip", targetDate: day(-5))
        store.setArchived(true, for: item)

        XCTAssertEqual(store.activeCountdowns.count, 0)
        XCTAssertEqual(store.archivedCountdowns.count, 1)

        store.setArchived(false, for: item)
        XCTAssertEqual(store.activeCountdowns.count, 1)
    }

    func testDeleteIsSoftAndRemovesTheCountdownFromEveryList() {
        let item = store.addCountdown(name: "Temp", targetDate: day(3))
        store.deleteCountdown(item)

        XCTAssertTrue(item.isTrashed)
        XCTAssertTrue(store.countdowns.isEmpty)
    }

    // MARK: - Day arithmetic

    func testDaysUntilCountsWholeCalendarDays() {
        let future = store.addCountdown(name: "Future", targetDate: day(10))
        XCTAssertEqual(future.daysUntil(), 10)

        let today = store.addCountdown(name: "Today", targetDate: day(0))
        XCTAssertEqual(today.daysUntil(), 0)

        let past = store.addCountdown(name: "Past", targetDate: day(-3))
        XCTAssertEqual(past.daysUntil(), -3)
    }

    func testDaysUntilUsesTheSuppliedReferenceDate() {
        let item = CountdownItem(name: "Trip", targetDate: date(2030, 6, 1))
        XCTAssertEqual(item.daysUntil(from: date(2030, 5, 25)), 7)
        XCTAssertEqual(item.daysUntil(from: date(2030, 6, 4)), -3)
    }

    // MARK: - Yearly repeat

    func testYearlyCountdownRollsForwardToTheNextAnniversary() {
        let item = CountdownItem(name: "Birthday", targetDate: date(2020, 5, 20), repeatYearly: true)
        let now = date(2026, 1, 1)

        let effective = item.effectiveTargetDate(from: now, calendar: calendar)
        XCTAssertEqual(calendar.component(.year, from: effective), 2026)
        XCTAssertEqual(calendar.component(.month, from: effective), 5)
        XCTAssertEqual(calendar.component(.day, from: effective), 20)
        XCTAssertEqual(item.daysUntil(from: now), 139, accuracy: 2)
    }

    func testYearlyCountdownKeepsThisYearsDateWhenItIsStillAhead() {
        let item = CountdownItem(name: "Birthday", targetDate: date(2020, 5, 20), repeatYearly: true)
        let now = date(2026, 5, 1)

        let effective = item.effectiveTargetDate(from: now, calendar: calendar)
        XCTAssertEqual(calendar.component(.year, from: effective), 2026)
        XCTAssertEqual(calendar.component(.day, from: effective), 20)
    }

    func testNonRepeatingCountdownNeverRollsForward() {
        let item = CountdownItem(name: "Launch", targetDate: date(2020, 5, 20), repeatYearly: false)
        let now = date(2026, 1, 1)

        XCTAssertEqual(item.effectiveTargetDate(from: now, calendar: calendar), date(2020, 5, 20))
        XCTAssertLessThan(item.daysUntil(from: now), 0)
    }

    func testFebruary29YearlyCountdownRollsToTheNextLeapYear() {
        let item = CountdownItem(name: "Leap day", targetDate: date(2024, 2, 29), repeatYearly: true)
        let now = date(2025, 3, 1)

        let effective = item.effectiveTargetDate(from: now, calendar: calendar)
        XCTAssertEqual(calendar.component(.year, from: effective), 2028)
        XCTAssertEqual(calendar.component(.month, from: effective), 2)
        XCTAssertEqual(calendar.component(.day, from: effective), 29)
    }

    // MARK: - Pinning and ordering

    func testPinnedCountdownsSortBeforeUnpinnedOnes() {
        let unpinned = store.addCountdown(name: "Normal", targetDate: day(5))
        let pinned = store.addCountdown(name: "Pinned", targetDate: day(50))
        pinned.isPinned = true
        store.save()

        XCTAssertEqual(store.countdowns.map(\.name), ["Pinned", "Normal"])
    }
}
