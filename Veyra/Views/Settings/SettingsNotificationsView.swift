import SwiftUI
import AppKit
import UserNotifications

struct SettingsNotificationsView: View {
    @EnvironmentObject private var model: AppModel

    @AppStorage(SettingsKeys.notificationAllDayMinutes) private var allDayMinutes = 9 * 60
    @AppStorage(SettingsKeys.notificationTimedLead) private var timedLead = 10
    @AppStorage(SettingsKeys.notificationStyle) private var styleRaw = "banner"
    @AppStorage(SettingsKeys.notificationSound) private var soundEnabled = true
    @AppStorage(SettingsKeys.notificationBadgeSource) private var badgeRaw = "today"

    @State private var testResult: TestResult?

    private enum TestResult {
        case sent
        case failed
    }

    private var isDenied: Bool { model.notificationStatus == .denied }

    private var statusText: String {
        switch model.notificationStatus {
        case .authorized, .provisional, .ephemeral:
            String(localized: "settings.notifications.status.authorized")
        case .denied:
            String(localized: "settings.notifications.status.denied")
        default:
            String(localized: "settings.notifications.status.notDetermined")
        }
    }

    private var statusColor: Color {
        switch model.notificationStatus {
        case .authorized, .provisional, .ephemeral: .green
        case .denied: .red
        default: .orange
        }
    }

    var body: some View {
        SettingsPageLayout(titleKey: "settings.tab.notifications") {
            SettingsCard("settings.notifications.permission") {
                HStack(spacing: 8) {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 8, height: 8)
                    Text(statusText)
                        .font(.system(size: 12))
                    Spacer()
                }

                HStack {
                    if model.notificationStatus == .notDetermined {
                        Button("settings.notifications.enable") {
                            Task { await model.requestNotificationPermission() }
                        }
                    }

                    Button("settings.notifications.openSystemSettings") {
                        openSystemSettings()
                    }
                }
                .controlSize(.small)

                if isDenied {
                    Label("settings.notifications.deniedHint", systemImage: "exclamationmark.triangle")
                        .font(.system(size: 10))
                        .foregroundStyle(.red)
                }
            }

            SettingsCard("settings.notifications.defaults") {
                SettingsRow("settings.notifications.allDayTime") {
                    DatePicker(
                        "",
                        selection: allDayTime,
                        displayedComponents: .hourAndMinute
                    )
                    .labelsHidden()
                    .datePickerStyle(.compact)
                }

                SettingsRow("settings.notifications.timedLead", hintKey: "settings.notifications.timedLead.hint") {
                    Picker("", selection: $timedLead) {
                        Text("settings.notifications.lead.atTime").tag(0)
                        Text("settings.notifications.lead.10min").tag(10)
                        Text("settings.notifications.lead.30min").tag(30)
                        Text("settings.notifications.lead.1hour").tag(60)
                        Text("settings.notifications.lead.1day").tag(1_440)
                    }
                    .labelsHidden()
                    .frame(width: 150)
                }
            }
            .disabled(isDenied)

            SettingsCard("settings.notifications.behavior") {
                SettingsRow("settings.notifications.style", hintKey: "settings.notifications.style.systemHint") {
                    Picker("", selection: $styleRaw) {
                        ForEach(NotificationStyle.allCases) { style in
                            Text(LocalizedStringKey(style.titleKey)).tag(style.rawValue)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 140)
                }

                Button("settings.notifications.openSystemSettings") {
                    openSystemSettings()
                }
                .controlSize(.small)

                SettingsRow("settings.notifications.sound") {
                    Toggle("", isOn: $soundEnabled)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }

                SettingsRow("settings.notifications.badge") {
                    Picker("", selection: $badgeRaw) {
                        ForEach(BadgeSource.allCases) { source in
                            Text(LocalizedStringKey(source.titleKey)).tag(source.rawValue)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 160)
                }
            }
            .disabled(isDenied)

            SettingsCard(highlightKey: "settings.notifications.test") {
                HStack {
                    Button("settings.notifications.test") {
                        sendTest()
                    }
                    .controlSize(.small)
                    .disabled(!NotificationTestAvailability.canSend(model.notificationStatus))

                    if testResult == .sent {
                        Label("settings.notifications.test.sent", systemImage: "checkmark.circle")
                            .font(.system(size: 10))
                            .foregroundStyle(.green)
                    } else if testResult == .failed {
                        Label("settings.notifications.test.failed", systemImage: "xmark.circle")
                            .font(.system(size: 10))
                            .foregroundStyle(.red)
                    }

                    Spacer()
                }

                Text(NotificationTestAvailability.canSend(model.notificationStatus)
                    ? "settings.notifications.test.hint"
                    : "settings.notifications.test.needsPermission")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
        }
        .task { await model.refreshNotificationStatus() }
        .onChange(of: styleRaw) { _, newValue in
            if newValue == "none" {
                UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
            } else {
                Task { await model.syncReminders() }
            }
        }
        .onChange(of: soundEnabled) { _, _ in
            Task { await model.syncReminders() }
        }
        .onChange(of: allDayMinutes) { _, _ in
            Task { await model.syncReminders() }
        }
    }

    private var allDayTime: Binding<Date> {
        Binding(
            get: {
                let minutes = allDayMinutes
                return Calendar.current.date(
                    bySettingHour: minutes / 60,
                    minute: minutes % 60,
                    second: 0,
                    of: .now
                ) ?? .now
            },
            set: { date in
                let components = Calendar.current.dateComponents([.hour, .minute], from: date)
                allDayMinutes = (components.hour ?? 9) * 60 + (components.minute ?? 0)
            }
        )
    }

    private func sendTest() {
        Task { @MainActor in
            let sent = await ReminderService.shared.scheduleTest()
            testResult = sent ? .sent : .failed
        }
    }

    private func openSystemSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
    }
}
