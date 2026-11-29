import XCTest
@testable import Veyra

/// REQ-SET-003 AC-2: the default reminder values must reach `ReminderService`.
@MainActor
final class M17SettingsNotificationTests: XCTestCase {
    override func setUp() async throws {
        UserDefaults.standard.removeObject(forKey: SettingsKeys.notificationAllDayMinutes)
        UserDefaults.standard.removeObject(forKey: SettingsKeys.notificationTimedLead)
    }

    override func tearDown() async throws {
        UserDefaults.standard.removeObject(forKey: SettingsKeys.notificationAllDayMinutes)
        UserDefaults.standard.removeObject(forKey: SettingsKeys.notificationTimedLead)
    }

    func testAllDayReminderUsesConfiguredTime() throws {
        var calendar = Calendar.current
        calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        let due = try XCTUnwrap(calendar.date(
            from: DateComponents(year: 2026, month: 11, day: 29, hour: 0, minute: 0)
        ))

        UserDefaults.standard.set(8 * 60, forKey: SettingsKeys.notificationAllDayMinutes)
        let eight = try XCTUnwrap(ReminderService.fireDate(
            dueDate: due, minutesBefore: 0, isAllDay: true,
            now: .distantPast, calendar: calendar
        ))
        XCTAssertEqual(calendar.component(.hour, from: eight), 8)

        UserDefaults.standard.set(21 * 60 + 30, forKey: SettingsKeys.notificationAllDayMinutes)
        let late = try XCTUnwrap(ReminderService.fireDate(
            dueDate: due, minutesBefore: 0, isAllDay: true,
            now: .distantPast, calendar: calendar
        ))
        XCTAssertEqual(calendar.component(.hour, from: late), 21)
        XCTAssertEqual(calendar.component(.minute, from: late), 30)
    }

    func testDefaultOffsetsFollowTheLeadPreference() {
        UserDefaults.standard.set(30, forKey: SettingsKeys.notificationTimedLead)
        XCTAssertEqual(SettingsStore.defaultReminderOffsets(isAllDay: false), [30])
        XCTAssertEqual(SettingsStore.defaultReminderOffsets(isAllDay: true), [0])

        UserDefaults.standard.set(0, forKey: SettingsKeys.notificationTimedLead)
        XCTAssertEqual(SettingsStore.defaultReminderOffsets(isAllDay: false), [0])
    }

    func testAllDayHourSettingIsClamped() {
        UserDefaults.standard.set(99_999, forKey: SettingsKeys.notificationAllDayMinutes)
        XCTAssertEqual(SettingsStore.allDayReminderMinutes, 23 * 60 + 59)
        UserDefaults.standard.set(-5, forKey: SettingsKeys.notificationAllDayMinutes)
        XCTAssertEqual(SettingsStore.allDayReminderMinutes, 0)
    }
}
