import SwiftUI
import SwiftData
import UserNotifications

@main
struct VeyraApp: App {
    @StateObject private var model = AppModel()
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    @AppStorage("veyra.appearance") private var appearance = "system"
    @AppStorage("veyra.language") private var language = "system"

    private var colorScheme: ColorScheme? {
        switch appearance {
        case "light": .light
        case "dark": .dark
        default: nil
        }
    }

    private var locale: Locale {
        switch language {
        case "en": Locale(identifier: "en")
        case "zh-Hans": Locale(identifier: "zh-Hans")
        default: Locale.autoupdatingCurrent
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(model)
                .modelContainer(model.container)
                .preferredColorScheme(colorScheme)
                .environment(\.locale, locale)
                .onAppear {
                    NotificationRouter.model = model
                    NotificationRouter.consumePending()
                }
                .task { await model.syncReminders() }
        }
        .defaultSize(width: 1200, height: 780)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("action.newTask") {
                    model.showingNewTask = true
                }
                .keyboardShortcut("n", modifiers: .command)

                Button("toolbar.calendar") {
                    model.showingCalendar.toggle()
                }
                .keyboardShortcut("c", modifiers: [.command, .shift])

                Divider()

                Button("action.delete") {
                    model.deleteSelectedTask()
                }
                .keyboardShortcut(.delete, modifiers: .command)
                .disabled(model.selectedTask == nil)
            }

            CommandGroup(after: .sidebar) {
                Button("sidebar.inbox") { model.selection = .inbox }
                    .keyboardShortcut("1", modifiers: .command)
                Button("sidebar.today") { model.selection = .today }
                    .keyboardShortcut("2", modifiers: .command)
                Button("sidebar.upcoming") { model.selection = .upcoming }
                    .keyboardShortcut("3", modifiers: .command)
                Button("sidebar.all") { model.selection = .all }
                    .keyboardShortcut("4", modifiers: .command)
            }

            CommandGroup(after: .textEditing) {
                Button("toolbar.search") {
                    model.showingCalendar = false
                    model.searchFocusRequest += 1
                }
                .keyboardShortcut("f", modifiers: .command)
            }
        }

        Settings {
            SettingsView()
                .environmentObject(model)
                .preferredColorScheme(colorScheme)
                .environment(\.locale, locale)
        }
    }
}

// MARK: - Notification routing

@MainActor
enum NotificationRouter {
    static weak var model: AppModel?
    static var pendingTaskID: UUID?

    static func handle(taskID: UUID) {
        if let model {
            model.selectedTaskID = taskID
        } else {
            pendingTaskID = taskID
        }
    }

    static func consumePending() {
        guard let taskID = pendingTaskID else { return }
        pendingTaskID = nil
        model?.selectedTaskID = taskID
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        UNUserNotificationCenter.current().delegate = self
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let userInfo = response.notification.request.content.userInfo
        guard let idString = userInfo["taskID"] as? String,
              let taskID = UUID(uuidString: idString) else { return }
        Task { @MainActor in
            NotificationRouter.handle(taskID: taskID)
        }
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
}
