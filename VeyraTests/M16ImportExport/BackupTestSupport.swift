import Foundation
import SwiftData
import XCTest
@testable import Veyra

/// Shared fixtures for the M1.6-A import/export tests.
@MainActor
enum BackupTestSupport {
    static let fixedDate = Date(timeIntervalSince1970: 1_761_000_000)

    struct ForcedError: Error {}

    static func insertTask(
        _ task: TaskItem,
        into model: AppModel
    ) throws {
        let context = ModelContext(model.container)
        context.insert(task)
        try context.save()
        model.refresh()
    }

    static func fetch<T: PersistentModel>(
        _ type: T.Type,
        from model: AppModel
    ) throws -> [T] {
        let context = ModelContext(model.container)
        return try context.fetch(FetchDescriptor<T>())
    }

    /// A library that touches every entity a backup must cover.
    static func makeRichModel() throws -> AppModel {
        let model = AppModel(inMemory: true, autoPurgeTrash: false)

        let group = try XCTUnwrap(model.addProjectGroup(name: "Work"))
        model.addProject(name: "Work")
        model.addProject(name: "Personal")
        let work = try XCTUnwrap(model.projects.first { $0.name == "Work" })
        let personal = try XCTUnwrap(model.projects.first { $0.name == "Personal" })
        model.moveProject(work, toGroup: group)
        let doing = try XCTUnwrap(model.addSection(name: "Doing", to: work.id))
        model.addSection(name: "Done", to: work.id, kind: .kanbanColumn)
        for tagName in ["urgent", "work", "done", "notes", "review"] {
            model.addTag(name: tagName)
        }

        model.addTask(
            title: "Parent task",
            notes: "line one\nline two",
            dueDate: fixedDate,
            priority: 3,
            projectID: work.id,
            tags: ["urgent", "work"],
            recurrence: RecurrenceRule(frequency: .weekly, interval: 2, weekdays: [2, 4]),
            reminderMinutesBefore: 30
        )
        let parent = try XCTUnwrap(model.tasks.first { $0.title == "Parent task" })
        model.setSection(doing.id, for: parent)
        model.addChecklistItem(to: parent, title: "Step 1")
        model.addChecklistItem(to: parent, title: "Step 2")

        model.addTask(title: "Child task", projectID: work.id, tags: ["work"])
        let child = try XCTUnwrap(model.tasks.first { $0.title == "Child task" })
        child.parentID = parent.id
        model.save()
        model.refresh()
        model.addTask(title: "Completed task", projectID: personal.id, tags: ["done"])
        let completed = try XCTUnwrap(model.tasks.first { $0.title == "Completed task" })
        completed.completedAt = fixedDate.addingTimeInterval(3600)
        model.save()
        model.refresh()

        model.addTask(title: "Trashed task", projectID: personal.id)
        let trashed = try XCTUnwrap(model.tasks.first { $0.title == "Trashed task" })
        trashed.deletedAt = fixedDate
        model.save()
        model.refresh()

        let note = try XCTUnwrap(
            model.contentStore.addNote(
                title: "Meeting notes",
                body: "# Heading\nBody",
                projectID: work.id,
                tags: ["work", "notes"]
            )
        )
        note.isPinned = true
        try model.contentStore.context.save()

        _ = model.contentStore.addTemplate(
            name: "Weekly review",
            taskTitle: "Review the week",
            taskNotes: "Look at the calendar",
            checklist: ["Collect wins", "Plan next week"],
            tags: ["work", "review"],
            priority: 2,
            projectID: work.id,
            dueOffsetDays: 3
        )

        let habit = model.moduleStore.addHabit(
            name: "Read",
            emoji: "📚",
            frequency: .weekly,
            daysOfWeek: [2, 4],
            reminderMinutes: 540
        )
        model.moduleStore.checkIn(habit, on: fixedDate, value: 2, note: "two chapters")

        _ = model.moduleStore.recordSession(
            type: .focus,
            taskID: parent.id,
            startedAt: fixedDate,
            endedAt: fixedDate.addingTimeInterval(1500),
            duration: 1500,
            pausedDuration: 60,
            note: "deep work"
        )

        _ = model.moduleStore.addCountdown(
            name: "Launch",
            targetDate: fixedDate.addingTimeInterval(86_400 * 30),
            repeatYearly: true,
            reminderOffsets: [1440, 60]
        )

        _ = try model.addLinkAttachment(
            to: parent,
            url: try XCTUnwrap(URL(string: "https://example.com/spec")),
            title: "Spec"
        )

        _ = model.addFilter(
            name: "High priority",
            rule: .condition(.init(field: .priority, matcher: .equals(.number(3)))),
            colorHex: "#FF375F"
        )

        _ = model.addRepeatException(
            seriesID: try XCTUnwrap(parent.seriesID),
            taskID: parent.id,
            originalDate: fixedDate,
            kind: .exdate
        )

        _ = model.addMatrixProfile(name: "Planning")

        let context = ModelContext(model.container)
        context.insert(
            StickyItem(
                title: "Sticky",
                body: "Don't forget",
                colorHex: "#FFD60A",
                positionX: 10,
                positionY: 20,
                width: 240,
                height: 200,
                isCollapsed: false,
                sortOrder: 0,
                createdAt: fixedDate,
                modifiedAt: fixedDate
            )
        )
        context.insert(
            ActivityItem(
                taskID: parent.id,
                kind: .created,
                field: "",
                newValue: "Parent task",
                createdAt: fixedDate
            )
        )
        try context.save()
        model.refresh()

        return model
    }
}
