import XCTest
@testable import Veyra

/// Every user-visible string introduced by M1.7 ships in `en` and `zh-Hans`
/// (docs/TESTING.md L-01 P0 gate).
final class M17SettingsLocalizationTests: XCTestCase {
    private let newKeys: [String] = [
        // Tabs
        "settings.tab.general", "settings.tab.appearance", "settings.tab.notifications",
        "settings.tab.shortcuts", "settings.tab.calendar", "settings.tab.focus",
        "settings.tab.habits", "settings.tab.data", "settings.tab.about",
        "settings.autosave.note",
        "settings.search.placeholder", "settings.search.clear", "settings.search.empty",
        // General
        "settings.section.language", "settings.section.region",
        "settings.timeFormat", "settings.timeFormat.12", "settings.timeFormat.24",
        "settings.weekStart", "settings.weekStart.sunday", "settings.weekStart.monday",
        "settings.weekStart.saturday", "settings.defaultList",
        "settings.reset", "settings.reset.title", "settings.reset.message",
        "settings.reset.confirm", "settings.reset.hint",
        // Appearance
        "settings.appearance.theme", "settings.appearance.accent",
        "settings.appearance.accent.indigo", "settings.appearance.accent.blue",
        "settings.appearance.accent.teal", "settings.appearance.accent.green",
        "settings.appearance.accent.orange", "settings.appearance.accent.pink",
        "settings.appearance.accent.hint", "settings.appearance.fontSize",
        "settings.appearance.fontSize.small", "settings.appearance.fontSize.standard",
        "settings.appearance.fontSize.large", "settings.appearance.fontSize.hint",
        // Notifications
        "settings.notifications.permission", "settings.notifications.deniedHint",
        "settings.notifications.style.systemHint", "settings.notifications.timedLead.hint",
        "settings.notifications.test.needsPermission",
        "settings.notifications.status.authorized", "settings.notifications.status.denied",
        "settings.notifications.status.notDetermined",
        "settings.notifications.defaults", "settings.notifications.allDayTime",
        "settings.notifications.timedLead", "settings.notifications.lead.atTime",
        "settings.notifications.lead.10min", "settings.notifications.lead.30min",
        "settings.notifications.lead.1hour", "settings.notifications.lead.1day",
        "settings.notifications.behavior", "settings.notifications.style",
        "settings.notifications.style.banner", "settings.notifications.style.alert",
        "settings.notifications.style.none", "settings.notifications.sound",
        "settings.notifications.badge", "settings.notifications.badge.today",
        "settings.notifications.badge.open", "settings.notifications.badge.none",
        "settings.notifications.test", "settings.notifications.test.title",
        "settings.notifications.test.body", "settings.notifications.test.hint",
        "settings.notifications.test.sent", "settings.notifications.test.failed",
        // Shortcuts
        "settings.shortcuts.hint", "settings.shortcuts.domain.global",
        "settings.shortcuts.domain.task", "settings.shortcuts.domain.navigation",
        "settings.shortcuts.domain.view", "settings.shortcuts.domain.edit",
        "settings.shortcuts.reset", "settings.shortcuts.resetAll",
        "settings.shortcuts.resetAll.hint", "settings.shortcuts.resetAll.title",
        "settings.shortcuts.resetAll.message", "settings.shortcuts.resetAll.confirm",
        "settings.shortcuts.conflict.title", "settings.shortcuts.conflict.message",
        "settings.shortcuts.conflict.useAnyway", "settings.shortcuts.reserved.title",
        "settings.shortcuts.reserved",
        // Shortcut names
        "shortcut.global.toggleSidebar", "shortcut.global.toggleCalendar", "shortcut.global.search",
        "shortcut.task.newTask", "shortcut.task.deleteTask", "shortcut.task.wontDo",
        "shortcut.navigation.inbox", "shortcut.navigation.today", "shortcut.navigation.upcoming",
        "shortcut.navigation.all", "shortcut.navigation.calendarPrevious",
        "shortcut.navigation.calendarNext", "shortcut.navigation.calendarToday",
        "shortcut.navigation.calendarNewTask", "shortcut.view.print",
        "shortcut.edit.undo", "shortcut.edit.redo", "shortcut.edit.save",
        // Calendar
        "settings.calendar.general", "settings.calendar.defaultView",
        "settings.calendar.weekStart.hint", "settings.calendar.showCompleted",
        "settings.calendar.location", "settings.calendar.timezone", "settings.calendar.timezone.hint",
        // Focus
        "settings.focus.durations", "settings.focus.pomodoro", "settings.focus.shortBreak",
        "settings.focus.longBreak", "settings.focus.hint", "settings.focus.behavior",
        "settings.focus.autoStartBreak", "settings.focus.menuBar",
        // Habits
        "settings.habits.defaults", "settings.habits.reminderTime", "settings.habits.dailyGoal",
        "settings.habits.dailyGoal.format", "settings.habits.hint",
        // About
        "settings.about.build.format", "settings.about.license", "settings.about.license.value",
        "settings.about.license.text", "settings.about.updates", "settings.about.checkUpdates",
        "settings.about.updates.checking", "settings.about.updates.upToDate",
        "settings.about.updates.available", "settings.about.updates.failed",
        "settings.about.acknowledgements", "settings.about.acknowledgements.text",
        "settings.about.diagnostics", "settings.about.exportDiagnostics",
        "settings.about.diagnostics.privacy", "settings.about.diagnostics.saved",
        "settings.about.diagnostics.failed"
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

    func testEveryNewKeyShipsInBothLanguages() throws {
        let en = try table("en")
        let zh = try table("zh-Hans")

        for key in newKeys {
            let english = try XCTUnwrap(en[key], "missing en/\(key)")
            let chinese = try XCTUnwrap(zh[key], "missing zh-Hans/\(key)")
            XCTAssertFalse(english.trimmingCharacters(in: .whitespaces).isEmpty, "\(key) en is empty")
            XCTAssertFalse(chinese.trimmingCharacters(in: .whitespaces).isEmpty, "\(key) zh-Hans is empty")
        }
    }

    func testChineseCopyIsNotEnglishCopy() throws {
        let en = try table("en")
        let zh = try table("zh-Hans")

        for key in newKeys {
            guard let english = en[key], let chinese = zh[key] else { continue }
            XCTAssertNotEqual(
                english,
                chinese,
                "\(key) still shows English in zh-Hans: \(chinese)"
            )
        }
    }

    func testNewKeysResolveThroughTheL10nBridge() {
        for key in newKeys {
            let resolved = VeyraL10n.text(key, en: "English \(key)", zh: "中文\(key)")
            XCTAssertNotEqual(resolved, "English \(key)", "\(key) was not resolved from the catalog")
        }
    }

    func testDynamicKeysExist() throws {
        let en = try table("en")
        var dynamic: [String] = []
        for tab in SettingsTab.allCases { dynamic.append(tab.titleKey) }
        for mode in AppearanceMode.allCases { dynamic.append(mode.titleKey) }
        for size in FontSize.allCases { dynamic.append(size.titleKey) }
        for accent in AccentPalette.allCases { dynamic.append(accent.titleKey) }
        for style in NotificationStyle.allCases { dynamic.append(style.titleKey) }
        for source in BadgeSource.allCases { dynamic.append(source.titleKey) }
        for domain in ShortcutDomain.allCases { dynamic.append(domain.titleKey) }
        for view in CalendarDefaultView.allCases { dynamic.append(view.titleKey) }

        for key in dynamic {
            XCTAssertNotNil(en[key], "missing dynamic en/\(key)")
        }
    }
}
