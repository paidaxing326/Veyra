import SwiftData
import XCTest
@testable import Veyra

/// M1.3-A A5: the smart-list AST, its compiler and its persistence.
@MainActor
final class FilterRuleM13Tests: XCTestCase {
    private let now = AcceptanceDates.date(2026, 6, 15, hour: 12)
    private var calendar: Calendar { AcceptanceDates.calendar }

    private func matches(
        _ rule: FilterRule,
        _ snapshot: TaskSnapshot,
        file: StaticString = #filePath,
        line: UInt = #line
    ) -> Bool {
        FilterCompiler.matches(snapshot, rule: rule, now: now, calendar: calendar)
    }

    // MARK: - Evaluation

    func testAllRequiresEveryCondition() {
        let snapshot = TaskSnapshot(title: "Report", priority: 3, projectID: UUID())

        XCTAssertTrue(matches(.all([
            .condition(FilterCondition(field: .priority, matcher: .equals(.number(3)))),
            .condition(FilterCondition(field: .title, matcher: .contains("Rep")))
        ]), snapshot))

        XCTAssertFalse(matches(.all([
            .condition(FilterCondition(field: .priority, matcher: .equals(.number(1)))),
            .condition(FilterCondition(field: .title, matcher: .contains("Rep")))
        ]), snapshot))
    }

    func testAnyRequiresOneCondition() {
        let snapshot = TaskSnapshot(title: "Report", priority: 3)

        XCTAssertTrue(matches(.any([
            .condition(FilterCondition(field: .priority, matcher: .equals(.number(1)))),
            .condition(FilterCondition(field: .priority, matcher: .equals(.number(3))))
        ]), snapshot))

        XCTAssertFalse(matches(.any([
            .condition(FilterCondition(field: .priority, matcher: .equals(.number(1)))),
            .condition(FilterCondition(field: .title, matcher: .contains("zzz")))
        ]), snapshot))
    }

    func testNotInverts() {
        let snapshot = TaskSnapshot(title: "Report", priority: 0)

        XCTAssertTrue(matches(.not(.condition(
            FilterCondition(field: .priority, matcher: .equals(.number(3)))
        )), snapshot))
        XCTAssertFalse(matches(.not(.condition(
            FilterCondition(field: .priority, matcher: .equals(.number(0)))
        )), snapshot))
    }

    func testProjectCondition() {
        let projectID = UUID()
        let inProject = TaskSnapshot(title: "A", projectID: projectID)
        let elsewhere = TaskSnapshot(title: "B", projectID: UUID())
        let inbox = TaskSnapshot(title: "C", projectID: nil)
        let rule = FilterRule.condition(FilterCondition(field: .project, matcher: .equals(.id(projectID))))

        XCTAssertTrue(matches(rule, inProject))
        XCTAssertFalse(matches(rule, elsewhere))
        XCTAssertFalse(matches(rule, inbox))
        XCTAssertTrue(matches(.condition(FilterCondition(field: .project, matcher: .isNotSet)), inbox))
    }

    func testTagConditionIsCaseInsensitiveAndMatchesPartial() {
        let snapshot = TaskSnapshot(title: "A", tags: ["Urgent", "home"])
        let rule = FilterRule.condition(FilterCondition(field: .tag, matcher: .contains("urgent")))

        XCTAssertTrue(matches(rule, snapshot))
        XCTAssertTrue(matches(.condition(FilterCondition(field: .tag, matcher: .contains("HOME"))), snapshot))
        XCTAssertTrue(matches(.condition(FilterCondition(field: .tag, matcher: .notContains("work"))), snapshot))
        XCTAssertTrue(matches(.condition(FilterCondition(field: .tag, matcher: .isSet)), snapshot))
        XCTAssertTrue(matches(.condition(FilterCondition(field: .tag, matcher: .isNotSet)), TaskSnapshot(title: "A")))
    }

    func testStatusConditionUsesRawValues() {
        let open = TaskSnapshot(title: "A")
        let done = TaskSnapshot(title: "B", isCompleted: true, completedAt: now)
        let abandoned = TaskSnapshot(title: "C", wontDoAt: now)

        XCTAssertTrue(matches(.condition(FilterCondition(field: .status, matcher: .equals(.number(0)))), open))
        XCTAssertTrue(matches(.condition(FilterCondition(field: .status, matcher: .equals(.number(2)))), done))
        XCTAssertTrue(matches(.condition(FilterCondition(field: .status, matcher: .equals(.number(-1)))), abandoned))
        XCTAssertTrue(matches(.condition(FilterCondition(field: .status, matcher: .isSet)), done))
        XCTAssertTrue(matches(.condition(FilterCondition(field: .status, matcher: .isNotSet)), open))
    }

    func testDueDateConditions() {
        let today = AcceptanceDates.date(2026, 6, 15, hour: 18)
        let nextWeek = AcceptanceDates.date(2026, 6, 22, hour: 9)
        let overdue = AcceptanceDates.date(2026, 6, 10, hour: 9)

        XCTAssertTrue(matches(.condition(FilterCondition(field: .dueDate, matcher: .withinDays(7))), TaskSnapshot(title: "A", dueDate: today)))
        XCTAssertTrue(matches(.condition(FilterCondition(field: .dueDate, matcher: .withinDays(7))), TaskSnapshot(title: "A", dueDate: nextWeek)))
        XCTAssertTrue(matches(.condition(FilterCondition(field: .dueDate, matcher: .isOverdue)), TaskSnapshot(title: "A", dueDate: overdue)))
        XCTAssertFalse(matches(.condition(FilterCondition(field: .dueDate, matcher: .isOverdue)), TaskSnapshot(title: "A", dueDate: today)))
        XCTAssertTrue(matches(.condition(FilterCondition(field: .dueDate, matcher: .isNotSet)), TaskSnapshot(title: "A")))
        XCTAssertTrue(matches(
            .condition(FilterCondition(field: .dueDate, matcher: .on(AcceptanceDates.date(2026, 6, 15, hour: 1)))),
            TaskSnapshot(title: "A", dueDate: today)
        ))
    }

    func testTextConditions() {
        let snapshot = TaskSnapshot(title: "Quarterly report", notes: "includes Q2 numbers")

        XCTAssertTrue(matches(.condition(FilterCondition(field: .title, matcher: .contains("quarter"))), snapshot))
        XCTAssertTrue(matches(.condition(FilterCondition(field: .notes, matcher: .contains("q2"))), snapshot))
        XCTAssertTrue(matches(.condition(FilterCondition(field: .notes, matcher: .isSet)), snapshot))
        XCTAssertFalse(matches(.condition(FilterCondition(field: .title, matcher: .contains("budget"))), snapshot))
    }

    func testIsRecurringCondition() {
        let plain = TaskSnapshot(title: "A")
        let repeating = TaskSnapshot(title: "B", recurrence: RecurrenceRule(frequency: .daily))

        XCTAssertTrue(matches(.condition(FilterCondition(field: .isRecurring, matcher: .isSet)), repeating))
        XCTAssertTrue(matches(.condition(FilterCondition(field: .isRecurring, matcher: .isNotSet)), plain))
    }

    func testNestedGroupsRespectPrecedence() {
        let snapshot = TaskSnapshot(title: "A", priority: 3, projectID: UUID())

        // (priority == 3) AND (project set OR title contains "zzz")
        let rule = FilterRule.all([
            .condition(FilterCondition(field: .priority, matcher: .equals(.number(3)))),
            .any([
                .condition(FilterCondition(field: .project, matcher: .isSet)),
                .condition(FilterCondition(field: .title, matcher: .contains("zzz")))
            ])
        ])

        XCTAssertTrue(matches(rule, snapshot))
    }

    // MARK: - Validation

    func testEmptyGroupIsRejected() {
        XCTAssertEqual(FilterCompiler.validate(.all([])), [.emptyRule])
        XCTAssertEqual(FilterCompiler.validate(.any([])), [.emptyRule])
    }

    func testNegativeWithinDaysIsRejected() {
        let rule = FilterRule.condition(FilterCondition(field: .dueDate, matcher: .withinDays(-1)))

        XCTAssertEqual(FilterCompiler.validate(rule), [.negativeDays(-1)])
        XCTAssertThrowsError(try FilterCompiler.compile(rule))
    }

    func testIncompatibleMatcherIsRejected() {
        let rule = FilterRule.condition(FilterCondition(field: .priority, matcher: .contains("high")))

        guard case .incompatibleMatcher(let field, _)? = FilterCompiler.validate(rule).first else {
            return XCTFail("expected an incompatibleMatcher error")
        }
        XCTAssertEqual(field, .priority)
    }

    func testValidRuleHasNoErrors() {
        let rule = FilterRule.all([
            .condition(FilterCondition(field: .dueDate, matcher: .withinDays(7))),
            .not(.condition(FilterCondition(field: .status, matcher: .equals(.number(2)))))
        ])

        XCTAssertTrue(FilterCompiler.validate(rule).isEmpty)
        XCTAssertNoThrow(try FilterCompiler.compile(rule))
    }

    func testInvalidRuleMatchesNothing() {
        let snapshot = TaskSnapshot(title: "A")
        XCTAssertFalse(matches(.all([]), snapshot))
    }

    // MARK: - Round trip

    func testRuleRoundTripsThroughJSON() throws {
        let projectID = UUID()
        let rule = FilterRule.all([
            .condition(FilterCondition(field: .project, matcher: .equals(.id(projectID)))),
            .any([
                .condition(FilterCondition(field: .dueDate, matcher: .withinDays(7))),
                .condition(FilterCondition(field: .tag, matcher: .contains("urgent")))
            ]),
            .not(.condition(FilterCondition(field: .status, matcher: .equals(.number(-1)))))
        ])

        let data = try FilterCompiler.encode(rule)
        let decoded = try FilterCompiler.decode(data)

        XCTAssertEqual(decoded, rule)
    }

    func testCorruptJSONYieldsNoRule() throws {
        XCTAssertThrowsError(try FilterCompiler.decode(Data("not json".utf8)))
    }

    // MARK: - CRUD through the store

    func testFilterCRUDAndPersistence() throws {
        let model = AppModel(inMemory: true)
        let projectID = UUID()
        model.addProject(name: "Work")

        let rule = FilterRule.all([
            .condition(FilterCondition(field: .project, matcher: .equals(.id(projectID)))),
            .condition(FilterCondition(field: .priority, matcher: .equals(.number(3))))
        ])

        let filter = try XCTUnwrap(model.addFilter(name: "  High priority work  ", rule: rule))
        XCTAssertEqual(filter.name, "High priority work", "filter names are trimmed")
        XCTAssertEqual(model.filters.count, 1)

        // The rule survives the store round trip.
        let context = ModelContext(model.container)
        let stored = try XCTUnwrap(context.fetch(FetchDescriptor<FilterItem>()).first)
        XCTAssertEqual(stored.rule, rule)

        // Rename.
        model.updateFilter(filter, name: "Hot work")
        XCTAssertEqual(model.filters.first?.name, "Hot work")

        // Rule replacement.
        let replacement = FilterRule.condition(FilterCondition(field: .title, matcher: .contains("report")))
        model.updateFilter(filter, rule: replacement)
        XCTAssertEqual(model.filters.first?.rule, replacement)

        // Delete.
        model.deleteFilter(model.filters[0])
        XCTAssertTrue(model.filters.isEmpty)
    }

    func testBlankAndDuplicateFilterNamesAreRejected() {
        let model = AppModel(inMemory: true)
        let rule = FilterRule.condition(FilterCondition(field: .title, matcher: .isSet))

        XCTAssertNil(model.addFilter(name: "   ", rule: rule))
        XCTAssertNotNil(model.addFilter(name: "Everything", rule: rule))
        XCTAssertNil(model.addFilter(name: "everything", rule: rule), "names are unique case-insensitively")
        XCTAssertEqual(model.filters.count, 1)
    }

    func testInvalidRuleIsRejectedByTheStore() {
        let model = AppModel(inMemory: true)

        XCTAssertNil(model.addFilter(name: "Broken", rule: .all([])))
        XCTAssertTrue(model.filters.isEmpty)
    }

    func testTasksMatchingReturnsOnlyLiveTasks() {
        let model = AppModel(inMemory: true)
        model.addProject(name: "Work")
        let projectID = model.projects[0].id
        model.addTask(title: "A", projectID: projectID)
        model.addTask(title: "B", projectID: projectID)
        model.addTask(title: "C")
        model.softDeleteTask(model.tasks.first { $0.title == "B" }!)

        let rule = FilterRule.condition(FilterCondition(field: .project, matcher: .equals(.id(projectID))))
        let matched = model.tasks(matching: rule)

        XCTAssertEqual(matched.map(\.title), ["A"], "trashed tasks never match")
        XCTAssertEqual(model.count(matching: rule), 1)
    }

    func testFilterItemDefaults() {
        let filter = FilterItem(name: "F", rule: .condition(FilterCondition(field: .title, matcher: .isSet)))

        XCTAssertEqual(filter.leadDays, 0)
        XCTAssertFalse(filter.showOnlyWhenNonEmpty)
        XCTAssertEqual(filter.sortOrder, 0)
    }
}
