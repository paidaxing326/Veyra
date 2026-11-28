import SwiftUI
import SwiftData

@main
struct VeyraApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(model)
                .modelContainer(model.container)
        }
        .commands {
            CommandGroup(after: .newItem) {
                Button("New Task") {
                    model.showingNewTask = true
                }
                .keyboardShortcut("n", modifiers: .command)

                Button("Toggle Calendar") {
                    model.showingCalendar.toggle()
                }
                .keyboardShortcut("c", modifiers: [.command, .shift])
            }
        }

        Settings {
            SettingsView()
                .environmentObject(model)
        }
    }
}
