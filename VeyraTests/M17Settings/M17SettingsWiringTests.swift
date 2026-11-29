import XCTest
import SwiftUI
@testable import Veyra

/// Round-2 fixes D-01…D-11: observation and wiring assertions that complement the
/// existing contract tests.
@MainActor
final class M17SettingsWiringTests: XCTestCase {
    override func setUp() async throws {
        ShortcutStore.resetAll()
    }

    override func tearDown() async throws {
        ShortcutStore.resetAll()
    }

    private func storedLabels(of value: Any) -> [String] {
        Mirror(reflecting: value).children.compactMap(\.label)
    }

    // MARK: D-01 time format

    func testTimeFormatProducesDifferentOutput() {
        var components = DateComponents()
        components.year = 2026
        components.month = 11
        components.day = 29
        components.hour = 15
        components.minute = 5
        let date = Calendar.current.date(from: components)!

        let twentyFour = VeyraDateFormatting.time(date, format: .twentyFour)
        let twelve = VeyraDateFormatting.time(date, format: .twelve)

        XCTAssertTrue(twentyFour.contains("15"), "24-hour output should contain 15: \(twentyFour)")
        XCTAssertFalse(twelve.contains("15"), "12-hour output should not contain 15: \(twelve)")
        XCTAssertTrue(twelve.contains("3"), "12-hour output should contain 3: \(twelve)")
    }

    func testTaskListDetailAndCalendarObserveTimeFormat() {
        let views: [(String, Any)] = [
            ("TaskListView", TaskListView(listMode: .constant(.list))),
            ("TaskDetailView", TaskDetailView(task: TaskItem(title: "Test"))),
            ("CalendarView", CalendarView())
        ]

        for (name, view) in views {
            XCTAssertTrue(
                storedLabels(of: view).contains("_timeFormat"),
                "\(name) does not observe \(SettingsKeys.timeFormat)"
            )
        }
    }

    // MARK: D-02 print / save shortcuts

    func testPrintAndSaveOverridesChangeTheResolvedShortcut() throws {
        let printEntry = try XCTUnwrap(ShortcutCatalog.entryByID["view.print"])
        let saveEntry = try XCTUnwrap(ShortcutCatalog.entryByID["edit.save"])

        let oldPrint = ShortcutStore.storageString(for: printEntry)
        let oldSave = ShortcutStore.storageString(for: saveEntry)

        ShortcutStore.set(ShortcutCombo(storage: "cmd+opt+p"), for: printEntry)
        ShortcutStore.set(ShortcutCombo(storage: "cmd+opt+s"), for: saveEntry)

        XCTAssertNotEqual(ShortcutStore.storageString(for: printEntry), oldPrint)
        XCTAssertNotEqual(ShortcutStore.storageString(for: saveEntry), oldSave)
        XCTAssertEqual(ShortcutStore.storageString(for: printEntry), "opt+cmd+p")
        XCTAssertEqual(ShortcutStore.storageString(for: saveEntry), "opt+cmd+s")
    }

    func testPrintAndSaveViewsObserveShortcutRevision() {
        XCTAssertTrue(
            storedLabels(of: TaskDetailView(task: TaskItem(title: "Test"))).contains("_shortcutRevision")
        )
        XCTAssertTrue(storedLabels(of: FilterEditorView()).contains("_shortcutRevision"))
        let model = AppModel(inMemory: true)
        let templateEditor = TemplateEditorView(
            store: ContentStore(container: model.container),
            model: model,
            template: nil
        )
        XCTAssertTrue(storedLabels(of: templateEditor).contains("_shortcutRevision"))
    }

    func testCmdShiftQIsReserved() throws {
        let combo = try XCTUnwrap(ShortcutCombo(storage: "cmd+shift+q"))
        XCTAssertTrue(combo.isReserved, "⌘⇧Q (Log Out) must be rejected")
    }

    // MARK: D-03 notification style

    func testNotificationStyleIsBannerOrNoneOnly() {
        XCTAssertEqual(NotificationStyle.allCases, [.banner, .none])
        XCTAssertNil(NotificationStyle(rawValue: "alert"), "alert is not an app-controllable style")
    }

    func testNotificationTestAvailability() {
        XCTAssertTrue(NotificationTestAvailability.canSend(.authorized))
        XCTAssertTrue(NotificationTestAvailability.canSend(.provisional))
        XCTAssertFalse(NotificationTestAvailability.canSend(.denied))
        XCTAssertFalse(NotificationTestAvailability.canSend(.notDetermined))
    }

    // MARK: D-04 / D-10 calendar observation

    func testCalendarViewObservesShowCompletedAndDefaultView() {
        let labels = storedLabels(of: CalendarView())
        XCTAssertTrue(labels.contains("_calendarShowCompleted"), "show-completed is not observed")
        XCTAssertTrue(labels.contains("_calendarDefaultViewRaw"), "default view is not observed")
    }

    func testCalendarDefaultViewMapsToEveryMode() {
        XCTAssertEqual(CalendarDefaultView.month.calendarMode, .month)
        XCTAssertEqual(CalendarDefaultView.week.calendarMode, .week)
        XCTAssertEqual(CalendarDefaultView.day.calendarMode, .day)
        XCTAssertEqual(CalendarDefaultView.agenda.calendarMode, .agenda)
    }

    // MARK: D-05 sidebar observation

    func testSidebarRowObservesAccentAndFontSize() {
        let labels = storedLabels(of: SidebarRow(title: "Test"))
        XCTAssertTrue(labels.contains("_accent"), "SidebarRow does not observe accent")
        XCTAssertTrue(labels.contains("_fontSize"), "SidebarRow does not observe font size")
    }

    // MARK: D-06 settings search

    func testSearchMatchesEnglishAndChineseKeywords() {
        let english = SettingsSearchIndex.search("time format")
        let chinese = SettingsSearchIndex.search("时间格式")
        XCTAssertTrue(english.contains { $0.id == "general.settings.timeFormat" })
        XCTAssertTrue(chinese.contains { $0.id == "general.settings.timeFormat" })

        XCTAssertTrue(SettingsSearchIndex.search("accent").contains { $0.id == "appearance.settings.appearance.accent" })
        XCTAssertTrue(SettingsSearchIndex.search("强调色").contains { $0.id == "appearance.settings.appearance.accent" })
        XCTAssertTrue(SettingsSearchIndex.search("快捷键").contains { $0.id == "page.shortcuts" })
        XCTAssertTrue(SettingsSearchIndex.search("shortcuts").contains { $0.id == "page.shortcuts" })
        XCTAssertTrue(SettingsSearchIndex.search("通知").contains { $0.id == "page.notifications" })
        XCTAssertTrue(SettingsSearchIndex.search("notification").contains { $0.id == "page.notifications" })
    }

    func testSearchFindsEveryPageTitleInBothLanguages() {
        let en = table("en")
        let zh = table("zh-Hans")

        for tab in SettingsTab.allCases {
            let englishTitle = en[tab.titleKey] ?? ""
            let chineseTitle = zh[tab.titleKey] ?? ""
            XCTAssertTrue(
                SettingsSearchIndex.search(englishTitle).contains { $0.id == "page.\(tab.rawValue)" },
                "English title \(englishTitle) did not find \(tab.rawValue)"
            )
            XCTAssertTrue(
                SettingsSearchIndex.search(chineseTitle).contains { $0.id == "page.\(tab.rawValue)" },
                "Chinese title \(chineseTitle) did not find \(tab.rawValue)"
            )
        }
    }

    func testSearchEntriesHaveUniqueIDsAndResolve() {
        let ids = SettingsSearchIndex.entries.map(\.id)
        XCTAssertEqual(ids.count, Set(ids).count, "search entry ids must be unique")
        XCTAssertGreaterThanOrEqual(ids.count, 40, "the index must cover page titles and key items")

        let en = table("en")
        let zh = table("zh-Hans")
        for entry in SettingsSearchIndex.entries {
            XCTAssertNotNil(en[entry.titleKey], "missing en/\(entry.titleKey)")
            XCTAssertNotNil(zh[entry.titleKey], "missing zh-Hans/\(entry.titleKey)")
            if let itemKey = entry.itemKey {
                XCTAssertFalse(itemKey.isEmpty)
            }
        }
    }

    private func table(_ localization: String) -> [String: String] {
        guard let path = Bundle.main.path(
            forResource: "Localizable",
            ofType: "strings",
            inDirectory: nil,
            forLocalization: localization
        ),
        let values = NSDictionary(contentsOfFile: path) as? [String: String] else {
            return [:]
        }
        return values
    }
}

