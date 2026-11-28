import XCTest
@testable import Veyra

/// M1.3-B Workstream C: saved filters through the real `AppModel`, i.e. exactly what
/// the sidebar row and the task list use (REQ-FLT-002 AC-3, REQ-FLT-003).
@MainActor
final class FilterSelectionIntegrationTests: XCTestCase {

    private func makeModel() -> AppModel { AppModel(inMemory: true) }

    private func highPriorityRule() -> FilterRule {
        .condition(FilterCondition(field: .priority, matcher: .equals(.number(3))))
    }

    // MARK: - Selection

    func testSelectingASavedFilterDrivesTheTaskList() throws {
        let model = makeModel()
        model.addTask(title: "High", priority: 3)
        model.addTask(title: "Low", priority: 0)

        let filter = try XCTUnwrap(model.addFilter(name: "High priority", rule: highPriorityRule()))
        model.selection = .filter(filter.id)

        XCTAssertEqual(model.filteredTasks.map(\.title), ["High"])
    }

    func testFilterCountAndPreviewAgreeWithTheList() throws {
        let model = makeModel()
        model.addTask(title: "High", priority: 3)
        model.addTask(title: "Low", priority: 0)
        let filter = try XCTUnwrap(model.addFilter(name: "High", rule: highPriorityRule()))

        model.selection = .filter(filter.id)
        XCTAssertEqual(model.filterCount(for: filter), model.filteredTasks.count)
        XCTAssertEqual(
            model.previewTasks(matching: try XCTUnwrap(filter.rule)).count,
            model.filteredTasks.count
        )
    }

    func testDeletingTheSelectedFilterDegradesToAllTasks() throws {
        let model = makeModel()
        model.addTask(title: "A")
        let filter = try XCTUnwrap(model.addFilter(name: "F", rule: highPriorityRule()))

        model.selection = .filter(filter.id)
        model.deleteFilter(filter)

        XCTAssertEqual(model.currentFilter, .all)
        XCTAssertEqual(model.filteredTasks.count, 1)
    }

    // MARK: - Terminal states

    func testCompletedTasksAreHiddenFromASavedFilterByDefault() throws {
        let model = makeModel()
        model.addTask(title: "High", priority: 3)
        let done = try XCTUnwrap(model.tasks.first)
        model.toggleCompletion(done)

        let filter = try XCTUnwrap(model.addFilter(name: "High", rule: highPriorityRule()))
        model.selection = .filter(filter.id)

        XCTAssertTrue(model.filteredTasks.isEmpty)
    }

    func testShowCompletedIncludesFinishedTasksInASavedFilter() throws {
        let model = makeModel()
        model.addTask(title: "High", priority: 3)
        model.toggleCompletion(try XCTUnwrap(model.tasks.first))

        let filter = try XCTUnwrap(model.addFilter(name: "High", rule: highPriorityRule()))
        model.selection = .filter(filter.id)
        model.showCompleted = true

        XCTAssertEqual(model.filteredTasks.count, 1)
    }

    func testWontDoTasksAreHiddenFromASavedFilter() throws {
        let model = makeModel()
        model.addTask(title: "High", priority: 3)
        model.setWontDo(true, for: try XCTUnwrap(model.tasks.first))

        let filter = try XCTUnwrap(model.addFilter(name: "High", rule: highPriorityRule()))
        model.selection = .filter(filter.id)

        XCTAssertTrue(model.filteredTasks.isEmpty)
    }

    // MARK: - Unreadable rules

    func testCorruptFilterRuleShowsAnEmptyListInsteadOfCrashing() throws {
        let model = makeModel()
        model.addTask(title: "A")
        let filter = try XCTUnwrap(model.addFilter(name: "Broken", rule: highPriorityRule()))
        filter.conditionJSON = Data("not json".utf8)

        model.selection = .filter(filter.id)

        XCTAssertTrue(model.filteredTasks.isEmpty)
        XCTAssertEqual(model.filterCount(for: filter), 0)
    }

    // MARK: - CRUD

    func testUpdateFilterRewritesTheRuleAndKeepsTheSelection() throws {
        let model = makeModel()
        model.addTask(title: "High", priority: 3)
        model.addTask(title: "Low", priority: 0)
        let filter = try XCTUnwrap(model.addFilter(name: "High", rule: highPriorityRule()))
        model.selection = .filter(filter.id)

        model.updateFilter(
            filter,
            name: "Low",
            rule: .condition(FilterCondition(field: .priority, matcher: .equals(.number(0))))
        )

        XCTAssertEqual(filter.name, "Low")
        XCTAssertEqual(model.filteredTasks.map(\.title), ["Low"])
    }

    func testBlankAndDuplicateNamesAreRejected() throws {
        let model = makeModel()
        XCTAssertNil(model.addFilter(name: "   ", rule: highPriorityRule()))

        let first = try XCTUnwrap(model.addFilter(name: "Urgent", rule: highPriorityRule()))
        XCTAssertNil(model.addFilter(name: " urgent ", rule: highPriorityRule()))
        XCTAssertEqual(model.filters.count, 1)
        XCTAssertEqual(model.filters.first?.id, first.id)
    }

    func testInvalidRuleIsRejected() {
        let model = makeModel()
        XCTAssertNil(model.addFilter(name: "Invalid", rule: .all([])))
        XCTAssertTrue(model.filters.isEmpty)
    }
}
