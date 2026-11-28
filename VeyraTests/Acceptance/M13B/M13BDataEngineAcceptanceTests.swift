import SwiftData
import XCTest
@testable import Veyra

/// M1.3-B Workstream D2 acceptance: the data engine behind filters, tags, recurrence
/// exceptions, Trash auto-clean and folders.
@MainActor
final class M13BDataEngineAcceptanceTests: XCTestCase {

    private func day(_ offset: Int, hour: Int = 9) -> Date {
        var components = Calendar.current.dateComponents([.year, .month, .day], from: .now)
        components.hour = hour
        components.minute = 0
        components.second = 0
        let today = Calendar.current.date(from: components)!
        return Calendar.current.date(byAdding: .day, value: offset, to: today)!
    }

    // MARK: - TaskTag join

    func testTaskTagJoinFollowsSetAddAndRemoveTag() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Ship", tags: ["urgent"])
        let task = model.tasks[0]
        XCTAssertEqual(model.tagNames(for: task.id), ["urgent"])

        model.setTags(["home", "work"], for: task)
        XCTAssertEqual(Set(model.tagNames(for: task.id)), ["home", "work"])

        model.addTag("urgent", to: task)
        XCTAssertEqual(Set(model.tagNames(for: task.id)), ["home", "work", "urgent"])

        model.removeTag("home", from: task)
        XCTAssertEqual(Set(model.tagNames(for: task.id)), ["work", "urgent"])
        XCTAssertEqual(Set(task.tags), ["work", "urgent"])
    }

    /// Undoing a tag deletion must restore the join rows, not only `task.tags`.
    func testUndoingTagDeletionRestoresTheJoinRows() throws {
        let model = AppModel(inMemory: true)
        model.addTag(name: "urgent")
        model.addTask(title: "Ship", tags: ["urgent"])
        let task = model.tasks[0]
        let tag = try XCTUnwrap(model.tags.first { $0.name == "urgent" })

        model.deleteTag(tag)
        XCTAssertTrue(model.tagNames(for: task.id).isEmpty)

        model.undo()

        XCTAssertEqual(task.tags, ["urgent"])
        XCTAssertEqual(
            model.tagNames(for: task.id),
            ["urgent"],
            "REQ-DAT-001: the join index must be rebuilt when a deleted tag is restored"
        )
    }

    // MARK: - RepeatException

    func testExdateSkipsOneOccurrence() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Daily", dueDate: day(0), recurrence: RecurrenceRule(frequency: .daily))
        let task = model.tasks[0]

        XCTAssertTrue(model.skipOccurrence(of: task))
        XCTAssertEqual(
            Calendar.current.startOfDay(for: task.dueDate!),
            Calendar.current.startOfDay(for: day(1))
        )
        XCTAssertEqual(model.repeatExceptions(for: task.seriesID!).map(\.kind), [.exdate])
    }

    func testOverrideMovesOnlyThatOccurrence() {
        let model = AppModel(inMemory: true)
        let original = day(0)
        let moved = day(5, hour: 14)
        model.addTask(title: "Daily", dueDate: original, recurrence: RecurrenceRule(frequency: .daily))
        let task = model.tasks[0]

        let exception = model.overrideOccurrence(of: task, to: moved)

        XCTAssertEqual(exception?.kind, .override)
        XCTAssertEqual(task.dueDate, moved)
        XCTAssertEqual(model.repeatExceptions(for: task.seriesID!).count, 1)
    }

    func testSplitEndsTheOldSeriesAndStartsANewOne() throws {
        let model = AppModel(inMemory: true)
        model.addTask(
            title: "Daily",
            dueDate: day(0),
            recurrence: RecurrenceRule(frequency: .daily, count: 5)
        )
        let task = model.tasks[0]
        let oldSeries = try XCTUnwrap(task.seriesID)

        let newSeries = try XCTUnwrap(model.splitSeries(at: task))

        XCTAssertNotEqual(newSeries, oldSeries)
        XCTAssertEqual(task.seriesID, newSeries)
        XCTAssertEqual(model.repeatExceptions(for: oldSeries).map(\.kind), [.split])
    }

    func testOccurrencesRespectExdateAndSplit() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        let engine = RecurrenceEngine(calendar: calendar, timeZone: calendar.timeZone)
        let rule = RecurrenceRule(frequency: .daily)
        let start = calendar.date(from: DateComponents(year: 2026, month: 1, day: 1, hour: 9))!

        let withExdate = engine.occurrences(
            start: start,
            rule: rule,
            limit: 3,
            exceptions: [.exdate(calendar.date(from: DateComponents(year: 2026, month: 1, day: 2, hour: 9))!)]
        )
        XCTAssertEqual(withExdate.count, 3)
        XCTAssertEqual(calendar.component(.day, from: withExdate[0]), 1)
        XCTAssertEqual(calendar.component(.day, from: withExdate[1]), 3)

        let split = engine.occurrences(
            start: start,
            rule: rule,
            limit: 10,
            exceptions: [.split(at: calendar.date(from: DateComponents(year: 2026, month: 1, day: 4, hour: 9))!)]
        )
        XCTAssertEqual(split.count, 3)
        XCTAssertEqual(calendar.component(.day, from: split[2]), 3)
    }

    // MARK: - Trash auto-clean

    func testPurgeTrashUsesThirtyDaysByDefault() throws {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Ancient")
        model.addTask(title: "Recent")
        let ancient = try XCTUnwrap(model.tasks.first { $0.title == "Ancient" })
        let recent = try XCTUnwrap(model.tasks.first { $0.title == "Recent" })
        model.softDeleteTask(ancient)
        model.softDeleteTask(recent)
        ancient.deletedAt = .now.addingTimeInterval(-31 * 86_400)
        recent.deletedAt = .now.addingTimeInterval(-29 * 86_400)

        XCTAssertEqual(model.purgeTrash(), 1)
        XCTAssertEqual(model.trashedTasks.map(\.title), ["Recent"])
    }

    // MARK: - Project groups

    func testProjectGroupAssignmentAndUngroupedLists() throws {
        let model = AppModel(inMemory: true)
        model.addProject(name: "Work")
        model.addProject(name: "Personal")
        let work = try XCTUnwrap(model.projects.first { $0.name == "Work" })
        let group = try XCTUnwrap(model.addProjectGroup(name: "Clients"))

        model.moveProject(work, toGroup: group)

        XCTAssertEqual(work.groupID, group.id)
        XCTAssertEqual(model.projects(in: group).map(\.id), [work.id])
        XCTAssertEqual(model.ungroupedProjects.map(\.name), ["Personal"])

        model.moveProject(work, toGroup: nil)
        XCTAssertNil(work.groupID)
        XCTAssertEqual(model.ungroupedProjects.count, 2)
    }

    func testProjectGroupAssignmentSurvivesDeleteUndo() throws {
        let model = AppModel(inMemory: true)
        model.addProject(name: "Work")
        let work = model.projects[0]
        let group = try XCTUnwrap(model.addProjectGroup(name: "Clients"))
        model.moveProject(work, toGroup: group)

        model.deleteProject(work)
        model.undo()

        let restored = try XCTUnwrap(model.projects.first { $0.id == work.id })
        XCTAssertEqual(restored.groupID, group.id)
    }

    // MARK: - Saved filters

    func testSavedFilterSelectionUsesTheStoredRule() throws {
        let model = AppModel(inMemory: true)
        model.addTask(title: "High", priority: 3)
        model.addTask(title: "Low", priority: 0)
        let filter = try XCTUnwrap(
            model.addFilter(
                name: "High",
                rule: .condition(FilterCondition(field: .priority, matcher: .equals(.number(3))))
            )
        )

        model.selection = .filter(filter.id)

        XCTAssertEqual(model.filteredTasks.map(\.title), ["High"])
        XCTAssertEqual(model.filterCount(for: filter), 1)
    }
}
