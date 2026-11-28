import SwiftData
import XCTest
@testable import Veyra

/// M1.3-B Workstream C acceptance: the filter editor is usable end-to-end.
///
/// Covers REQ-FLT-002 (builder, live preview, validation) and REQ-FLT-003 (save,
/// edit, delete, duplicate names, corrupt rules).
@MainActor
final class M13BFilterEditorAcceptanceTests: XCTestCase {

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

    private var highPriority: FilterRule {
        .condition(FilterCondition(field: .priority, matcher: .equals(.number(3))))
    }

    // MARK: - Save gating

    func testDefaultEditorCannotSaveAndHasOneEmptyRow() {
        let state = FilterEditorState()
        XCTAssertEqual(state.rows.count, 1)
        XCTAssertTrue(state.name.isEmpty)
        XCTAssertFalse(state.canSave)
        XCTAssertNil(state.rule)
    }

    func testBlankNameBlocksSaving() {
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
        XCTAssertNil(state.rule)
        XCTAssertFalse(state.canSave)
    }

    func testDuplicateFilterNameIsRejectedByTheModel() throws {
        let model = AppModel(inMemory: true)
        let first = try XCTUnwrap(model.addFilter(name: "Urgent", rule: highPriority))
        XCTAssertNil(model.addFilter(name: " urgent ", rule: highPriority))
        XCTAssertEqual(model.filters.map(\.id), [first.id])
    }

    // MARK: - Rule construction

    func testMatchAllAndMatchAnyCompile() throws {
        var all = FilterEditorState()
        all.name = "All"
        all.matchAll = true
        all.rows = [
            row(.priority, .equals, number: 3),
            row(.title, .contains, text: "urgent"),
        ]
        guard case .all(let children) = try XCTUnwrap(all.rule) else {
            return XCTFail("expected an AND rule")
        }
        XCTAssertEqual(children.count, 2)

        var any = FilterEditorState()
        any.name = "Any"
        any.matchAll = false
        any.rows = [
            row(.priority, .equals, number: 3),
            row(.title, .contains, text: "urgent"),
        ]
        guard case .any = try XCTUnwrap(any.rule) else {
            return XCTFail("expected an OR rule")
        }
        XCTAssertTrue(any.canSave)
    }

    func testFieldChangeClampsOperatorAndResetsOperand() {
        var state = FilterEditorState()
        state.rows = [row(.title, .contains, text: "report")]

        state.rows[0].field = .priority
        state.rows[0].fieldDidChange()

        XCTAssertTrue(FilterOperator.operators(for: .priority).contains(state.rows[0].op))
        XCTAssertEqual(state.rows[0].number, 3)
        XCTAssertNotNil(state.rows[0].condition)
    }

    func testEveryOfferedOperatorProducesAValidCondition() {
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
                XCTAssertEqual(FilterCompiler.validate(.condition(condition)), [])
            }
        }
    }

    // MARK: - Locked / damaged rules

    func testLockedNestedRuleIsPreservedAndRenamable() {
        let rule = FilterRule.all([
            .condition(FilterCondition(field: .priority, matcher: .equals(.number(3)))),
            .not(.condition(FilterCondition(field: .tag, matcher: .contains("later")))),
        ])
        var state = FilterEditorState(filter: FilterItem(name: "Advanced", rule: rule))
        XCTAssertEqual(state.lockedRule, rule)
        XCTAssertEqual(state.rule, rule)
        XCTAssertTrue(state.canSave, "renaming a locked filter must stay possible")

        state.name = "Renamed"
        XCTAssertEqual(state.rule, rule, "renaming must not flatten or destroy the nested rule")
    }

    func testUnreadableRuleDegradesToAnEditableEmptyDocument() {
        let filter = FilterItem(name: "Broken", rule: highPriority)
        filter.conditionJSON = Data("not json".utf8)

        let state = FilterEditorState(filter: filter)
        XCTAssertTrue(state.ruleWasUnreadable)
        XCTAssertEqual(state.rows.count, 1)
        XCTAssertFalse(state.canSave)
    }

    // MARK: - Save / edit / delete

    func testSaveEditAndDeletePersistThroughTheStore() throws {
        let model = AppModel(inMemory: true)
        let created = try XCTUnwrap(model.addFilter(name: "High", rule: highPriority))
        XCTAssertEqual(model.filters.map(\.name), ["High"])

        model.updateFilter(created, name: "Highest", rule: .condition(FilterCondition(field: .priority, matcher: .equals(.number(2)))))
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

    // MARK: - Live preview and sidebar counts

    func testLivePreviewCountMatchesTheTasksTheFilterWillShow() throws {
        let model = AppModel(inMemory: true)
        model.addTask(title: "High", priority: 3)
        model.addTask(title: "Low", priority: 0)
        let filter = try XCTUnwrap(model.addFilter(name: "High", rule: highPriority))

        XCTAssertEqual(model.count(matching: highPriority), 1)
        XCTAssertEqual(model.previewTasks(matching: highPriority).map(\.title), ["High"])
        XCTAssertEqual(model.filterCount(for: filter), 1)
    }

    func testSelectingASavedFilterDrivesTheListAndItsCount() throws {
        let model = AppModel(inMemory: true)
        model.addTask(title: "High", priority: 3)
        model.addTask(title: "Low", priority: 0)
        let filter = try XCTUnwrap(model.addFilter(name: "High", rule: highPriority))

        model.selection = .filter(filter.id)

        XCTAssertEqual(model.currentFilter, .savedFilter(filter.id))
        XCTAssertEqual(model.filteredTasks.map(\.title), ["High"])
        XCTAssertEqual(model.filterCount(for: filter), model.filteredTasks.count)
    }

    func testCorruptRuleShowsAnEmptyListInsteadOfCrashing() throws {
        let model = AppModel(inMemory: true)
        model.addTask(title: "A")
        let filter = try XCTUnwrap(model.addFilter(name: "Broken", rule: highPriority))
        filter.conditionJSON = Data("not json".utf8)

        model.selection = .filter(filter.id)

        XCTAssertTrue(model.filteredTasks.isEmpty)
        XCTAssertEqual(model.filterCount(for: filter), 0)
    }
}
