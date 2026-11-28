import SwiftUI

struct SettingsView: View {
    var body: some View {
        Form {
            Section("About") {
                LabeledContent("Version", value: "0.1.0")
                Text("Veyra is a local-first task manager. Your data stays on this Mac.")
            }

            Section("Privacy") {
                Label("No account. No cloud sync. No analytics.", systemImage: "lock.shield")
            }
        }
        .formStyle(.grouped)
        .padding()
        .frame(width: 420, height: 260)
    }
}
