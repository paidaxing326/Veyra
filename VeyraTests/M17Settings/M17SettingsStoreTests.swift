import XCTest
@testable import Veyra

/// REQ-SET-002 / REQ-SET-005: every settings key persists immediately and reset
/// touches settings only.
@MainActor
final class M17SettingsStoreTests: XCTestCase {
    override func setUp() async throws {
        clearSettings()
    }

    override func tearDown() async throws {
        clearSettings()
    }

    private func clearSettings() {
        for key in SettingsKeys.resettable + SettingsReset.shortcutOverrideKeys {
            UserDefaults.standard.removeObject(forKey: key)
        }
        UserDefaults.standard.removeObject(forKey: "AppleLanguages")
        UserDefaults.standard.removeObject(forKey: "veyra.unrelated.data")
    }

    func testDefaultsAreSensible() {
        XCTAssertEqual(SettingsStore.appearance, "system")
        XCTAssertEqual(SettingsStore.language, "system")
        XCTAssertEqual(SettingsStore.timeFormat, .twentyFour)
        XCTAssertEqual(SettingsStore.weekStart, .monday)
        XCTAssertNil(SettingsStore.defaultListProjectID)
        XCTAssertEqual(SettingsStore.accentPalette, .indigo)
        XCTAssertEqual(SettingsStore.fontScale, 1.0)
        XCTAssertEqual(SettingsStore.allDayReminderMinutes, 9 * 60)
        XCTAssertEqual(SettingsStore.timedReminderLead, 10)
        XCTAssertEqual(SettingsStore.notificationStyle, .banner)
        XCTAssertTrue(SettingsStore.notificationSoundEnabled)
        XCTAssertEqual(SettingsStore.badgeSource, .today)
        XCTAssertEqual(SettingsStore.calendarDefaultView, .month)
        XCTAssertFalse(SettingsStore.calendarShowsCompleted)
        XCTAssertEqual(SettingsStore.focusMinutes, 25)
        XCTAssertEqual(SettingsStore.shortBreakMinutes, 5)
        XCTAssertEqual(SettingsStore.longBreakMinutes, 15)
        XCTAssertTrue(SettingsStore.autoStartBreak)
        XCTAssertFalse(SettingsStore.focusMenuBarEnabled)
        XCTAssertEqual(SettingsStore.habitReminderMinutes, 9 * 60)
        XCTAssertEqual(SettingsStore.habitDailyGoal, 1)
    }

    func testValuesPersistImmediately() {
        UserDefaults.standard.set("dark", forKey: SettingsKeys.appearance)
        UserDefaults.standard.set("12", forKey: SettingsKeys.timeFormat)
        UserDefaults.standard.set("saturday", forKey: SettingsKeys.weekStart)
        UserDefaults.standard.set(480, forKey: SettingsKeys.notificationAllDayMinutes)
        UserDefaults.standard.set(30, forKey: SettingsKeys.notificationTimedLead)
        UserDefaults.standard.set("none", forKey: SettingsKeys.notificationStyle)
        UserDefaults.standard.set(false, forKey: SettingsKeys.notificationSound)
        UserDefaults.standard.set("open", forKey: SettingsKeys.notificationBadgeSource)
        UserDefaults.standard.set("week", forKey: SettingsKeys.calendarDefaultView)
        UserDefaults.standard.set(true, forKey: SettingsKeys.calendarShowCompleted)
        UserDefaults.standard.set(50, forKey: SettingsKeys.focusPomodoroMinutes)
        UserDefaults.standard.set(20, forKey: SettingsKeys.focusLongBreakMinutes)
        UserDefaults.standard.set(false, forKey: SettingsKeys.focusAutoStartBreak)
        UserDefaults.standard.set(true, forKey: SettingsKeys.focusMenuBar)
        UserDefaults.standard.set(8 * 60 + 30, forKey: SettingsKeys.habitReminderMinutes)
        UserDefaults.standard.set(3, forKey: SettingsKeys.habitDailyGoal)

        XCTAssertEqual(SettingsStore.appearance, "dark")
        XCTAssertEqual(SettingsStore.timeFormat, .twelve)
        XCTAssertEqual(SettingsStore.weekStart, .saturday)
        XCTAssertEqual(SettingsStore.allDayReminderMinutes, 480)
        XCTAssertEqual(SettingsStore.timedReminderLead, 30)
        XCTAssertEqual(SettingsStore.notificationStyle, .none)
        XCTAssertFalse(SettingsStore.notificationSoundEnabled)
        XCTAssertEqual(SettingsStore.badgeSource, .open)
        XCTAssertEqual(SettingsStore.calendarDefaultView, .week)
        XCTAssertTrue(SettingsStore.calendarShowsCompleted)
        XCTAssertEqual(SettingsStore.focusMinutes, 50)
        XCTAssertEqual(SettingsStore.longBreakMinutes, 20)
        XCTAssertFalse(SettingsStore.autoStartBreak)
        XCTAssertTrue(SettingsStore.focusMenuBarEnabled)
        XCTAssertEqual(SettingsStore.habitReminderMinutes, 8 * 60 + 30)
        XCTAssertEqual(SettingsStore.habitDailyGoal, 3)
    }

    func testDefaultListProjectID() {
        let id = UUID()
        UserDefaults.standard.set(id.uuidString, forKey: SettingsKeys.defaultList)
        XCTAssertEqual(SettingsStore.defaultListProjectID, id)

        UserDefaults.standard.set("not-a-uuid", forKey: SettingsKeys.defaultList)
        XCTAssertNil(SettingsStore.defaultListProjectID)
    }

    func testFontScale() {
        UserDefaults.standard.set("small", forKey: SettingsKeys.fontSize)
        XCTAssertEqual(SettingsStore.fontScale, 0.9)
        UserDefaults.standard.set("large", forKey: SettingsKeys.fontSize)
        XCTAssertEqual(SettingsStore.fontScale, 1.1)
        UserDefaults.standard.set("standard", forKey: SettingsKeys.fontSize)
        XCTAssertEqual(SettingsStore.fontScale, 1.0)
    }

    func testCalendarUsesWeekStartPreference() {
        UserDefaults.standard.set("saturday", forKey: SettingsKeys.weekStart)
        XCTAssertEqual(Calendar.veyraCurrent.firstWeekday, 7)
        UserDefaults.standard.set("sunday", forKey: SettingsKeys.weekStart)
        XCTAssertEqual(Calendar.veyraCurrent.firstWeekday, 1)
        UserDefaults.standard.set("monday", forKey: SettingsKeys.weekStart)
        XCTAssertEqual(Calendar.veyraCurrent.firstWeekday, 2)
    }

    func testResetRemovesSettingsButKeepsShortcutsAndData() {
        UserDefaults.standard.set("dark", forKey: SettingsKeys.appearance)
        UserDefaults.standard.set(50, forKey: SettingsKeys.focusPomodoroMinutes)
        UserDefaults.standard.set("open", forKey: SettingsKeys.notificationBadgeSource)
        UserDefaults.standard.set("cmd+shift+9", forKey: SettingsKeys.shortcut("task.newTask"))
        UserDefaults.standard.set("keep-me", forKey: "veyra.unrelated.data")
        UserDefaults.standard.set(["zh-Hans"], forKey: "AppleLanguages")

        SettingsReset.restoreDefaults(includeShortcuts: false)

        XCTAssertEqual(SettingsStore.appearance, "system")
        XCTAssertEqual(SettingsStore.focusMinutes, 25)
        XCTAssertEqual(SettingsStore.badgeSource, .today)
        XCTAssertEqual(
            UserDefaults.standard.string(forKey: SettingsKeys.shortcut("task.newTask")),
            "cmd+shift+9",
            "reset must not clear shortcut overrides"
        )
        XCTAssertEqual(UserDefaults.standard.string(forKey: "veyra.unrelated.data"), "keep-me")
        XCTAssertNil(UserDefaults.standard.string(forKey: "AppleLanguages"))
    }

    func testResetIncludingShortcuts() {
        UserDefaults.standard.set("cmd+shift+9", forKey: SettingsKeys.shortcut("task.newTask"))
        UserDefaults.standard.set("cmd+shift+8", forKey: SettingsKeys.shortcut("task.deleteTask"))

        SettingsReset.restoreDefaults(includeShortcuts: true)

        XCTAssertNil(UserDefaults.standard.string(forKey: SettingsKeys.shortcut("task.newTask")))
        XCTAssertNil(UserDefaults.standard.string(forKey: SettingsKeys.shortcut("task.deleteTask")))
    }

    func testEveryKeyUsesTheSettingsNamespace() {
        for key in SettingsKeys.resettable {
            XCTAssertTrue(key.hasPrefix("veyra.settings."), "\(key) is outside the namespace")
        }
        for entry in ShortcutCatalog.entries {
            XCTAssertTrue(
                SettingsKeys.shortcut(entry.id).hasPrefix("veyra.settings.shortcuts."),
                "\(entry.id) is outside the namespace"
            )
        }
    }
}
