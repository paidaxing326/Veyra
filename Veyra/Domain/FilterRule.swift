import Foundation

/// The field a filter condition inspects.
public enum FilterField: String, Codable, CaseIterable, Sendable, Equatable {
    case project
    case tag
    case priority
    case status
    case dueDate
    case startDate
    case completedDate
    case title
    case notes
    case isRecurring

    public var title: String {
        switch self {
        case .project: "List"
        case .tag: "Tag"
        case .priority: "Priority"
        case .status: "Status"
        case .dueDate: "Due Date"
        case .startDate: "Start Date"
        case .completedDate: "Completed Date"
        case .title: "Title"
        case .notes: "Notes"
        case .isRecurring: "Repeats"
        }
    }

    /// Whether the field holds a date-like value (used for matcher validation).
    var isDateField: Bool {
        switch self {
        case .dueDate, .startDate, .completedDate: true
        default: false
        }
    }

    /// Whether the field holds a textual value.
    var isTextField: Bool {
        switch self {
        case .title, .notes, .tag: true
        default: false
        }
    }

    /// Whether the field holds a numeric value.
    var isNumericField: Bool {
        switch self {
        case .priority, .status: true
        default: false
        }
    }
}

/// A typed literal used by filter matchers.
public enum FilterValue: Codable, Equatable, Sendable {
    case text(String)
    case number(Int)
    case flag(Bool)
    case id(UUID)
    case date(Date)
}

/// How a field is compared.
public enum FilterMatcher: Codable, Equatable, Sendable {
    case equals(FilterValue)
    case notEquals(FilterValue)
    case contains(String)
    case notContains(String)
    case before(Date)
    case after(Date)
    case on(Date)
    /// `dueDate` falls within the next `n` calendar days (inclusive).
    case withinDays(Int)
    /// `dueDate` is strictly before the start of "today".
    case isOverdue
    /// The field has a value.
    case isSet
    /// The field has no value.
    case isNotSet
}

/// A single `field + matcher` pair.
public struct FilterCondition: Codable, Equatable, Sendable {
    public var field: FilterField
    public var matcher: FilterMatcher

    public init(field: FilterField, matcher: FilterMatcher) {
        self.field = field
        self.matcher = matcher
    }
}

/// A serializable boolean AST for smart lists.
///
/// `all` is AND, `any` is OR, `not` negates. The tree is intentionally shallow:
/// a smart list is a set of condition rows joined by AND/OR, optionally negated.
public indirect enum FilterRule: Codable, Equatable, Sendable {
    case all([FilterRule])
    case any([FilterRule])
    case not(FilterRule)
    case condition(FilterCondition)

    /// An empty AND group matches nothing; an empty OR group matches nothing too.
    /// Both are rejected by `validate`.
    public var isEmpty: Bool {
        switch self {
        case .all(let rules), .any(let rules):
            rules.isEmpty || rules.allSatisfy(\.isEmpty)
        case .not(let rule):
            rule.isEmpty
        case .condition:
            false
        }
    }

    /// Every condition in the tree, depth-first.
    public var conditions: [FilterCondition] {
        switch self {
        case .all(let rules), .any(let rules):
            rules.flatMap(\.conditions)
        case .not(let rule):
            rule.conditions
        case .condition(let condition):
            [condition]
        }
    }
}

/// Why a rule cannot be compiled into a predicate.
public enum FilterError: Error, Equatable, Sendable {
    /// A group has no children, or the whole rule is empty.
    case emptyRule
    /// `withinDays` received a negative value.
    case negativeDays(Int)
    /// The matcher cannot be applied to the field (e.g. `priority contains "x"`).
    case incompatibleMatcher(field: FilterField, matcher: FilterMatcher)
}

public extension FilterRule {
    /// Convenience constructors so call sites read like a sentence.
    static func and(_ rules: [FilterRule]) -> FilterRule { .all(rules) }
    static func or(_ rules: [FilterRule]) -> FilterRule { .any(rules) }
}
