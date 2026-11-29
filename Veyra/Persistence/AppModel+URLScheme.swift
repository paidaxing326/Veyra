import Foundation
import AppKit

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
            QuickAddPrefill.pending = applyListResolution(to: draft)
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

        // §4.3C.4: the link must bring the window forward, not just change the selection.
        NSApp.activate(ignoringOtherApps: true)
        NSApp.windows.first?.makeKeyAndOrderFront(nil)

        return true
    }

    /// A `project` the store does not know lands in Inbox with a warning, per §4.3C.3.
    private func applyListResolution(to draft: QuickAddDraft) -> QuickAddDraft {
        var result = draft
        guard let name = draft.listName else { return result }

        if projects.first(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) != nil {
            return result
        }

        result.listName = nil
        result.warnings.append(
            String(
                format: VeyraL10n.text(
                    "url.warning.listMissing.format",
                    en: "List “%@” doesn’t exist. The task was added to Inbox.",
                    zh: "清单“%@”不存在，已放入收件箱。"
                ),
                name
            )
        )
        return result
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
        case .urlTooLong:
            VeyraL10n.text(
                "url.error.tooLong",
                en: "The link is too long.",
                zh: "链接过长。"
            )
        case .tooManyParameters:
            VeyraL10n.text(
                "url.error.tooManyParameters",
                en: "The link has too many parameters.",
                zh: "链接参数过多。"
            )
        case .duplicateParameter(let name):
            String(
                format: VeyraL10n.text(
                    "url.error.duplicateParameter.format",
                    en: "The link repeats the parameter “%@”.",
                    zh: "链接重复了参数“%@”。"
                ),
                name
            )
        case .invalidCharacters:
            VeyraL10n.text(
                "url.error.invalidCharacters",
                en: "The link contains characters that aren’t allowed.",
                zh: "链接包含不允许的字符。"
            )
        case .titleTooLong:
            VeyraL10n.text(
                "url.error.titleTooLong",
                en: "The task title is too long (500 characters at most).",
                zh: "任务标题过长（最多 500 个字符）。"
            )
        case .notesTooLong:
            VeyraL10n.text(
                "url.error.notesTooLong",
                en: "The notes are too long (4,000 characters at most).",
                zh: "备注过长（最多 4000 个字符）。"
            )
        case .listTooLong:
            VeyraL10n.text(
                "url.error.listTooLong",
                en: "The list name is too long (200 characters at most).",
                zh: "清单名称过长（最多 200 个字符）。"
            )
        case .tooManyTags:
            VeyraL10n.text(
                "url.error.tooManyTags",
                en: "The link has too many tags (10 at most).",
                zh: "标签过多（最多 10 个）。"
            )
        case .invalidDue:
            VeyraL10n.text(
                "url.error.invalidDue",
                en: "The date couldn’t be recognised.",
                zh: "日期格式无法识别。"
            )
        case .invalidAllDay:
            VeyraL10n.text(
                "url.error.invalidAllDay",
                en: "The all-day value must be true or false.",
                zh: "全天参数必须为 true 或 false。"
            )
        case .invalidPriority:
            VeyraL10n.text(
                "url.error.invalidPriority",
                en: "The priority is invalid.",
                zh: "优先级无效。"
            )
        }
    }
}
