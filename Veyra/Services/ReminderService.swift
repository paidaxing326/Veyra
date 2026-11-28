import Foundation
import UserNotifications

/// Schedules and cancels local reminders through `UNUserNotificationCenter`.
///
/// Notification identifiers are stable (`task.<uuid>.<occurrenceIndex>`), so replacing a
/// request for the same task simply overwrites the previous one.
@MainActor
final class ReminderService {
    static let shared = ReminderService()

    private let center = UNUserNotificationCenter.current()
    private let calendar = Calendar.current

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

    // MARK: - Scheduling

    func schedule(
        taskID: UUID,
        title: String,
        dueDate: Date,
        minutesBefore: Int,
        isAllDay: Bool,
        occurrenceIndex: Int
    ) async {
        guard minutesBefore >= 0 else { return }

        let fireDate: Date
        if isAllDay {
            var components = calendar.dateComponents([.year, .month, .day], from: dueDate)
            components.hour = 9
            components.minute = 0
            components.second = 0
            let nine = calendar.date(from: components) ?? dueDate
            fireDate = calendar.date(byAdding: .minute, value: -minutesBefore, to: nine) ?? nine
        } else {
            fireDate = calendar.date(byAdding: .minute, value: -minutesBefore, to: dueDate) ?? dueDate
        }

        guard fireDate > .now else { return }

        let content = UNMutableNotificationContent()
        content.title = title
        content.body = String(
            localized: "notification.body \(dueDate.formatted(date: .abbreviated, time: .omitted))"
        )
        content.sound = .default
        content.userInfo = ["taskID": taskID.uuidString]

        let triggerComponents = calendar.dateComponents(
            [.year, .month, .day, .hour, .minute, .second],
            from: fireDate
        )
        let trigger = UNCalendarNotificationTrigger(dateMatching: triggerComponents, repeats: false)
        let request = UNNotificationRequest(
            identifier: identifier(taskID: taskID, occurrenceIndex: occurrenceIndex),
            content: content,
            trigger: trigger
        )

        try? await center.add(request)
    }

    func cancel(taskID: UUID, occurrenceIndex: Int) {
        center.removePendingNotificationRequests(
            withIdentifiers: [identifier(taskID: taskID, occurrenceIndex: occurrenceIndex)]
        )
    }

    func cancelAll(taskID: UUID) async {
        let prefix = "task.\(taskID.uuidString)."
        let requests = await center.pendingNotificationRequests()
        let identifiers = requests.map(\.identifier).filter { $0.hasPrefix(prefix) }
        guard !identifiers.isEmpty else { return }
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
    }

    private func identifier(taskID: UUID, occurrenceIndex: Int) -> String {
        "task.\(taskID.uuidString).\(occurrenceIndex)"
    }
}
