import XCTest
@testable import Veyra

/// M1.3-B: the sidebar entries Workstream C needs — Tomorrow and Won't Do — plus the
/// placeholder selections for Archived Lists and Summary.
@MainActor
final class NewFiltersAndSelectionsM13BTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        calendar.firstWeekday = 1
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 9) -> Date {
        calendar.date(
            from: DateComponents(year: year, month: month, day: day, hour: hour)
        )!
    }

    private var now: Date { date(2026, 1, 10, hour: 12) }

    private func snapshot(
        _ title: String,
        due: Date? = nil,
        start: Date? = nil,
        completedAt: Date? = nil,
        wontDoAt: Date? = nil
    ) -> TaskSnapshot {
        TaskSnapshot(
            title: title,
            dueDate: due,
            startDate: start,
            // `TaskSnapshot` keeps a dedicated flag; the real model derives it from
            // `completedAt`, so the fixture has to set both.
            isCompleted: completedAt != nil,
            completedAt: completedAt,
            wontDoAt: wontDoAt
        )
    }

    // MARK: - TaskFilter.tomorrow

    func testTomorrowMatchesADueDateTomorrow() {
        let task = snapshot("Due tomorrow", due: date(2026, 1, 11))
        XCTAssertTrue(TaskFilterEngine.matches(task, filter: .tomorrow, now: now, calendar: calendar))
    }

    func testTomorrowMatchesAStartDateTomorrow() {
        let task = snapshot("Starts tomorrow", start: date(2026, 1, 11))
        XCTAssertTrue(TaskFilterEngine.matches(task, filter: .tomorrow, now: now, calendar: calendar))
    }

    func testTomorrowExcludesTodayAndTheDayAfter() {
        XCTAssertFalse(TaskFilterEngine.matches(
            snapshot("Today", due: date(2026, 1, 10)), filter: .tomorrow, now: now, calendar: calendar
        ))
        XCTAssertFalse(TaskFilterEngine.matches(
            snapshot("Overdue", due: date(2026, 1, 5)), filter: .tomorrow, now: now, calendar: calendar
        ))
        XCTAssertFalse(TaskFilterEngine.matches(
            snapshot("Day after", due: date(2026, 1, 12)), filter: .tomorrow, now: now, calendar: calendar
        ))
    }

    func testTomorrowUsesTheWholeLocalDay() {
        XCTAssertTrue(TaskFilterEngine.matches(
            snapshot("Midnight", due: date(2026, 1, 11, hour: 0)),
            filter: .tomorrow, now: now, calendar: calendar
        ))
        XCTAssertTrue(TaskFilterEngine.matches(
            snapshot("Late", due: date(2026, 1, 11, hour: 23)),
            filter: .tomorrow, now: now, calendar: calendar
        ))
    }

    func testTomorrowExcludesCompletedAndWontDoByDefault() {
        XCTAssertFalse(TaskFilterEngine.matches(
            snapshot("Done", due: date(2026, 1, 11), completedAt: now),
            filter: .tomorrow, now: now, calendar: calendar
        ))
        XCTAssertFalse(TaskFilterEngine.matches(
            snapshot("Dropped", due: date(2026, 1, 11), wontDoAt: now),
            filter: .tomorrow, now: now, calendar: calendar
        ))
    }

    func testTomorrowIncludesCompletedWhenAsked() {
        XCTAssertTrue(TaskFilterEngine.matches(
            snapshot("Done", due: date(2026, 1, 11), completedAt: now),
            filter: .tomorrow, now: now, calendar: calendar, includeCompleted: true
        ))
    }

    // MARK: - TaskFilter.wontDo

    func testWontDoMatchesOnlyAbandonedTasks() {
        XCTAssertTrue(TaskFilterEngine.matches(
            snapshot("Dropped", due: date(2026, 1, 11), wontDoAt: now),
            filter: .wontDo, now: now, calendar: calendar
        ))
        XCTAssertFalse(TaskFilterEngine.matches(
            snapshot("Open", due: date(2026, 1, 11)),
            filter: .wontDo, now: now, calendar: calendar
        ))
    }

    func testWontDoNeverMatchesACompletedTask() {
        XCTAssertFalse(TaskFilterEngine.matches(
            snapshot("Done", due: date(2026, 1, 11), completedAt: now),
            filter: .wontDo, now: now, calendar: calendar, includeCompleted: true
        ))
    }

    func testWontDoMatchesWithoutIncludeCompleted() {
        // The Won't Do archive must not depend on the "Show Completed" toggle.
        XCTAssertTrue(TaskFilterEngine.matches(
            snapshot("Dropped", due: date(2026, 1, 11), wontDoAt: now),
            filter: .wontDo, now: now, calendar: calendar, includeCompleted: false
        ))
    }

    func testWontDoIgnoresTrashedTasks() {
        let trashed = TaskSnapshot(
            title: "Dropped",
            dueDate: date(2026, 1, 11),
            wontDoAt: now,
            deletedAt: now
        )
        XCTAssertFalse(TaskFilterEngine.matches(trashed, filter: .wontDo, now: now, calendar: calendar))
    }

    // MARK: - filteredTasks

    func testWontDoListShowsOnlyAbandonedTasksNewestFirst() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Old")
        model.addTask(title: "New")
        model.addTask(title: "Still open")
        let old = model.tasks.first { $0.title == "Old" }!
        let new = model.tasks.first { $0.title == "New" }!
        model.setWontDo(true, for: old)
        model.setWontDo(true, for: new)
        old.wontDoAt = .now.addingTimeInterval(-600)
        new.wontDoAt = .now

        model.selection = .wontDo

        XCTAssertEqual(model.filteredTasks.map(\.title), ["New", "Old"])
        XCTAssertEqual(model.currentFilter, .wontDo)
    }

    func testWontDoListIgnoresTheShowCompletedToggle() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Dropped")
        model.setWontDo(true, for: model.tasks[0])
        model.selection = .wontDo

        model.showCompleted = false
        XCTAssertEqual(model.filteredTasks.count, 1)

        model.showCompleted = true
        XCTAssertEqual(model.filteredTasks.count, 1, "the toggle must not duplicate the archive")
    }

    func testTomorrowListShowsTasksDueTomorrow() {
        let model = AppModel(inMemory: true)
        let calendar = Calendar.current
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: .now))!
        model.addTask(title: "Tomorrow", dueDate: tomorrow)
        model.addTask(title: "Today", dueDate: .now)

        model.selection = .tomorrow

        XCTAssertEqual(model.filteredTasks.map(\.title), ["Tomorrow"])
        XCTAssertEqual(model.currentFilter, .tomorrow)
    }

    func testTomorrowListHidesCompletedTasks() {
        let model = AppModel(inMemory: true)
        let calendar = Calendar.current
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: .now))!
        model.addTask(title: "Tomorrow", dueDate: tomorrow)
        model.toggleCompletion(model.tasks[0])
        model.selection = .tomorrow

        XCTAssertTrue(model.filteredTasks.isEmpty)

        // Deliberately consistent with "Today": the smart list has no Show Completed
        // toggle, so flipping the global flag must not change the result.
        model.showCompleted = true
        XCTAssertTrue(model.filteredTasks.isEmpty)
        XCTAssertFalse(TaskFilter.tomorrow.supportsShowCompleted)
    }

    // MARK: - Selection plumbing

    func testArchivedProjectsFallsBackToAllTasks() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "One")
        model.addTask(title: "Two")

        model.selection = .archivedProjects

        XCTAssertEqual(model.currentFilter, .all)
        XCTAssertEqual(model.filteredTasks.count, 2)
    }

    func testSummaryFallsBackToAllTasks() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "One")

        model.selection = .summary

        XCTAssertEqual(model.currentFilter, .all)
        XCTAssertEqual(model.filteredTasks.count, 1)
    }

    func testSearchOverridesTheNewSelections() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Needle")
        model.selection = .wontDo

        model.searchText = "needle"

        XCTAssertEqual(model.currentFilter, .search("needle"))
        XCTAssertEqual(model.filteredTasks.map(\.title), ["Needle"])
    }

    func testNewSelectionsAreDistinct() {
        let id = UUID()
        let selections: [SidebarSelection] = [.tomorrow, .wontDo, .archivedProjects, .summary, .filter(id)]
        XCTAssertEqual(Set(selections).count, selections.count)
        XCTAssertEqual(SidebarSelection.tomorrow, SidebarSelection.tomorrow)
    }

    // MARK: - Counts

    func testWontDoCountExcludesCompletedTasks() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Dropped")
        model.addTask(title: "Done")
        model.setWontDo(true, for: model.tasks[0])
        model.toggleCompletion(model.tasks[1])

        XCTAssertEqual(model.wontDoCount, 1)
        XCTAssertEqual(model.completedCount, 2, "the archive total keeps counting every terminal state")
    }

    func testTomorrowCountCountsOnlyOpenTasksDueTomorrow() {
        let model = AppModel(inMemory: true)
        let calendar = Calendar.current
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: .now))!
        model.addTask(title: "Tomorrow", dueDate: tomorrow)
        model.addTask(title: "Tomorrow done", dueDate: tomorrow)
        model.toggleCompletion(model.tasks[1])

        XCTAssertEqual(model.tomorrowCount, 1)
    }

    func testWontDoCountIsZeroWhenNothingIsAbandoned() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Open")
        XCTAssertEqual(model.wontDoCount, 0)
    }

    // MARK: - Titles

    func testNewFilterTitlesAreStable() {
        XCTAssertEqual(TaskFilter.tomorrow.title, "Tomorrow")
        XCTAssertEqual(TaskFilter.wontDo.title, "Won't Do")
    }
}
