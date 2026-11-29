import SwiftUI

struct SettingsFocusView: View {
    @ObservedObject private var timer = FocusTimerCenter.shared

    var body: some View {
        SettingsPageLayout(titleKey: "settings.tab.focus") {
            SettingsCard("settings.focus.durations") {
                SettingsRow("settings.focus.pomodoro") {
                    Stepper(value: $timer.focusMinutes, in: 5...120, step: 5) {
                        Text(FocusL10n.minutes(timer.focusMinutes))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .frame(width: 70, alignment: .trailing)
                    }
                    .fixedSize()
                }

                SettingsRow("settings.focus.shortBreak") {
                    Stepper(value: $timer.breakMinutes, in: 1...30, step: 1) {
                        Text(FocusL10n.minutes(timer.breakMinutes))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .frame(width: 70, alignment: .trailing)
                    }
                    .fixedSize()
                }

                SettingsRow("settings.focus.longBreak") {
                    Stepper(value: $timer.longBreakMinutes, in: 5...60, step: 5) {
                        Text(FocusL10n.minutes(timer.longBreakMinutes))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .frame(width: 70, alignment: .trailing)
                    }
                    .fixedSize()
                }

                Text("settings.focus.hint")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }

            SettingsCard("settings.focus.behavior") {
                SettingsRow("settings.focus.autoStartBreak") {
                    Toggle("", isOn: $timer.autoStartBreak)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }

                SettingsRow("settings.focus.menuBar") {
                    Toggle("", isOn: $timer.menuBarEnabled)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }
            }
        }
    }
}
