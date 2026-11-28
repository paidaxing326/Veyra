import Foundation

// MARK: - Operator

/// The operator half of a filter condition row (`field + operator + value`).
///
/// Deliberately separate from `FilterMatcher`: the matcher is a *typed* value that
/// already carries its operand, while this is what the user picks from a menu before
/// a value exists. `FilterConditionRow.matcher` bridges the two.
enum FilterOperator: String, CaseIterable, Identifiable, Equatable, Sendable {
    case isSet
    case isNotSet
    case equals
    case notEquals
    case contains
    case notContains
    case before
    case after
    case on
    case withinDays
    case isOverdue

    var id: String { rawValue }

    /// Operators that are meaningful for `field`, in menu order.
    ///
    /// This mirrors `FilterCompiler.validate`: every operator returned here must be
    /// accepted by the compiler for that field, otherwise a freshly added row would
    /// start its life invalid.
    static func operators(for field: FilterField) -> [FilterOperator] {
        var operators: [FilterOperator] = [.isSet, .isNotSet]

        switch field {
        case .project:
            operators += [.equals, .notEquals]
        case .tag:
            operators += [.contains, .notContains, .equals, .notEquals]
        case .priority, .status, .isRecurring:
            operators += [.equals, .notEquals]
        case .dueDate, .startDate, .completedDate:
            operators += [.equals, .notEquals, .before, .after, .on, .withinDays]
            if field == .dueDate { operators.append(.isOverdue) }
        case .title, .notes:
            operators += [.contains, .notContains, .equals, .notEquals]
        }

        return operators
    }

    /// What kind of value control the row needs.
    static func valueKind(field: FilterField, op: FilterOperator) -> FilterValueKind {
        switch op {
        case .isSet, .isNotSet, .isOverdue:
            return .none
        case .withinDays:
            return .days
        case .before, .after, .on:
            return .date
        case .equals, .notEquals:
            switch field {
            case .project: return .project
            case .tag: return .tag
            case .priority, .status: return .number
            case .isRecurring: return .flag
            case .dueDate, .startDate, .completedDate: return .date
            case .title, .notes: return .text
            }
        case .contains, .notContains:
            return field == .tag ? .tag : .text
        }
    }

    var localizedTitle: String {
        switch self {
        case .isSet: String(localized: "filter.op.isSet")
        case .isNotSet: String(localized: "filter.op.isNotSet")
        case .equals: String(localized: "filter.op.equals")
        case .notEquals: String(localized: "filter.op.notEquals")
        case .contains: String(localized: "filter.op.contains")
        case .notContains: String(localized: "filter.op.notContains")
        case .before: String(localized: "filter.op.before")
        case .after: String(localized: "filter.op.after")
        case .on: String(localized: "filter.op.on")
        case .withinDays: String(localized: "filter.op.withinDays")
        case .isOverdue: String(localized: "filter.op.isOverdue")
        }
    }
}

// MARK: - Value kind

/// Which editor widget a condition row needs for its value.
enum FilterValueKind: Equatable, Sendable {
    /// No value at all (`is set`, `is overdue`, …).
    case none
    case text
    case number
    case date
    case flag
    case project
    case tag
    case days
}

// MARK: - Condition row

/// One `field + operator + value` row, editable before it is compiled.
///
/// The row is a *draft*: `matcher` is `nil` while the value is still missing (an
/// empty text operand, no list picked, …), and the editor refuses to save until every
/// row compiles. Nothing here can throw, so a half-filled row can never crash the UI.
///
/// `negated` turns the row into `NOT (field op value)`. It is stored beside the row
/// rather than inside `FilterMatcher`, so the on-disk rule format and every existing
/// flat filter stay byte-for-byte compatible.
struct FilterConditionRow: Identifiable, Equatable, Sendable {
    var id = UUID()
    var field: FilterField = .title
    var op: FilterOperator = .contains
    var text = ""
    var number = 3
    var date = Date.now
    var flag = true
    var projectID: UUID?
    var tag = ""
    var days = 7
    /// `true` when the row reads `NOT (field op value)`.
    var negated = false

    init() {}

    init(condition: FilterCondition, negated: Bool = false) {
        self.negated = negated
        field = condition.field

        switch condition.matcher {
        case .isSet:
            op = .isSet
        case .isNotSet:
            op = .isNotSet
        case .isOverdue:
            op = .isOverdue
        case .withinDays(let value):
            op = .withinDays
            days = value
        case .before(let value):
            op = .before
            date = value
        case .after(let value):
            op = .after
            date = value
        case .on(let value):
            op = .on
            date = value
        case .contains(let value):
            op = .contains
            text = value
            tag = value
        case .notContains(let value):
            op = .notContains
            text = value
            tag = value
        case .equals(let value):
            op = .equals
            Self.apply(value, to: &self)
        case .notEquals(let value):
            op = .notEquals
            Self.apply(value, to: &self)
        }
    }

    private static func apply(_ value: FilterValue, to row: inout FilterConditionRow) {
        switch value {
        case .text(let text):
            row.text = text
            row.tag = text
        case .number(let number):
            row.number = number
        case .flag(let flag):
            row.flag = flag
        case .id(let id):
            row.projectID = id
        case .date(let date):
            row.date = date
        }
    }

    var valueKind: FilterValueKind {
        FilterOperator.valueKind(field: field, op: op)
    }

    private var trimmedText: String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var trimmedTag: String {
        tag.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The typed matcher, or `nil` when the row is still missing its operand.
    var matcher: FilterMatcher? {
        switch op {
        case .isSet:
            return .isSet
        case .isNotSet:
            return .isNotSet
        case .isOverdue:
            return .isOverdue
        case .equals, .notEquals:
            switch valueKind {
            case .text:
                guard !trimmedText.isEmpty else { return nil }
                return op == .equals ? .equals(.text(trimmedText)) : .notEquals(.text(trimmedText))
            case .tag:
                guard !trimmedTag.isEmpty else { return nil }
                return op == .equals ? .equals(.text(trimmedTag)) : .notEquals(.text(trimmedTag))
            case .number:
                return op == .equals ? .equals(.number(number)) : .notEquals(.number(number))
            case .flag:
                return op == .equals ? .equals(.flag(flag)) : .notEquals(.flag(flag))
            case .date:
                return op == .equals ? .equals(.date(date)) : .notEquals(.date(date))
            case .project:
                guard let projectID else { return nil }
                return op == .equals ? .equals(.id(projectID)) : .notEquals(.id(projectID))
            case .days, .none:
                return nil
            }
        case .contains, .notContains:
            let needle = valueKind == .tag ? trimmedTag : trimmedText
            guard !needle.isEmpty else { return nil }
            return op == .contains ? .contains(needle) : .notContains(needle)
        case .before:
            return .before(date)
        case .after:
            return .after(date)
        case .on:
            return .on(date)
        case .withinDays:
            return .withinDays(max(0, days))
        }
    }

    var condition: FilterCondition? {
        matcher.map { FilterCondition(field: field, matcher: $0) }
    }

    /// The row as a rule node, or `nil` while the operand is still missing.
    var rule: FilterRule? {
        guard let condition else { return nil }
        return negated ? .not(.condition(condition)) : .condition(condition)
    }

    /// Called when the field changes: clamps the operator to the ones the new field
    /// supports and resets the operand to a sensible default for the new type.
    mutating func fieldDidChange() {
        let supported = FilterOperator.operators(for: field)
        if !supported.contains(op) {
            op = supported.first ?? .isSet
        }

        switch valueKind {
        case .number:
            number = field == .priority ? 3 : 0
        case .text, .tag:
            text = ""
            tag = ""
        case .project:
            projectID = nil
        case .date:
            date = .now
        case .days:
            days = 7
        case .flag:
            flag = true
        case .none:
            break
        }
    }
}

// MARK: - Group

/// A nested condition group: `AND`/`OR` over its own rows and child groups,
/// optionally negated.
///
/// The *root* document is `FilterEditorState` itself (its `matchAll` / `rootNegated`
/// / `rows`); `FilterEditorGroup` only models groups below the root, which keeps the
/// M1.3-B flat document API intact.
struct FilterEditorGroup: Identifiable, Equatable, Sendable {
    var id = UUID()
    /// `true` = match **all** children (AND), `false` = match **any** child (OR).
    var matchAll = true
    /// `true` when the whole group is negated (`NOT (…)`).
    var negated = false
    var rows: [FilterConditionRow] = [.init()]
    var groups: [FilterEditorGroup] = []

    init(
        id: UUID = UUID(),
        matchAll: Bool = true,
        negated: Bool = false,
        rows: [FilterConditionRow] = [FilterConditionRow()],
        groups: [FilterEditorGroup] = []
    ) {
        self.id = id
        self.matchAll = matchAll
        self.negated = negated
        self.rows = rows
        self.groups = groups
    }

    /// Every condition row in this group and its descendants, depth-first.
    var allRows: [FilterConditionRow] {
        rows + groups.flatMap(\.allRows)
    }

    /// Whether this subtree contains at least one complete condition.
    var hasUsableCondition: Bool {
        rows.contains { $0.condition != nil } || groups.contains { $0.hasUsableCondition }
    }

    /// Number of groups in this subtree that hold no usable condition. An empty parent
    /// is counted once; its empty descendants are not counted again.
    var emptyGroupCount: Int {
        guard hasUsableCondition else { return 1 }
        return groups.reduce(0) { $0 + $1.emptyGroupCount }
    }

    /// The group as a rule node, or `nil` when it holds no usable condition.
    var rule: FilterRule? {
        var children: [FilterRule] = []
        for row in rows {
            if let node = row.rule { children.append(node) }
        }
        for group in groups {
            if let node = group.rule { children.append(node) }
        }
        guard !children.isEmpty else { return nil }
        let base: FilterRule = matchAll ? .all(children) : .any(children)
        return negated ? .not(base) : base
    }

    // MARK: Mutations

    /// Appends a starter row.
    mutating func addRow() {
        rows.append(.init())
    }

    /// Removes a row anywhere in this subtree. A group that becomes empty is removed
    /// from its parent, which is reported through the return value so the caller can
    /// decide whether to drop itself.
    @discardableResult
    mutating func removeRow(id: UUID) -> Bool {
        let before = rows.count
        rows.removeAll { $0.id == id }
        if rows.count != before { return true }

        for index in groups.indices {
            if groups[index].removeRow(id: id) {
                if groups[index].rows.isEmpty, groups[index].groups.isEmpty {
                    groups.remove(at: index)
                }
                return true
            }
        }
        return false
    }

    /// Removes a child group by id, searching the whole subtree.
    @discardableResult
    mutating func removeGroup(id: UUID) -> Bool {
        let before = groups.count
        groups.removeAll { $0.id == id }
        if groups.count != before { return true }
        for index in groups.indices {
            if groups[index].removeGroup(id: id) { return true }
        }
        return false
    }

    /// Sets AND/OR on this group, or on a descendant group when `id` is deeper.
    ///
    /// The self-check matters: `FilterEditorState` calls this on each top-level
    /// group, and a direct child of the root must be found here — searching only
    /// `groups` would skip every first-level group.
    @discardableResult
    mutating func setMatchAll(_ matchAll: Bool, inGroup id: UUID) -> Bool {
        if self.id == id {
            self.matchAll = matchAll
            return true
        }
        for index in groups.indices {
            if groups[index].setMatchAll(matchAll, inGroup: id) { return true }
        }
        return false
    }

    /// Sets `NOT` on this group, or on a descendant group when `id` is deeper.
    @discardableResult
    mutating func setNegated(_ negated: Bool, inGroup id: UUID) -> Bool {
        if self.id == id {
            self.negated = negated
            return true
        }
        for index in groups.indices {
            if groups[index].setNegated(negated, inGroup: id) { return true }
        }
        return false
    }

    /// Depth of a descendant group (root children are level 2).
    func depth(ofGroup id: UUID) -> Int? {
        for group in groups {
            if group.id == id { return 2 }
            if let found = group.depth(ofGroup: id, startingAt: 3) { return found }
        }
        return nil
    }

    func depth(ofGroup id: UUID, startingAt depth: Int) -> Int? {
        for group in groups {
            if group.id == id { return depth }
            if let found = group.depth(ofGroup: id, startingAt: depth + 1) { return found }
        }
        return nil
    }
}

// MARK: - Editor state

/// The whole editable document of the filter sheet: a name, a root AND/OR switch, a
/// root `NOT`, condition rows and nested groups.
///
/// Kept free of SwiftUI so it can be unit tested directly (`VeyraTests/M13BFilter`
/// and `VeyraTests/M13CFilterCalendar`).
struct FilterEditorState: Equatable, Sendable {
    /// Deepest group level the editor can express. Root = 1, a group under the root =
    /// 2, a group inside that = 3 (UX_FLOWS §15.3 "嵌套最多 3 层").
    static let maxGroupDepth = 3

    /// How a stored rule is loaded into the document.
    enum EditingMode: Equatable, Sendable {
        /// M1.3-B behaviour: a nested/NOT rule is kept verbatim as a read-only
        /// `lockedRule` so renaming never destroys it.
        case flat
        /// M1.3-C behaviour: nested groups and `NOT` are decomposed into the tree so
        /// the user can edit them. Rules deeper than `maxGroupDepth` still lock.
        case advanced
    }

    /// `nil` while creating a new filter.
    private(set) var editingID: UUID?

    var name = ""
    /// `true` = match **all** rows (AND), `false` = match **any** row (OR).
    var matchAll = true
    /// `true` when the whole root group is negated (`NOT (…)`).
    var rootNegated = false
    /// Root-level condition rows.
    var rows: [FilterConditionRow] = [.init()]
    /// Groups nested under the root. Empty for every filter built before M1.3-C.
    var groups: [FilterEditorGroup] = []

    /// A stored rule this editor cannot express (deeper than `maxGroupDepth`). It is
    /// kept verbatim so renaming the filter never silently destroys the conditions.
    private(set) var lockedRule: FilterRule?
    /// The stored JSON could not be decoded (corrupt store or a newer schema).
    private(set) var ruleWasUnreadable = false

    init() {}

    init(filter: FilterItem, editingMode: EditingMode = .flat) {
        editingID = filter.id
        name = filter.name

        guard let rule = filter.rule else {
            // REQ-FLT-002 AC-4: an unreadable rule degrades to an editable, empty
            // document instead of crashing or silently matching everything.
            ruleWasUnreadable = true
            return
        }

        if editingMode == .advanced, let group = Self.parse(rule, depth: 1) {
            matchAll = group.matchAll
            rootNegated = group.negated
            rows = group.rows
            groups = group.groups
            if rows.isEmpty, groups.isEmpty { rows = [.init()] }
            return
        }

        switch rule {
        case .all(let rules):
            matchAll = true
            adopt(rules, fallback: rule)
        case .any(let rules):
            matchAll = false
            adopt(rules, fallback: rule)
        case .not:
            lockedRule = rule
            rows = []
        case .condition(let condition):
            rows = [FilterConditionRow(condition: condition)]
        }

        if rows.isEmpty, lockedRule == nil {
            rows = [.init()]
        }
    }

    /// Decomposes a stored rule into an editable group, or `nil` when it nests deeper
    /// than `maxGroupDepth` (or is otherwise not representable).
    private static func parse(_ rule: FilterRule, depth: Int) -> FilterEditorGroup? {
        guard depth <= maxGroupDepth else { return nil }

        switch rule {
        case .condition(let condition):
            return FilterEditorGroup(rows: [FilterConditionRow(condition: condition)])

        case .not(let inner):
            guard var group = parse(inner, depth: depth) else { return nil }
            group.negated.toggle()
            return group

        case .all(let rules), .any(let rules):
            var group = FilterEditorGroup(rows: [])
            if case .any = rule { group.matchAll = false }

            var rows: [FilterConditionRow] = []
            var nested: [FilterEditorGroup] = []

            for child in rules {
                switch child {
                case .condition(let condition):
                    rows.append(FilterConditionRow(condition: condition))
                case .not(.condition(let condition)):
                    rows.append(FilterConditionRow(condition: condition, negated: true))
                default:
                    guard let childGroup = parse(child, depth: depth + 1) else { return nil }
                    nested.append(childGroup)
                }
            }

            group.rows = rows
            group.groups = nested
            return group
        }
    }

    private mutating func adopt(_ rules: [FilterRule], fallback: FilterRule) {
        var conditions: [FilterCondition] = []
        var rest: [FilterRule] = []

        for rule in rules {
            if case .condition(let condition) = rule {
                conditions.append(condition)
            } else {
                rest.append(rule)
            }
        }

        rows = conditions.map { FilterConditionRow(condition: $0) }
        if !rest.isEmpty { lockedRule = fallback }
    }

    // MARK: Derived

    var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Every condition row in the document, root first, then depth-first.
    var allRows: [FilterConditionRow] {
        rows + groups.flatMap(\.allRows)
    }

    /// The rule the editor currently describes, or `nil` when there is nothing to
    /// save yet (no rows, or every row is still incomplete).
    var rule: FilterRule? {
        if let lockedRule { return lockedRule }

        var children: [FilterRule] = []
        for row in rows {
            if let node = row.rule { children.append(node) }
        }
        for group in groups {
            if let node = group.rule { children.append(node) }
        }

        guard !children.isEmpty else { return nil }
        let base: FilterRule = matchAll ? .all(children) : .any(children)
        return rootNegated ? .not(base) : base
    }

    /// Rows that are still missing an operand ("Priority — is — (nothing)").
    var incompleteRowCount: Int {
        allRows.filter { $0.condition == nil }.count
    }

    /// Groups with no usable condition in their subtree.
    var emptyGroupCount: Int {
        groups.reduce(0) { $0 + $1.emptyGroupCount }
    }

    var validationErrors: [FilterError] {
        guard let rule else { return [] }
        return FilterCompiler.validate(rule)
    }

    var hasBlockingError: Bool {
        incompleteRowCount > 0 || emptyGroupCount > 0 || !validationErrors.isEmpty
    }

    /// The Save button's enabled state.
    ///
    /// A locked rule keeps saving available so the user can still rename the filter;
    /// the conditions themselves stay read-only.
    var canSave: Bool {
        guard !trimmedName.isEmpty else { return false }
        if lockedRule != nil { return true }
        guard !(rows.isEmpty && groups.isEmpty) else { return false }
        guard incompleteRowCount == 0 else { return false }
        guard emptyGroupCount == 0 else { return false }
        return validationErrors.isEmpty
    }

    // MARK: Depth

    /// Level of a nested group: root children are `2`, their children `3`.
    func depth(ofGroup id: UUID) -> Int? {
        for group in groups {
            if group.id == id { return 2 }
            if let found = group.depth(ofGroup: id, startingAt: 3) { return found }
        }
        return nil
    }

    /// Whether another group may be added to `groupID` (`nil` = root).
    func canAddGroup(inGroup groupID: UUID? = nil) -> Bool {
        guard let groupID else { return Self.maxGroupDepth >= 2 }
        guard let depth = depth(ofGroup: groupID) else { return false }
        return depth < Self.maxGroupDepth
    }

    // MARK: Mutations

    mutating func addRow() {
        rows.append(.init())
    }

    /// Adds a starter row to a nested group.
    @discardableResult
    mutating func addRow(toGroup groupID: UUID) -> Bool {
        for index in groups.indices {
            if groups[index].id == groupID {
                groups[index].addRow()
                return true
            }
            if Self.addRow(toGroup: groupID, in: &groups[index]) { return true }
        }
        return false
    }

    private static func addRow(toGroup groupID: UUID, in group: inout FilterEditorGroup) -> Bool {
        if group.id == groupID {
            group.addRow()
            return true
        }
        for index in group.groups.indices {
            if Self.addRow(toGroup: groupID, in: &group.groups[index]) { return true }
        }
        return false
    }

    /// Adds a group under the root (or under `inGroup`). `false` at max depth.
    @discardableResult
    mutating func addGroup(inGroup groupID: UUID? = nil) -> Bool {
        guard let groupID else {
            guard canAddGroup() else { return false }
            groups.append(.init())
            return true
        }
        guard canAddGroup(inGroup: groupID) else { return false }
        return Self.addGroup(id: groupID, to: &groups)
    }

    private static func addGroup(id: UUID, to groups: inout [FilterEditorGroup]) -> Bool {
        for index in groups.indices {
            if groups[index].id == id {
                groups[index].groups.append(.init())
                return true
            }
            if Self.addGroup(id: id, to: &groups[index].groups) { return true }
        }
        return false
    }

    /// Removing the last row leaves an *empty* document (Save disabled) rather than
    /// silently substituting a valid default condition the user never asked for.
    mutating func removeRow(id: UUID) {
        let before = rows.count
        rows.removeAll { $0.id == id }
        if rows.count != before { return }

        for index in groups.indices {
            if groups[index].removeRow(id: id) {
                if groups[index].rows.isEmpty, groups[index].groups.isEmpty {
                    groups.remove(at: index)
                }
                return
            }
        }
    }

    mutating func removeGroup(id: UUID) {
        for index in groups.indices {
            if groups[index].id == id {
                groups.remove(at: index)
                return
            }
            if groups[index].removeGroup(id: id) { return }
        }
    }

    /// Sets AND/OR on a group anywhere in the tree. `false` when the id is stale.
    @discardableResult
    mutating func setMatchAll(_ matchAll: Bool, inGroup groupID: UUID) -> Bool {
        for index in groups.indices {
            if groups[index].setMatchAll(matchAll, inGroup: groupID) { return true }
        }
        return false
    }

    /// Sets `NOT` on a group anywhere in the tree. `false` when the id is stale.
    @discardableResult
    mutating func setNegated(_ negated: Bool, inGroup groupID: UUID) -> Bool {
        for index in groups.indices {
            if groups[index].setNegated(negated, inGroup: groupID) { return true }
        }
        return false
    }

    mutating func clearRows() {
        rows = []
        groups = []
    }
}

// MARK: - Field titles

extension FilterField {
    var localizedTitle: String {
        switch self {
        case .project: String(localized: "filter.field.project")
        case .tag: String(localized: "filter.field.tag")
        case .priority: String(localized: "filter.field.priority")
        case .status: String(localized: "filter.field.status")
        case .dueDate: String(localized: "filter.field.dueDate")
        case .startDate: String(localized: "filter.field.startDate")
        case .completedDate: String(localized: "filter.field.completedDate")
        case .title: String(localized: "filter.field.title")
        case .notes: String(localized: "filter.field.notes")
        case .isRecurring: String(localized: "filter.field.isRecurring")
        }
    }
}

extension FilterError {
    var localizedMessage: String {
        switch self {
        case .emptyRule:
            String(localized: "filter.error.emptyRule")
        case .negativeDays:
            String(localized: "filter.error.negativeDays")
        case .incompatibleMatcher:
            String(localized: "filter.error.incompatibleMatcher")
        }
    }
}
