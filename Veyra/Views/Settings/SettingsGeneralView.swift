import SwiftUI
import AppKit

struct SettingsGeneralView: View {
    @EnvironmentObject private var model: AppModel

    @AppStorage(SettingsKeys.language) private var language = "system"
    @AppStorage(SettingsKeys.timeFormat) private var timeFormatRaw = "24"
    @AppStorage(SettingsKeys.weekStart) private var weekStartRaw = "monday"
    @AppStorage(SettingsKeys.defaultList) private var defaultListRaw = ""

    @State private var showRestartNote = false
    @State private var showResetConfirmation = false

    private var timeFormat: Binding<TimeFormat> {
        Binding(
            get: { TimeFormat(rawValue: timeFormatRaw) ?? .twentyFour },
            set: { timeFormatRaw = $0.rawValue }
        )
    }

    private var weekStart: Binding<WeekStart> {
        Binding(
            get: { WeekStart(rawValue: weekStartRaw) ?? .monday },
            set: { weekStartRaw = $0.rawValue }
        )
    }

    private var activeProjects: [ProjectItem] {
        model.projects.filter { !$0.isArchived }.sorted { $0.sortOrder < $1.sortOrder }
    }

    var body: some View {
        SettingsPageLayout(titleKey: "settings.tab.general") {
            SettingsCard("settings.section.language") {
                Picker("settings.language.preferred", selection: $language) {
                    Text("settings.language.system").tag("system")
                    Text("settings.language.english").tag("en")
                    Text("settings.language.chinese").tag("zh-Hans")
                }
                .onChange(of: language) { _, newValue in
                    applyLanguage(newValue)
                }

                if showRestartNote {
                    Label("settings.language.restart", systemImage: "arrow.counterclockwise")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }

            SettingsCard("settings.section.region") {
                SettingsRow("settings.timeFormat") {
                    SettingsSegmentPicker(
                        options: TimeFormat.allCases,
                        selection: timeFormat,
                        title: { VeyraL10n.text($0.titleKey, en: $0.titleKey, zh: $0.titleKey) }
                    )
                }

                SettingsRow("settings.weekStart") {
                    Picker("", selection: weekStart) {
                        ForEach(WeekStart.allCases) { start in
                            Text(LocalizedStringKey(start.titleKey)).tag(start)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 150)
                }

                SettingsRow("settings.defaultList") {
                    Picker("", selection: $defaultListRaw) {
                        Text("detail.project.inbox").tag("")
                        ForEach(activeProjects, id: \.id) { project in
                            Text(project.name).tag(project.id.uuidString)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 190)
                }
            }

            SettingsCard(highlightKey: "settings.reset") {
                Button(role: .destructive) {
                    showResetConfirmation = true
                } label: {
                    Label("settings.reset", systemImage: "arrow.counterclockwise")
                        .font(.system(size: 12))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.red)

                Text("settings.reset.hint")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
        }
        .confirmationDialog(
            LocalizedStringKey("settings.reset.title"),
            isPresented: $showResetConfirmation,
            titleVisibility: .visible
        ) {
            Button("settings.reset.confirm", role: .destructive) {
                SettingsReset.restoreDefaults(includeShortcuts: false)
            }
            Button("action.cancel", role: .cancel) {}
        } message: {
            Text("settings.reset.message")
        }
    }

    private func applyLanguage(_ newValue: String) {
        if newValue == "system" {
            UserDefaults.standard.removeObject(forKey: "AppleLanguages")
        } else {
            UserDefaults.standard.set([newValue], forKey: "AppleLanguages")
        }
        showRestartNote = true
    }
}
