import XCTest
import AppKit
@testable import Veyra

/// SPRINT_M16D §3.3.5: exactly 48 commands, stable IDs, correct groups.
@MainActor
final class CommandPaletteCatalogTests: XCTestCase {
    private let requiredIDs: Set<String> = [
        "task.newTask", "task.quickAdd", "task.complete", "task.reopen", "task.wontDo",
        "task.delete", "task.duplicate", "task.pin", "task.moveToInbox",
        "task.moveToToday", "task.moveToTomorrow",
        "list.new", "list.newFolder", "list.rename", "list.archive", "list.showCompleted",
        "nav.today", "nav.inbox", "nav.upcoming", "nav.all", "nav.completed",
        "nav.trash", "nav.search", "nav.calendar",
        "view.toggleSidebar", "view.sortBy", "view.printList", "view.appearance",
        "module.notes", "module.templates", "module.matrix", "module.habits",
        "module.focus", "module.countdown", "module.summary", "module.weeklyReview",
        "data.export", "data.importCSV", "data.importICal", "data.backup",
        "data.restore", "data.reveal",
        "window.main", "window.mini", "window.commandPalette", "window.settings",
        "help.shortcuts", "help.about"
    ]

    private func table(_ localization: String) throws -> [String: String] {
        let path = try XCTUnwrap(
            Bundle.main.path(
                forResource: "Localizable",
                ofType: "strings",
                inDirectory: nil,
                forLocalization: localization
            ),
            "the app bundle must ship \(localization)/Localizable.strings"
        )
        return try XCTUnwrap(NSDictionary(contentsOfFile: path) as? [String: String])
    }

    func testCatalogHasExactlyFortyEightCommands() {
        XCTAssertEqual(CommandCatalog.all.count, 48)
        XCTAssertEqual(CommandPaletteCatalog.items.count, 48)
    }

    func testEveryCommandIDIsUniqueAndMatchesTheSprint() {
        let ids = Set(CommandPaletteCatalog.items.map(\.id))
        XCTAssertEqual(ids, requiredIDs)
        XCTAssertEqual(CommandPaletteCatalog.items.count, ids.count, "duplicate command ids")
    }

    func testEveryCommandHasIconNamesAndSearchableKeywords() {
        for item in CommandPaletteCatalog.items {
            XCTAssertFalse(item.systemImage.trimmingCharacters(in: .whitespaces).isEmpty, "\(item.id) has no SF Symbol")
            XCTAssertFalse(item.englishTitle.trimmingCharacters(in: .whitespaces).isEmpty, "\(item.id) has no English name")
            XCTAssertFalse(item.chineseTitle.trimmingCharacters(in: .whitespaces).isEmpty, "\(item.id) has no Chinese name")
            XCTAssertFalse(item.keywords.isEmpty, "\(item.id) has no searchable keywords")
            XCTAssertFalse(item.searchText.isEmpty, "\(item.id) has no search index")
        }
    }

    func testEveryCommandShipsItsTitleInBothLanguages() throws {
        let en = try table("en")
        let zh = try table("zh-Hans")

        for item in CommandPaletteCatalog.items {
            let english = try XCTUnwrap(en[item.titleKey], "missing en/\(item.titleKey)")
            let chinese = try XCTUnwrap(zh[item.titleKey], "missing zh-Hans/\(item.titleKey)")
            XCTAssertFalse(english.trimmingCharacters(in: .whitespaces).isEmpty)
            XCTAssertFalse(chinese.trimmingCharacters(in: .whitespaces).isEmpty)
        }
    }

    func testGroupCountsMatchTheSprint() {
        let counts = Dictionary(grouping: CommandPaletteCatalog.items, by: \.group)
            .mapValues(\.count)

        XCTAssertEqual(counts[.task], 11)
        XCTAssertEqual(counts[.list], 5)
        XCTAssertEqual(counts[.navigation], 8)
        XCTAssertEqual(counts[.view], 4)
        XCTAssertEqual(counts[.module], 8)
        XCTAssertEqual(counts[.data], 6)
        XCTAssertEqual(counts[.window], 4)
        XCTAssertEqual(counts[.help], 2)
    }

    func testGroupOrderMatchesTheSprint() {
        XCTAssertEqual(
            CommandPaletteGroup.allCases,
            [.task, .list, .navigation, .view, .module, .data, .window, .help]
        )
    }

    func testAvailabilityConditionsMatchTheSprint() {
        XCTAssertEqual(CommandPaletteCatalog.item(id: "task.complete")?.availability, .needsTask)
        XCTAssertEqual(CommandPaletteCatalog.item(id: "task.reopen")?.availability, .needsCompletedTask)
        XCTAssertEqual(CommandPaletteCatalog.item(id: "task.wontDo")?.availability, .needsOpenTask)
        XCTAssertEqual(CommandPaletteCatalog.item(id: "task.delete")?.availability, .needsTask)
        XCTAssertEqual(CommandPaletteCatalog.item(id: "task.duplicate")?.availability, .needsTask)
        XCTAssertEqual(CommandPaletteCatalog.item(id: "task.pin")?.availability, .needsTask)
        XCTAssertEqual(CommandPaletteCatalog.item(id: "list.rename")?.availability, .needsList)
        XCTAssertEqual(CommandPaletteCatalog.item(id: "list.archive")?.availability, .needsList)
        XCTAssertEqual(CommandPaletteCatalog.item(id: "view.sortBy")?.availability, .needsListSurface)
        XCTAssertEqual(CommandPaletteCatalog.item(id: "view.printList")?.availability, .needsPrintableTasks)
    }

    func testAvailabilityUsesTheCommandContext() {
        let task = TaskItem(title: "Read")
        let project = ProjectItem(name: "Work")

        let empty = CommandContext()
        XCTAssertFalse(CommandPaletteCatalog.item(id: "task.complete")!.isAvailable(in: empty))
        XCTAssertTrue(CommandPaletteCatalog.item(id: "task.complete")!.isAvailable(in: CommandContext(selectedTask: task)))

        task.completedAt = .now
        let completedContext = CommandContext(selectedTask: task)
        XCTAssertTrue(CommandPaletteCatalog.item(id: "task.reopen")!.isAvailable(in: completedContext))
        XCTAssertFalse(CommandPaletteCatalog.item(id: "task.wontDo")!.isAvailable(in: completedContext))

        XCTAssertTrue(CommandPaletteCatalog.item(id: "list.rename")!.isAvailable(in: CommandContext(selectedList: project)))
        XCTAssertTrue(CommandPaletteCatalog.item(id: "view.sortBy")!.isAvailable(in: CommandContext(isListSurface: true)))
        XCTAssertTrue(CommandPaletteCatalog.item(id: "view.printList")!.isAvailable(in: CommandContext(hasPrintableTasks: true)))
    }

    func testDisabledReasonsAreAvailableForNonAlwaysCommands() {
        for item in CommandPaletteCatalog.items where item.availability != .always {
            XCTAssertNotNil(item.disabledReasonKey, "\(item.id) has no disabled reason")
        }
        for item in CommandPaletteCatalog.items where item.availability == .always {
            XCTAssertNil(item.disabledReasonKey, "\(item.id) should not have a disabled reason")
        }
    }

    func testPaletteShortcutDefaultsToCommandShiftP() {
        XCTAssertEqual(CommandPaletteCatalog.commandPaletteShortcut.storageString, "cmd+shift+p")
        XCTAssertEqual(CommandPaletteCatalog.commandPaletteShortcut.displayString, "⌘⇧P")
    }

    func testShortcutsMatchTheSprintDefaults() {
        let expectations: [String: String] = [
            "task.newTask": "⌘N",
            "task.quickAdd": "⌘⇧N",
            "task.complete": "Space",
            "task.wontDo": "⌘⇧W",
            "task.delete": "⌘⌫",
            "task.duplicate": "⌘D",
            "list.showCompleted": "⌘⇧H",
            "nav.today": "⌘T",
            "nav.inbox": "⌘1",
            "nav.upcoming": "⌘3",
            "nav.all": "⌘4",
            "nav.search": "⌘F",
            "nav.calendar": "⌘⇧C",
            "view.toggleSidebar": "⌘⇧S",
            "view.printList": "⌘P",
            "data.export": "⌘⇧E",
            "data.backup": "⌘⇧B",
            "window.main": "⌥⌘V",
            "window.mini": "⌃⌘M",
            "window.commandPalette": "⌘⇧P",
            "window.settings": "⌘,",
            "help.shortcuts": "⌘⇧/"
        ]

        for (id, display) in expectations {
            XCTAssertEqual(CommandCatalog.item(id: id)?.shortcutDisplayString, display, id)
        }
        XCTAssertNil(CommandCatalog.item(id: "task.reopen")?.shortcutDisplayString)
    }

    func testPalettePanelSizeIs560By420() {
        XCTAssertEqual(CommandPalettePanelController.size, NSSize(width: 560, height: 420))
    }

    func testItemsInGroupReturnOnlyThatGroup() {
        for group in CommandPaletteGroup.allCases {
            let items = CommandPaletteCatalog.items(in: group)
            XCTAssertFalse(items.isEmpty, "\(group) has no commands")
            XCTAssertTrue(items.allSatisfy { $0.group == group })
        }
    }
}
