import XCTest
@testable import Veyra

/// M1.3-B Workstream C: the filter editor's document model.
///
/// `FilterEditorView` is a thin wrapper over `FilterEditorState`, so these tests pin
/// the decisions that matter for REQ-FLT-002: when Save is enabled, how a rule is
/// rebuilt, and — the part that must never regress — that a damaged or advanced rule
/// degrades instead of crashing (AC-4).
final class FilterEditorStateTests: XCTestCase {

    private func row(
        _ field: FilterField,
        _ op: FilterOperator,
        text: String = "",
        number: Int = 3,
        tag: String = "",
        projectID: UUID? = nil,
        days: Int = 7
    ) -> FilterConditionRow {
        var row = FilterConditionRow()
        row.field = field
        row.op = op
        row.text = text
        row.number = number
        row.tag = tag
        row.projectID = projectID
        row.days = days
        return row
    }

    // MARK: - Save gating

    func testDefaultStateCannotSaveWithoutAName() {
        let state = FilterEditorState()
        XCTAssertEqual(state.rows.count, 1)
        XCTAssertFalse(state.canSave, "a name is required")
        XCTAssertNil(state.rows[0].condition, "the starter row must not save silently")
        XCTAssertTrue(state.validationErrors.isEmpty, "an empty document is not an error, just unsaved")
    }

    func testBlankNameBlocksSavingEvenWithAValidCondition() {
        var state = FilterEditorState()
        state.name = "   "
        state.rows = [row(.priority, .equals)]
        XCTAssertFalse(state.canSave)
    }

    func testIncompleteRowBlocksSaving() {
        var state = FilterEditorState()
        state.name = "Broken"
        state.rows = [row(.title, .contains, text: "   ")]

        XCTAssertEqual(state.incompleteRowCount, 1)
        XCTAssertNil(state.rows[0].condition)
        XCTAssertNil(state.rule)
        XCTAssertFalse(state.canSave)
    }

    func testRemovingTheLastRowLeavesAnEmptyDocument() {
        var state = FilterEditorState()
        state.name = "X"
        state.rows = [row(.priority, .equals)]
        state.removeRow(id: state.rows[0].id)

        XCTAssertTrue(state.rows.isEmpty)
        XCTAssertNil(state.rule)
        XCTAssertFalse(state.canSave, "an empty document must never save a default rule")
    }

    func testClearRowsEmptiesTheDocument() {
        var state = FilterEditorState()
        state.name = "X"
        state.rows = [row(.priority, .equals)]
        state.clearRows()

        XCTAssertTrue(state.rows.isEmpty)
        XCTAssertFalse(state.canSave)
    }

    // MARK: - Rule construction

    func testSingleConditionBecomesAnAllRule() throws {
        var state = FilterEditorState()
        state.name = "High priority"
        state.rows = [row(.priority, .equals, number: 3)]

        let rule = try XCTUnwrap(state.rule)
        guard case .all(let children) = rule else { return XCTFail("expected .all") }
        XCTAssertEqual(children.count, 1)
        XCTAssertTrue(state.canSave)
    }

    func testMatchAnyBecomesAnOrRule() throws {
        var state = FilterEditorState()
        state.name = "Urgent"
        state.matchAll = false
        state.rows = [
            row(.priority, .equals, number: 3),
            row(.title, .contains, text: "today"),
        ]

        let rule = try XCTUnwrap(state.rule)
        guard case .any = rule else { return XCTFail("expected .any") }
        XCTAssertEqual(state.incompleteRowCount, 0)
        XCTAssertTrue(state.canSave)
    }

    // MARK: - Field changes

    func testChangingFieldClampsTheOperator() {
        var state = FilterEditorState()
        state.rows = [row(.title, .contains, text: "a")]

        state.rows[0].field = .project
        state.rows[0].fieldDidChange()

        XCTAssertTrue(FilterOperator.operators(for: .project).contains(state.rows[0].op))
        XCTAssertNotEqual(state.rows[0].op, .contains)
    }

    func testChangingFieldResetsTheOperand() {
        var state = FilterEditorState()
        state.rows = [row(.title, .contains, text: "report")]

        state.rows[0].field = .priority
        state.rows[0].fieldDidChange()

        XCTAssertEqual(state.rows[0].number, 3)
        XCTAssertNotNil(state.rows[0].condition)
    }

    /// Every operator the menu offers must be accepted by the compiler, otherwise a
    /// freshly added row would start its life invalid.
    func testEveryOfferedOperatorIsAcceptedByTheCompiler() {
        for field in FilterField.allCases {
            for op in FilterOperator.operators(for: field) {
                var candidate = FilterConditionRow()
                candidate.field = field
                candidate.op = op
                candidate.text = "sample"
                candidate.tag = "sample"
                candidate.projectID = UUID()
                candidate.number = field == .status ? 0 : 3

                guard let condition = candidate.condition else {
                    XCTFail("no condition for \(field) / \(op)")
                    continue
                }
                XCTAssertEqual(
                    FilterCompiler.validate(.condition(condition)), [],
                    "\(field) / \(op) produced an invalid condition"
                )
            }
        }
    }

    /// The menu never offers this combination, but a row is a plain struct: a manual
    /// mismatch must surface as a validation error, not crash or save silently.
    func testManualIncompatibleOperatorSurfacesAValidationError() {
        var state = FilterEditorState()
        state.name = "Bad"
        state.rows = [row(.priority, .contains, text: "x")]

        XCTAssertFalse(state.validationErrors.isEmpty)
        XCTAssertFalse(state.canSave)
    }

    // MARK: - Round trips

    func testConditionRowsRoundTripThroughTheMatcher() {
        let fixtures: [FilterCondition] = [
            FilterCondition(field: .priority, matcher: .equals(.number(2))),
            FilterCondition(field: .title, matcher: .contains("report")),
            FilterCondition(field: .project, matcher: .equals(.id(UUID()))),
            FilterCondition(field: .dueDate, matcher: .withinDays(3)),
            FilterCondition(field: .dueDate, matcher: .isOverdue),
            FilterCondition(field: .status, matcher: .equals(.number(-1))),
            FilterCondition(field: .isRecurring, matcher: .equals(.flag(true))),
        ]

        for fixture in fixtures {
            XCTAssertEqual(FilterConditionRow(condition: fixture).condition, fixture)
        }
    }

    func testEditingAnAllRuleDecomposesIntoRows() throws {
        let rule = FilterRule.all([
            .condition(FilterCondition(field: .priority, matcher: .equals(.number(3)))),
            .condition(FilterCondition(field: .title, matcher: .contains("urgent"))),
        ])
        let state = FilterEditorState(filter: FilterItem(name: "Urgent", rule: rule))

        XCTAssertEqual(state.name, "Urgent")
        XCTAssertTrue(state.matchAll)
        XCTAssertEqual(state.rows.count, 2)
        XCTAssertNil(state.lockedRule)
        XCTAssertEqual(state.rule, rule)
    }

    func testEditingAnAnyRuleKeepsTheOrSwitch() {
        let rule = FilterRule.any([
            .condition(FilterCondition(field: .tag, matcher: .contains("home"))),
        ])
        let state = FilterEditorState(filter: FilterItem(name: "Home", rule: rule))

        XCTAssertFalse(state.matchAll)
        XCTAssertEqual(state.rule, rule)
    }

    // MARK: - Damaged / advanced rules (AC-4)

    func testNestedRuleIsLockedInsteadOfBeingFlattened() {
        let rule = FilterRule.all([
            .condition(FilterCondition(field: .priority, matcher: .equals(.number(3)))),
            .not(.condition(FilterCondition(field: .tag, matcher: .contains("later")))),
        ])
        let state = FilterEditorState(filter: FilterItem(name: "Advanced", rule: rule))

        XCTAssertEqual(state.lockedRule, rule)
        XCTAssertEqual(state.rule, rule, "saving must keep the original conditions")
        XCTAssertTrue(state.canSave, "renaming a locked filter is still allowed")
    }

    func testUnreadableStoredRuleIsEditableInsteadOfCrashing() {
        let filter = FilterItem(
            name: "Broken",
            rule: .condition(FilterCondition(field: .priority, matcher: .equals(.number(3))))
        )
        filter.conditionJSON = Data("not json".utf8)

        let state = FilterEditorState(filter: filter)
        XCTAssertTrue(state.ruleWasUnreadable)
        XCTAssertEqual(state.rows.count, 1)
        XCTAssertFalse(state.canSave, "the user has to add a condition first")
    }
}
