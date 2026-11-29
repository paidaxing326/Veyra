import XCTest
@testable import Veyra

/// REQ-SET-005 / focus settings: the settings page writes through
/// `FocusTimerCenter`, whose properties persist immediately.
@MainActor
final class M17SettingsFocusTests: XCTestCase {
    override func setUp() async throws {
        clearFocusKeys()
    }

    override func tearDown() async throws {
        clearFocusKeys()
    }

    private func clearFocusKeys() {
        for key in [
            SettingsKeys.focusPomodoroMinutes,
            SettingsKeys.focusShortBreakMinutes,
            SettingsKeys.focusLongBreakMinutes,
            SettingsKeys.focusAutoStartBreak,
            SettingsKeys.focusMenuBar
        ] {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }

    func testTimerPropertiesPersistImmediately() {
        let timer = FocusTimerCenter.shared
        timer.focusMinutes = 45
        timer.breakMinutes = 10
        timer.longBreakMinutes = 30
        timer.autoStartBreak = false
        timer.menuBarEnabled = true

        XCTAssertEqual(UserDefaults.standard.integer(forKey: SettingsKeys.focusPomodoroMinutes), 45)
        XCTAssertEqual(UserDefaults.standard.integer(forKey: SettingsKeys.focusShortBreakMinutes), 10)
        XCTAssertEqual(UserDefaults.standard.integer(forKey: SettingsKeys.focusLongBreakMinutes), 30)
        XCTAssertFalse(UserDefaults.standard.bool(forKey: SettingsKeys.focusAutoStartBreak))
        XCTAssertTrue(UserDefaults.standard.bool(forKey: SettingsKeys.focusMenuBar))

        timer.menuBarEnabled = false
    }

    func testSettingsReadBackTheSameValues() {
        UserDefaults.standard.set(40, forKey: SettingsKeys.focusPomodoroMinutes)
        UserDefaults.standard.set(15, forKey: SettingsKeys.focusShortBreakMinutes)
        UserDefaults.standard.set(25, forKey: SettingsKeys.focusLongBreakMinutes)
        UserDefaults.standard.set(false, forKey: SettingsKeys.focusAutoStartBreak)

        XCTAssertEqual(SettingsStore.focusMinutes, 40)
        XCTAssertEqual(SettingsStore.shortBreakMinutes, 15)
        XCTAssertEqual(SettingsStore.longBreakMinutes, 25)
        XCTAssertFalse(SettingsStore.autoStartBreak)
    }
}
