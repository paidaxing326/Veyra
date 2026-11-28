import Foundation

// MARK: - Saved smart-list helpers used by the sidebar and the editor preview

extension AppModel {
    /// What a saved smart list shows right now.
    ///
    /// `AppModel.filteredTasks` evaluates the *selected* filter; the sidebar and the
    /// filter editor need the same answer for filters that are not selected (badge
    /// counts, live preview), so the rule is applied here with the same
    /// "hide finished work unless Show Completed is on" rule.
    func previewTasks(matching rule: FilterRule) -> [TaskItem] {
        guard FilterCompiler.validate(rule).isEmpty else { return [] }
        let includeCompleted = showCompleted
        return tasks(matching: rule).filter {
            includeCompleted || (!$0.isCompleted && $0.status != .wontDo)
        }
    }

    /// Badge count for a saved smart list.
    ///
    /// Goes through `count(matching:)` when Show Completed is on so the two paths can
    /// never drift; the default path has to exclude terminal states, which
    /// `count(matching:)` does not know about.
    func previewCount(matching rule: FilterRule) -> Int {
        guard FilterCompiler.validate(rule).isEmpty else { return 0 }
        guard !showCompleted else { return count(matching: rule) }
        return previewTasks(matching: rule).count
    }

    func filterCount(for filter: FilterItem) -> Int {
        guard let rule = filter.rule else { return 0 }
        return previewCount(matching: rule)
    }
}
