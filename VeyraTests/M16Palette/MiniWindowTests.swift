import XCTest
import AppKit
@testable import Veyra

/// SPRINT_M16D §3.4: today filter, completion, pin state, placement.
@MainActor
final class MiniWindowTests: XCTestCase {
    private let calendar = Calendar.current

    private func date(_ day: Int, hour: Int = 12, minute: Int = 0) -> Date {
        calendar.date(
            from: DateComponents(year: 2026, month: 11, day: day, hour: hour, minute: minute)
        )!
    }

    func testTodayFilterReturnsOverdueAllDayAndTimedActiveTasks() {
        let now = date(29)
        let tasks = [
            MiniWindowTask(title: "Yesterday", dueDate: date(28), priority: 1),
            MiniWindowTask(title: "All day", dueDate: date(29), isAllDay: true),
            MiniWindowTask(title: "At three", dueDate: date(29, hour: 15)),
            MiniWindowTask(title: "Done", isCompleted: true, completedAt: date(29, hour: 9), dueDate: date(29))
        ]

        let sections = MiniWindowTodayFilter.sections(for: tasks, now: now, calendar: calendar)

        XCTAssertEqual(sections.map(\.kind), [.overdue, .allDay, .timed])
        XCTAssertEqual(sections[0].tasks.map(\.title), ["Yesterday"])
        XCTAssertEqual(sections[1].tasks.map(\.title), ["All day"])
        XCTAssertEqual(sections[2].tasks.map(\.title), ["At three"])
        XCTAssertFalse(sections.flatMap(\.tasks).contains { $0.title == "Done" })
    }

    func testExcludesTomorrowUndatedAndCompletedTasks() {
        let now = date(29)
        let tasks = [
            MiniWindowTask(title: "Tomorrow", dueDate: date(30)),
            MiniWindowTask(title: "Someday", dueDate: nil),
            MiniWindowTask(title: "Done", isCompleted: true, completedAt: date(29), dueDate: date(29)),
            MiniWindowTask(title: "Today", dueDate: date(29))
        ]

        let sections = MiniWindowTodayFilter.sections(for: tasks, now: now, calendar: calendar)

        XCTAssertEqual(sections.flatMap(\.tasks).map(\.title), ["Today"])
    }

    func testSortsByDueDateThenPriorityDescending() {
        let tasks = [
            MiniWindowTask(title: "Low", dueDate: date(29, hour: 10), priority: 1),
            MiniWindowTask(title: "High", dueDate: date(29, hour: 10), priority: 3),
            MiniWindowTask(title: "Earlier", dueDate: date(29, hour: 8), priority: 0)
        ]

        let sections = MiniWindowTodayFilter.sections(for: tasks, now: date(29), calendar: calendar)
        let titles = sections.flatMap(\.tasks).map(\.title)

        XCTAssertEqual(titles, ["Earlier", "High", "Low"])
    }

    func testEmptySectionsAreOmitted() {
        let sections = MiniWindowTodayFilter.sections(
            for: [MiniWindowTask(title: "All day", dueDate: date(29), isAllDay: true)],
            now: date(29),
            calendar: calendar
        )

        XCTAssertEqual(sections.map(\.kind), [.allDay])
    }

    func testToggleCompletionFlipsTheTaskAndReturnsItsID() {
        let id = UUID()
        var state = MiniWindowState(tasks: [MiniWindowTask(id: id, title: "Read")])

        XCTAssertFalse(state.tasks[0].isCompleted)
        XCTAssertEqual(state.toggleCompletion(for: id), id)
        XCTAssertTrue(state.tasks[0].isCompleted)
        XCTAssertNotNil(state.tasks[0].completedAt)

        XCTAssertEqual(state.toggleCompletion(for: id), id)
        XCTAssertFalse(state.tasks[0].isCompleted)
        XCTAssertNil(state.tasks[0].completedAt)
    }

    func testToggleCompletionIgnoresUnknownID() {
        var state = MiniWindowState(tasks: [MiniWindowTask(title: "Read")])

        XCTAssertNil(state.toggleCompletion(for: UUID()))
        XCTAssertEqual(state.tasks.count, 1)
    }

    func testPinnedIsOnByDefaultAndToggles() {
        var state = MiniWindowState()

        XCTAssertTrue(state.isPinned)
        XCTAssertFalse(state.togglePinned())
        XCTAssertFalse(state.isPinned)
        XCTAssertTrue(state.togglePinned())
        XCTAssertTrue(state.isPinned)
    }

    func testPinPolicyMapsToFloatingAndNormalLevels() {
        XCTAssertEqual(MiniWindowPinPolicy.windowLevel(isPinned: true), .floating)
        XCTAssertEqual(MiniWindowPinPolicy.windowLevel(isPinned: false), .normal)
        XCTAssertEqual(MiniWindowPinPolicy.symbol(isPinned: true), "pin.fill")
        XCTAssertEqual(MiniWindowPinPolicy.symbol(isPinned: false), "pin")
        XCTAssertEqual(MiniWindowPinPolicy.titleKey(isPinned: true), "mini.unpin")
        XCTAssertEqual(MiniWindowPinPolicy.titleKey(isPinned: false), "mini.pin")
    }

    func testQuickAddTrimsAndClearsTheDraft() {
        var state = MiniWindowState(quickAddText: "  Buy milk  ")

        XCTAssertEqual(state.submitQuickAdd(), "Buy milk")
        XCTAssertEqual(state.quickAddText, "")
        XCTAssertNil(state.submitQuickAdd())
    }

    func testQuickAddRejectsWhitespaceOnlyDraft() {
        var state = MiniWindowState(quickAddText: "   ")

        XCTAssertNil(state.submitQuickAdd())
    }

    func testMiniWindowSizeIs280By420() {
        XCTAssertEqual(MiniWindowPlacement.size, NSSize(width: 280, height: 420))
    }

    func testDefaultFrameIsTopRightWithSixteenPointMargin() {
        let screen = NSScreen.screens.first ?? NSScreen.main
        guard let screen else { return }
        let frame = MiniWindowPlacement.defaultFrame(on: screen)
        let visible = screen.visibleFrame

        XCTAssertEqual(frame.width, 280)
        XCTAssertEqual(frame.height, 420)
        XCTAssertEqual(frame.maxX, visible.maxX - 16, accuracy: 0.001)
        XCTAssertEqual(frame.maxY, visible.maxY - 16, accuracy: 0.001)
    }

    func testClampKeepsTheWindowInsideTheVisibleFrame() {
        let screen = NSScreen.screens.first ?? NSScreen.main
        guard let screen else { return }
        let visible = screen.visibleFrame
        let frame = NSRect(x: visible.maxX + 100, y: visible.maxY + 100, width: 280, height: 420)

        let clamped = MiniWindowPlacement.clamp(frame, to: [screen])

        XCTAssertGreaterThanOrEqual(clamped.minX, visible.minX)
        XCTAssertLessThanOrEqual(clamped.maxX, visible.maxX)
        XCTAssertGreaterThanOrEqual(clamped.minY, visible.minY)
        XCTAssertLessThanOrEqual(clamped.maxY, visible.maxY)
    }

    func testResolvedFrameRestoresASavedFrame() {
        let defaults = UserDefaults(suiteName: "MiniWindowTests.\(UUID().uuidString)")!
        let screen = NSScreen.screens.first ?? NSScreen.main
        guard let screen else { return }
        let saved = NSRect(x: 100, y: 100, width: 280, height: 420)
        defaults.set(NSStringFromRect(saved), forKey: MiniWindowPlacement.frameKey)

        let resolved = MiniWindowPlacement.resolvedFrame(defaults: defaults, screens: [screen])

        XCTAssertEqual(resolved.origin.x, saved.origin.x, accuracy: 0.001)
        XCTAssertEqual(resolved.origin.y, saved.origin.y, accuracy: 0.001)
    }
}
