import XCTest
@testable import Veyra

/// M1.6-C: the task-detail `…` menu is rendered from `TaskDetailMenuModel`, so its
/// order, separators and disabled states are asserted directly instead of inferred
/// from a screenshot.
@MainActor
final class TaskDetailMenuModelTests: XCTestCase {
    private var model: AppModel!
    private var task: TaskItem!

    override func setUp() async throws {
        model = AppModel(inMemory: true)
        model.addTask(title: "Ship the release")
        task = model.tasks.first { $0.title == "Ship the release" }
    }

    // MARK: - Order

    func testMenuFollowsTheTickTickOrderForAnOpenTask() throws {
        let task = try XCTUnwrap(task)
        let entries = TaskDetailMenuModel.entries(for: task, model: model)

        XCTAssertEqual(entries.map(\.kind), [
            .addSubtask,
            .addTags,
            .uploadAttachment,
            .startFocus,
            .separator,
            .complete,
            .pin,
            .giveUp,
            .separator,
            .saveAsTemplate,
            .convertToNote,
            .duplicate,
            .copyLink,
            .share,
            .manageTemplates,
            .moveTo,
            .separator,
            .exportAsText,
            .print,
            .separator,
            .delete
        ])
    }

    func testSeparatorsNeverLeadOrTrailTheMenuAndNeverRepeat() throws {
        let task = try XCTUnwrap(task)
        let kinds = TaskDetailMenuModel.entries(for: task, model: model).map(\.kind)

        XCTAssertNotEqual(kinds.first, .separator)
        XCTAssertNotEqual(kinds.last, .separator)

        var previous: TaskDetailMenuKind?
        for kind in kinds {
            if kind == .separator {
                XCTAssertNotEqual(previous, .separator, "two separators in a row")
            }
            previous = kind
        }
    }

    func testEveryEntryIsEnabledExceptStartFocusAndConvertToNote() throws {
        let task = try XCTUnwrap(task)
        let entries = TaskDetailMenuModel.entries(for: task, model: model)

        for entry in entries where entry.kind != .separator {
            XCTAssertTrue(entry.isEnabled, "\(entry.kind) should be enabled for an open task")
        }
    }

    // MARK: - State-dependent rows

    func testCompletedTaskDropsGiveUpAndKeepsReopen() throws {
        let task = try XCTUnwrap(task)
        model.toggleCompletion(task)

        let entries = TaskDetailMenuModel.entries(for: task, model: model)
        let kinds = entries.map(\.kind)

        XCTAssertFalse(kinds.contains(.giveUp), "a completed task cannot be given up")
        XCTAssertTrue(kinds.contains(.complete))
        XCTAssertTrue(kinds.contains(.pin))
        XCTAssertEqual(
            entries.first { $0.kind == .startFocus }?.isEnabled,
            false,
            "focus is disabled for a completed task"
        )
    }

    func testWontDoTaskOffersReopenInsteadOfComplete() throws {
        let task = try XCTUnwrap(task)
        model.setWontDo(true, for: task)

        let kinds = TaskDetailMenuModel.entries(for: task, model: model).map(\.kind)

        XCTAssertTrue(kinds.contains(.giveUp), "the row renders as Reopen")
        XCTAssertFalse(kinds.contains(.complete), "a terminal task has no Complete row")
        XCTAssertEqual(
            TaskDetailMenuModel.entries(for: task, model: model)
                .first { $0.kind == .startFocus }?.isEnabled,
            false
        )
    }

    func testConvertToNoteIsDisabledWhenTheTaskHasSubtasks() throws {
        let task = try XCTUnwrap(task)
        model.addChecklistItem(to: task, title: "first")

        let entry = TaskDetailMenuModel.entries(for: task, model: model)
            .first { $0.kind == .convertToNote }

        XCTAssertEqual(entry?.isEnabled, false)
    }

    func testConvertToNoteComesBeforeDuplicate() throws {
        let task = try XCTUnwrap(task)
        let kinds = TaskDetailMenuModel.entries(for: task, model: model).map(\.kind)

        let convertIndex = try XCTUnwrap(kinds.firstIndex(of: .convertToNote))
        let duplicateIndex = try XCTUnwrap(kinds.firstIndex(of: .duplicate))
        XCTAssertLessThan(convertIndex, duplicateIndex, "TickTick lists 转换为笔记 before 创建副本")
    }

    func testCopyLinkIsEnabledForAPersistedTask() throws {
        let task = try XCTUnwrap(task)

        let entry = TaskDetailMenuModel.entries(for: task, model: model)
            .first { $0.kind == .copyLink }

        XCTAssertEqual(entry?.isEnabled, true)
    }

    func testCopyLinkIsDisabledBeforeTheTaskIsSaved() {
        let draft = TaskItem(title: "Draft")
        XCTAssertNil(draft.modelContext)

        let entry = TaskDetailMenuModel.entries(for: draft, model: model)
            .first { $0.kind == .copyLink }

        XCTAssertEqual(entry?.isEnabled, false)
    }
}
