import XCTest
@testable import Veyra

/// SPRINT_M16D §3.3.4: keyboard navigation, disabled-row skipping, Enter and Esc.
@MainActor
final class CommandPaletteStateTests: XCTestCase {
    func testMoveDownClampsAtLastResult() {
        var state = CommandPaletteState()
        let last = state.results.count - 1
        for _ in 0..<(state.results.count + 5) {
            state.moveDown()
        }
        XCTAssertEqual(state.selectedIndex, last)
    }

    func testMoveUpClampsAtZero() {
        var state = CommandPaletteState()
        state.select(3)
        for _ in 0..<10 {
            state.moveUp()
        }
        XCTAssertEqual(state.selectedIndex, 0)
    }

    func testMoveDownAndUpTrackSelection() {
        var state = CommandPaletteState()
        XCTAssertEqual(state.selectedIndex, 0)
        state.moveDown()
        XCTAssertEqual(state.selectedIndex, 1)
        state.moveUp()
        XCTAssertEqual(state.selectedIndex, 0)
    }

    func testMoveDownSkipsDisabledRows() {
        var state = CommandPaletteState(
            items: CommandCatalog.items,
            disabledIDs: ["task.quickAdd", "task.complete"]
        )
        state.present(items: CommandCatalog.items, disabledIDs: ["task.quickAdd", "task.complete"])
        XCTAssertEqual(state.results[0].id, "task.newTask")
        state.moveDown()
        XCTAssertEqual(state.results[state.selectedIndex].id, "task.reopen")
        state.moveUp()
        XCTAssertEqual(state.results[state.selectedIndex].id, "task.newTask")
    }

    func testMoveUpSkipsDisabledRows() {
        var state = CommandPaletteState()
        state.present(
            items: CommandCatalog.items,
            disabledIDs: ["task.quickAdd", "task.complete"]
        )
        state.select(3) // task.wontDo
        state.moveUp()
        XCTAssertEqual(state.results[state.selectedIndex].id, "task.newTask")
    }

    func testExecuteReturnsTheSelectedCommandAndCloses() {
        var state = CommandPaletteState()
        state.select(2)
        let expected = state.results[2].id
        state.isPresented = true

        let executed = state.execute()

        XCTAssertEqual(executed?.id, expected)
        XCTAssertFalse(state.isPresented)
    }

    func testExecuteOnDisabledCommandReturnsNilAndKeepsPaletteOpen() {
        var state = CommandPaletteState()
        state.present(
            items: CommandCatalog.items,
            disabledIDs: ["task.complete", "task.reopen", "task.wontDo"]
        )
        state.select(2) // task.complete, disabled
        state.isPresented = true

        XCTAssertNil(state.execute())
        XCTAssertTrue(state.isPresented)
    }

    func testExecuteWithNoResultsReturnsNil() {
        var state = CommandPaletteState()
        state.updateQuery("zzzz-not-a-command", items: CommandCatalog.items)

        XCTAssertNil(state.execute())
        XCTAssertFalse(state.isPresented)
    }

    func testDismissClosesWithoutExecuting() {
        var state = CommandPaletteState()
        state.isPresented = true

        state.dismiss()

        XCTAssertFalse(state.isPresented)
    }

    func testUpdateQueryFiltersAndResetsSelection() {
        var state = CommandPaletteState()
        state.moveDown()
        state.moveDown()

        state.updateQuery("新建", items: CommandCatalog.items)

        XCTAssertEqual(state.query, "新建")
        XCTAssertEqual(state.selectedIndex, 0)
        XCTAssertTrue(state.results.contains { $0.id == "task.newTask" })
    }

    func testSelectIgnoresOutOfRangeIndexes() {
        var state = CommandPaletteState()
        state.select(-1)
        XCTAssertEqual(state.selectedIndex, 0)
        state.select(state.results.count)
        XCTAssertEqual(state.selectedIndex, 0)
    }

    func testPresentResetsQueryAndSelection() {
        var state = CommandPaletteState()
        state.updateQuery("任务", items: CommandCatalog.items)
        state.moveDown()

        state.present(items: CommandCatalog.items)

        XCTAssertEqual(state.query, "")
        XCTAssertEqual(state.selectedIndex, 0)
        XCTAssertTrue(state.isPresented)
        XCTAssertEqual(state.results.count, 48)
    }
}
