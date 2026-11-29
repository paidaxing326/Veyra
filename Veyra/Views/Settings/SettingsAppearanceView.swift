import SwiftUI

struct SettingsAppearanceView: View {
    @AppStorage(SettingsKeys.appearance) private var appearance = "system"
    @AppStorage(SettingsKeys.accent) private var accent = "indigo"
    @AppStorage(SettingsKeys.fontSize) private var fontSize = "standard"

    private var appearanceBinding: Binding<AppearanceMode> {
        Binding(
            get: { AppearanceMode(rawValue: appearance) ?? .system },
            set: { appearance = $0.rawValue }
        )
    }

    var body: some View {
        SettingsPageLayout(titleKey: "settings.tab.appearance") {
            SettingsCard("settings.appearance.theme") {
                Picker("", selection: appearanceBinding) {
                    ForEach(AppearanceMode.allCases) { mode in
                        Text(LocalizedStringKey(mode.titleKey)).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
            }

            SettingsCard("settings.appearance.accent") {
                HStack(spacing: 12) {
                    ForEach(AccentPalette.allCases) { palette in
                        Button {
                            accent = palette.rawValue
                        } label: {
                            ZStack {
                                Circle()
                                    .fill(palette.color)
                                    .frame(width: 26, height: 26)
                                Circle()
                                    .strokeBorder(
                                        accent == palette.rawValue ? Color.primary : Color.clear,
                                        lineWidth: 2
                                    )
                                    .frame(width: 32, height: 32)
                                if accent == palette.rawValue {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(.white)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(LocalizedStringKey(palette.titleKey)))
                        .accessibilityAddTraits(accent == palette.rawValue ? [.isSelected] : [])
                    }
                }

                Text("settings.appearance.accent.hint")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }

            SettingsCard("settings.appearance.fontSize") {
                Picker("", selection: $fontSize) {
                    ForEach(FontSize.allCases) { size in
                        Text(LocalizedStringKey(size.titleKey)).tag(size.rawValue)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()

                Text("settings.appearance.fontSize.hint")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
        }
    }
}
