import SwiftData
import XCTest
@testable import Veyra

/// M1.3-A A2/A7 acceptance: every v2 entity survives a real close-and-reopen of an
/// on-disk store, and the schema advertises version 2.
@MainActor
final class M13EntityPersistenceAcceptanceTests: XCTestCase {
    private var storeURL: URL!

    override func setUp() async throws {
        storeURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("veyra-m13-acceptance-\(UUID().uuidString).sqlite")
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: storeURL)
        try? FileManager.default.removeItem(at: URL(fileURLWithPath: storeURL.path + "-wal"))
        try? FileManager.default.removeItem(at: URL(fileURLWithPath: storeURL.path + "-shm"))
    }

    private func makeConfiguration() -> ModelConfiguration {
        ModelConfiguration(
            "VeyraM13Acceptance",
            schema: Schema(VeyraSchema.entities),
            url: storeURL
        )
    }

    private func count<T: PersistentModel>(_ type: T.Type, in context: ModelContext) throws -> Int {
        try context.fetch(FetchDescriptor<T>()).count
    }

    func testSchemaVersionIsThreeAndRegistersEveryEntity() {
        XCTAssertEqual(VeyraSchema.version, 3)
        XCTAssertEqual(VeyraSchema.entities.count, 20)
        XCTAssertTrue(VeyraSchema.entities.contains { $0 == ProjectGroup.self })
        XCTAssertTrue(VeyraSchema.entities.contains { $0 == SectionItem.self })
        XCTAssertTrue(VeyraSchema.entities.contains { $0 == FilterItem.self })
        XCTAssertTrue(VeyraSchema.entities.contains { $0 == RepeatException.self })
        XCTAssertTrue(VeyraSchema.entities.contains { $0 == NoteItem.self })
        XCTAssertTrue(VeyraSchema.entities.contains { $0 == TemplateItem.self })
        XCTAssertTrue(VeyraSchema.entities.contains { $0 == AttachmentItem.self })
        XCTAssertTrue(VeyraSchema.entities.contains { $0 == HabitItem.self })
        XCTAssertTrue(VeyraSchema.entities.contains { $0 == HabitCheckinItem.self })
        XCTAssertTrue(VeyraSchema.entities.contains { $0 == FocusSessionItem.self })
        XCTAssertTrue(VeyraSchema.entities.contains { $0 == CountdownItem.self })
        XCTAssertTrue(VeyraSchema.entities.contains { $0 == StickyItem.self })
        XCTAssertTrue(VeyraSchema.entities.contains { $0 == MatrixProfile.self })
        XCTAssertTrue(VeyraSchema.entities.contains { $0 == MatrixQuadrant.self })
        XCTAssertTrue(VeyraSchema.entities.contains { $0 == ActivityItem.self })
        XCTAssertTrue(VeyraSchema.entities.contains { $0 == TaskTag.self })
    }

    func testEveryV2EntityRoundTripsAcrossAReopenedStore() throws {
        let configuration = makeConfiguration()
        let taskID = UUID()
        let habitID = UUID()
        let matrixID = UUID()

        // First launch: create one row of every new entity.
        do {
            let container = try ModelContainer(for: Schema(VeyraSchema.entities), configurations: [configuration])
            let context = ModelContext(container)
            context.insert(ProjectGroup(name: "Folder"))
            context.insert(SectionItem(name: "Section", projectID: UUID(), kind: .kanbanColumn))
            context.insert(
                FilterItem(
                    name: "High",
                    rule: .condition(FilterCondition(field: .priority, matcher: .equals(.number(3))))
                )
            )
            context.insert(
                RepeatException(
                    seriesID: UUID(), taskID: taskID,
                    originalDate: .now, kind: .exdate
                )
            )
            context.insert(NoteItem(title: "Note", body: "Body", tags: ["a"], isPinned: true))
            context.insert(TemplateItem(name: "Template", taskTitle: "Task", checklist: ["one", "two"]))
            context.insert(AttachmentItem(taskID: taskID, filename: "a.pdf", localPath: "Attachments/a.pdf"))
            context.insert(HabitItem(name: "Read", emoji: "📚", frequency: .weekly))
            context.insert(HabitCheckinItem(habitID: habitID, date: .now, value: 2))
            context.insert(FocusSessionItem(taskID: taskID, startedAt: .now, duration: 1_500))
            context.insert(CountdownItem(name: "Launch", targetDate: .now.addingTimeInterval(86_400), repeatYearly: true))
            context.insert(StickyItem(title: "Sticky", body: "Body", positionX: 10, positionY: 20))
            context.insert(MatrixProfile(name: "Matrix", isDefault: true))
            context.insert(MatrixQuadrant(profileID: matrixID, index: 0, name: "Urgent + Important"))
            context.insert(ActivityItem(taskID: taskID, kind: .created, newValue: "Task"))
            try context.save()
        }

        // Second launch: the same file must open and every row must still be there.
        let reopened = try ModelContainer(for: Schema(VeyraSchema.entities), configurations: [configuration])
        let context = ModelContext(reopened)

        XCTAssertEqual(try count(ProjectGroup.self, in: context), 1)
        XCTAssertEqual(try count(SectionItem.self, in: context), 1)
        XCTAssertEqual(try count(FilterItem.self, in: context), 1)
        XCTAssertEqual(try count(RepeatException.self, in: context), 1)
        XCTAssertEqual(try count(NoteItem.self, in: context), 1)
        XCTAssertEqual(try count(TemplateItem.self, in: context), 1)
        XCTAssertEqual(try count(AttachmentItem.self, in: context), 1)
        XCTAssertEqual(try count(HabitItem.self, in: context), 1)
        XCTAssertEqual(try count(HabitCheckinItem.self, in: context), 1)
        XCTAssertEqual(try count(FocusSessionItem.self, in: context), 1)
        XCTAssertEqual(try count(CountdownItem.self, in: context), 1)
        XCTAssertEqual(try count(StickyItem.self, in: context), 1)
        XCTAssertEqual(try count(MatrixProfile.self, in: context), 1)
        XCTAssertEqual(try count(MatrixQuadrant.self, in: context), 1)
        XCTAssertEqual(try count(ActivityItem.self, in: context), 1)

        let template = try XCTUnwrap(context.fetch(FetchDescriptor<TemplateItem>()).first)
        XCTAssertEqual(template.checklist, ["one", "two"])
        let habit = try XCTUnwrap(context.fetch(FetchDescriptor<HabitItem>()).first)
        XCTAssertEqual(habit.frequency, .weekly)
        let section = try XCTUnwrap(context.fetch(FetchDescriptor<SectionItem>()).first)
        XCTAssertEqual(section.kind, .kanbanColumn)
        let matrix = try XCTUnwrap(context.fetch(FetchDescriptor<MatrixProfile>()).first)
        XCTAssertTrue(matrix.isDefault)
    }

    func testSoftDeletableEntitiesExposeIsTrashed() {
        XCTAssertTrue(ProjectGroup(name: "F").isTrashed == false)
        XCTAssertTrue(SectionItem(name: "S", projectID: UUID()).isTrashed == false)
        XCTAssertTrue(FilterItem(name: "F", rule: .condition(FilterCondition(field: .title, matcher: .isSet))).isTrashed == false)
        XCTAssertTrue(NoteItem(title: "N").isTrashed == false)
        XCTAssertTrue(TemplateItem(name: "T", taskTitle: "T").isTrashed == false)
        XCTAssertTrue(AttachmentItem(taskID: UUID(), filename: "a", localPath: "a").isTrashed == false)
        XCTAssertTrue(HabitItem(name: "H").isTrashed == false)
        XCTAssertTrue(FocusSessionItem(startedAt: .now).isTrashed == false)
        XCTAssertTrue(CountdownItem(name: "C", targetDate: .now).isTrashed == false)
        XCTAssertTrue(StickyItem(title: "S").isTrashed == false)
        XCTAssertTrue(MatrixProfile(name: "M").isTrashed == false)
    }
}
