import SwiftUI

struct SettingsHabitsView: View {
    @AppStorage(SettingsKeys.habitReminderMinutes) private var reminderMinutes = 9 * 60
    @AppStorage(SettingsKeys.habitDailyGoal) private var dailyGoal = 1

    var body: some View {
        SettingsPageLayout(titleKey: "settings.tab.habits") {
            SettingsCard("settings.habits.defaults") {
                SettingsRow("settings.habits.reminderTime") {
                    DatePicker(
                        "",
                        selection: reminderTime,
                        displayedComponents: .hourAndMinute
                    )
                    .labelsHidden()
                    .datePickerStyle(.compact)
                }

                SettingsRow("settings.habits.dailyGoal") {
                    Stepper(value: $dailyGoal, in: 1...20) {
                        Text(String(
                            format: String(localized: "settings.habits.dailyGoal.format"),
                            dailyGoal
                        ))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .frame(width: 80, alignment: .trailing)
                    }
                    .fixedSize()
                }

                Text("settings.habits.hint")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var reminderTime: Binding<Date> {
        Binding(
            get: {
                Calendar.current.date(
                    bySettingHour: reminderMinutes / 60,
                    minute: reminderMinutes % 60,
                    second: 0,
                    of: .now
                ) ?? .now
            },
            set: { date in
                let components = Calendar.current.dateComponents([.hour, .minute], from: date)
                reminderMinutes = (components.hour ?? 9) * 60 + (components.minute ?? 0)
            }
        )
    }
}
