import XCTest
@testable import Veyra

/// M1.4 acceptance — Templates (Workstream I).
///
/// Product contract under test:
///   * a template is a reusable blueprint: applying it creates a *new* task with the
///     title, notes, checklist, tags, priority and list copied;
///   * identity, completion and attachments are never copied;
///   * names are unique, an empty task can't become a template, trash is restorable.
@MainActor
final class TemplatesAcceptanceTests: XCTestCase {
    private var model: AppModel!
    private var store: ContentStore!

    override func setUp() async throws {
        model = AppModel(inMemory: true)
        store = model.contentStore
    }

    private func makeList(_ name: String) throws -> ProjectItem {
        model.addProject(name: name)
        return try XCTUnwrap(model.projects.first { $0.name == name })
    }

    // MARK: - CRUD

    func testTemplateCRUDRoundTrip() throws {
        let created = try XCTUnwrap(
            store.addTemplate(
                name: "Weekly review",
                taskTitle: "Write the weekly review",
                taskNotes: "Cover wins, risks, next steps.",
                checklist: ["Gather data", "Draft", "Publish"],
                tags: ["ops"],
                priority: 2,
                dueOffsetDays: 3
            )
        )

        XCTAssertEqual(store.activeTemplates.map(\.id), [created.id])
        XCTAssertEqual(created.checklist, ["Gather data", "Draft", "Publish"])
        XCTAssertEqual(created.priority, 2)
        XCTAssertEqual(created.dueOffsetDays, 3)

        XCTAssertTrue(
            store.updateTemplate(
                created,
                name: "Weekly review",
                taskTitle: "Write the weekly review",
                taskNotes: "Updated notes",
                checklist: ["Draft"],
                tags: ["ops", "weekly"],
                priority: 1,
                projectID: nil,
                dueOffsetDays: nil
            )
        )
        XCTAssertEqual(created.taskNotes, "Updated notes")
        XCTAssertEqual(created.checklist, ["Draft"])
        XCTAssertEqual(created.priority, 1)
        XCTAssertNil(created.dueOffsetDays)
    }

    func testTemplateNameIsUniqueCaseInsensitively() throws {
        _ = try XCTUnwrap(store.addTemplate(name: "Report", taskTitle: "Write report"))

        XCTAssertNil(store.addTemplate(name: "  report  ", taskTitle: "Another"))
        XCTAssertNotNil(store.errorMessage)
        XCTAssertEqual(store.activeTemplates.count, 1)
    }

    func testTemplateRequiresANameAndATaskTitle() {
        XCTAssertNil(store.addTemplate(name: "   ", taskTitle: "Task"))
        XCTAssertNil(store.addTemplate(name: "Name", taskTitle: "  "))
        XCTAssertTrue(store.activeTemplates.isEmpty)
    }

    func testBlankChecklistEntriesAreDropped() throws {
        let template = try XCTUnwrap(
            store.addTemplate(name: "T", taskTitle: "Task", checklist: ["Keep", "   ", "Also keep"])
        )

        XCTAssertEqual(template.checklist, ["Keep", "Also keep"])
    }

    // MARK: - Apply

    func testApplyingATemplateCreatesATaskWithEveryField() throws {
        let list = try makeList("Work")
        let template = try XCTUnwrap(
            store.addTemplate(
                name: "Launch",
                taskTitle: "Launch the feature",
                taskNotes: "Checklist and notes",
                checklist: ["Design", "Build", "Ship"],
                tags: ["launch"],
                priority: 3,
                projectID: list.id,
                dueOffsetDays: 2
            )
        )

        let task = try XCTUnwrap(model.applyTemplate(template))

        XCTAssertEqual(task.title, "Launch the feature")
        XCTAssertEqual(task.notes, "Checklist and notes")
        XCTAssertEqual(task.priority, 3)
        XCTAssertEqual(task.projectID, list.id)
        XCTAssertEqual(task.tags, ["launch"])
        XCTAssertEqual(
            model.checklistItems.filter { $0.taskID == task.id }.map(\.title),
            ["Design", "Build", "Ship"]
        )
    }

    func testApplyingATemplateSetsAnAllDayDueDateFromTheOffset() throws {
        let template = try XCTUnwrap(
            store.addTemplate(name: "Tomorrow", taskTitle: "Pay rent", dueOffsetDays: 1)
        )

        let task = try XCTUnwrap(model.applyTemplate(template))

        let due = try XCTUnwrap(task.dueDate)
        XCTAssertTrue(task.isAllDay)
        XCTAssertTrue(Calendar.current.isDate(due, inSameDayAs: Date.now.addingTimeInterval(86_400)))
    }

    func testApplyingATemplateWithoutAnOffsetLeavesTheTaskUndated() throws {
        let template = try XCTUnwrap(store.addTemplate(name: "Someday", taskTitle: "Read"))

        let task = try XCTUnwrap(model.applyTemplate(template))

        XCTAssertNil(task.dueDate)
        XCTAssertFalse(task.isAllDay)
    }

    func testApplyingATemplateNeverCopiesCompletionOrIdentity() throws {
        let template = try XCTUnwrap(store.addTemplate(name: "T", taskTitle: "Task"))
        let first = try XCTUnwrap(model.applyTemplate(template))
        model.toggleCompletion(first)
        let second = try XCTUnwrap(model.applyTemplate(template))

        XCTAssertFalse(second.isCompleted)
        XCTAssertNotEqual(second.id, first.id)
        XCTAssertNil(second.seriesID)
        XCTAssertNotEqual(second.id, template.id)
    }

    func testProjectOverrideWinsOverTheTemplateProject() throws {
        let templateList = try makeList("Template list")
        let overrideList = try makeList("Override list")
        let template = try XCTUnwrap(
            store.addTemplate(name: "T", taskTitle: "Task", projectID: templateList.id)
        )

        let task = try XCTUnwrap(model.applyTemplate(template, toProjectID: overrideList.id))

        XCTAssertEqual(task.projectID, overrideList.id)
    }

    func testApplyingATemplateSelectsTheNewTask() throws {
        let template = try XCTUnwrap(store.addTemplate(name: "T", taskTitle: "Selected"))
        model.selectedTaskID = nil

        let task = try XCTUnwrap(model.applyTemplate(template))

        XCTAssertEqual(model.selectedTaskID, task.id)
    }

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

    // MARK: - Save task as template

    func testSaveTaskAsTemplateCopiesTheSelectedFields() throws {
        let list = try makeList("Work")
        model.addTask(
            title: "Release checklist",
            notes: "Follow the runbook.",
            priority: 2,
            projectID: list.id,
            tags: ["release"]
        )
        let task = try XCTUnwrap(model.tasks.first { $0.title == "Release checklist" })
        model.addChecklistItem(to: task, title: "Tag")
        model.addChecklistItem(to: task, title: "Deploy")

        let template = try XCTUnwrap(model.saveAsTemplate(from: task, name: "Release"))

        XCTAssertEqual(template.taskTitle, "Release checklist")
        XCTAssertEqual(template.taskNotes, "Follow the runbook.")
        XCTAssertEqual(template.tags, ["release"])
        XCTAssertEqual(template.priority, 2)
        XCTAssertEqual(template.projectID, list.id)
        XCTAssertEqual(template.checklist, ["Tag", "Deploy"])
    }

    func testSaveTaskAsTemplateHonoursExcludeOptions() throws {
        let list = try makeList("Work")
        model.addTask(
            title: "Only title",
            notes: "secret",
            priority: 3,
            projectID: list.id,
            tags: ["secret"]
        )
        let task = try XCTUnwrap(model.tasks.first { $0.title == "Only title" })
        model.addChecklistItem(to: task, title: "secret step")

        let template = try XCTUnwrap(
            model.saveAsTemplate(from: task, name: "Title only", include: [])
        )

        XCTAssertEqual(template.taskTitle, "Only title")
        XCTAssertEqual(template.taskNotes, "")
        XCTAssertTrue(template.tags.isEmpty)
        XCTAssertEqual(template.priority, 0)
        XCTAssertNil(template.projectID)
        XCTAssertTrue(template.checklist.isEmpty)
    }

    func testAnEmptyTaskCannotBeSavedAsATemplate() throws {
        model.addTask(title: "Temp")
        let task = try XCTUnwrap(model.tasks.first)
        // `addTask` rejects a blank title up front, so clear it directly to reach the
        // "save as template" guard.
        task.title = "   "

        XCTAssertNil(model.saveAsTemplate(from: task, name: "Empty"))
        XCTAssertNotNil(model.contentStore.errorMessage)
    }

    func testDuplicateTemplateGetsAUniqueNameAndCopiesContent() throws {
        let template = try XCTUnwrap(
            store.addTemplate(name: "Report", taskTitle: "Write report", checklist: ["Draft"])
        )

        let copy = try XCTUnwrap(store.duplicateTemplate(template))

        XCTAssertEqual(copy.name, "Report 2")
        XCTAssertEqual(copy.taskTitle, "Write report")
        XCTAssertEqual(copy.checklist, ["Draft"])
        XCTAssertNotEqual(copy.id, template.id)
    }

    // MARK: - Trash

    func testDeletedTemplatesCanBeRestoredAndPermanentlyDeleted() throws {
        let template = try XCTUnwrap(store.addTemplate(name: "Report", taskTitle: "Write report"))

        store.deleteTemplate(template)
        XCTAssertTrue(template.isTrashed)
        XCTAssertTrue(store.activeTemplates.isEmpty)
        XCTAssertEqual(store.trashedTemplates.map(\.id), [template.id])

        store.restoreTemplate(template)
        XCTAssertFalse(template.isTrashed)
        XCTAssertEqual(store.activeTemplates.map(\.id), [template.id])

        store.deleteTemplate(template)
        store.permanentlyDeleteTemplate(template)
        XCTAssertNil(store.template(withID: template.id))
    }

    func testTemplateTrashCanBeEmptied() throws {
        let first = try XCTUnwrap(store.addTemplate(name: "A", taskTitle: "Task A"))
        let second = try XCTUnwrap(store.addTemplate(name: "B", taskTitle: "Task B"))
        store.deleteTemplate(first)
        store.deleteTemplate(second)

        store.emptyTemplateTrash()

        XCTAssertTrue(store.templates.isEmpty)
    }
}
