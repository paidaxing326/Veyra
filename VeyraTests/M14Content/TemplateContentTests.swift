import XCTest
@testable import Veyra

/// M1.4 Workstream I: template CRUD, applying a template and saving a task as one.
@MainActor
final class TemplateContentTests: XCTestCase {
    private var model: AppModel!
    private var store: ContentStore!

    override func setUp() async throws {
        model = AppModel(inMemory: true)
        store = model.contentStore
    }

    // MARK: - CRUD

    func testAddingATemplatePutsItInTheActiveList() throws {
        let template = try XCTUnwrap(
            store.addTemplate(name: "Weekly report", taskTitle: "Write the weekly report")
        )

        XCTAssertEqual(store.activeTemplates.map(\.id), [template.id])
        XCTAssertEqual(template.taskTitle, "Write the weekly report")
        XCTAssertFalse(template.isTrashed)
    }

    func testBlankNamesAndTitlesAreRejected() {
        XCTAssertNil(store.addTemplate(name: "  ", taskTitle: "Task"))
        XCTAssertNotNil(store.errorMessage)

        store.errorMessage = nil
        XCTAssertNil(store.addTemplate(name: "Name", taskTitle: "  "))
        XCTAssertNotNil(store.errorMessage)
        XCTAssertTrue(store.activeTemplates.isEmpty)
    }

    func testDuplicateNamesAreRejectedCaseInsensitively() throws {
        _ = try XCTUnwrap(store.addTemplate(name: "Report", taskTitle: "A"))

        XCTAssertNil(store.addTemplate(name: " report ", taskTitle: "B"))
        XCTAssertTrue(store.isTemplateNameTaken("REPORT"))
        XCTAssertEqual(store.activeTemplates.count, 1)
    }

    func testUpdatingRewritesEveryField() throws {
        let template = try XCTUnwrap(store.addTemplate(name: "Old", taskTitle: "Old task"))
        let project = model.addProjectNamed("Work")

        let ok = store.updateTemplate(
            template,
            name: "New",
            taskTitle: "New task",
            taskNotes: "notes",
            checklist: ["one", "two"],
            tags: ["a"],
            priority: 2,
            projectID: project.id,
            dueOffsetDays: 3
        )

        XCTAssertTrue(ok)
        XCTAssertEqual(template.name, "New")
        XCTAssertEqual(template.taskTitle, "New task")
        XCTAssertEqual(template.taskNotes, "notes")
        XCTAssertEqual(template.checklist, ["one", "two"])
        XCTAssertEqual(template.tags, ["a"])
        XCTAssertEqual(template.priority, 2)
        XCTAssertEqual(template.projectID, project.id)
        XCTAssertEqual(template.dueOffsetDays, 3)
    }

    func testUpdatingKeepsItsOwnName() throws {
        let template = try XCTUnwrap(store.addTemplate(name: "Same", taskTitle: "A"))

        XCTAssertTrue(store.updateTemplate(
            template,
            name: "Same",
            taskTitle: "A",
            taskNotes: "",
            checklist: [],
            tags: [],
            priority: 0,
            projectID: nil,
            dueOffsetDays: nil
        ))
    }

    func testUpdatingToAnotherTemplatesNameIsRejected() throws {
        _ = try XCTUnwrap(store.addTemplate(name: "First", taskTitle: "A"))
        let second = try XCTUnwrap(store.addTemplate(name: "Second", taskTitle: "B"))

        XCTAssertFalse(store.updateTemplate(
            second,
            name: "First",
            taskTitle: "B",
            taskNotes: "",
            checklist: [],
            tags: [],
            priority: 0,
            projectID: nil,
            dueOffsetDays: nil
        ))
        XCTAssertEqual(second.name, "Second", "the rejected edit must not be written")
    }

    // MARK: - Apply

    func testApplyingACreatesATaskWithEveryFieldCopied() throws {
        let project = model.addProjectNamed("Work")
        let template = try XCTUnwrap(store.addTemplate(
            name: "Report",
            taskTitle: "Write the report",
            taskNotes: "Use the Q3 template.",
            checklist: ["Draft", "Review"],
            tags: ["work"],
            priority: 3,
            projectID: project.id
        ))

        let task = try XCTUnwrap(model.applyTemplate(template))

        XCTAssertEqual(task.title, "Write the report")
        XCTAssertEqual(task.notes, "Use the Q3 template.")
        XCTAssertEqual(task.priority, 3)
        XCTAssertEqual(task.projectID, project.id)
        XCTAssertEqual(task.tags, ["work"])
        XCTAssertNil(task.dueDate)
        XCTAssertEqual(model.selectedTaskID, task.id, "the new task is selected")
    }

    func testApplyingCopiesTheChecklistWithFreshIdentifiers() throws {
        let template = try XCTUnwrap(store.addTemplate(
            name: "Onboarding",
            taskTitle: "Onboard",
            checklist: ["Laptop", "Accounts"]
        ))

        let task = try XCTUnwrap(model.applyTemplate(template))
        let items = model.checklistItems.filter { $0.taskID == task.id }

        XCTAssertEqual(items.map(\.title), ["Laptop", "Accounts"])
        XCTAssertEqual(Set(items.map(\.id)).count, 2)
        XCTAssertTrue(items.allSatisfy { !$0.isCompleted })
    }

    /// Undoing a template application must remove the task *and* the checklist rows it
    /// produced. They are separate entities, so nothing cascades on its own.
    func testUndoAfterApplyingATemplateRemovesTheTaskAndItsChecklist() throws {
        let template = try XCTUnwrap(
            store.addTemplate(name: "T", taskTitle: "Task", checklist: ["One", "Two"])
        )

        let task = try XCTUnwrap(model.applyTemplate(template))
        let checklistIDs = Set(
            model.checklistItems.filter { $0.taskID == task.id }.map(\.id)
        )
        XCTAssertEqual(checklistIDs.count, 2)

        model.undo()

        XCTAssertNil(model.tasks.first { $0.id == task.id })
        XCTAssertTrue(
            model.checklistItems.filter { checklistIDs.contains($0.id) }.isEmpty,
            "undo must remove the checklist rows the template created, not orphan them"
        )
    }

    func testUndoingATemplateApplicationDoesNotPushASpuriousDeleteEntry() throws {
        let template = try XCTUnwrap(
            store.addTemplate(name: "T", taskTitle: "Task", checklist: ["One"])
        )
        let task = try XCTUnwrap(model.applyTemplate(template))

        model.undo()

        XCTAssertNil(model.tasks.first { $0.id == task.id })
        XCTAssertEqual(model.nextRedoName, "Add task from template")
        // A second ⌘Z lands on the (now no-op) "Add task" entry and must not resurrect
        // the task or its checklist.
        model.undo()
        XCTAssertNil(model.tasks.first { $0.id == task.id })
        XCTAssertTrue(model.checklistItems.filter { $0.taskID == task.id }.isEmpty)
    }

    func testRedoAfterUndoingATemplateApplicationRestoresTaskAndChecklist() throws {
        let template = try XCTUnwrap(
            store.addTemplate(name: "T", taskTitle: "Task", checklist: ["One", "Two"])
        )

        let task = try XCTUnwrap(model.applyTemplate(template))
        model.undo()
        XCTAssertNil(model.tasks.first { $0.id == task.id })

        model.redo()

        let restored = try XCTUnwrap(model.tasks.first { $0.id == task.id })
        XCTAssertEqual(restored.title, "Task")
        XCTAssertEqual(
            model.checklistItems.filter { $0.taskID == task.id }.map(\.title),
            ["One", "Two"]
        )
    }

    func testApplyingATemplateWithoutAChecklistStaysASingleUndoStep() throws {
        let template = try XCTUnwrap(store.addTemplate(name: "T", taskTitle: "Task"))

        let task = try XCTUnwrap(model.applyTemplate(template))
        model.undo()

        XCTAssertNil(model.tasks.first { $0.id == task.id })
        XCTAssertFalse(model.canUndo, "a checklist-less template needs no composite entry")
    }

    func testApplyingSetsAnAllDayDueDateFromTheOffset() throws {
        let template = try XCTUnwrap(store.addTemplate(
            name: "Follow up",
            taskTitle: "Follow up",
            dueOffsetDays: 3
        ))

        let task = try XCTUnwrap(model.applyTemplate(template))
        let expected = Calendar.current.date(
            byAdding: .day,
            value: 3,
            to: Calendar.current.startOfDay(for: .now)
        )

        XCTAssertTrue(task.isAllDay)
        XCTAssertTrue(Calendar.current.isDate(task.dueDate!, inSameDayAs: expected!))
    }

    func testApplyingToAnotherListOverridesTheTemplatesList() throws {
        let home = model.addProjectNamed("Home")
        let work = model.addProjectNamed("Work")
        let template = try XCTUnwrap(store.addTemplate(
            name: "Chores",
            taskTitle: "Clean",
            projectID: home.id
        ))

        let task = try XCTUnwrap(model.applyTemplate(template, toProjectID: work.id))

        XCTAssertEqual(task.projectID, work.id)
    }

    func testApplyingDoesNotMutateTheTemplate() throws {
        let template = try XCTUnwrap(store.addTemplate(
            name: "Stable",
            taskTitle: "Original",
            taskNotes: "keep",
            checklist: ["a"]
        ))

        let task = try XCTUnwrap(model.applyTemplate(template))
        model.updateTask(task, name: "Edit") { edited in
            edited.title = "Changed"
            edited.notes = "changed"
        }

        XCTAssertEqual(template.taskTitle, "Original")
        XCTAssertEqual(template.taskNotes, "keep")
        XCTAssertEqual(template.checklist, ["a"])
    }

    func testApplyingProducesANewIdentifier() throws {
        let template = try XCTUnwrap(store.addTemplate(name: "Id", taskTitle: "Task"))
        let first = try XCTUnwrap(model.applyTemplate(template))
        let second = try XCTUnwrap(model.applyTemplate(template))

        XCTAssertNotEqual(first.id, second.id)
        XCTAssertNotEqual(first.id, template.id)
    }

    // MARK: - Duplicate / delete

    func testDuplicatingAppendsANumberedSuffix() throws {
        let template = try XCTUnwrap(store.addTemplate(name: "Report", taskTitle: "A", checklist: ["x"]))

        let copy = try XCTUnwrap(store.duplicateTemplate(template))

        XCTAssertEqual(copy.name, "Report 2")
        XCTAssertEqual(copy.taskTitle, "A")
        XCTAssertEqual(copy.checklist, ["x"])
        XCTAssertEqual(store.activeTemplates.count, 2)
    }

    func testDeletingATemplateMovesItToTheTrashAndRestoringBringsItBack() throws {
        let template = try XCTUnwrap(store.addTemplate(name: "Temp", taskTitle: "A"))

        store.deleteTemplate(template)
        XCTAssertEqual(store.activeTemplates.count, 0)
        XCTAssertEqual(store.trashedTemplates.count, 1)

        store.restoreTemplate(template)
        XCTAssertEqual(store.activeTemplates.count, 1)
        XCTAssertTrue(store.trashedTemplates.isEmpty)
    }

    func testPermanentlyDeletingAndEmptyingTheTrash() throws {
        let keep = try XCTUnwrap(store.addTemplate(name: "Keep", taskTitle: "A"))
        let gone = try XCTUnwrap(store.addTemplate(name: "Gone", taskTitle: "B"))
        store.deleteTemplate(gone)

        store.emptyTemplateTrash()

        XCTAssertEqual(store.activeTemplates.map(\.id), [keep.id])
        XCTAssertTrue(store.trashedTemplates.isEmpty)
        XCTAssertNil(store.template(withID: gone.id))
    }

    // MARK: - Save task as template

    func testSavingATaskCopiesNotesTagsChecklistPriorityAndList() throws {
        let project = model.addProjectNamed("Work")
        model.addTask(
            title: "Prepare the review",
            notes: "Bring the numbers.",
            priority: 2,
            projectID: project.id,
            tags: ["review"]
        )
        let task = try XCTUnwrap(model.tasks.first)
        model.addChecklistItem(to: task, title: "Draft")
        model.addChecklistItem(to: task, title: "Send")

        let template = try XCTUnwrap(model.saveAsTemplate(from: task, name: "Review"))

        XCTAssertEqual(template.taskTitle, "Prepare the review")
        XCTAssertEqual(template.taskNotes, "Bring the numbers.")
        XCTAssertEqual(template.tags, ["review"])
        XCTAssertEqual(template.priority, 2)
        XCTAssertEqual(template.projectID, project.id)
        XCTAssertEqual(template.checklist, ["Draft", "Send"])
    }

    func testSavingHonoursTheSelectedOptions() throws {
        model.addTask(title: "Bare", notes: "hidden", priority: 3, tags: ["x"])
        let task = try XCTUnwrap(model.tasks.first)

        let template = try XCTUnwrap(model.saveAsTemplate(from: task, name: "Bare", include: []))

        XCTAssertEqual(template.taskTitle, "Bare")
        XCTAssertEqual(template.taskNotes, "")
        XCTAssertEqual(template.priority, 0)
        XCTAssertTrue(template.tags.isEmpty)
    }

    func testAnEmptyTaskCannotBeSavedAsATemplate() {
        model.addTask(title: "   ")

        XCTAssertTrue(model.tasks.isEmpty, "AppModel already rejects blank titles")
        let phantom = TaskItem(title: "   ")
        XCTAssertNil(model.saveAsTemplate(from: phantom, name: "Nope"))
        XCTAssertTrue(store.activeTemplates.isEmpty)
    }

    func testSavingRejectsADuplicateName() throws {
        model.addTask(title: "Same")
        let task = try XCTUnwrap(model.tasks.first)
        _ = try XCTUnwrap(store.addTemplate(name: "Taken", taskTitle: "Other"))

        XCTAssertNil(model.saveAsTemplate(from: task, name: "Taken"))
        XCTAssertEqual(store.activeTemplates.count, 1)
    }

    // MARK: - Cross-store isolation

    func testTemplatesBelongToOneContainerOnly() throws {
        let other = AppModel(inMemory: true)
        _ = try XCTUnwrap(store.addTemplate(name: "Mine", taskTitle: "A"))

        XCTAssertTrue(other.contentStore.activeTemplates.isEmpty)
        XCTAssertEqual(store.activeTemplates.count, 1)
    }
}

@MainActor
private extension AppModel {
    @discardableResult
    func addProjectNamed(_ name: String) -> ProjectItem {
        addProject(name: name)
        return projects.first { $0.name == name }!
    }
}
