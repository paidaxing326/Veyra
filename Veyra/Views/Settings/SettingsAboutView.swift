import SwiftUI
import AppKit

/// Version metadata is pure so the About page can be verified in tests.
enum AboutInfo {
    static var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1.0"
    }

    static var build: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
    }
}

struct SettingsAboutView: View {
    @EnvironmentObject private var model: AppModel

    @State private var updateState: UpdateState = .idle
    @State private var diagnosticsResult: DiagnosticsResult?

    private enum UpdateState: Equatable {
        case idle
        case checking
        case upToDate
        case available(String)
        case failed
    }

    private enum DiagnosticsResult: Equatable {
        case saved
        case failed
    }

    private var appIcon: NSImage {
        if let image = NSImage(named: "AppIcon") {
            return image
        }
        return NSWorkspace.shared.icon(forFile: Bundle.main.bundlePath)
    }

    var body: some View {
        SettingsPageLayout(titleKey: "settings.tab.about") {
            SettingsCard {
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
                            AboutInfo.version
                        ))
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                        Text(String(
                            format: String(localized: "settings.about.build.format"),
                            AboutInfo.build
                        ))
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                    }
                }
                .padding(.vertical, 4)
            }

            SettingsCard("settings.about.license") {
                Text("settings.about.license.value")
                    .font(.system(size: 12))
                Text("settings.about.license.text")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }

            SettingsCard("settings.about.updates") {
                HStack {
                    Button("settings.about.checkUpdates") {
                        checkForUpdates()
                    }
                    .controlSize(.small)
                    .disabled(updateState == .checking)

                    updateLabel
                    Spacer()
                }
            }

            SettingsCard("settings.about.acknowledgements") {
                Text("settings.about.acknowledgements.text")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }

            SettingsCard("settings.about.diagnostics") {
                HStack {
                    Button("settings.about.exportDiagnostics") {
                        exportDiagnostics()
                    }
                    .controlSize(.small)

                    if diagnosticsResult == .saved {
                        Label("settings.about.diagnostics.saved", systemImage: "checkmark.circle")
                            .font(.system(size: 10))
                            .foregroundStyle(.green)
                    } else if diagnosticsResult == .failed {
                        Label("settings.about.diagnostics.failed", systemImage: "xmark.circle")
                            .font(.system(size: 10))
                            .foregroundStyle(.red)
                    }

                    Spacer()
                }

                Text("settings.about.diagnostics.privacy")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private var updateLabel: some View {
        switch updateState {
        case .idle:
            EmptyView()
        case .checking:
            Text("settings.about.updates.checking")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
        case .upToDate:
            Text("settings.about.updates.upToDate")
                .font(.system(size: 10))
                .foregroundStyle(.green)
        case .available(let version):
            Text(String(
                format: String(localized: "settings.about.updates.available"),
                version
            ))
            .font(.system(size: 10))
            .foregroundStyle(.green)
        case .failed:
            Text("settings.about.updates.failed")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
        }
    }

    private func checkForUpdates() {
        updateState = .checking
        Task { @MainActor in
            let outcome = await UpdateChecker.check()
            switch outcome {
            case .upToDate: updateState = .upToDate
            case .available(let version): updateState = .available(version)
            case .failed: updateState = .failed
            }
        }
    }

    private func exportDiagnostics() {
        if SettingsDiagnostics.export(model: model) != nil {
            diagnosticsResult = .saved
        } else {
            diagnosticsResult = .failed
        }
    }
}
