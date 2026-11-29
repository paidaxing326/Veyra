import Foundation
import UserNotifications

/// Schedules and cancels local reminders through `UNUserNotificationCenter`.
///
/// Two identifier shapes exist, and they are deliberately compatible:
///
/// - legacy single reminder: `task.<uuid>.<occurrenceIndex>`
/// - multi reminder:        `task.<uuid>.<occurrenceIndex>.r<offsetMinutes>`
///
/// Both start with `task.<uuid>.<occurrenceIndex>`, so `cancel(taskID:occurrenceIndex:)`
/// clears either shape and `cancelAll(taskID:)` clears every occurrence.
@MainActor
final class ReminderService {
    static let shared = ReminderService()

    /// Legacy default hour for all-day reminders (09:00 local). The actual value
    /// comes from `veyra.settings.notification.allDayMinutes`.
    static let allDayHour = 9

    private let center = UNUserNotificationCenter.current()
    private let calendar = Calendar.current

    /// Identifiers scheduled during this session, keyed by `task.<uuid>.<occurrence>`.
    /// Lets `cancel(taskID:occurrenceIndex:)` remove multi-reminder requests
    /// synchronously instead of racing an async query.
    private var scheduledIdentifiers: [String: Set<String>] = [:]

    private init() {}

    // MARK: - Authorization

    func authorizationStatus() async -> UNAuthorizationStatus {
        await center.notificationSettings().authorizationStatus
    }

    /// Requests permission only when it has not been decided yet. Returns `true` when
    /// notifications may be scheduled.
    func requestAuthorization() async -> Bool {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional:
            return true
        case .denied:
            return false
        default:
            return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        }
    }

    // MARK: - Fire date math

    /// The absolute moment a reminder fires.
    ///
    /// All-day tasks anchor to 09:00 local time; timed tasks anchor to the due date.
    /// Returns `nil` when the fire moment is not in the future.
    static func fireDate(
        dueDate: Date,
        minutesBefore: Int,
        isAllDay: Bool,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> Date? {
        guard minutesBefore >= 0 else { return nil }

        let anchor: Date
        if isAllDay {
            var components = calendar.dateComponents([.year, .month, .day], from: dueDate)
            let configuredMinutes = SettingsStore.allDayReminderMinutes
            components.hour = configuredMinutes / 60
            components.minute = configuredMinutes % 60
            components.second = 0
            anchor = calendar.date(from: components) ?? dueDate
        } else {
            anchor = dueDate
        }

        let fireDate = calendar.date(byAdding: .minute, value: -minutesBefore, to: anchor) ?? anchor
        return fireDate > now ? fireDate : nil
    }

    // MARK: - Scheduling

    /// Legacy single-reminder scheduling. Kept for M1.2 call sites and tests.
    func schedule(
        taskID: UUID,
        title: String,
        dueDate: Date,
        minutesBefore: Int,
        isAllDay: Bool,
        occurrenceIndex: Int
    ) async {
        await schedule(
            taskID: taskID,
            title: title,
            dueDate: dueDate,
            offsets: [minutesBefore],
            isAllDay: isAllDay,
            occurrenceIndex: occurrenceIndex,
            legacyIdentifier: true
        )
    }

    /// Schedules one notification per offset and replaces every previously pending
    /// request for this task + occurrence.
    func schedule(
        taskID: UUID,
        title: String,
        dueDate: Date,
        offsets: [Int],
        isAllDay: Bool,
        occurrenceIndex: Int
    ) async {
        await schedule(
            taskID: taskID,
            title: title,
            dueDate: dueDate,
            offsets: offsets,
            isAllDay: isAllDay,
            occurrenceIndex: occurrenceIndex,
            legacyIdentifier: false
        )
    }

    /// Schedules every reminder of a task in one pass.
    func schedule(
        taskID: UUID,
        title: String,
        dueDate: Date,
        offsets: [Int],
        isAllDay: Bool,
        occurrenceIndex: Int,
        legacyIdentifier: Bool
    ) async {
        let base = baseIdentifier(taskID: taskID, occurrenceIndex: occurrenceIndex)

        // Style "none" is an explicit opt-out: nothing is scheduled and any
        // previously pending request for this occurrence is cleared.
        guard SettingsStore.notificationStyle != .none else {
            await removePending(forBase: base)
            return
        }

        let uniqueOffsets = Array(Set(offsets.filter { $0 >= 0 })).sorted()
        await removePending(forBase: base)

        guard !uniqueOffsets.isEmpty else { return }

        for offset in uniqueOffsets {
            guard let fireDate = Self.fireDate(
                dueDate: dueDate,
                minutesBefore: offset,
                isAllDay: isAllDay
            ) else { continue }

            let content = UNMutableNotificationContent()
            content.title = title
            content.body = String(
                localized: "notification.body \(dueDate.formatted(date: .abbreviated, time: .omitted))"
            )
            content.sound = SettingsStore.notificationSoundEnabled ? .default : nil
            content.userInfo = [
                "taskID": taskID.uuidString,
                "occurrenceIndex": occurrenceIndex,
                "offsetMinutes": offset
            ]

            let triggerComponents = calendar.dateComponents(
                [.year, .month, .day, .hour, .minute, .second],
                from: fireDate
            )
            let trigger = UNCalendarNotificationTrigger(dateMatching: triggerComponents, repeats: false)
            let identifier = legacyIdentifier
                ? base
                : offsetIdentifier(taskID: taskID, occurrenceIndex: occurrenceIndex, offset: offset)
            let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
            try? await center.add(request)
            scheduledIdentifiers[base, default: []].insert(identifier)
        }
    }

    /// Sends a one-shot notification so the user can verify permission and style.
    /// Returns `false` when the system rejects it (for example no permission).
    func scheduleTest() async -> Bool {
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .authorized
                || settings.authorizationStatus == .provisional else {
            return false
        }

        let content = UNMutableNotificationContent()
        content.title = String(localized: "settings.notifications.test.title")
        content.body = String(localized: "settings.notifications.test.body")
        content.sound = SettingsStore.notificationSoundEnabled ? .default : nil

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let request = UNNotificationRequest(
            identifier: "veyra.test.\(UUID().uuidString)",
            content: content,
            trigger: trigger
        )
        do {
            try await center.add(request)
            return true
        } catch {
            return false
        }
    }

    // MARK: - Cancelling

    /// Removes every pending request for one occurrence (legacy and multi shapes).
    ///
    /// The identifiers known from this session are removed synchronously; a sweep
    /// cleans up anything scheduled by a previous launch.
    func cancel(taskID: UUID, occurrenceIndex: Int) {
        let base = baseIdentifier(taskID: taskID, occurrenceIndex: occurrenceIndex)
        var identifiers = [base]
        identifiers.append(contentsOf: scheduledIdentifiers[base] ?? [])
        scheduledIdentifiers[base] = nil
        center.removePendingNotificationRequests(withIdentifiers: identifiers)

        Task { @MainActor in
            await self.removePending(forBase: base)
        }
    }

    /// Removes every pending request for a task, across all occurrences.
    func cancelAll(taskID: UUID) async {
        scheduledIdentifiers = scheduledIdentifiers.filter { key, _ in
            !key.hasPrefix("task.\(taskID.uuidString).")
        }
        await removePending(withPrefix: "task.\(taskID.uuidString).")
    }

    /// Removes one occurrence's base identifier plus every `...r<offset>` variant.
    private func removePending(forBase base: String) async {
        let requests = await center.pendingNotificationRequests()
        let identifiers = requests
            .map(\.identifier)
            .filter { $0 == base || $0.hasPrefix(base + ".") }
        guard !identifiers.isEmpty else { return }
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
    }

    private func removePending(withPrefix prefix: String) async {
        let requests = await center.pendingNotificationRequests()
        let identifiers = requests
            .map(\.identifier)
            .filter { $0 == prefix || $0.hasPrefix(prefix) }
        guard !identifiers.isEmpty else { return }
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
    }

    // MARK: - Identifiers

    static func baseIdentifier(taskID: UUID, occurrenceIndex: Int) -> String {
        "task.\(taskID.uuidString).\(occurrenceIndex)"
    }

    static func offsetIdentifier(taskID: UUID, occurrenceIndex: Int, offset: Int) -> String {
        "\(baseIdentifier(taskID: taskID, occurrenceIndex: occurrenceIndex)).r\(offset)"
    }

    private func baseIdentifier(taskID: UUID, occurrenceIndex: Int) -> String {
        Self.baseIdentifier(taskID: taskID, occurrenceIndex: occurrenceIndex)
    }

    private func offsetIdentifier(taskID: UUID, occurrenceIndex: Int, offset: Int) -> String {
        Self.offsetIdentifier(taskID: taskID, occurrenceIndex: occurrenceIndex, offset: offset)
    }
}
