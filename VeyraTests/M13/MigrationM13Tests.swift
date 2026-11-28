import SwiftData
import XCTest
@testable import Veyra

/// M1.3-A A7: additive schema changes must never destroy M1.2 data.
///
/// Every v2 column is either optional or defaulted, which is what makes SwiftData's
/// lightweight migration possible. These tests pin that contract.
@MainActor
final class MigrationM13Tests: XCTestCase {
    private var storeURL: URL!

    override func setUp() async throws {
        storeURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("veyra-m13-\(UUID().uuidString).sqlite")
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: storeURL)
    }

    /// `XCTAssertEqual(try context.fetch(FetchDescriptor<T>())...)` does not
    /// parse inside an autoclosure, so counts go through this helper.
    private func count<T: PersistentModel>(_ type: T.Type, in context: ModelContext) throws -> Int {
        try context.fetch(FetchDescriptor<T>()).count
    }

    /// Every v2 property must be either optional or defaulted so a v1 row can be
    /// read without supplying a value.
    func testNewTaskPropertiesAreAllDefaulted() {
        let task = TaskItem(title: "v1-shaped record")

        XCTAssertNil(task.deletedAt)
        XCTAssertNil(task.endDate)
        XCTAssertNil(task.sectionID)
        XCTAssertNil(task.wontDoAt)
        XCTAssertEqual(task.kind, .text)
        XCTAssertEqual(task.kindRaw, "text")
        XCTAssertEqual(task.reminderOffsets, [])
        XCTAssertEqual(task.status, .normal)
        XCTAssertEqual(task.statusRaw, 0)
        XCTAssertFalse(task.isTrashed)
    }

    func testLegacyReminderColumnFeedsTheV2Array() {
        let task = TaskItem(title: "legacy", reminderMinutesBefore: 45)

        XCTAssertEqual(task.reminderOffsets, [45])
        XCTAssertEqual(task.effectiveReminderOffsets, [45])
    }

    func testOnDiskStoreReopensAndKeepsData() throws {
        let schema = Schema(VeyraSchema.entities)
        let configuration = ModelConfiguration(
            "VeyraMigrationTest",
            schema: schema,
            url: storeURL
        )

        // First launch: write a task and a smart list.
        do {
            let container = try ModelContainer(for: schema, configurations: [configuration])
            let context = ModelContext(container)
            context.insert(TaskItem(title: "Persisted", reminderMinutesBefore: 30))
            context.insert(
                FilterItem(
                    name: "Open work",
                    rule: .condition(FilterCondition(field: .title, matcher: .isSet))
                )
            )
            try context.save()
        }

        // Second launch: the same file must open and still hold both rows.
        let reopened = try ModelContainer(for: schema, configurations: [configuration])
        let context = ModelContext(reopened)

        let tasks = try context.fetch(FetchDescriptor<TaskItem>())
        XCTAssertEqual(tasks.count, 1)
        XCTAssertEqual(tasks.first?.title, "Persisted")
        XCTAssertEqual(tasks.first?.reminderOffsets, [30])
        XCTAssertEqual(tasks.first?.status, .normal)
        XCTAssertFalse(tasks.first?.isTrashed ?? true)

        let filters = try context.fetch(FetchDescriptor<FilterItem>())
        XCTAssertEqual(filters.count, 1)
        XCTAssertEqual(filters.first?.name, "Open work")
    }

    func testSecondContainerSeesEveryV2Entity() throws {
        let schema = Schema(VeyraSchema.entities)
        let configuration = ModelConfiguration(
            "VeyraMigrationTest",
            schema: schema,
            url: storeURL
        )

        let container = try ModelContainer(for: schema, configurations: [configuration])
        let context = ModelContext(container)

        let habit = HabitItem(name: "Stretch")
        context.insert(habit)
        context.insert(ProjectGroup(name: "Folder"))
        context.insert(SectionItem(name: "Section", projectID: UUID()))
        context.insert(NoteItem(title: "Note"))
        context.insert(TemplateItem(name: "T", taskTitle: "Task"))
        context.insert(AttachmentItem(taskID: UUID(), filename: "a.txt", localPath: "a.txt"))
        context.insert(HabitCheckinItem(habitID: habit.id, date: .now))
        context.insert(FocusSessionItem(startedAt: .now))
        context.insert(CountdownItem(name: "C", targetDate: .now))
        context.insert(StickyItem(title: "S"))
        context.insert(MatrixProfile(name: "M"))
        context.insert(MatrixQuadrant(profileID: UUID(), index: 0, name: "Q"))
        context.insert(ActivityItem(taskID: nil, kind: .created))
        try context.save()

        XCTAssertEqual(try count(HabitItem.self, in: context), 1)
        XCTAssertEqual(try count(ProjectGroup.self, in: context), 1)
        XCTAssertEqual(try count(SectionItem.self, in: context), 1)
        XCTAssertEqual(try count(NoteItem.self, in: context), 1)
        XCTAssertEqual(try count(TemplateItem.self, in: context), 1)
        XCTAssertEqual(try count(AttachmentItem.self, in: context), 1)
        XCTAssertEqual(try count(HabitCheckinItem.self, in: context), 1)
        XCTAssertEqual(try count(FocusSessionItem.self, in: context), 1)
        XCTAssertEqual(try count(CountdownItem.self, in: context), 1)
        XCTAssertEqual(try count(StickyItem.self, in: context), 1)
        XCTAssertEqual(try count(MatrixProfile.self, in: context), 1)
        XCTAssertEqual(try count(MatrixQuadrant.self, in: context), 1)
        XCTAssertEqual(try count(ActivityItem.self, in: context), 1)
    }

    /// Opening the same on-disk file twice in a row must not raise, which is the
    /// behaviour a real v1 → v2 upgrade relies on.
    func testRepeatedOpenIsStable() throws {
        let schema = Schema(VeyraSchema.entities)
        let configuration = ModelConfiguration(
            "VeyraMigrationTest",
            schema: schema,
            url: storeURL
        )

        for _ in 0..<3 {
            let container = try ModelContainer(for: schema, configurations: [configuration])
            let context = ModelContext(container)
            context.insert(TaskItem(title: "row"))
            try context.save()
        }

        let container = try ModelContainer(for: schema, configurations: [configuration])
        let count = try ModelContext(container).fetch(FetchDescriptor<TaskItem>()).count
        XCTAssertEqual(count, 3)
    }
}
