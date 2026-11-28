import XCTest
@testable import Veyra

/// M1.3-B D2.5: saved-filter selection plumbing.
///
/// `SidebarSelection.filter(id)` → `TaskFilter.savedFilter(id)` → the rule stored on
/// the `FilterItem` decides what the list shows.
@MainActor
final class FilterSelectionM13BTests: XCTestCase {
    private func highPriorityRule() -> FilterRule {
        .condition(FilterCondition(field: .priority, matcher: .equals(.number(3))))
    }

    func testSavedFilterSelectionResolvesItsRule() throws {
        let model = AppModel(inMemory: true)
        model.addTask(title: "High", priority: 3)
        model.addTask(title: "Low", priority: 1)
        let filter = try XCTUnwrap(model.addFilter(name: "High priority", rule: highPriorityRule()))

        model.selection = .filter(filter.id)

        XCTAssertEqual(model.currentFilter, .savedFilter(filter.id))
        XCTAssertEqual(model.filteredTasks.map(\.title), ["High"])
    }

    func testSavedFilterIsEvaluatedFromTheRuleNotTheEnum() {
        // The pure matcher cannot see the store, so it must not guess.
        let snapshot = TaskSnapshot(title: "High", priority: 3)
        XCTAssertFalse(
            TaskFilterEngine.matches(snapshot, filter: .savedFilter(UUID()))
        )
    }

    func testSavedFilterExcludesCompletedByDefault() throws {
        let model = AppModel(inMemory: true)
        model.addTask(title: "High", priority: 3)
        model.toggleCompletion(model.tasks[0])
        let filter = try XCTUnwrap(model.addFilter(name: "High priority", rule: highPriorityRule()))

        model.selection = .filter(filter.id)
        XCTAssertTrue(model.filteredTasks.isEmpty)

        model.showCompleted = true
        XCTAssertEqual(model.filteredTasks.map(\.title), ["High"])
    }

    func testSavedFilterSupportsShowCompleted() {
        XCTAssertTrue(TaskFilter.savedFilter(UUID()).supportsShowCompleted)
    }

    func testSelectingADeletedFilterFallsBackToAllTasks() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "One")
        model.addTask(title: "Two")

        model.selection = .filter(UUID())

        XCTAssertEqual(model.currentFilter, .all)
        XCTAssertEqual(model.filteredTasks.count, 2)
    }

    func testSearchOverridesTheSavedFilterSelection() throws {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Needle", priority: 1)
        model.addTask(title: "Haystack", priority: 3)
        let filter = try XCTUnwrap(model.addFilter(name: "High priority", rule: highPriorityRule()))
        model.selection = .filter(filter.id)

        model.searchText = "needle"

        XCTAssertEqual(model.currentFilter, .search("needle"))
        XCTAssertEqual(model.filteredTasks.map(\.title), ["Needle"])
    }

    func testSavedFilterFollowsTheCurrentSort() throws {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Bravo", priority: 3)
        model.addTask(title: "Alpha", priority: 3)
        let filter = try XCTUnwrap(model.addFilter(name: "High priority", rule: highPriorityRule()))
        model.selection = .filter(filter.id)

        model.sort = TaskSort(option: .title, direction: .ascending)
        XCTAssertEqual(model.filteredTasks.map(\.title), ["Alpha", "Bravo"])

        model.sort = TaskSort(option: .title, direction: .descending)
        XCTAssertEqual(model.filteredTasks.map(\.title), ["Bravo", "Alpha"])
    }

    func testSavedFilterIgnoresTrashedTasks() throws {
        let model = AppModel(inMemory: true)
        model.addTask(title: "High", priority: 3)
        let filter = try XCTUnwrap(model.addFilter(name: "High priority", rule: highPriorityRule()))
        model.softDeleteTask(model.tasks[0])

        model.selection = .filter(filter.id)
        XCTAssertTrue(model.filteredTasks.isEmpty)
    }

    func testSavedFilterSurvivesAStoreRoundTrip() throws {
        let model = AppModel(inMemory: true)
        model.addTask(title: "High", priority: 3)
        let filter = try XCTUnwrap(model.addFilter(name: "High priority", rule: highPriorityRule()))

        model.selection = .filter(filter.id)
        model.refresh()

        XCTAssertEqual(model.filteredTasks.map(\.title), ["High"])
    }

    func testFilterSelectionIsDistinctFromProjectAndTagSelections() {
        let id = UUID()
        XCTAssertNotEqual(SidebarSelection.filter(id), SidebarSelection.project(id))
        XCTAssertNotEqual(SidebarSelection.filter(id), SidebarSelection.tag(id))
        XCTAssertEqual(SidebarSelection.filter(id), SidebarSelection.filter(id))
    }

    func testSavedFilterTitleIsStable() {
        XCTAssertEqual(TaskFilter.savedFilter(UUID()).title, "Smart List")
    }
}
