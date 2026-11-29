import Foundation
import SwiftUI
import AppKit
import UserNotifications

// MARK: - Keys

/// Every settings key. New keys must use the `veyra.settings.*` namespace and be
/// documented in `docs/M17_SETTINGS.md`.
enum SettingsKeys {
    static let appearance = "veyra.settings.appearance"
    static let language = "veyra.settings.language"
    static let timeFormat = "veyra.settings.timeFormat"
    static let weekStart = "veyra.settings.weekStart"
    static let defaultList = "veyra.settings.defaultList"

    static let accent = "veyra.settings.accent"
    static let fontSize = "veyra.settings.fontSize"

    static let notificationAllDayMinutes = "veyra.settings.notification.allDayMinutes"
    static let notificationTimedLead = "veyra.settings.notification.timedLeadMinutes"
    static let notificationStyle = "veyra.settings.notification.style"
    static let notificationSound = "veyra.settings.notification.sound"
    static let notificationBadgeSource = "veyra.settings.notification.badgeSource"

    static let calendarDefaultView = "veyra.settings.calendar.defaultView"
    static let calendarShowCompleted = "veyra.settings.calendar.showCompleted"

    static let focusPomodoroMinutes = "veyra.settings.focus.pomodoroMinutes"
    static let focusShortBreakMinutes = "veyra.settings.focus.shortBreakMinutes"
    static let focusLongBreakMinutes = "veyra.settings.focus.longBreakMinutes"
    static let focusAutoStartBreak = "veyra.settings.focus.autoStartBreak"
    static let focusMenuBar = "veyra.settings.focus.menuBar"

    static let habitReminderMinutes = "veyra.settings.habit.reminderMinutes"
    static let habitDailyGoal = "veyra.settings.habit.dailyGoal"

    static let selectedTab = "veyra.settings.selectedTab"

    static let shortcutPrefix = "veyra.settings.shortcuts."
    static let shortcutRevision = "veyra.settings.shortcuts.revision"

    static func shortcut(_ id: String) -> String {
        shortcutPrefix + id
    }

    /// Keys removed by "Restore Default Settings". Shortcut overrides are kept
    /// unless the caller explicitly includes them (REQ-SET-005 AC-1).
    static var resettable: [String] {
        [
            appearance, language, timeFormat, weekStart, defaultList,
            accent, fontSize,
            notificationAllDayMinutes, notificationTimedLead, notificationStyle,
            notificationSound, notificationBadgeSource,
            calendarDefaultView, calendarShowCompleted,
            focusPomodoroMinutes, focusShortBreakMinutes, focusLongBreakMinutes,
            focusAutoStartBreak, focusMenuBar,
            habitReminderMinutes, habitDailyGoal,
            selectedTab
        ]
    }
}

// MARK: - Raw values

enum SettingsStore {
    static var defaults: UserDefaults { .standard }

    static func string(_ key: String, fallback: String) -> String {
        defaults.string(forKey: key) ?? fallback
    }

    static func integer(_ key: String, fallback: Int) -> Int {
        defaults.object(forKey: key) == nil ? fallback : defaults.integer(forKey: key)
    }

    static func bool(_ key: String, fallback: Bool) -> Bool {
        defaults.object(forKey: key) == nil ? fallback : defaults.bool(forKey: key)
    }

    // MARK: General

    static var appearance: String { string(SettingsKeys.appearance, fallback: "system") }
    static var language: String { string(SettingsKeys.language, fallback: "system") }
    static var timeFormat: TimeFormat {
        TimeFormat(rawValue: string(SettingsKeys.timeFormat, fallback: "24")) ?? .twentyFour
    }
    static var weekStart: WeekStart {
        WeekStart(rawValue: string(SettingsKeys.weekStart, fallback: "monday")) ?? .monday
    }
    static var defaultListProjectID: UUID? {
        guard let raw = defaults.string(forKey: SettingsKeys.defaultList),
              let id = UUID(uuidString: raw) else { return nil }
        return id
    }

    // MARK: Appearance

    static var accentPalette: AccentPalette {
        AccentPalette(rawValue: string(SettingsKeys.accent, fallback: "indigo")) ?? .indigo
    }
    static var fontScale: CGFloat {
        switch string(SettingsKeys.fontSize, fallback: "standard") {
        case "small": 0.9
        case "large": 1.1
        default: 1.0
        }
    }

    // MARK: Notifications

    static var allDayReminderMinutes: Int {
        min(23 * 60 + 59, max(0, integer(SettingsKeys.notificationAllDayMinutes, fallback: 9 * 60)))
    }
    static var timedReminderLead: Int {
        max(0, integer(SettingsKeys.notificationTimedLead, fallback: 10))
    }
    static var notificationStyle: NotificationStyle {
        NotificationStyle(rawValue: string(SettingsKeys.notificationStyle, fallback: "banner")) ?? .banner
    }
    static var notificationSoundEnabled: Bool {
        bool(SettingsKeys.notificationSound, fallback: true)
    }
    static var badgeSource: BadgeSource {
        BadgeSource(rawValue: string(SettingsKeys.notificationBadgeSource, fallback: "today")) ?? .today
    }

    /// Offsets applied to a freshly created task that has a due date but no
    /// explicitly chosen reminder.
    static func defaultReminderOffsets(isAllDay: Bool) -> [Int] {
        [isAllDay ? 0 : timedReminderLead]
    }

    // MARK: Calendar

    static var calendarDefaultView: CalendarDefaultView {
        CalendarDefaultView(rawValue: string(SettingsKeys.calendarDefaultView, fallback: "month")) ?? .month
    }
    static var calendarShowsCompleted: Bool {
        bool(SettingsKeys.calendarShowCompleted, fallback: false)
    }

    // MARK: Focus

    static var focusMinutes: Int { max(1, integer(SettingsKeys.focusPomodoroMinutes, fallback: 25)) }
    static var shortBreakMinutes: Int { max(1, integer(SettingsKeys.focusShortBreakMinutes, fallback: 5)) }
    static var longBreakMinutes: Int { max(1, integer(SettingsKeys.focusLongBreakMinutes, fallback: 15)) }
    static var autoStartBreak: Bool { bool(SettingsKeys.focusAutoStartBreak, fallback: true) }
    static var focusMenuBarEnabled: Bool { bool(SettingsKeys.focusMenuBar, fallback: false) }

    // MARK: Habits

    static var habitReminderMinutes: Int {
        min(23 * 60 + 59, max(0, integer(SettingsKeys.habitReminderMinutes, fallback: 9 * 60)))
    }
    static var habitDailyGoal: Int {
        max(1, integer(SettingsKeys.habitDailyGoal, fallback: 1))
    }
}

// MARK: - Enums

enum TimeFormat: String, CaseIterable, Identifiable, Sendable {
    case twelve = "12"
    case twentyFour = "24"

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .twelve: "settings.timeFormat.12"
        case .twentyFour: "settings.timeFormat.24"
        }
    }
}

enum WeekStart: String, CaseIterable, Identifiable, Sendable {
    case sunday
    case monday
    case saturday

    var id: String { rawValue }

    /// `Calendar` weekday index (1 = Sunday).
    var weekday: Int {
        switch self {
        case .sunday: 1
        case .monday: 2
        case .saturday: 7
        }
    }

    var titleKey: String { "settings.weekStart.\(rawValue)" }
}

enum AppearanceMode: String, CaseIterable, Identifiable, Sendable {
    case system
    case light
    case dark

    var id: String { rawValue }
    var colorScheme: ColorScheme? {
        switch self {
        case .light: .light
        case .dark: .dark
        case .system: nil
        }
    }
    var titleKey: String { "settings.appearance.\(rawValue)" }
}

enum FontSize: String, CaseIterable, Identifiable, Sendable {
    case small
    case standard
    case large

    var id: String { rawValue }
    var titleKey: String { "settings.appearance.fontSize.\(rawValue)" }
    var scale: CGFloat {
        switch self {
        case .small: 0.9
        case .standard: 1
        case .large: 1.1
        }
    }
}

enum NotificationStyle: String, CaseIterable, Identifiable, Sendable {
    /// macOS decides whether a notification is presented as a banner or an alert in
    /// System Settings → Notifications; the app can only opt in or out.
    case banner
    case none

    var id: String { rawValue }
    var titleKey: String { "settings.notifications.style.\(rawValue)" }
}

enum NotificationTestAvailability {
    static func canSend(_ status: UNAuthorizationStatus) -> Bool {
        switch status {
        case .authorized, .provisional, .ephemeral: true
        default: false
        }
    }
}

enum BadgeSource: String, CaseIterable, Identifiable, Sendable {
    case today
    case open
    case none

    var id: String { rawValue }
    var titleKey: String { "settings.notifications.badge.\(rawValue)" }
}

enum CalendarDefaultView: String, CaseIterable, Identifiable, Sendable {
    case month
    case week
    case day
    case agenda

    var id: String { rawValue }

    var calendarMode: CalendarMode {
        switch self {
        case .month: .month
        case .week: .week
        case .day: .day
        case .agenda: .agenda
        }
    }

    var titleKey: String { "calendar.mode.\(rawValue)" }
}

// MARK: - Reset

enum SettingsReset {
    /// Removes every settings value without touching the SwiftData store or
    /// shortcut overrides (REQ-SET-005 AC-1).
    static func restoreDefaults(includeShortcuts: Bool = false) {
        for key in SettingsKeys.resettable {
            UserDefaults.standard.removeObject(forKey: key)
        }
        if includeShortcuts {
            for entry in ShortcutCatalog.entries {
                UserDefaults.standard.removeObject(forKey: SettingsKeys.shortcut(entry.id))
            }
            UserDefaults.standard.removeObject(forKey: SettingsKeys.shortcutRevision)
        }
        // A custom language writes AppleLanguages; restoring defaults clears it.
        UserDefaults.standard.removeObject(forKey: "AppleLanguages")
        UserDefaults.standard.synchronize()
    }

    static var shortcutOverrideKeys: [String] {
        ShortcutCatalog.entries.map { SettingsKeys.shortcut($0.id) }
    }
}

// MARK: - Calendar

extension Calendar {
    /// The current calendar with the user's week-start preference applied. Used by
    /// every month/week grid in `CalendarView` (REQ-SET-002 AC-3).
    static var veyraCurrent: Calendar {
        var calendar = Calendar.current
        calendar.firstWeekday = SettingsStore.weekStart.weekday
        return calendar
    }
}

// MARK: - Date formatting

enum VeyraDateFormatting {
    static func time(_ date: Date, format: TimeFormat = SettingsStore.timeFormat) -> String {
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.dateFormat = format == .twelve ? "h:mm a" : "HH:mm"
        return formatter.string(from: date)
    }

    static func dateTime(_ date: Date, format: TimeFormat = SettingsStore.timeFormat) -> String {
        let day = date.formatted(date: .abbreviated, time: .omitted)
        return "\(day) \(time(date, format: format))"
    }
}

// MARK: - Accent palette

/// Six accents. The light variants are dark enough that white labels on a filled
/// button meet WCAG AA; the dark variants are bright enough against the dark window
/// background. `M17AccentContrastTests` pins both numbers.
enum AccentPalette: String, CaseIterable, Identifiable, Sendable {
    case indigo
    case blue
    case teal
    case green
    case orange
    case pink

    var id: String { rawValue }

    var lightHex: String {
        switch self {
        case .indigo: "#5B5BD6"
        case .blue: "#0071E3"
        case .teal: "#0E7490"
        case .green: "#1E7B34"
        case .orange: "#A14000"
        case .pink: "#C4003C"
        }
    }

    var darkHex: String {
        switch self {
        case .indigo: "#8B8BF0"
        case .blue: "#409CFF"
        case .teal: "#22D3EE"
        case .green: "#4ADE80"
        case .orange: "#FDBA74"
        case .pink: "#FB7185"
        }
    }

    var titleKey: String { "settings.appearance.accent.\(rawValue)" }

    var color: Color {
        Color.veyraAdaptive(lightHex: lightHex, darkHex: darkHex)
    }
}

// MARK: - Dock badge

@MainActor
enum DockBadge {
    static func update(tasks: [TaskItem], source: BadgeSource = SettingsStore.badgeSource) {
        NSApp.dockTile.badgeLabel = label(for: count(tasks: tasks, source: source))
    }

    /// `today` counts active tasks due at or before the end of today, so overdue
    /// tasks are included (REQ-UX-001 / Sprint M1.6-D §3.5.2).
    static func count(tasks: [TaskItem], source: BadgeSource = SettingsStore.badgeSource) -> Int {
        switch source {
        case .none:
            return 0
        case .today:
            let calendar = Calendar.current
            let endOfToday = calendar.date(
                byAdding: .day,
                value: 1,
                to: calendar.startOfDay(for: .now)
            ) ?? .now
            return tasks.filter { task in
                guard isActive(task), let due = task.dueDate else { return false }
                return due < endOfToday
            }.count
        case .open:
            return tasks.filter(isActive).count
        }
    }

    /// Dock badges stop at `99+`; zero hides the badge entirely.
    static func label(for count: Int) -> String? {
        guard count > 0 else { return nil }
        return count > 99 ? "99+" : String(count)
    }

    private static func isActive(_ task: TaskItem) -> Bool {
        !task.isCompleted && !task.isTrashed && task.status != .wontDo
    }
}

// MARK: - Diagnostics

/// REQ-SET-005 AC-3: the exported log contains environment and settings metadata
/// only. It never includes task titles, notes, project names or attachment paths.
enum SettingsDiagnostics {
    struct Input {
        var appVersion: String
        var build: String
        var systemVersion: String
        var localeIdentifier: String
        var taskCount: Int
        var projectCount: Int
        var notificationStatus: String
    }

    @MainActor
    static func currentInput(model: AppModel?) -> Input {
        let info = Bundle.main.infoDictionary
        return Input(
            appVersion: info?["CFBundleShortVersionString"] as? String ?? "0.1.0",
            build: info?["CFBundleVersion"] as? String ?? "1",
            systemVersion: ProcessInfo.processInfo.operatingSystemVersionString,
            localeIdentifier: Locale.current.identifier,
            taskCount: model?.tasks.count ?? 0,
            projectCount: model?.projects.count ?? 0,
            notificationStatus: model.map { statusName($0.notificationStatus) } ?? "unknown"
        )
    }

    static func report(_ input: Input) -> String {
        var lines: [String] = []
        lines.append("Veyra diagnostics")
        lines.append("generated: \(ISO8601DateFormatter().string(from: .now))")
        lines.append("version: \(input.appVersion) (\(input.build))")
        lines.append("system: \(input.systemVersion)")
        lines.append("locale: \(input.localeIdentifier)")
        lines.append("notificationPermission: \(input.notificationStatus)")
        lines.append("taskCount: \(input.taskCount)")
        lines.append("projectCount: \(input.projectCount)")
        lines.append("settings:")
        lines.append("  appearance: \(SettingsStore.appearance)")
        lines.append("  accent: \(SettingsStore.accentPalette.rawValue)")
        lines.append("  fontSize: \(SettingsStore.string(SettingsKeys.fontSize, fallback: "standard"))")
        lines.append("  language: \(SettingsStore.language)")
        lines.append("  timeFormat: \(SettingsStore.timeFormat.rawValue)")
        lines.append("  weekStart: \(SettingsStore.weekStart.rawValue)")
        lines.append("  notificationStyle: \(SettingsStore.notificationStyle.rawValue)")
        lines.append("  badgeSource: \(SettingsStore.badgeSource.rawValue)")
        lines.append("  calendarDefaultView: \(SettingsStore.calendarDefaultView.rawValue)")
        lines.append("  focusPomodoroMinutes: \(SettingsStore.focusMinutes)")
        lines.append("noTaskContent: true")
        return lines.joined(separator: "\n")
    }

    @MainActor
    static func report(model: AppModel?) -> String {
        report(currentInput(model: model))
    }

    /// Writes the report to a user-chosen location. Returns `nil` when cancelled.
    @MainActor
    static func export(model: AppModel?) -> URL? {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "Veyra-diagnostics.txt"
        panel.allowedContentTypes = [.plainText]
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        do {
            try report(model: model).write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            return nil
        }
    }

    private static func statusName(_ status: UNAuthorizationStatus) -> String {
        switch status {
        case .authorized, .provisional, .ephemeral: "authorized"
        case .denied: "denied"
        case .notDetermined: "notDetermined"
        @unknown default: "unknown"
        }
    }
}

// MARK: - Update check

/// Update check is best-effort: a failure never blocks the About page
/// (REQ-SET-005). The feed URL is optional and defaults to a local placeholder.
enum UpdateChecker {
    enum Outcome: Equatable {
        case upToDate
        case available(String)
        case failed
    }

    static var feedURL: URL? {
        (Bundle.main.infoDictionary?["VEYRA_UPDATE_FEED_URL"] as? String)
            .flatMap(URL.init(string:))
    }

    static func check() async -> Outcome {
        guard let url = feedURL else { return .failed }
        var request = URLRequest(url: url)
        request.timeoutInterval = 5
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                return .failed
            }
            let text = String(decoding: data, as: UTF8.self)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { return .failed }
            let current = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1.0"
            if text.compare(current, options: .numeric) == .orderedDescending {
                return .available(text)
            }
            return .upToDate
        } catch {
            return .failed
        }
    }
}
