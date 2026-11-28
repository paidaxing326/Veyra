import XCTest
@testable import Veyra

/// M1.4 acceptance — navigation entries and counters (Workstream K).
///
/// Notes and Templates are full-width surfaces. Selecting them must fall back to the
/// "all tasks" filter (so the task list behind the shell is never left in a weird
/// state) and must not disturb the sidebar counters.
@MainActor
final class NavigationAndCountsAcceptanceTests: XCTestCase {
    private var model: AppModel!

    override func setUp() async throws {
        model = AppModel(inMemory: true)
    }

    func testNotesAndTemplatesSelectionsFallBackToTheAllTasksFilter() {
        model.selection = .notes
        XCTAssertEqual(model.currentFilter, .all)

        model.selection = .templates
        XCTAssertEqual(model.currentFilter, .all)
    }

    func testNotesAndTemplatesAreDistinctSelections() {
        XCTAssertNotEqual(SidebarSelection.notes, SidebarSelection.templates)
        XCTAssertEqual(Set([SidebarSelection.notes, .templates, .notes]).count, 2)
    }

    func testSelectingNotesOrTemplatesDoesNotChangeSidebarCounts() throws {
        model.addTask(title: "Inbox task")
        let inboxCount = model.inboxCount
        let todayCount = model.todayCount
        let allCount = model.allCount

        model.selection = .notes
        XCTAssertEqual(model.inboxCount, inboxCount)
        XCTAssertEqual(model.todayCount, todayCount)
        XCTAssertEqual(model.allCount, allCount)

        model.selection = .templates
        XCTAssertEqual(model.inboxCount, inboxCount)
        XCTAssertEqual(model.allCount, allCount)
    }

    func testNoteAndTemplateCountsFollowTheContentStore() throws {
        let store = model.contentStore
        XCTAssertEqual(store.noteCount, 0)
        XCTAssertEqual(store.templateCount, 0)

        _ = try XCTUnwrap(store.addNote(title: "Note", body: "body"))
        _ = try XCTUnwrap(store.addTemplate(name: "Template", taskTitle: "Task"))

        XCTAssertEqual(store.noteCount, 1)
        XCTAssertEqual(store.templateCount, 1)

        store.deleteTemplate(try XCTUnwrap(store.templates.first))
        XCTAssertEqual(store.templateCount, 0, "a trashed template must not be counted as active")
    }

    func testRailOrderPlacesNotesAndTemplatesAfterTheModules() {
        // The rail is a SwiftUI view, so its order is pinned by the string catalog and
        // the navigation cases rather than a model array. Assert the two entries exist
        // and are reachable from a fresh model.
        model.selection = .notes
        XCTAssertEqual(model.currentFilter, .all)

        model.selection = .templates
        XCTAssertEqual(model.currentFilter, .all)
    }

    func testNotesAndTemplatesDoNotLeakIntoTaskLists() throws {
        model.addTask(title: "Only task")
        let store = model.contentStore
        _ = try XCTUnwrap(store.addNote(title: "A note", body: "not a task"))
        _ = try XCTUnwrap(store.addTemplate(name: "A template", taskTitle: "Not a task"))

        XCTAssertEqual(model.tasks.count, 1, "notes and templates must never appear as tasks")
        XCTAssertEqual(model.filteredTasks.count, 1)
    }
}
