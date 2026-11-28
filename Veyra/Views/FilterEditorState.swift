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

    init() {}

    init(condition: FilterCondition) {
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

// MARK: - Editor state

/// The whole editable document of the filter sheet: a name, an AND/OR switch and a
/// flat list of condition rows.
///
/// Kept free of SwiftUI so it can be unit tested directly (`VeyraTests/M13BFilter`).
struct FilterEditorState: Equatable, Sendable {
    /// `nil` while creating a new filter.
    private(set) var editingID: UUID?

    var name = ""
    /// `true` = match **all** rows (AND), `false` = match **any** row (OR).
    var matchAll = true
    var rows: [FilterConditionRow] = [.init()]

    /// A stored rule this editor cannot express (nested groups, `NOT`). It is kept
    /// verbatim so renaming the filter never silently destroys the user's conditions.
    private(set) var lockedRule: FilterRule?
    /// The stored JSON could not be decoded (corrupt store or a newer schema).
    private(set) var ruleWasUnreadable = false

    init() {}

    init(filter: FilterItem) {
        editingID = filter.id
        name = filter.name

        guard let rule = filter.rule else {
            // REQ-FLT-002 AC-4: an unreadable rule degrades to an editable, empty
            // document instead of crashing or silently matching everything.
            ruleWasUnreadable = true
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

        rows = conditions.map(FilterConditionRow.init(condition:))
        if !rest.isEmpty { lockedRule = fallback }
    }

    // MARK: Derived

    var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The rule the editor currently describes, or `nil` when there is nothing to
    /// save yet (no rows, or every row is still incomplete).
    var rule: FilterRule? {
        if let lockedRule { return lockedRule }

        let conditions = rows.compactMap(\.condition)
        guard !conditions.isEmpty else { return nil }
        return matchAll
            ? .all(conditions.map { .condition($0) })
            : .any(conditions.map { .condition($0) })
    }

    /// Rows that are still missing an operand ("Priority — is — (nothing)").
    var incompleteRowCount: Int {
        rows.filter { $0.condition == nil }.count
    }

    var validationErrors: [FilterError] {
        guard let rule else { return [] }
        return FilterCompiler.validate(rule)
    }

    var hasBlockingError: Bool {
        incompleteRowCount > 0 || !validationErrors.isEmpty
    }

    /// The Save button's enabled state.
    ///
    /// A locked rule keeps saving available so the user can still rename the filter;
    /// the conditions themselves stay read-only.
    var canSave: Bool {
        guard !trimmedName.isEmpty else { return false }
        if lockedRule != nil { return true }
        guard !rows.isEmpty else { return false }
        guard incompleteRowCount == 0 else { return false }
        return validationErrors.isEmpty
    }

    // MARK: Mutations

    mutating func addRow() {
        rows.append(.init())
    }

    /// Removing the last row leaves an *empty* document (Save disabled) rather than
    /// silently substituting a valid default condition the user never asked for.
    mutating func removeRow(id: UUID) {
        rows.removeAll { $0.id == id }
    }

    mutating func clearRows() {
        rows = []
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
