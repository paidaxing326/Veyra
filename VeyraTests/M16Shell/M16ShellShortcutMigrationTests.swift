import XCTest
@testable import Veyra

/// Sprint M1.6-D §3.2.2: ⌘⇧N moves from the calendar's new-task command to global
/// quick add; the two Carbon shortcuts join the normal conflict graph.
@MainActor
final class M16ShellShortcutMigrationTests: XCTestCase {
    override func setUp() async throws {
        ShortcutStore.resetAll()
    }

    override func tearDown() async throws {
        ShortcutStore.resetAll()
    }

    func testCalendarNewTaskDefaultMovedToCmdOptN() throws {
        let entry = try XCTUnwrap(ShortcutCatalog.entryByID["navigation.calendarNewTask"])
        XCTAssertEqual(entry.defaultCombo, "opt+cmd+n")
        XCTAssertEqual(ShortcutStore.storageString(for: entry), "opt+cmd+n")
    }

    func testGlobalEntriesExistWithTheDocumentedDefaults() throws {
        let quickAdd = try XCTUnwrap(ShortcutCatalog.entryByID["global.quickAdd"])
        let toggle = try XCTUnwrap(ShortcutCatalog.entryByID["global.toggleMainWindow"])

        XCTAssertEqual(quickAdd.domain, .global)
        XCTAssertEqual(quickAdd.defaultCombo, "cmd+shift+n")
        XCTAssertTrue(quickAdd.isGlobalHotkey)

        XCTAssertEqual(toggle.domain, .global)
        XCTAssertEqual(toggle.defaultCombo, "opt+cmd+v")
        XCTAssertTrue(toggle.isGlobalHotkey)
    }

    func testGlobalQuickAddOwnsCmdShiftNAndConflictsAreDetected() throws {
        let quickAdd = try XCTUnwrap(ShortcutCatalog.entryByID["global.quickAdd"])
        let calendarNewTask = try XCTUnwrap(ShortcutCatalog.entryByID["navigation.calendarNewTask"])
        let combo = try XCTUnwrap(ShortcutCombo(storage: "cmd+shift+n"))

        XCTAssertEqual(ShortcutStore.storageString(for: quickAdd), "cmd+shift+n")
        XCTAssertEqual(ShortcutStore.storageString(for: calendarNewTask), "opt+cmd+n")

        ShortcutStore.set(combo, for: calendarNewTask)
        XCTAssertTrue(
            ShortcutStore.conflictingEntries(for: combo, excluding: calendarNewTask.id).contains(quickAdd),
            "global quick add must participate in conflict detection"
        )
    }

    func testExistingCalendarOverrideIsPreserved() throws {
        let entry = try XCTUnwrap(ShortcutCatalog.entryByID["navigation.calendarNewTask"])
        ShortcutStore.set(ShortcutCombo(storage: "cmd+shift+9"), for: entry)

        XCTAssertEqual(ShortcutStore.storageString(for: entry), "cmd+shift+9")
        XCTAssertEqual(entry.defaultCombo, "opt+cmd+n")
    }
}
