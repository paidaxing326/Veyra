import SwiftData
import XCTest
@testable import Veyra

/// M1.3-A A5 acceptance: the filter AST must behave like a product feature, not just
/// a data structure. REQ-FLT-002 / REQ-FLT-003.
@MainActor
final class M13FilterAcceptanceTests: XCTestCase {

    private func makeModel() -> AppModel { AppModel(inMemory: true) }

    private var highPriority: FilterRule {
        .condition(FilterCondition(field: .priority, matcher: .equals(.number(3))))
    }

    // MARK: - Boolean semantics

    func testAndOrNotEvaluateCorrectly() {
        let model = makeModel()
        model.addTask(title: "Alpha", priority: 3)
        model.addTask(title: "Beta", priority: 0)
        model.addTask(title: "Gamma", notes: "contains secret", priority: 3)

        let andRule = FilterRule.all([
            .condition(FilterCondition(field: .priority, matcher: .equals(.number(3)))),
            .condition(FilterCondition(field: .title, matcher: .contains("a")))
        ])
        XCTAssertEqual(Set(model.tasks(matching: andRule).map(\.title)), ["Alpha", "Gamma"])

        let orRule = FilterRule.any([
            .condition(FilterCondition(field: .title, matcher: .equals(.text("Beta")))),
            .condition(FilterCondition(field: .notes, matcher: .contains("secret")))
        ])
        XCTAssertEqual(Set(model.tasks(matching: orRule).map(\.title)), ["Beta", "Gamma"])

        let notRule = FilterRule.not(highPriority)
        XCTAssertEqual(Set(model.tasks(matching: notRule).map(\.title)), ["Beta"])
    }

    func testEveryFieldConditionEvaluatesAgainstTheSnapshot() {
        let model = makeModel()
        let projectID = UUID()
        model.addProject(name: "Work")
        let realProjectID = model.projects[0].id
        let due = Date.now.addingTimeInterval(3 * 86_400)
        model.addTask(
            title: "Full",
            notes: "body text",
            dueDate: due,
            startDate: due,
            priority: 2,
            projectID: realProjectID,
            tags: ["urgent"],
            recurrence: RecurrenceRule(frequency: .daily)
        )
        model.addTask(title: "Empty")

        func matches(_ field: FilterField, _ matcher: FilterMatcher) -> [String] {
            model.tasks(matching: .condition(FilterCondition(field: field, matcher: matcher))).map(\.title)
        }

        XCTAssertEqual(matches(.project, .equals(.id(realProjectID))), ["Full"])
        XCTAssertEqual(Set(matches(.project, .isNotSet)), ["Empty"])
        XCTAssertEqual(matches(.tag, .contains("urgent")), ["Full"])
        XCTAssertEqual(Set(matches(.tag, .isNotSet)), ["Empty"])
        XCTAssertEqual(matches(.priority, .equals(.number(2))), ["Full"])
        XCTAssertEqual(Set(matches(.status, .equals(.number(0)))), ["Full", "Empty"])
        XCTAssertEqual(matches(.title, .contains("full")), ["Full"])
        XCTAssertEqual(matches(.notes, .isSet), ["Full"])
        XCTAssertEqual(matches(.isRecurring, .equals(.flag(true))), ["Full"])
        XCTAssertEqual(matches(.dueDate, .isSet), ["Full"])
        XCTAssertEqual(matches(.dueDate, .withinDays(7)), ["Full"])
        XCTAssertTrue(matches(.dueDate, .isOverdue).isEmpty)
        _ = projectID
    }

    // MARK: - Validation

    func testInvalidRulesAreRejectedByAddFilter() {
        let model = makeModel()

        XCTAssertNil(model.addFilter(name: "Empty", rule: .all([])), "an empty AND group must not be saved")
        XCTAssertNil(
            model.addFilter(
                name: "Incompatible",
                rule: .condition(FilterCondition(field: .priority, matcher: .contains("x")))
            ),
            "a text matcher on a numeric field must not be saved"
        )
        XCTAssertNil(
            model.addFilter(
                name: "Negative",
                rule: .condition(FilterCondition(field: .dueDate, matcher: .withinDays(-1)))
            )
        )
        XCTAssertTrue(model.filters.isEmpty)
    }

    // MARK: - JSON persistence

    func testFilterRuleJSONRoundTripsEveryMatcher() throws {
        let date = AcceptanceDates.date(2026, 6, 1, hour: 9)
        let rule = FilterRule.all([
            .condition(FilterCondition(field: .dueDate, matcher: .on(date))),
            .condition(FilterCondition(field: .dueDate, matcher: .before(date))),
            .condition(FilterCondition(field: .dueDate, matcher: .after(date))),
            .condition(FilterCondition(field: .dueDate, matcher: .withinDays(7))),
            .condition(FilterCondition(field: .dueDate, matcher: .isOverdue)),
            .condition(FilterCondition(field: .dueDate, matcher: .isSet)),
            .condition(FilterCondition(field: .dueDate, matcher: .isNotSet)),
            .condition(FilterCondition(field: .dueDate, matcher: .equals(.date(date)))),
            .condition(FilterCondition(field: .dueDate, matcher: .notEquals(.date(date)))),
            .condition(FilterCondition(field: .title, matcher: .contains("x"))),
            .condition(FilterCondition(field: .title, matcher: .notContains("y"))),
            .condition(FilterCondition(field: .title, matcher: .equals(.text("z")))),
            .condition(FilterCondition(field: .title, matcher: .notEquals(.text("w")))),
            .condition(FilterCondition(field: .priority, matcher: .equals(.number(3)))),
            .condition(FilterCondition(field: .priority, matcher: .notEquals(.number(1)))),
            .condition(FilterCondition(field: .isRecurring, matcher: .equals(.flag(true)))),
            .condition(FilterCondition(field: .project, matcher: .equals(.id(UUID()))))
        ])

        let data = try FilterCompiler.encode(rule)
        let decoded = try FilterCompiler.decode(data)
        XCTAssertEqual(decoded, rule)
    }

    // MARK: - CRUD

    func testFilterItemCRUDAndPersistence() throws {
        let model = makeModel()
        let rule = highPriority
        let filter = try XCTUnwrap(model.addFilter(name: "High", rule: rule))

        XCTAssertEqual(model.filters.map(\.name), ["High"])
        XCTAssertEqual(model.filterRule(for: filter), rule)

        model.updateFilter(filter, name: "Highest", rule: .condition(FilterCondition(field: .priority, matcher: .equals(.number(2)))))
        XCTAssertEqual(model.filters.first?.name, "Highest")
        XCTAssertEqual(
            model.filterRule(for: model.filters[0]),
            .condition(FilterCondition(field: .priority, matcher: .equals(.number(2))))
        )

        model.deleteFilter(model.filters[0])
        XCTAssertTrue(model.filters.isEmpty)

        let context = ModelContext(model.container)
        XCTAssertTrue(try context.fetch(FetchDescriptor<FilterItem>()).isEmpty)
    }

    func testFilterPreviewCountMatchesTasksMatching() {
        let model = makeModel()
        model.addTask(title: "High", priority: 3)
        model.addTask(title: "Low", priority: 1)
        model.addTask(title: "None")

        XCTAssertEqual(model.count(matching: highPriority), 1)
        XCTAssertEqual(model.tasks(matching: highPriority).count, 1)
    }

    /// REQ-FLT-002: 命名（非空、唯一）. Renaming must not be able to create a duplicate.
    func testFilterRenameCannotCreateDuplicateNames() throws {
        let model = makeModel()
        model.addFilter(name: "Alpha", rule: highPriority)
        let beta = try XCTUnwrap(model.addFilter(name: "Beta", rule: highPriority))

        model.updateFilter(beta, name: "Alpha")

        let alphaCount = model.filters.filter { $0.name.caseInsensitiveCompare("Alpha") == .orderedSame }.count
        XCTAssertEqual(alphaCount, 1, "renaming a filter to an existing name must be rejected")
    }

    // MARK: - Safety

    func testDeletedTasksNeverMatchAFilter() {
        let model = makeModel()
        model.addTask(title: "Trashed", priority: 3)
        let task = model.tasks[0]
        model.softDeleteTask(task)

        XCTAssertTrue(model.tasks(matching: highPriority).isEmpty)
    }

    func testDanglingProjectReferenceMatchesNothing() {
        let model = makeModel()
        model.addTask(title: "Orphan", priority: 3)

        let rule = FilterRule.condition(
            FilterCondition(field: .project, matcher: .equals(.id(UUID())))
        )

        XCTAssertTrue(model.tasks(matching: rule).isEmpty, "a deleted list reference must degrade to an empty result")
    }
}
