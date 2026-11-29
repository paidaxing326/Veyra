import SwiftUI
import AppKit

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel

    @AppStorage("veyra.appearance") private var appearance = "system"
    @AppStorage("veyra.language") private var language = "system"

    @State private var showRestartNote = false
    @State private var activeDataSheet: DataSheet?

    private enum DataSheet: String, Identifiable {
        case export
        case importCSV
        case importICal
        case backup
        case restore

        var id: String { rawValue }
    }

    private var appIcon: NSImage {
        if let image = NSImage(named: "AppIcon") {
            return image
        }
        return NSWorkspace.shared.icon(forFile: Bundle.main.bundlePath)
    }

    var body: some View {
        Form {
            Section("settings.appearance") {
                Picker("settings.theme", selection: $appearance) {
                    Text("settings.appearance.system").tag("system")
                    Text("settings.appearance.light").tag("light")
                    Text("settings.appearance.dark").tag("dark")
                }
                .pickerStyle(.segmented)
            }

            Section("settings.language") {
                Picker("settings.language.preferred", selection: $language) {
                    Text("settings.language.system").tag("system")
                    Text("settings.language.english").tag("en")
                    Text("settings.language.chinese").tag("zh-Hans")
                }
                .onChange(of: language) { _, newValue in
                    if newValue == "system" {
                        UserDefaults.standard.removeObject(forKey: "AppleLanguages")
                    } else {
                        UserDefaults.standard.set([newValue], forKey: "AppleLanguages")
                    }
                    showRestartNote = true
                }

                if showRestartNote {
                    Label("settings.language.restart", systemImage: "arrow.counterclockwise")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section("settings.notifications") {
                LabeledContent("settings.notifications.status") {
                    Text(notificationStatusText)
                        .foregroundStyle(.secondary)
                }

                Button("settings.notifications.enable") {
                    Task { await model.requestNotificationPermission() }
                }
                .disabled(model.notificationStatus == .authorized)

                if model.notificationStatus == .denied {
                    Button("settings.notifications.openSystemSettings") {
                        if let url = URL(
                            string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension"
                        ) {
                            NSWorkspace.shared.open(url)
                        }
                    }
                }

                Text("settings.notifications.description")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("settings.about") {
                HStack(spacing: 14) {
                    Image(nsImage: appIcon)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 56, height: 56)
                        .accessibilityLabel(Text("app.name"))

                    VStack(alignment: .leading, spacing: 3) {
                        Text("app.name")
                            .font(.system(size: 16, weight: .semibold))
                        Text("settings.about.tagline")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                        Text(String(
                            format: String(localized: "settings.version.format"),
                            "0.1.0"
                        ))
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                    }
                }
                .padding(.vertical, 4)
            }

            Section("settings.data") {
                Button("settings.data.export") { activeDataSheet = .export }
                Button("settings.data.importCSV") { activeDataSheet = .importCSV }
                Button("settings.data.importICal") { activeDataSheet = .importICal }
                Button("settings.data.backup") { activeDataSheet = .backup }
                Button("settings.data.restore") { activeDataSheet = .restore }

                Text("settings.data.description")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("settings.privacy") {
                Label("settings.privacy.description", systemImage: "lock.shield")
                Text("settings.dataLocation")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 480, height: 560)
        .task { await model.refreshNotificationStatus() }
        .sheet(item: $activeDataSheet) { sheet in
            switch sheet {
            case .export:
                ExportSheet()
                    .environmentObject(model)
            case .importCSV:
                ImportSheet(mode: .csv)
                    .environmentObject(model)
            case .importICal:
                ImportSheet(mode: .ical)
                    .environmentObject(model)
            case .backup:
                BackupRestoreSheet(mode: .backup)
                    .environmentObject(model)
            case .restore:
                BackupRestoreSheet(mode: .restore)
                    .environmentObject(model)
            }
        }
    }

    private var notificationStatusText: String {
        switch model.notificationStatus {
        case .authorized, .provisional, .ephemeral:
            String(localized: "settings.notifications.authorized")
        case .denied:
            String(localized: "settings.notifications.denied")
        default:
            String(localized: "settings.notifications.notDetermined")
        }
    }
}
