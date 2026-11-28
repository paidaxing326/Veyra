import XCTest
@testable import Veyra

/// M1.3-C acceptance — filter editor NOT / nested groups.
///
/// The storage format must stay byte-compatible: a NOT row is still
/// `.not(.condition(...))`, and a nested group is still `.all`/`.any` children.
final class FilterEditorAcceptanceTests: XCTestCase {

    private func row(
        _ field: FilterField,
        _ matcher: FilterMatcher,
        negated: Bool = false
    ) -> FilterConditionRow {
        FilterConditionRow(condition: FilterCondition(field: field, matcher: matcher), negated: negated)
    }

    private func group(
        matchAll: Bool = true,
        negated: Bool = false,
        rows: [FilterConditionRow],
        groups: [FilterEditorGroup] = []
    ) -> FilterEditorGroup {
        FilterEditorGroup(matchAll: matchAll, negated: negated, rows: rows, groups: groups)
    }

    private func namedState(_ name: String = "Filter") -> FilterEditorState {
        var state = FilterEditorState()
        state.name = name
        return state
    }

    // MARK: - NOT

    func testNegatedRowProducesANotNode() {
        var state = namedState()
        state.rows = [row(.title, .contains("urgent"), negated: true)]

        XCTAssertEqual(
            state.rule,
            .all([.not(.condition(FilterCondition(field: .title, matcher: .contains("urgent"))))])
        )
        XCTAssertTrue(state.canSave)
    }

    func testRootNotWrapsTheWholeRule() {
        var state = namedState()
        state.rows = [row(.title, .contains("a"))]
        state.rootNegated = true

        XCTAssertEqual(
            state.rule,
            .not(.all([.condition(FilterCondition(field: .title, matcher: .contains("a")))]))
        )
    }

    func testNotRoundTripsThroughTheStoredRule() {
        let rule: FilterRule = .not(.condition(FilterCondition(field: .priority, matcher: .equals(.number(3)))))
        let filter = FilterItem(name: "Not high", rule: rule)

        let state = FilterEditorState(filter: filter, editingMode: .advanced)
        let roundTripped = state.rule

        XCTAssertEqual(state.rows.count, 1)
        XCTAssertTrue(state.rootNegated, "the NOT is preserved as a root negation")
        guard case .not? = roundTripped else {
            return XCTFail("the NOT wrapper was lost: \(String(describing: roundTripped))")
        }

        // Re-opening the rebuilt rule must be stable (no drift on every save).
        let second = FilterEditorState(
            filter: FilterItem(name: "Not high", rule: roundTripped!),
            editingMode: .advanced
        )
        XCTAssertEqual(second.rule, roundTripped)
    }

    func testDoubleNegationCollapses() {
        let rule: FilterRule = .not(.not(.condition(FilterCondition(field: .title, matcher: .contains("x")))))
        let filter = FilterItem(name: "Double", rule: rule)

        let state = FilterEditorState(filter: filter, editingMode: .advanced)

        XCTAssertEqual(state.rows.count, 1)
        XCTAssertFalse(state.rows[0].negated)
        XCTAssertFalse(state.rootNegated)
        XCTAssertEqual(
            state.rule,
            .all([.condition(FilterCondition(field: .title, matcher: .contains("x")))])
        )
    }

    // MARK: - Nested groups

    func testNestedGroupIsEditableAndRoundTrips() {
        let nested: FilterRule = .all([
            .condition(FilterCondition(field: .title, matcher: .contains("a"))),
            .any([
                .condition(FilterCondition(field: .priority, matcher: .equals(.number(3)))),
                .condition(FilterCondition(field: .notes, matcher: .contains("b")))
            ])
        ])
        let filter = FilterItem(name: "Nested", rule: nested)
        let state = FilterEditorState(filter: filter, editingMode: .advanced)

        XCTAssertEqual(state.rows.count, 1)
        XCTAssertEqual(state.groups.count, 1)
        XCTAssertEqual(state.groups[0].rows.count, 2)
        XCTAssertFalse(state.groups[0].matchAll)
        XCTAssertEqual(state.rule, nested)
    }

    func testThreeLevelNestingIsSupported() {
        let deep: FilterRule = .all([
            .any([
                .all([
                    .condition(FilterCondition(field: .title, matcher: .contains("x")))
                ])
            ])
        ])
        let filter = FilterItem(name: "Deep", rule: deep)
        let state = FilterEditorState(filter: filter, editingMode: .advanced)

        XCTAssertNil(state.lockedRule)
        XCTAssertEqual(state.depth(ofGroup: state.groups[0].id), 2)
        XCTAssertEqual(state.depth(ofGroup: state.groups[0].groups[0].id), 3)
        XCTAssertEqual(state.rule, deep)
    }

    func testFourLevelNestingLocksInsteadOfFlattening() {
        let tooDeep: FilterRule = .all([
            .any([
                .all([
                    .any([
                        .condition(FilterCondition(field: .title, matcher: .contains("x")))
                    ])
                ])
            ])
        ])
        let filter = FilterItem(name: "Too deep", rule: tooDeep)
        let state = FilterEditorState(filter: filter, editingMode: .advanced)

        XCTAssertNotNil(state.lockedRule)
        XCTAssertEqual(state.lockedRule, tooDeep)
        XCTAssertTrue(state.canSave, "a locked rule can still be renamed")
    }

    func testFlatModeKeepsTheOldLockingBehaviour() {
        let nested: FilterRule = .all([
            .any([.condition(FilterCondition(field: .title, matcher: .contains("x")))])
        ])
        let filter = FilterItem(name: "Nested", rule: nested)
        let state = FilterEditorState(filter: filter, editingMode: .flat)

        XCTAssertNotNil(state.lockedRule)
        XCTAssertEqual(state.lockedRule, nested)
    }

    func testAddingAGroupThenEditingItsStarterRowBuildsANestedRule() {
        var state = namedState()
        state.rows = [row(.title, .contains("a"))]
        XCTAssertTrue(state.addGroup())

        XCTAssertEqual(state.groups.count, 1)
        XCTAssertEqual(state.groups[0].rows.count, 1, "a new group starts with one editable row")

        state.groups[0].rows[0].field = .priority
        state.groups[0].rows[0].op = .equals
        state.groups[0].rows[0].number = 3

        XCTAssertEqual(
            state.rule,
            .all([
                .condition(FilterCondition(field: .title, matcher: .contains("a"))),
                .all([.condition(FilterCondition(field: .priority, matcher: .equals(.number(3))))])
            ])
        )
    }

    func testGroupNotAndMatchAllRoundTrip() {
        var state = namedState()
        state.rows = [row(.title, .contains("a"))]
        state.addGroup()
        // This is what the SwiftUI binding (`$group.matchAll` / `$group.negated`) does.
        state.groups[0].matchAll = false
        state.groups[0].negated = true
        state.groups[0].rows[0].field = .tag
        state.groups[0].rows[0].op = .contains
        state.groups[0].rows[0].tag = "home"
        state.groups[0].rows[0].text = "home"

        XCTAssertEqual(state.rule, .all([
            .condition(FilterCondition(field: .title, matcher: .contains("a"))),
            .not(.any([.condition(FilterCondition(field: .tag, matcher: .contains("home")))]))
        ]))
    }

    /// `FilterEditorState.setMatchAll(_:inGroup:)` / `setNegated(_:inGroup:)` are the
    /// documented mutation API for a group. They must work for a root-level group too.
    func testSetMatchAllAndNegatedWorkOnARootLevelGroup() {
        var state = namedState()
        state.rows = [row(.title, .contains("a"))]
        state.addGroup()
        let groupID = state.groups[0].id
        state.groups[0].rows[0].field = .tag
        state.groups[0].rows[0].op = .contains
        state.groups[0].rows[0].tag = "home"

        state.setMatchAll(false, inGroup: groupID)
        state.setNegated(true, inGroup: groupID)

        XCTAssertTrue(state.groups[0].negated)
        XCTAssertFalse(state.groups[0].matchAll)
        XCTAssertEqual(state.rule, .all([
            .condition(FilterCondition(field: .title, matcher: .contains("a"))),
            .not(.any([.condition(FilterCondition(field: .tag, matcher: .contains("home")))]))
        ]))
    }

    // MARK: - Validation

    func testEmptyNameBlocksSaving() {
        var state = namedState("")
        state.rows = [row(.title, .contains("a"))]
        XCTAssertFalse(state.canSave)
    }

    func testEmptyDocumentBlocksSaving() {
        var state = namedState()
        state.rows = []
        XCTAssertFalse(state.canSave)
    }

    func testIncompleteRowBlocksSaving() {
        var state = namedState()
        state.rows = [FilterConditionRow()]
        XCTAssertEqual(state.incompleteRowCount, 1)
        XCTAssertFalse(state.canSave)
    }

    func testEmptyGroupBlocksSaving() {
        var state = namedState()
        state.rows = [row(.title, .contains("a"))]
        state.groups = [group(rows: [.init()])]

        XCTAssertEqual(state.emptyGroupCount, 1)
        XCTAssertFalse(state.canSave)
    }

    func testRemovingTheLastRowOfAGroupDeletesTheGroup() {
        var state = namedState()
        state.rows = [row(.title, .contains("a"))]
        state.addGroup()
        let rowID = state.groups[0].rows[0].id

        state.removeRow(id: rowID)

        XCTAssertTrue(state.groups.isEmpty, "an empty group shell must not survive")
        XCTAssertEqual(state.rule, .all([.condition(FilterCondition(field: .title, matcher: .contains("a")))]))
    }

    func testRemovingAGroupByIDDropsItsWholeSubtree() {
        var state = namedState()
        state.rows = [row(.title, .contains("a"))]
        state.addGroup()
        let groupID = state.groups[0].id
        state.addRow(toGroup: groupID)
        state.groups[0].rows[0].field = .tag
        state.groups[0].rows[0].op = .contains
        state.groups[0].rows[0].text = "x"

        state.removeGroup(id: groupID)

        XCTAssertTrue(state.groups.isEmpty)
        XCTAssertEqual(state.rule, .all([.condition(FilterCondition(field: .title, matcher: .contains("a")))]))
    }

    // MARK: - Depth limits

    func testCanAddGroupRespectsTheThreeLevelLimit() {
        var state = namedState()
        XCTAssertTrue(state.canAddGroup())

        state.addGroup()
        let level2 = state.groups[0].id
        XCTAssertTrue(state.canAddGroup(inGroup: level2))

        state.addGroup(inGroup: level2)
        let level3 = state.groups[0].groups[0].id
        XCTAssertFalse(state.canAddGroup(inGroup: level3))
        XCTAssertFalse(state.addGroup(inGroup: level3))
    }

    func testUnknownGroupIDReturnsFalse() {
        var state = namedState()
        XCTAssertFalse(state.addRow(toGroup: UUID()))
        XCTAssertFalse(state.addGroup(inGroup: UUID()))
    }

    // MARK: - Regression: flat filters are untouched

    func testPlainFlatFilterRoundTripsWithoutGroups() {
        let rule: FilterRule = .all([
            .condition(FilterCondition(field: .title, matcher: .contains("a"))),
            .condition(FilterCondition(field: .tag, matcher: .contains("b")))
        ])
        let filter = FilterItem(name: "Flat", rule: rule)
        let state = FilterEditorState(filter: filter, editingMode: .advanced)

        XCTAssertEqual(state.rows.count, 2)
        XCTAssertTrue(state.groups.isEmpty)
        XCTAssertNil(state.lockedRule)
        XCTAssertEqual(state.rule, rule)
    }

    func testUnreadableRuleIsEditableButEmpty() {
        let filter = FilterItem(name: "Broken", rule: .all([]))
        filter.conditionJSON = Data("not json".utf8)
        let state = FilterEditorState(filter: filter, editingMode: .advanced)

        XCTAssertTrue(state.ruleWasUnreadable)
        XCTAssertNil(state.rule)
        XCTAssertFalse(state.canSave)
    }
}
