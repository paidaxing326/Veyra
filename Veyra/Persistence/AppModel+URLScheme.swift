import Foundation

// MARK: - `veyra://` routing

/// Routes `veyra://` links into the app.
///
/// Both routes go through the model rather than the view so a link opened from a
/// notification, a browser or another app behaves identically to the same action taken
/// in the UI, and so the routing is testable without a window.
extension AppModel {
    /// The single entry point used by `.onOpenURL`.
    ///
    /// `false` means the link was rejected; a localized reason is already on
    /// `errorMessage`, which the window shell presents as an alert.
    @discardableResult
    func handle(url: URL) -> Bool {
        switch VeyraURLScheme.parse(url) {
        case .success(.add(let draft)):
            QuickAddPrefill.pending = draft
            showingNewTask = true
            return true

        case .success(.task(let id)):
            return openTask(id: id)

        case .failure(let error):
            errorMessage = message(for: error)
            return false
        }
    }

    /// `veyra://task/<uuid>`: select the task and make sure the list it lives in is the
    /// one on screen, otherwise the detail column would stay empty.
    @discardableResult
    func openTask(id: UUID) -> Bool {
        guard let task = tasks.first(where: { $0.id == id && !$0.isTrashed }) else {
            errorMessage = VeyraL10n.text(
                "url.task.notFound",
                en: "This task no longer exists. It may have been deleted.",
                zh: "找不到该任务，它可能已被删除。"
            )
            return false
        }

        // Keep the current list when the task is already visible in it. Otherwise fall
        // back to All Tasks, turning "Show Completed" on when the task is completed so
        // the row (and the inspector) can actually appear.
        if !filteredTasks.contains(where: { $0.id == id }) {
            selection = .all
            if task.isCompleted && !showCompleted {
                showCompleted = true
            }
        }

        selectedTaskID = id
        return true
    }

    private func message(for error: VeyraURLSchemeError) -> String {
        switch error {
        case .notVeyra:
            VeyraL10n.text(
                "url.error.notVeyra",
                en: "This link doesn’t open Veyra.",
                zh: "该链接无法用 Veyra 打开。"
            )
        case .unsupported:
            VeyraL10n.text(
                "url.error.unsupported",
                en: "Veyra can’t open this kind of link.",
                zh: "Veyra 无法打开该类型的链接。"
            )
        case .missingTitle:
            VeyraL10n.text(
                "url.error.missingTitle",
                en: "The link is missing a task title.",
                zh: "该链接缺少任务标题。"
            )
        case .invalidTaskID:
            VeyraL10n.text(
                "url.error.invalidTaskID",
                en: "The link doesn’t contain a valid task.",
                zh: "该链接中的任务编号无效。"
            )
        }
    }
}
