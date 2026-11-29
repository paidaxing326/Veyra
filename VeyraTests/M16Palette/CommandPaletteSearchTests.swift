import XCTest
@testable import Veyra

/// SPRINT_M16D §3.3.3: fuzzy search, weights, bilingual queries and performance.
@MainActor
final class CommandPaletteSearchTests: XCTestCase {
    private var items: [CommandPaletteItem] { CommandCatalog.items }

    private func ids(for query: String) -> [String] {
        CommandPaletteSearch.filter(items, query: query).map(\.id)
    }

    func testEmptyQueryReturnsTheWholeCatalogInOrder() {
        let filtered = CommandPaletteSearch.filter(items, query: "")
        XCTAssertEqual(filtered.map(\.id), items.map(\.id))
        XCTAssertEqual(CommandPaletteSearch.filter(items, query: "   ").count, 48)
    }

    func testNoMatchReturnsEmptyArray() {
        XCTAssertTrue(CommandPaletteSearch.filter(items, query: "zzzz-not-a-command").isEmpty)
    }

    func testSubsequenceMatchesPrintList() {
        XCTAssertTrue(ids(for: "pt").contains("view.printList"))
        XCTAssertTrue(ids(for: "prntlst").contains("view.printList"))
    }

    func testChineseQueriesMatchChineseTitles() {
        XCTAssertTrue(ids(for: "打印").contains("view.printList"))
        XCTAssertTrue(ids(for: "打印任务列表").contains("view.printList"))
        XCTAssertTrue(ids(for: "备份").contains("data.backup"))
        XCTAssertTrue(ids(for: "命令面板").contains("window.commandPalette"))
    }

    func testEnglishQueriesMatchEnglishTitles() {
        XCTAssertTrue(ids(for: "print").contains("view.printList"))
        XCTAssertTrue(ids(for: "backup").contains("data.backup"))
        XCTAssertTrue(ids(for: "command palette").contains("window.commandPalette"))
    }

    func testChineseAndEnglishSynonymsBothMatchNewTask() {
        XCTAssertTrue(ids(for: "新建").contains("task.newTask"))
        XCTAssertTrue(ids(for: "new").contains("task.newTask"))
        XCTAssertTrue(ids(for: "create").contains("task.newTask"))
        XCTAssertTrue(ids(for: "创建").contains("task.newTask"))
    }

    func testTokensAreOrderIndependent() {
        XCTAssertTrue(ids(for: "task new").contains("task.newTask"))
        XCTAssertTrue(ids(for: "new task").contains("task.newTask"))
    }

    func testMatchesHelperUsesTheSameRule() {
        let item = CommandPaletteCatalog.item(id: "task.newTask")!
        XCTAssertTrue(CommandPaletteSearch.matches("新建", item: item))
        XCTAssertTrue(CommandPaletteSearch.matches("new", item: item))
        XCTAssertFalse(CommandPaletteSearch.matches("zzzz", item: item))
    }

    func testIsSubsequence() {
        XCTAssertTrue(CommandPaletteSearch.isSubsequence("abc", "a-b-c"))
        XCTAssertTrue(CommandPaletteSearch.isSubsequence("任务", "新建任务"))
        XCTAssertFalse(CommandPaletteSearch.isSubsequence("任务", "新建"))
        XCTAssertFalse(CommandPaletteSearch.isSubsequence("cat", "act"))
        XCTAssertTrue(CommandPaletteSearch.isSubsequence("", "anything"))
    }

    func testExactMatchRanksBeforePrefixAndSubsequence() {
        // "new" is an exact keyword for several commands; the tie-break is group
        // order, so the task group wins before the list group.
        XCTAssertEqual(ids(for: "new").first, "task.newTask")
    }

    func testQueryIsTruncatedToOneHundredCharacters() {
        let long = "print" + String(repeating: "z", count: 200)
        XCTAssertEqual(CommandPaletteSearch.maxQueryLength, 100)
        // The first 100 characters contain "printzzzz…" and must not crash.
        _ = CommandPaletteSearch.filter(items, query: long)
    }

    func testCacheRespectsDifferentItemSets() {
        let full = CommandPaletteSearch.filter(items, query: "new")
        XCTAssertTrue(full.contains { $0.id == "list.new" })

        let taskOnly = Array(items.prefix(11))
        let subset = CommandPaletteSearch.filter(taskOnly, query: "new")
        XCTAssertFalse(subset.contains { $0.id == "list.new" })
        XCTAssertTrue(subset.contains { $0.id == "task.newTask" })
    }

    func testFilterTenThousandTimesStaysUnderFiftyMilliseconds() {
        let queries = ["print", "打印", "new task", "备份", "nav inbox", "pt", "task.newTask"]
        let start = Date.now
        for index in 0..<10_000 {
            _ = CommandPaletteSearch.filter(items, query: queries[index % queries.count])
        }
        let elapsed = Date.now.timeIntervalSince(start)
        XCTAssertLessThan(elapsed / 10_000, 0.05, "average filter took \(elapsed / 10_000)s")
    }
}
