import XCTest
@testable import Veyra

/// SPRINT_M16D §3.3.5: command actions dispatch through the injected context.
@MainActor
final class CommandPaletteContextTests: XCTestCase {
    func testActionsDispatchThroughInjectedContext() {
        var navigated: SidebarSelection?
        var completed = false
        var toggledAppearance = false

        var context = CommandContext()
        context.navigate = { navigated = $0 }
        context.completeSelected = { completed = true }
        context.toggleAppearance = { toggledAppearance = true }

        CommandCatalog.item(id: "nav.today")?.action(context)
        XCTAssertEqual(navigated, .today)

        CommandCatalog.item(id: "task.complete")?.action(context)
        XCTAssertTrue(completed)

        CommandCatalog.item(id: "view.appearance")?.action(context)
        XCTAssertTrue(toggledAppearance)
    }

    func testLiveContextNavigatesAndTogglesShowCompleted() {
        let model = AppModel(inMemory: true)
        let context = CommandContext.live(model: model)

        CommandCatalog.item(id: "nav.today")?.action(context)
        XCTAssertEqual(model.selection, .today)

        CommandCatalog.item(id: "list.showCompleted")?.action(context)
        XCTAssertTrue(model.showCompleted)
    }

    func testLiveContextNewTaskRequestsQuickAdd() {
        let model = AppModel(inMemory: true)
        let context = CommandContext.live(model: model)

        CommandCatalog.item(id: "task.newTask")?.action(context)
        XCTAssertTrue(model.showingNewTask)
    }

    func testLiveContextReopensCompletedTask() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Read")
        let task = model.tasks[0]
        task.completedAt = .now
        model.selectedTaskID = task.id

        let context = CommandContext.live(model: model)
        CommandCatalog.item(id: "task.reopen")?.action(context)

        XCTAssertFalse(task.isCompleted)
    }

    func testLiveContextAbandonsSelectedTask() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Read")
        model.selectedTaskID = model.tasks[0].id

        let context = CommandContext.live(model: model)
        CommandCatalog.item(id: "task.wontDo")?.action(context)

        XCTAssertEqual(model.tasks[0].status, .wontDo)
    }

    func testLiveContextDuplicatesSelectedTask() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Read")
        model.selectedTaskID = model.tasks[0].id

        let context = CommandContext.live(model: model)
        CommandCatalog.item(id: "task.duplicate")?.action(context)

        XCTAssertEqual(model.tasks.count, 2)
        XCTAssertEqual(model.tasks.filter { $0.title == "Read" }.count, 2)
    }

    func testLiveContextMovesSelectedTaskToInbox() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Read")
        let task = model.tasks[0]
        model.selectedTaskID = task.id

        let context = CommandContext.live(model: model)
        CommandCatalog.item(id: "task.moveToInbox")?.action(context)

        XCTAssertNil(task.projectID)
    }

    func testLiveContextMovesSelectedTaskToToday() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Read")
        let task = model.tasks[0]
        model.selectedTaskID = task.id

        let context = CommandContext.live(model: model)
        CommandCatalog.item(id: "task.moveToToday")?.action(context)

        XCTAssertNotNil(task.dueDate)
        XCTAssertTrue(task.isAllDay)
    }

    func testLiveContextMovesSelectedTaskToTomorrow() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Read")
        let task = model.tasks[0]
        model.selectedTaskID = task.id

        let context = CommandContext.live(model: model)
        CommandCatalog.item(id: "task.moveToTomorrow")?.action(context)

        XCTAssertNotNil(task.dueDate)
        XCTAssertTrue(task.isAllDay)
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: .now)!
        XCTAssertTrue(Calendar.current.isDate(task.dueDate!, inSameDayAs: tomorrow))
    }

    func testLiveContextAvailabilityReflectsTheModel() {
        let model = AppModel(inMemory: true)
        var context = CommandContext.live(model: model)
        XCTAssertFalse(CommandCatalog.item(id: "task.complete")!.isAvailable(in: context))

        model.addTask(title: "Read")
        model.selectedTaskID = model.tasks[0].id
        context = CommandContext.live(model: model)
        XCTAssertTrue(CommandCatalog.item(id: "task.complete")!.isAvailable(in: context))
    }

    func testMiniWindowSnapshotsFilterTrashAndCarryListName() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "Read")
        model.softDeleteTask(model.tasks[0])
        model.addTask(title: "Write")

        let snapshots = MiniWindowTask.snapshots(from: model)

        XCTAssertEqual(snapshots.map(\.title), ["Write"])
        XCTAssertEqual(snapshots.first?.listName, String(localized: "sidebar.inbox"))
    }
}
