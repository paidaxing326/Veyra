import Foundation

/// Compiles a `FilterRule` into an in-memory predicate over `TaskSnapshot`.
///
/// The compiler validates the rule first: an invalid rule never silently matches
/// everything, it throws. Smart lists therefore degrade loudly instead of showing
/// the wrong tasks.
public enum FilterCompiler {
    public typealias Predicate = @Sendable (TaskSnapshot) -> Bool

    /// Returns every validation error in the tree (empty when the rule is usable).
    public static func validate(_ rule: FilterRule) -> [FilterError] {
        var errors: [FilterError] = []
        collect(rule, into: &errors)
        return errors
    }

    private static func collect(_ rule: FilterRule, into errors: inout [FilterError]) {
        switch rule {
        case .all(let rules):
            if rules.isEmpty { errors.append(.emptyRule) }
            rules.forEach { collect($0, into: &errors) }
        case .any(let rules):
            if rules.isEmpty { errors.append(.emptyRule) }
            rules.forEach { collect($0, into: &errors) }
        case .not(let inner):
            collect(inner, into: &errors)
        case .condition(let condition):
            validate(condition, into: &errors)
        }
    }

    private static func validate(_ condition: FilterCondition, into errors: inout [FilterError]) {
        let field = condition.field
        let matcher = condition.matcher

        if case .withinDays(let days) = matcher, days < 0 {
            errors.append(.negativeDays(days))
            return
        }

        let compatible: Bool
        switch matcher {
        case .equals(let value), .notEquals(let value):
            switch value {
            case .id: compatible = field == .project
            case .number: compatible = field.isNumericField || field == .tag || field == .status
            case .text: compatible = field.isTextField || field == .tag
            case .flag: compatible = field == .isRecurring || field == .status
            case .date: compatible = field.isDateField
            }
        case .contains, .notContains:
            compatible = field.isTextField || field == .tag
        case .before, .after, .on, .withinDays, .isOverdue:
            compatible = field.isDateField
        case .isSet, .isNotSet:
            compatible = true
        }

        if !compatible {
            errors.append(.incompatibleMatcher(field: field, matcher: matcher))
        }
    }

    /// Compiles a rule, throwing when the rule is structurally invalid.
    public static func compile(
        _ rule: FilterRule,
        now: Date = .now,
        calendar: Calendar = .current
    ) throws -> Predicate {
        let errors = validate(rule)
        if let first = errors.first { throw first }

        let evaluator = Evaluator(now: now, calendar: calendar)
        return { snapshot in evaluator.matches(snapshot, rule: rule) }
    }

    /// Convenience: compile + evaluate, returning `false` for invalid rules.
    public static func matches(
        _ snapshot: TaskSnapshot,
        rule: FilterRule,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> Bool {
        guard let predicate = try? compile(rule, now: now, calendar: calendar) else { return false }
        return predicate(snapshot)
    }

    /// Serializes a rule for storage in `FilterItem.conditionJSON`.
    public static func encode(_ rule: FilterRule) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(rule)
    }

    /// Reads a rule back from `FilterItem.conditionJSON`.
    public static func decode(_ data: Data) throws -> FilterRule {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(FilterRule.self, from: data)
    }

    // MARK: - Evaluation

    private struct Evaluator: Sendable {
        let now: Date
        let calendar: Calendar

        func matches(_ snapshot: TaskSnapshot, rule: FilterRule) -> Bool {
            switch rule {
            case .all(let rules):
                return rules.allSatisfy { matches(snapshot, rule: $0) }
            case .any(let rules):
                return rules.contains { matches(snapshot, rule: $0) }
            case .not(let inner):
                return !matches(snapshot, rule: inner)
            case .condition(let condition):
                return matches(snapshot, condition: condition)
            }
        }

        func matches(_ snapshot: TaskSnapshot, condition: FilterCondition) -> Bool {
            let field = condition.field
            let matcher = condition.matcher

            // Date fields share one comparison implementation.
            if field.isDateField {
                let date: Date?
                switch field {
                case .dueDate: date = snapshot.dueDate
                case .startDate: date = snapshot.startDate
                case .completedDate: date = snapshot.completedAt
                default: date = nil
                }
                return matchesDate(date, matcher: matcher)
            }

            switch field {
            case .project:
                return matchesID(snapshot.projectID, matcher: matcher)
            case .tag:
                return matchesTag(snapshot.tags, matcher: matcher)
            case .priority:
                return matchesNumber(snapshot.priority, matcher: matcher)
            case .status:
                return matchesStatus(snapshot, matcher: matcher)
            case .title:
                return matchesText(snapshot.title, matcher: matcher)
            case .notes:
                return matchesText(snapshot.notes, matcher: matcher)
            case .isRecurring:
                return matchesFlag(snapshot.isRecurring, matcher: matcher)
            case .dueDate, .startDate, .completedDate:
                return false
            }
        }

        // MARK: Date

        private func matchesDate(_ date: Date?, matcher: FilterMatcher) -> Bool {
            switch matcher {
            case .isSet:
                return date != nil
            case .isNotSet:
                return date == nil
            case .isOverdue:
                guard let date else { return false }
                let startOfToday = calendar.startOfDay(for: now)
                return date < startOfToday
            case .withinDays(let days):
                guard let date else { return false }
                let start = calendar.startOfDay(for: now)
                guard let end = calendar.date(byAdding: .day, value: max(0, days), to: start) else {
                    return false
                }
                // Inclusive: "within 7 days" covers today through day 7 at 23:59.
                guard let endExclusive = calendar.date(byAdding: .day, value: 1, to: end) else {
                    return false
                }
                return date >= start && date < endExclusive
            case .before(let bound):
                guard let date else { return false }
                return date < bound
            case .after(let bound):
                guard let date else { return false }
                return date > bound
            case .on(let day):
                guard let date else { return false }
                return calendar.isDate(date, inSameDayAs: day)
            case .equals(let value):
                guard let date, case .date(let bound) = value else { return false }
                return calendar.isDate(date, inSameDayAs: bound)
            case .notEquals(let value):
                guard let date, case .date(let bound) = value else { return true }
                return !calendar.isDate(date, inSameDayAs: bound)
            case .contains, .notContains:
                return false
            }
        }

        // MARK: Value kinds

        private func matchesID(_ id: UUID?, matcher: FilterMatcher) -> Bool {
            switch matcher {
            case .isSet: return id != nil
            case .isNotSet: return id == nil
            case .equals(let value):
                guard case .id(let bound) = value else { return false }
                return id == bound
            case .notEquals(let value):
                guard case .id(let bound) = value else { return true }
                return id != bound
            default:
                return false
            }
        }

        private func matchesTag(_ tags: [String], matcher: FilterMatcher) -> Bool {
            let needle: String
            switch matcher {
            case .contains(let text):
                needle = text
            case .notContains(let text):
                needle = text
            case .equals(let value):
                guard case .text(let text) = value else { return false }
                needle = text
            case .notEquals(let value):
                guard case .text(let text) = value else { return true }
                needle = text
            case .isSet:
                return !tags.isEmpty
            case .isNotSet:
                return tags.isEmpty
            default:
                return false
            }

            let hit = tags.contains { $0.localizedCaseInsensitiveContains(needle) }
            if case .notContains = matcher { return !hit }
            if case .notEquals = matcher { return !hit }
            return hit
        }

        private func matchesNumber(_ number: Int, matcher: FilterMatcher) -> Bool {
            switch matcher {
            case .equals(let value):
                guard case .number(let bound) = value else { return false }
                return number == bound
            case .notEquals(let value):
                guard case .number(let bound) = value else { return true }
                return number != bound
            default:
                return false
            }
        }

        private func matchesStatus(_ snapshot: TaskSnapshot, matcher: FilterMatcher) -> Bool {
            switch matcher {
            case .equals(let value):
                guard case .number(let raw) = value else { return false }
                return snapshot.status.rawValue == raw
            case .notEquals(let value):
                guard case .number(let raw) = value else { return true }
                return snapshot.status.rawValue != raw
            case .isSet:
                return snapshot.status != .normal
            case .isNotSet:
                return snapshot.status == .normal
            default:
                return false
            }
        }

        private func matchesFlag(_ flag: Bool, matcher: FilterMatcher) -> Bool {
            switch matcher {
            case .equals(let value):
                guard case .flag(let bound) = value else { return false }
                return flag == bound
            case .notEquals(let value):
                guard case .flag(let bound) = value else { return true }
                return flag != bound
            case .isSet:
                return flag
            case .isNotSet:
                return !flag
            default:
                return false
            }
        }

        private func matchesText(_ text: String, matcher: FilterMatcher) -> Bool {
            switch matcher {
            case .contains(let needle):
                return text.localizedCaseInsensitiveContains(needle)
            case .notContains(let needle):
                return !text.localizedCaseInsensitiveContains(needle)
            case .equals(let value):
                guard case .text(let bound) = value else { return false }
                return text.caseInsensitiveCompare(bound) == .orderedSame
            case .notEquals(let value):
                guard case .text(let bound) = value else { return true }
                return text.caseInsensitiveCompare(bound) != .orderedSame
            case .isSet:
                return !text.isEmpty
            case .isNotSet:
                return text.isEmpty
            default:
                return false
            }
        }
    }
}
