import XCTest
@testable import Veyra

/// M1.3-C acceptance — Focus / Pomodoro.
@MainActor
final class FocusAcceptanceTests: XCTestCase {

    private var model: AppModel!
    private var store: ModuleStore!
    private var calendar: Calendar { Calendar.current }

    override func setUp() async throws {
        model = AppModel(inMemory: true)
        store = model.moduleStore
        FocusTimerCenter.shared.reset()
        FocusTimerCenter.shared.menuBarEnabled = false
    }

    override func tearDown() async throws {
        FocusTimerCenter.shared.reset()
        model = nil
        store = nil
    }

    private var startOfToday: Date { calendar.startOfDay(for: .now) }
    private func day(_ offset: Int) -> Date {
        calendar.date(byAdding: .day, value: offset, to: startOfToday)!
    }

    // MARK: - Session recording and stats

    func testRecordSessionAppearsInHistoryAndCountsTowardsFocusStats() {
        store.recordSession(
            type: .focus,
            taskID: nil,
            startedAt: day(0).addingTimeInterval(3600),
            endedAt: day(0).addingTimeInterval(3600 + 1500),
            duration: 1500,
            pausedDuration: 120
        )

        XCTAssertEqual(store.sessions.count, 1)
        XCTAssertEqual(store.todayFocusSeconds, 1500)
        XCTAssertEqual(store.totalFocusSeconds, 1500)
        XCTAssertEqual(store.sessionsToday, 1)
        XCTAssertEqual(store.pomodorosToday, 1)
    }

    func testBreakSessionsAreExcludedFromFocusTotals() {
        store.recordSession(
            type: .shortBreak,
            taskID: nil,
            startedAt: day(0),
            endedAt: day(0).addingTimeInterval(300),
            duration: 300,
            pausedDuration: 0
        )

        XCTAssertEqual(store.sessions.count, 1)
        XCTAssertEqual(store.todayFocusSeconds, 0)
        XCTAssertEqual(store.sessionsToday, 0)
    }

    func testWeekTotalOnlyCountsSessionsInsideTheCurrentWeek() {
        let weekInterval = calendar.dateInterval(of: .weekOfYear, for: .now)!
        store.recordSession(
            type: .focus,
            taskID: nil,
            startedAt: weekInterval.start.addingTimeInterval(60),
            endedAt: weekInterval.start.addingTimeInterval(660),
            duration: 600,
            pausedDuration: 0
        )
        store.recordSession(
            type: .focus,
            taskID: nil,
            startedAt: weekInterval.start.addingTimeInterval(-86400),
            endedAt: weekInterval.start.addingTimeInterval(-86400 + 600),
            duration: 600,
            pausedDuration: 0
        )

        XCTAssertEqual(store.weekFocusSeconds, 600)
        XCTAssertEqual(store.totalFocusSeconds, 1200)
    }

    func testLastSevenDayTotalsAreOrderedOldestFirstAndEndToday() {
        store.recordSession(
            type: .focus,
            taskID: nil,
            startedAt: day(-6).addingTimeInterval(3600),
            endedAt: day(-6).addingTimeInterval(3600 + 300),
            duration: 300,
            pausedDuration: 0
        )

        let totals = store.lastSevenDayTotals()
        XCTAssertEqual(totals.count, 7)
        XCTAssertEqual(totals.first?.day, day(-6))
        XCTAssertEqual(totals.last?.day, day(0))
        XCTAssertEqual(totals.first?.seconds, 300)
        XCTAssertEqual(totals.last?.seconds, 0)
    }

    func testDeletingASessionHidesItFromStats() {
        let session = store.recordSession(
            type: .focus,
            taskID: nil,
            startedAt: day(0),
            endedAt: day(0).addingTimeInterval(600),
            duration: 600,
            pausedDuration: 0
        )

        store.deleteSession(session)

        XCTAssertTrue(session.isTrashed)
        XCTAssertTrue(store.sessions.isEmpty)
        XCTAssertEqual(store.totalFocusSeconds, 0)
    }

    func testNegativeDurationAndPauseAreClampedToZero() {
        let session = store.recordSession(
            type: .focus,
            taskID: nil,
            startedAt: day(0),
            endedAt: day(0),
            duration: -100,
            pausedDuration: -50
        )

        XCTAssertEqual(session.duration, 0)
        XCTAssertEqual(session.pausedDuration, 0)
    }

    // MARK: - Timer center

    func testTimerStartsPausesResumesAndRecordsALinkedSession() async throws {
        model.addTask(title: "Deep work")
        let taskID = model.tasks.first { $0.title == "Deep work" }!.id

        let center = FocusTimerCenter.shared
        center.attach(store)
        center.linkedTaskID = taskID
        center.switchMode(.pomodoro)
        center.setPreset(minutes: 25)

        center.start()
        XCTAssertEqual(center.phase, .running)
        try await Task.sleep(for: .milliseconds(1200))

        center.pause()
        XCTAssertEqual(center.phase, .paused)
        let pausedElapsed = center.elapsed

        center.resume()
        XCTAssertEqual(center.phase, .running)
        try await Task.sleep(for: .milliseconds(300))

        center.stop(completed: true)

        XCTAssertEqual(center.phase, .idle)
        XCTAssertEqual(store.sessions.count, 1)
        let session = try XCTUnwrap(store.sessions.first)
        XCTAssertEqual(session.taskID, taskID)
        XCTAssertEqual(session.type, .focus)
        XCTAssertGreaterThanOrEqual(session.duration, 1)
        XCTAssertGreaterThanOrEqual(pausedElapsed, 0)
    }

    func testGivingUpDoesNotRecordASession() async throws {
        let center = FocusTimerCenter.shared
        center.attach(store)
        center.switchMode(.stopwatch)
        center.start()
        try await Task.sleep(for: .milliseconds(200))
        center.stop(completed: false)

        XCTAssertTrue(store.sessions.isEmpty)
        XCTAssertEqual(center.phase, .idle)
    }

    func testSwitchingModeOnlyWorksWhileIdle() {
        let center = FocusTimerCenter.shared
        center.switchMode(.countdown)
        XCTAssertEqual(center.mode, .countdown)

        center.start()
        center.switchMode(.pomodoro)
        XCTAssertEqual(center.mode, .countdown, "mode must not change mid-session")

        center.reset()
    }

    func testPresetChangesTheFocusAndCustomMinutes() {
        let center = FocusTimerCenter.shared
        center.switchMode(.pomodoro)
        center.setPreset(minutes: 50)
        XCTAssertEqual(center.focusMinutes, 50)
        XCTAssertEqual(center.customMinutes, 50)
        XCTAssertEqual(center.plannedDuration, 50 * 60)
    }

    func testStopwatchPlannedDurationAndProgressAreZero() {
        let center = FocusTimerCenter.shared
        center.switchMode(.stopwatch)
        XCTAssertEqual(center.plannedDuration, 0)
        XCTAssertEqual(center.progress, 0)
        XCTAssertEqual(center.displaySeconds, 0)
    }

    func testCountdownModeShowsRemainingTime() {
        let center = FocusTimerCenter.shared
        center.switchMode(.countdown)
        center.setPreset(minutes: 10)
        XCTAssertEqual(center.remaining, 600, accuracy: 1)
        XCTAssertEqual(center.progress, 0, accuracy: 0.0001)
    }

    // MARK: - Formatting

    func testClockFormatsMinutesSecondsAndHours() {
        XCTAssertEqual(FocusMath.clock(0), "00:00")
        XCTAssertEqual(FocusMath.clock(59), "00:59")
        XCTAssertEqual(FocusMath.clock(60), "01:00")
        XCTAssertEqual(FocusMath.clock(1500), "25:00")
        XCTAssertEqual(FocusMath.clock(3661), "1:01:01")
    }

    func testDurationIsHumanReadable() {
        XCTAssertEqual(FocusMath.duration(0), FocusL10n.minutes(0))
        XCTAssertFalse(FocusMath.duration(1500).isEmpty)
        XCTAssertNotEqual(FocusMath.duration(1500), FocusMath.duration(3600))
    }
}
