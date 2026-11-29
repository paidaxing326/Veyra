import SwiftUI

struct SettingsCalendarView: View {
    @AppStorage(SettingsKeys.calendarDefaultView) private var defaultViewRaw = "month"
    @AppStorage(SettingsKeys.weekStart) private var weekStartRaw = "monday"
    @AppStorage(SettingsKeys.calendarShowCompleted) private var showCompleted = false

    private var defaultView: Binding<CalendarDefaultView> {
        Binding(
            get: { CalendarDefaultView(rawValue: defaultViewRaw) ?? .month },
            set: { defaultViewRaw = $0.rawValue }
        )
    }

    private var weekStart: Binding<WeekStart> {
        Binding(
            get: { WeekStart(rawValue: weekStartRaw) ?? .monday },
            set: { weekStartRaw = $0.rawValue }
        )
    }

    var body: some View {
        SettingsPageLayout(titleKey: "settings.tab.calendar") {
            SettingsCard("settings.calendar.general") {
                SettingsRow("settings.calendar.defaultView") {
                    Picker("", selection: defaultView) {
                        ForEach(CalendarDefaultView.allCases) { view in
                            Text(LocalizedStringKey(view.titleKey)).tag(view)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 150)
                }

                SettingsRow("settings.weekStart", hintKey: "settings.calendar.weekStart.hint") {
                    Picker("", selection: weekStart) {
                        ForEach(WeekStart.allCases) { start in
                            Text(LocalizedStringKey(start.titleKey)).tag(start)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 150)
                }

                SettingsRow("settings.calendar.showCompleted") {
                    Toggle("", isOn: $showCompleted)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }
            }

            SettingsCard("settings.calendar.location") {
                SettingsRow("settings.calendar.timezone") {
                    Text(timeZoneText)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }

                Text("settings.calendar.timezone.hint")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var timeZoneText: String {
        let name = TimeZone.current.localizedName(for: .generic, locale: .current)
        if let name, name != TimeZone.current.identifier {
            return "\(name) (\(TimeZone.current.identifier))"
        }
        return TimeZone.current.identifier
    }
}
