import SwiftData
import XCTest
@testable import Veyra

/// M1.3-A A2: every new entity has a stable UUID id, timestamps, and can be
/// created, read back and soft-deleted through the shared container.
@MainActor
final class EntityCrudM13Tests: XCTestCase {
    private var model: AppModel!

    override func setUp() async throws {
        model = AppModel(inMemory: true)
    }

    private func fetch<T: PersistentModel>(_ type: T.Type) throws -> [T] {
        let context = ModelContext(model.container)
        return try context.fetch(FetchDescriptor<T>())
    }

    func testSchemaRegistersEveryEntity() {
        XCTAssertEqual(VeyraSchema.entities.count, 20)
        XCTAssertEqual(VeyraSchema.version, 3)
    }

    func testProjectGroupRoundTrip() throws {
        let group = model.addProjectGroup(name: "  Work  ")!

        XCTAssertEqual(group.name, "Work")
        XCTAssertEqual(model.groups.map(\.name), ["Work"])

        let stored = try fetch(ProjectGroup.self)
        XCTAssertEqual(stored.count, 1)
        XCTAssertEqual(stored[0].id, group.id)
        XCTAssertFalse(stored[0].isTrashed)
        XCTAssertNil(stored[0].deletedAt)
    }

    func testBlankProjectGroupNameIsRejected() {
        XCTAssertNil(model.addProjectGroup(name: "   "))
    }

    func testSectionRoundTripAndListOwnership() throws {
        model.addProject(name: "Board")
        let projectID = model.projects[0].id
        let section = model.addSection(name: "Doing", to: projectID, kind: .kanbanColumn)!

        XCTAssertEqual(section.kind, .kanbanColumn)
        XCTAssertEqual(section.projectID, projectID)
        XCTAssertEqual(model.sections(for: projectID).map(\.name), ["Doing"])

        let stored = try fetch(SectionItem.self)
        XCTAssertEqual(stored.count, 1)
        XCTAssertEqual(stored[0].id, section.id)
    }

    func testDeletingAProjectDeletesItsSections() {
        model.addProject(name: "Board")
        let projectID = model.projects[0].id
        model.addSection(name: "Doing", to: projectID)

        model.deleteProject(model.projects[0])

        XCTAssertTrue(model.sections(for: projectID).isEmpty)
        XCTAssertEqual(model.groups.count, 0)
    }

    func testDeletingASectionClearsItFromTasks() {
        model.addProject(name: "Board")
        let projectID = model.projects[0].id
        let section = model.addSection(name: "Doing", to: projectID)!
        model.addTask(title: "Card")
        model.setSection(section.id, for: model.tasks[0])

        model.deleteSection(section)

        XCTAssertNil(model.tasks[0].sectionID)
    }

    func testRepeatExceptionRoundTrip() throws {
        let context = ModelContext(model.container)
        let exception = RepeatException(
            seriesID: UUID(),
            taskID: UUID(),
            originalDate: AcceptanceDates.date(2026, 3, 1, hour: 9),
            kind: .split,
            newDate: AcceptanceDates.date(2026, 3, 8, hour: 9)
        )
        context.insert(exception)
        try context.save()

        let stored = try fetch(RepeatException.self)
        XCTAssertEqual(stored.count, 1)
        XCTAssertEqual(stored[0].kind, .split)
        XCTAssertNotNil(stored[0].newDate)
        XCTAssertEqual(stored[0].id, exception.id)
    }

    func testAllRepeatExceptionKindsRoundTrip() throws {
        let context = ModelContext(model.container)
        for kind in RepeatExceptionKind.allCases {
            context.insert(
                RepeatException(
                    seriesID: UUID(), taskID: UUID(),
                    originalDate: .now, kind: kind
                )
            )
        }
        try context.save()

        XCTAssertEqual(Set(try fetch(RepeatException.self).map(\.kind)), Set(RepeatExceptionKind.allCases))
    }

    func testNoteItemRoundTrip() throws {
        let context = ModelContext(model.container)
        context.insert(
            NoteItem(title: "Ideas", body: "Ship the thing", tags: ["product"], isPinned: true)
        )
        try context.save()

        let stored = try fetch(NoteItem.self)
        XCTAssertEqual(stored.count, 1)
        XCTAssertEqual(stored[0].title, "Ideas")
        XCTAssertEqual(stored[0].body, "Ship the thing")
        XCTAssertTrue(stored[0].isPinned)
    }

    func testTemplateItemChecklistRoundTrip() throws {
        // One context for the whole test: a fresh `ModelContext` per fetch would not
        // see mutations made against another context until it is saved.
        let context = ModelContext(model.container)
        let template = TemplateItem(
            name: "Weekly review",
            taskTitle: "Review the week",
            checklist: ["Inbox zero", "Review goals", "Plan next week"],
            tags: ["routine"],
            priority: 2
        )
        context.insert(template)
        try context.save()

        var stored = try context.fetch(FetchDescriptor<TemplateItem>())
        XCTAssertEqual(stored.count, 1)
        XCTAssertEqual(stored[0].checklist, ["Inbox zero", "Review goals", "Plan next week"])
        XCTAssertEqual(stored[0].priority, 2)

        stored[0].checklist = []
        try context.save()

        stored = try context.fetch(FetchDescriptor<TemplateItem>())
        XCTAssertNil(stored[0].checklistJSON)
        XCTAssertEqual(stored[0].checklist, [])
    }

    func testAttachmentItemRoundTrip() throws {
        let taskID = UUID()
        let context = ModelContext(model.container)
        context.insert(
            AttachmentItem(
                taskID: taskID,
                filename: "receipt.pdf",
                localPath: "Attachments/receipt.pdf",
                fileSize: 12_345,
                fileType: "com.adobe.pdf"
            )
        )
        try context.save()

        let stored = try fetch(AttachmentItem.self)
        XCTAssertEqual(stored.count, 1)
        XCTAssertEqual(stored[0].filename, "receipt.pdf")
        XCTAssertEqual(stored[0].fileSize, 12_345)
        XCTAssertEqual(stored[0].taskID, taskID)
    }

    func testHabitAndCheckinRoundTrip() throws {
        let context = ModelContext(model.container)
        let habit = HabitItem(
            name: "Read 20 minutes",
            emoji: "📚",
            frequency: .weekly,
            daysOfWeek: [2, 4, 6],
            targetCount: 3
        )
        context.insert(habit)
        context.insert(
            HabitCheckinItem(habitID: habit.id, date: AcceptanceDates.date(2026, 5, 1, hour: 0), value: 1)
        )
        try context.save()

        let storedHabit = try fetch(HabitItem.self)
        XCTAssertEqual(storedHabit.count, 1)
        XCTAssertEqual(storedHabit[0].frequency, .weekly)
        XCTAssertEqual(storedHabit[0].daysOfWeek, [2, 4, 6])

        let storedCheckin = try fetch(HabitCheckinItem.self)
        XCTAssertEqual(storedCheckin.count, 1)
        XCTAssertEqual(storedCheckin[0].habitID, habit.id)
    }

    func testFocusSessionRoundTrip() throws {
        let context = ModelContext(model.container)
        context.insert(
            FocusSessionItem(
                startedAt: .now,
                endedAt: .now.addingTimeInterval(1_500),
                duration: 1_500,
                pausedDuration: 120,
                type: .focus
            )
        )
        try context.save()

        let stored = try fetch(FocusSessionItem.self)
        XCTAssertEqual(stored.count, 1)
        XCTAssertEqual(stored[0].type, .focus)
        XCTAssertEqual(stored[0].duration, 1_500)
        XCTAssertFalse(stored[0].isRunning)
    }

    func testCountdownRoundTrip() throws {
        let context = ModelContext(model.container)
        context.insert(
            CountdownItem(
                name: "Launch",
                targetDate: AcceptanceDates.date(2026, 12, 1, hour: 9),
                repeatYearly: true,
                reminderOffsets: [0, 1440]
            )
        )
        try context.save()

        let stored = try fetch(CountdownItem.self)
        XCTAssertEqual(stored.count, 1)
        XCTAssertTrue(stored[0].repeatYearly)
        XCTAssertEqual(stored[0].reminderOffsets, [0, 1440])
    }

    func testStickyItemRoundTrip() throws {
        let context = ModelContext(model.container)
        context.insert(StickyItem(title: "Standup", body: "09:30", colorHex: "#FFD60A", positionX: 40, positionY: 60))
        try context.save()

        let stored = try fetch(StickyItem.self)
        XCTAssertEqual(stored.count, 1)
        XCTAssertEqual(stored[0].positionX, 40)
        XCTAssertEqual(stored[0].positionY, 60)
        XCTAssertEqual(stored[0].width, 240)
    }

    func testMatrixProfileAndQuadrantsRoundTrip() throws {
        let context = ModelContext(model.container)
        let profile = MatrixProfile(name: "Default", isDefault: true)
        context.insert(profile)
        for index in 0..<4 {
            context.insert(MatrixQuadrant(profileID: profile.id, index: index, name: "Q\(index)"))
        }
        try context.save()

        XCTAssertEqual(try fetch(MatrixProfile.self).count, 1)
        let quadrants = try fetch(MatrixQuadrant.self)
        XCTAssertEqual(quadrants.count, 4)
        XCTAssertEqual(Set(quadrants.map(\.index)), [0, 1, 2, 3])
    }

    func testActivityItemRoundTrip() throws {
        let context = ModelContext(model.container)
        context.insert(
            ActivityItem(
                taskID: UUID(),
                kind: .updated,
                field: "dueDate",
                oldValue: "2026-01-01",
                newValue: "2026-01-05"
            )
        )
        try context.save()

        let stored = try fetch(ActivityItem.self)
        XCTAssertEqual(stored.count, 1)
        XCTAssertEqual(stored[0].kind, .updated)
        XCTAssertEqual(stored[0].field, "dueDate")
    }

    func testSoftDeleteFlagsAreIndependent() throws {
        let context = ModelContext(model.container)
        let group = ProjectGroup(name: "G")
        let note = NoteItem(title: "N")
        group.deletedAt = .now
        context.insert(group)
        context.insert(note)
        try context.save()

        XCTAssertTrue(try fetch(ProjectGroup.self)[0].isTrashed)
        XCTAssertFalse(try fetch(NoteItem.self)[0].isTrashed)
    }
}
