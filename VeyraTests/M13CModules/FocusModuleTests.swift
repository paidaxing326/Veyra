import XCTest
@testable import Veyra

/// M1.3-C Workstream F: focus session recording and statistics.
@MainActor
final class FocusModuleTests: XCTestCase {
    private func makeStore() -> ModuleStore {
        AppModel(inMemory: true).moduleStore
    }

    private var calendar: Calendar { Calendar.current }

    func testRecordingASessionPutsItInTheHistory() {
        let store = makeStore()
        let start = Calendar.current.startOfDay(for: .now)
        let end = start.addingTimeInterval(1_500)

        store.recordSession(
            type: .focus,
            taskID: nil,
            startedAt: start,
            endedAt: end,
            duration: 1_500,
            pausedDuration: 0
        )

        XCTAssertEqual(store.sessions.count, 1)
        XCTAssertEqual(store.sessions.first?.type, .focus)
        XCTAssertEqual(store.sessions.first?.duration, 1_500)
        XCTAssertEqual(store.todayFocusSeconds, 1_500)
    }

    func testBreakSessionsDoNotCountAsFocusTime() {
        let store = makeStore()

        store.recordSession(type: .focus, taskID: nil, startedAt: .now, endedAt: .now, duration: 1_500, pausedDuration: 0)
        store.recordSession(type: .shortBreak, taskID: nil, startedAt: .now, endedAt: .now, duration: 300, pausedDuration: 0)

        XCTAssertEqual(store.sessions.count, 2)
        XCTAssertEqual(store.todayFocusSeconds, 1_500)
        XCTAssertEqual(store.sessionsToday, 1)
    }

    func testWeeklyTotalIncludesEarlierDaysOfThisWeek() throws {
        let store = makeStore()
        let weekStart = try XCTUnwrap(calendar.dateInterval(of: .weekOfYear, for: .now)?.start)
        // A session yesterday (or at the week start when today is the first day).
        let earlier = max(weekStart, calendar.date(byAdding: .day, value: -1, to: .now) ?? .now)
        let later = calendar.date(byAdding: .minute, value: 30, to: earlier) ?? earlier

        store.recordSession(type: .focus, taskID: nil, startedAt: earlier, endedAt: later, duration: 1_800, pausedDuration: 0)

        XCTAssertGreaterThanOrEqual(store.weekFocusSeconds, 1_800)
        XCTAssertEqual(store.totalFocusSeconds, 1_800)
    }

    func testDeletingASessionRemovesItFromStats() {
        let store = makeStore()
        let session = store.recordSession(
            type: .focus,
            taskID: nil,
            startedAt: .now,
            endedAt: .now,
            duration: 600,
            pausedDuration: 0
        )

        store.deleteSession(session)

        XCTAssertTrue(store.sessions.isEmpty)
        XCTAssertEqual(store.todayFocusSeconds, 0)
    }

    func testLastSevenDayTotalsHasOneEntryPerDay() {
        let store = makeStore()
        store.recordSession(type: .focus, taskID: nil, startedAt: .now, endedAt: .now, duration: 900, pausedDuration: 0)

        let totals = store.lastSevenDayTotals()
        XCTAssertEqual(totals.count, 7)
        XCTAssertEqual(totals.last?.seconds, 900)
        XCTAssertEqual(totals.last?.day, calendar.startOfDay(for: .now))
    }

    func testSessionsOutsideTodayDoNotInflateTheTodayStat() {
        let store = makeStore()
        let yesterday = calendar.date(byAdding: .day, value: -1, to: .now) ?? .now
        store.recordSession(type: .focus, taskID: nil, startedAt: yesterday, endedAt: yesterday, duration: 900, pausedDuration: 0)

        XCTAssertEqual(store.todayFocusSeconds, 0)
        XCTAssertEqual(store.totalFocusSeconds, 900)
    }

    // MARK: - Formatting

    func testClockFormatting() {
        XCTAssertEqual(FocusMath.clock(0), "00:00")
        XCTAssertEqual(FocusMath.clock(59), "00:59")
        XCTAssertEqual(FocusMath.clock(1_500), "25:00")
        XCTAssertEqual(FocusMath.clock(3_600), "1:00:00")
        XCTAssertEqual(FocusMath.clock(3_661), "1:01:01")
    }

    func testDurationFormattingAlwaysReturnsSomethingReadable() {
        XCTAssertFalse(FocusMath.duration(0).isEmpty)
        XCTAssertFalse(FocusMath.duration(1_500).isEmpty)
        XCTAssertFalse(FocusMath.duration(7_200).isEmpty)
    }

    // MARK: - Persistence

    func testSessionsSurviveAStoreReload() {
        let model = AppModel(inMemory: true)
        let store = ModuleStore(container: model.container)
        store.recordSession(type: .focus, taskID: nil, startedAt: .now, endedAt: .now, duration: 300, pausedDuration: 0)

        let reloaded = ModuleStore(container: model.container)

        XCTAssertEqual(reloaded.sessions.count, 1)
        XCTAssertEqual(reloaded.totalFocusSeconds, 300)
    }
}
