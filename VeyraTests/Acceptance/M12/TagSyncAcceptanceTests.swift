import XCTest
@testable import Veyra

/// M1.2 acceptance: the `TagItem` index stays in sync with the tag strings on
/// tasks (PRD P0-06 AC1/AC3/AC4).
@MainActor
final class TagSyncAcceptanceTests: XCTestCase {
    func testTagInputCreatesMissingTagItems() throws {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Report")
        let task = try XCTUnwrap(model.tasks.first)

        model.setTags(["Urgent", "Work"], for: task)

        XCTAssertEqual(
            Set(model.tags.map(\.name)),
            ["urgent", "work"],
            "unknown tags typed in the detail editor must create TagItem rows"
        )
        XCTAssertEqual(task.tags, ["Urgent", "Work"], "the task keeps the typed casing")
    }

    func testTagInputTrimsAndDeduplicatesCaseInsensitively() throws {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Report")
        let task = try XCTUnwrap(model.tasks.first)

        model.setTags([" Urgent ", "URGENT", "urgent", "   "], for: task)

        XCTAssertEqual(task.tags, ["Urgent"], "tags are trimmed, de-duplicated case-insensitively")
        XCTAssertEqual(model.tags.map(\.name), ["urgent"])
    }

    func testAddingSingleTagCreatesTagItem() throws {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Report")
        let task = try XCTUnwrap(model.tasks.first)

        model.addTag("Deep work", to: task)
        model.addTag("Deep work", to: task)

        XCTAssertEqual(task.tags, ["Deep work"], "adding the same tag twice must not duplicate it")
        XCTAssertEqual(model.tags.map(\.name), ["deep work"])
    }

    func testDeletingTagRemovesItFromEveryTaskAndFromTheIndex() throws {
        let model = AppModel(inMemory: true)
        model.addTask(title: "A", tags: [])
        model.addTask(title: "B", tags: [])
        let first = model.tasks[0]
        let second = model.tasks[1]
        model.setTags(["urgent", "home"], for: first)
        model.setTags(["Urgent"], for: second)

        let tag = try XCTUnwrap(model.tags.first { $0.name == "urgent" })
        model.deleteTag(tag)

        XCTAssertFalse(
            model.tags.contains { $0.name == "urgent" },
            "the deleted tag must leave the sidebar index"
        )
        XCTAssertEqual(model.tags.map(\.name), ["home"], "other tags survive")
        XCTAssertEqual(first.tags, ["home"], "other tags survive")
        XCTAssertTrue(second.tags.isEmpty)
        XCTAssertEqual(model.tasks.count, 2, "deleting a tag must not delete tasks")
    }

    func testTagNamesAreLowercasedInTheIndex() throws {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Report")
        let task = try XCTUnwrap(model.tasks.first)

        model.setTags(["URGENT"], for: task)

        XCTAssertEqual(model.tags.first?.name, "urgent", "index entries are normalized to lowercase")
    }
}
