import XCTest
@testable import Veyra

/// M1.3-C Workstream H: `NOT` and nested groups in the filter editor document model.
///
/// REQ-FLT-002 AC-2 ("AND/OR/NOT 语义正确") and UX_FLOWS §15.3 ("高级：嵌套条件组，
/// 最多 3 层"). The engine already evaluated `FilterRule.not`; these tests pin the
/// editor side: decomposition, round-trip, depth limits and save gating.
final class FilterEditorAdvancedTests: XCTestCase {

    private func condition(_ field: FilterField, _ matcher: FilterMatcher) -> FilterCondition {
        FilterCondition(field: field, matcher: matcher)
    }

    private var highPriority: FilterCondition {
        condition(.priority, .equals(.number(3)))
    }

    private func state(
        _ rule: FilterRule,
        mode: FilterEditorState.EditingMode = .advanced
    ) -> FilterEditorState {
        FilterEditorState(filter: FilterItem(name: "Filter", rule: rule), editingMode: mode)
    }

    // MARK: - Decomposition

    func testAdvancedModeDecomposesNestedGroups() {
        let rule = FilterRule.all([
            .condition(highPriority),
            .any([
                .condition(condition(.tag, .contains("home"))),
                .condition(condition(.title, .contains("urgent"))),
            ]),
        ])
        let state = state(rule)

        XCTAssertNil(state.lockedRule)
        XCTAssertEqual(state.rows.count, 1)
        XCTAssertEqual(state.groups.count, 1)
        XCTAssertEqual(state.groups[0].rows.count, 2)
        XCTAssertFalse(state.groups[0].matchAll, "the nested group keeps its OR")
        XCTAssertEqual(state.rule, rule, "decomposition must round-trip the exact tree")
        XCTAssertTrue(state.canSave)
    }

    func testAdvancedModeDecomposesANegatedCondition() {
        let rule = FilterRule.all([
            .condition(highPriority),
            .not(.condition(condition(.tag, .contains("later")))),
        ])
        let state = state(rule)

        XCTAssertNil(state.lockedRule)
        XCTAssertEqual(state.rows.count, 2)
        XCTAssertFalse(state.rows[0].negated)
        XCTAssertTrue(state.rows[1].negated)
        XCTAssertEqual(state.rule, rule)
        XCTAssertTrue(state.canSave)
    }

    func testAdvancedModeDecomposesANegatedGroup() {
        let rule = FilterRule.not(.any([
            .condition(condition(.priority, .equals(.number(0)))),
            .condition(condition(.status, .equals(.number(-1)))),
        ]))
        let state = state(rule)

        XCTAssertNil(state.lockedRule)
        XCTAssertTrue(state.rootNegated)
        XCTAssertFalse(state.matchAll)
        XCTAssertEqual(state.rule, rule)
    }

    func testDoubleNegationCollapses() {
        let rule = FilterRule.not(.not(.condition(highPriority)))
        let state = state(rule)

        XCTAssertNil(state.lockedRule)
        XCTAssertFalse(state.rootNegated)
        XCTAssertFalse(state.rows[0].negated)
        XCTAssertEqual(state.rule, .all([.condition(highPriority)]))
    }

    // MARK: - Depth limits

    func testThreeGroupLevelsAreSupported() {
        let rule = FilterRule.all([
            .condition(highPriority),
            .all([
                .condition(condition(.title, .contains("a"))),
                .any([.condition(condition(.title, .contains("b")))]),
            ]),
        ])
        let state = state(rule)

        XCTAssertNil(state.lockedRule)
        XCTAssertEqual(state.groups.count, 1)
        XCTAssertEqual(state.groups[0].groups.count, 1)
        XCTAssertEqual(state.rule, rule)
    }

    func testFourGroupLevelsAreLockedInsteadOfFlattened() {
        let rule = FilterRule.all([
            .all([
                .all([
                    .all([.condition(highPriority)]),
                ]),
            ]),
        ])
        let state = state(rule)

        XCTAssertEqual(state.lockedRule, rule)
        XCTAssertEqual(state.rule, rule, "saving must keep the original conditions")
        XCTAssertTrue(state.canSave, "renaming a locked filter is still allowed")
    }

    func testAddingGroupsStopsAtTheThirdLevel() throws {
        var state = FilterEditorState()
        state.name = "Deep"
        state.rows = [FilterConditionRow(condition: highPriority)]

        XCTAssertTrue(state.addGroup())
        let level2 = try XCTUnwrap(state.groups.first?.id)
        XCTAssertTrue(state.addGroup(inGroup: level2))
        let level3 = try XCTUnwrap(state.groups.first?.groups.first?.id)

        XCTAssertFalse(state.addGroup(inGroup: level3), "a 4th level must be refused")
        XCTAssertFalse(state.canAddGroup(inGroup: level3))
        XCTAssertTrue(state.canAddGroup(inGroup: level2))
        XCTAssertTrue(state.canAddGroup(), "the root always accepts a group")
    }

    // MARK: - Editing

    func testAddingAGroupNestsUnderTheRoot() throws {
        var state = FilterEditorState()
        state.name = "Nested"
        state.rows = [FilterConditionRow(condition: highPriority)]

        XCTAssertTrue(state.addGroup())
        XCTAssertEqual(state.groups.count, 1)
        XCTAssertFalse(state.canSave, "the new group still has an empty starter row")

        state.groups[0].rows = [
            FilterConditionRow(condition: condition(.tag, .contains("home"))),
        ]
        XCTAssertTrue(state.canSave)

        let rule = try XCTUnwrap(state.rule)
        guard case .all(let children) = rule, children.count == 2 else {
            return XCTFail("expected the root to hold a condition and a group")
        }
        guard case .all(let nested) = children[1] else {
            return XCTFail("expected a nested AND group")
        }
        XCTAssertEqual(nested.count, 1)
    }

    func testTogglingNotOnARowBuildsANotNode() {
        var state = FilterEditorState()
        state.name = "Not"
        state.rows = [FilterConditionRow(condition: highPriority)]

        state.rows[0].negated = true

        XCTAssertEqual(state.rule, .all([.not(.condition(highPriority))]))
        XCTAssertTrue(state.canSave)
    }

    func testRemovingTheLastRowOfAGroupRemovesTheGroup() {
        var state = FilterEditorState()
        state.name = "Empty"
        state.rows = [FilterConditionRow(condition: highPriority)]
        state.addGroup()

        let starterID = state.groups[0].rows[0].id
        state.removeRow(id: starterID)

        XCTAssertEqual(state.groups.count, 0, "an empty group must not linger")
        XCTAssertTrue(state.canSave)
    }

    func testAnEmptyGroupBlocksSaving() {
        var state = FilterEditorState()
        state.name = "Empty group"
        state.rows = [FilterConditionRow(condition: highPriority)]
        state.groups = [
            FilterEditorGroup(rows: [], groups: []),
        ]

        XCTAssertGreaterThan(state.emptyGroupCount, 0)
        XCTAssertFalse(state.canSave)
    }

    func testLegacyModeStillLocksNestedRules() {
        // M1.3-B contract: the flat document model keeps advanced rules read-only.
        let rule = FilterRule.all([
            .condition(highPriority),
            .not(.condition(condition(.tag, .contains("later")))),
        ])
        let state = state(rule, mode: .flat)

        XCTAssertEqual(state.lockedRule, rule)
        XCTAssertEqual(state.rule, rule)
        XCTAssertTrue(state.canSave)
    }

    // MARK: - Codable / evaluation

    func testNestedRuleSurvivesAJSONRoundTrip() throws {
        let rule = FilterRule.not(.all([
            .condition(highPriority),
            .any([.condition(condition(.tag, .contains("home")))]),
        ]))

        let data = try FilterCompiler.encode(rule)
        XCTAssertEqual(try FilterCompiler.decode(data), rule)
    }

    func testNestedNotRuleEvaluatesCorrectly() {
        let rule = FilterRule.all([
            .condition(FilterCondition(field: .priority, matcher: .equals(.number(3)))),
            .not(.condition(FilterCondition(field: .tag, matcher: .contains("later")))),
        ])
        let keep = TaskSnapshot(title: "A", priority: 3, tags: ["home"])
        let drop = TaskSnapshot(title: "B", priority: 3, tags: ["later"])

        XCTAssertTrue(FilterCompiler.matches(keep, rule: rule))
        XCTAssertFalse(FilterCompiler.matches(drop, rule: rule))
    }

    func testNestedOrGroupEvaluatesCorrectly() {
        let rule = FilterRule.all([
            .condition(FilterCondition(field: .priority, matcher: .equals(.number(3)))),
            .any([
                .condition(FilterCondition(field: .tag, matcher: .contains("home"))),
                .condition(FilterCondition(field: .title, matcher: .contains("urgent"))),
            ]),
        ])

        XCTAssertTrue(FilterCompiler.matches(TaskSnapshot(title: "A", priority: 3, tags: ["home"]), rule: rule))
        XCTAssertTrue(FilterCompiler.matches(TaskSnapshot(title: "Urgent thing", priority: 3), rule: rule))
        XCTAssertFalse(FilterCompiler.matches(TaskSnapshot(title: "B", priority: 3), rule: rule))
        XCTAssertFalse(FilterCompiler.matches(TaskSnapshot(title: "Urgent thing", priority: 0), rule: rule))
    }

    // MARK: - Regression: group setters must reach the group itself

    /// `FilterEditorGroup.setMatchAll` used to search only its *children*, so a
    /// direct child of the root was never found and the AND/OR + NOT flags were lost.
    func testSetMatchAllAndNegatedReachARootLevelGroup() throws {
        var state = FilterEditorState()
        state.name = "Filter"
        state.rows = [FilterConditionRow(condition: condition(.title, .contains("a")))]
        XCTAssertTrue(state.addGroup())
        let groupID = try XCTUnwrap(state.groups.first?.id)
        state.groups[0].rows[0].field = .tag
        state.groups[0].rows[0].op = .contains
        state.groups[0].rows[0].tag = "home"

        XCTAssertTrue(state.setMatchAll(false, inGroup: groupID))
        XCTAssertTrue(state.setNegated(true, inGroup: groupID))

        XCTAssertFalse(state.groups[0].matchAll)
        XCTAssertTrue(state.groups[0].negated)
        XCTAssertEqual(state.rule, .all([
            .condition(condition(.title, .contains("a"))),
            .not(.any([.condition(condition(.tag, .contains("home")))])),
        ]))
    }

    func testSetMatchAllAndNegatedReachADeeplyNestedGroup() throws {
        var state = FilterEditorState()
        state.name = "Filter"
        state.rows = [FilterConditionRow(condition: condition(.title, .contains("a")))]
        XCTAssertTrue(state.addGroup())
        let level2 = try XCTUnwrap(state.groups.first?.id)
        XCTAssertTrue(state.addGroup(inGroup: level2))
        let level3 = try XCTUnwrap(state.groups.first?.groups.first?.id)
        state.groups[0].groups[0].rows[0].field = .tag
        state.groups[0].groups[0].rows[0].op = .contains
        state.groups[0].groups[0].rows[0].tag = "deep"

        XCTAssertTrue(state.setMatchAll(false, inGroup: level3))
        XCTAssertTrue(state.setNegated(true, inGroup: level3))

        XCTAssertFalse(state.groups[0].groups[0].matchAll)
        XCTAssertTrue(state.groups[0].groups[0].negated)
        XCTAssertEqual(state.rule, .all([
            .condition(condition(.title, .contains("a"))),
            .all([.not(.any([.condition(condition(.tag, .contains("deep")))]))]),
        ]))
    }

    func testStaleGroupIDReturnsFalse() {
        var state = FilterEditorState()
        state.name = "Filter"
        XCTAssertFalse(state.setMatchAll(false, inGroup: UUID()))
        XCTAssertFalse(state.setNegated(true, inGroup: UUID()))
    }

    func testRootMatchAnyAndNegatedBuildsANotAnyRule() {
        var state = FilterEditorState()
        state.name = "Filter"
        state.matchAll = false
        state.rootNegated = true
        state.rows = [FilterConditionRow(condition: condition(.title, .contains("a")))]

        XCTAssertEqual(
            state.rule,
            .not(.any([.condition(condition(.title, .contains("a")))]))
        )
    }
}
