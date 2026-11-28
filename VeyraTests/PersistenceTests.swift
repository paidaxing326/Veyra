import XCTest
@testable import Veyra

@MainActor
final class PersistenceTests: XCTestCase {
    func testAddFetchAndCompleteTask() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Write tests", notes: "Cover recurrence")

        XCTAssertEqual(model.tasks.count, 1)
        XCTAssertEqual(model.tasks.first?.title, "Write tests")

        let task = model.tasks[0]
        model.toggleCompletion(task)

        XCTAssertNotNil(model.tasks[0].completedAt)
        XCTAssertFalse(model.filteredTasks.contains { $0.id == task.id })
    }

    func testAddProjectAndTag() {
        let model = AppModel(inMemory: true)
        model.addProject(name: "Work")
        model.addTag(name: "urgent")

        XCTAssertEqual(model.projects.first?.name, "Work")
        XCTAssertEqual(model.tags.first?.name, "urgent")
    }

    func testAddChecklistItem() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Parent")
        guard let task = model.tasks.first else {
            return XCTFail("Task was not created")
        }

        model.addChecklistItem(to: task, title: "Child")

        XCTAssertEqual(model.checklistItems.count, 1)
        XCTAssertEqual(model.checklistItems.first?.taskID, task.id)
    }

    func testDeleteTask() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Delete me")
        guard let task = model.tasks.first else {
            return XCTFail("Task was not created")
        }

        model.deleteTask(task)

        XCTAssertTrue(model.tasks.isEmpty)
    }
}
