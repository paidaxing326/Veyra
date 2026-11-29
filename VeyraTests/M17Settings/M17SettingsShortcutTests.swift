import XCTest
@testable import Veyra

/// REQ-SET-004: complete catalog, accurate conflict detection, system-reserved
/// rejection, and scoped reset.
@MainActor
final class M17SettingsShortcutTests: XCTestCase {
    override func setUp() async throws {
        ShortcutStore.resetAll()
    }

    override func tearDown() async throws {
        ShortcutStore.resetAll()
    }

    func testCatalogCoversAllDomainsAndHasUniqueIDs() {
        XCTAssertEqual(
            Set(ShortcutCatalog.entries.map(\.domain)),
            Set(ShortcutDomain.allCases)
        )
        for domain in ShortcutDomain.allCases {
            XCTAssertFalse(ShortcutCatalog.entries(in: domain).isEmpty, "\(domain.rawValue) is empty")
        }
        let ids = ShortcutCatalog.entries.map(\.id)
        XCTAssertEqual(ids.count, Set(ids).count, "shortcut ids must be unique")
        XCTAssertGreaterThanOrEqual(ids.count, 18, "the catalog must list the app's shortcuts")
    }

    func testEveryDefaultParsesAndRenders() {
        for entry in ShortcutCatalog.entries {
            let combo = ShortcutCombo(storage: entry.defaultCombo)
            XCTAssertNotNil(combo, "\(entry.id) default does not parse")
            XCTAssertNotNil(combo?.keyboardShortcut, "\(entry.id) default has no KeyEquivalent")
            XCTAssertFalse(combo?.displayString.isEmpty ?? true, "\(entry.id) has no display string")
            XCTAssertFalse(combo?.isReserved ?? true, "\(entry.id) default is reserved")
        }
    }

    func testDefaultCatalogHasNoConflicts() {
        let usage = ShortcutStore.usage()
        for (combo, ids) in usage {
            XCTAssertEqual(ids.count, 1, "default \(combo) is bound to \(ids)")
        }
    }

    func testConflictDetection() throws {
        let newTask = try XCTUnwrap(ShortcutCatalog.entryByID["task.newTask"])
        let undo = try XCTUnwrap(ShortcutCatalog.entryByID["edit.undo"])
        let cmdZ = try XCTUnwrap(ShortcutCombo(storage: "cmd+z"))

        ShortcutStore.set(cmdZ, for: newTask)

        let conflicts = ShortcutStore.conflictingEntries(for: cmdZ, excluding: newTask.id)
        XCTAssertTrue(conflicts.contains(undo), "cmd+z must conflict with Undo")
        XCTAssertTrue(ShortcutStore.hasConflict(cmdZ, excluding: newTask.id))
        XCTAssertTrue(
            ShortcutStore.conflictingEntries(for: cmdZ, excluding: undo.id).contains(newTask),
            "undo itself is excluded but the overridden New Task remains a conflict"
        )
    }

    func testSystemReservedCombinationsAreRejected() throws {
        for storage in ShortcutCombo.reserved {
            let combo = try XCTUnwrap(ShortcutCombo(storage: storage))
            XCTAssertTrue(combo.isReserved, "\(storage) should be reserved")
        }
        XCTAssertFalse(try XCTUnwrap(ShortcutCombo(storage: "cmd+shift+9")).isReserved)
    }

    func testParseAndDisplay() throws {
        let combo = try XCTUnwrap(ShortcutCombo(storage: "cmd+shift+n"))
        XCTAssertEqual(combo.modifiers, ["cmd", "shift"])
        XCTAssertEqual(combo.key, "n")
        XCTAssertEqual(combo.displayString, "⌘⇧N")
        XCTAssertEqual(combo.storageString, "cmd+shift+n")
    }

    func testResetSingleKeepsOtherOverrides() throws {
        let newTask = try XCTUnwrap(ShortcutCatalog.entryByID["task.newTask"])
        let deleteTask = try XCTUnwrap(ShortcutCatalog.entryByID["task.deleteTask"])
        ShortcutStore.set(ShortcutCombo(storage: "cmd+shift+9"), for: newTask)
        ShortcutStore.set(ShortcutCombo(storage: "cmd+shift+8"), for: deleteTask)

        ShortcutStore.reset(newTask)

        XCTAssertEqual(ShortcutStore.storageString(for: newTask), newTask.defaultCombo)
        XCTAssertEqual(ShortcutStore.storageString(for: deleteTask), "cmd+shift+8")
    }

    func testResetAllClearsEveryOverride() {
        for entry in ShortcutCatalog.entries {
            ShortcutStore.set(ShortcutCombo(storage: "cmd+alt+\(entry.id.count)"), for: entry)
        }
        ShortcutStore.resetAll()
        for entry in ShortcutCatalog.entries {
            XCTAssertEqual(
                ShortcutStore.storageString(for: entry),
                entry.defaultCombo,
                "\(entry.id) still has an override"
            )
        }
    }
}
