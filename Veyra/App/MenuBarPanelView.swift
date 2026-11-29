import SwiftUI

/// Root of the `MenuBarExtra` panel.
///
/// `MenuBarExtra` does not inherit the `WindowGroup`'s environment, so the app
/// passes its `AppModel` in explicitly. A missing model still renders a usable
/// degraded panel instead of trapping on `@EnvironmentObject`.
struct MenuBarPanelView: View {
    var model: AppModel?

    var body: some View {
        Group {
            if let model {
                MenuBarPanelContent()
                    .environmentObject(model)
            } else {
                MenuBarUnavailableView()
            }
        }
        .frame(width: 360, height: 480)
    }
}

// MARK: - Content

private struct MenuBarPanelContent: View {
    @EnvironmentObject private var model: AppModel
    @ObservedObject private var hotkeys = GlobalHotkeyService.shared
    @AppStorage("veyra.menuBar.view") private var storedSection = MenuBarSection.today.rawValue

    private var section: Binding<MenuBarSection> {
        Binding(
            get: { MenuBarSection(rawValue: storedSection) ?? .today },
            set: { storedSection = $0.rawValue }
        )
    }

    private var todayCount: Int {
        MenuBarTodayDataSource.visibleTasks(model.tasks).count
    }

    var body: some View {
        VStack(spacing: 0) {
            header

            if let failure = hotkeys.lastFailure {
                hotkeyFailureBanner(failure)
            }

            Divider()

            ZStack {
                switch section.wrappedValue {
                case .today:
                    MenuBarTodayView()
                case .calendar:
                    MenuBarCalendarView()
                case .focus:
                    MenuBarFocusView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Divider()

            footer
        }
        .background(VeyraTheme.windowBackground)
    }

    private var header: some View {
        HStack(spacing: 10) {
            Text("menubar.title")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.primary)

            Spacer(minLength: 6)

            Picker("menubar.view.picker", selection: section) {
                ForEach(MenuBarSection.allCases) { section in
                    Text(LocalizedStringKey(section.titleKey)).tag(section)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(maxWidth: 250)
        }
        .padding(.horizontal, 14)
        .frame(height: 44)
    }

    private var footer: some View {
        HStack(spacing: 8) {
            Button {
                AppWindowPresenter.showMainWindow()
            } label: {
                Label("menubar.open", systemImage: "macwindow")
                    .lineLimit(1)
            }
            .controlSize(.small)
            .buttonStyle(.bordered)

            Spacer(minLength: 4)

            if todayCount > 0 {
                Text(String(format: NSLocalizedString("menubar.todayCount", comment: ""), todayCount))
                    .font(.system(size: 10).monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 4)

            Button {
                AppWindowPresenter.openQuickAdd(model: model)
            } label: {
                Label("menubar.quickAdd", systemImage: "plus")
                    .lineLimit(1)
            }
            .controlSize(.small)
            .buttonStyle(.borderedProminent)
        }
        .padding(.horizontal, 14)
        .frame(height: 44)
    }

    private func hotkeyFailureBanner(_ failure: GlobalHotkeyFailure) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
                .font(.system(size: 11))

            VStack(alignment: .leading, spacing: 2) {
                Text(failure.title)
                    .font(.system(size: 10, weight: .semibold))
                Text(failure.message)
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)

            Button("hotkey.retry") {
                hotkeys.refresh()
            }
            .controlSize(.mini)

            Button("action.ok") {
                hotkeys.clearFailure()
            }
            .controlSize(.mini)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
    }
}

// MARK: - Today

private struct MenuBarTodayView: View {
    @EnvironmentObject private var model: AppModel

    private var groups: [MenuBarTaskGrouping] {
        MenuBarTodayDataSource.grouped(model.tasks)
    }

    var body: some View {
        if groups.isEmpty {
            MenuBarTodayEmptyView()
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(groups) { grouping in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(LocalizedStringKey(grouping.group.titleKey))
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(.secondary)
                                .textCase(.uppercase)

                            ForEach(grouping.tasks, id: \.id) { task in
                                MenuBarTaskRow(task: task)
                            }
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 340)
            .scrollIndicators(.hidden)
        }
    }
}

private struct MenuBarTodayEmptyView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "sun.max")
                .font(.system(size: 32, weight: .light))
                .foregroundStyle(VeyraTheme.accent)

            Text("menubar.empty.today.title")
                .font(.system(size: 13, weight: .semibold))

            Text("menubar.empty.today.subtitle")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)

            Button("menubar.quickAdd") {
                AppWindowPresenter.openQuickAdd(model: model)
            }
            .controlSize(.small)
            .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, 20)
    }
}

private struct MenuBarTaskRow: View {
    @EnvironmentObject private var model: AppModel
    let task: TaskItem

    private var timeText: String? {
        guard let date = task.dueDate ?? task.startDate else { return nil }
        if task.isAllDay {
            return NSLocalizedString("menubar.today.allDay", comment: "")
        }
        return VeyraDateFormatting.time(date)
    }

    private var isOverdue: Bool {
        guard let date = task.dueDate ?? task.startDate else { return false }
        return date < Calendar.current.startOfDay(for: .now)
    }

    private var priorityColor: Color {
        switch task.priority {
        case 3: VeyraTheme.priorityHigh
        case 2: VeyraTheme.priorityMedium
        case 1: VeyraTheme.priorityLow
        default: VeyraTheme.priorityNone
        }
    }

    var body: some View {
        HStack(spacing: 8) {
            Button {
                model.toggleCompletion(task)
            } label: {
                Image(systemName: "circle")
                    .font(.system(size: 18))
                    .foregroundStyle(.secondary)
                    .frame(width: 18, height: 18)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("action.done"))
            .help("action.done")

            Text(task.title)
                .font(.system(size: 13))
                .lineLimit(1)
                .help(task.title)

            Circle()
                .fill(priorityColor)
                .frame(width: 6, height: 6)

            Spacer(minLength: 0)

            if let timeText {
                Text(timeText)
                    .font(.system(size: 11).monospacedDigit())
                    .foregroundStyle(isOverdue ? Color.red : Color.secondary)
            }
        }
        .frame(height: 44)
        .contentShape(Rectangle())
        .onTapGesture {
            AppWindowPresenter.openTask(task, model: model)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(task.title))
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Calendar

private struct MenuBarCalendarView: View {
    @EnvironmentObject private var model: AppModel

    @State private var anchor = Calendar.current.startOfDay(for: .now)
    @State private var selected = Calendar.current.startOfDay(for: .now)

    private var calendar: Calendar { Calendar.veyraCurrent }

    private var days: [MenuBarCalendarDay] {
        MenuBarCalendarModel.days(anchor: anchor, tasks: model.tasks, calendar: calendar)
    }

    private var weekdaySymbols: [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        return (0..<7).map { symbols[(calendar.firstWeekday - 1 + $0) % 7] }
    }

    var body: some View {
        VStack(spacing: 6) {
            header
            weekdayHeader
            monthGrid
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private var header: some View {
        HStack(spacing: 4) {
            Button {
                shiftMonth(-1)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 22, height: 20)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("calendar.previousMonth"))

            Spacer(minLength: 0)

            Text(MenuBarCalendarModel.monthTitle(anchor))
                .font(.system(size: 11, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            Spacer(minLength: 0)

            Button {
                shiftMonth(1)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 22, height: 20)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("calendar.nextMonth"))

            Button("menubar.calendar.today") {
                selectDay(.now)
            }
            .controlSize(.mini)
            .font(.system(size: 9))
        }
    }

    private var weekdayHeader: some View {
        HStack(spacing: 0) {
            ForEach(weekdaySymbols, id: \.self) { symbol in
                Text(symbol)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private var monthGrid: some View {
        let days = days

        return VStack(spacing: 0) {
            ForEach(0..<6, id: \.self) { row in
                HStack(spacing: 0) {
                    ForEach(0..<7, id: \.self) { column in
                        let day = days[row * 7 + column]
                        MenuBarCalendarDayCell(
                            day: day,
                            isSelected: calendar.isDate(day.date, inSameDayAs: selected)
                        ) {
                            selectDay(day.date)
                        }
                    }
                }
            }
        }
    }

    private func shiftMonth(_ direction: Int) {
        anchor = calendar.date(byAdding: .month, value: direction, to: anchor) ?? anchor
    }

    private func selectDay(_ day: Date) {
        let startOfDay = calendar.startOfDay(for: day)
        selected = startOfDay
        anchor = startOfDay
        AppWindowPresenter.openCalendarDay(startOfDay, model: model)
    }
}

private struct MenuBarCalendarDayCell: View {
    let day: MenuBarCalendarDay
    let isSelected: Bool
    let action: () -> Void

    private var dotCount: Int {
        min(3, day.taskCount)
    }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 1) {
                Text(day.date.formatted(.dateTime.day()))
                    .font(.system(size: 12, weight: day.isToday ? .semibold : .regular))
                    .foregroundStyle(foreground)
                    .frame(width: 24, height: 24)
                    .background(
                        Circle().fill(
                            isSelected
                                ? VeyraTheme.accentSoft
                                : (day.isToday ? VeyraTheme.accent : Color.clear)
                        )
                    )
                    .overlay(
                        Circle().stroke(
                            isSelected ? VeyraTheme.accent : Color.clear,
                            lineWidth: 1
                        )
                    )

                HStack(spacing: 2) {
                    ForEach(0..<dotCount, id: \.self) { _ in
                        Circle()
                            .fill(VeyraTheme.accent)
                            .frame(width: 3, height: 3)
                    }

                    if day.taskCount > 3 {
                        Text("+\(day.taskCount - 3)")
                            .font(.system(size: 7, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(height: 6)
            }
            .frame(width: 44, height: 40)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
            Text(day.date.formatted(.dateTime.weekday(.wide).day().month(.abbreviated)))
        )
        .accessibilityValue(Text("\(day.taskCount)"))
    }

    private var foreground: Color {
        if day.isToday && !isSelected { return .white }
        return day.isCurrentMonth ? .primary : .secondary.opacity(0.5)
    }
}

// MARK: - Focus

private struct MenuBarFocusView: View {
    @EnvironmentObject private var model: AppModel
    @ObservedObject private var timer = FocusTimerCenter.shared

    var body: some View {
        VStack(spacing: 8) {
            Text(MenuBarFocusPresentation.modeTitle(timer.mode))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)

            ZStack {
                Circle()
                    .stroke(VeyraTheme.accentSoft, lineWidth: 8)

                Circle()
                    .trim(from: 0, to: max(0.002, timer.progress))
                    .stroke(
                        VeyraTheme.accent,
                        style: StrokeStyle(lineWidth: 8, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))

                Text(timer.timeText)
                    .font(.system(size: 28, weight: .semibold, design: .rounded).monospacedDigit())
                    .contentTransition(.numericText())
                    .animation(.easeInOut(duration: 0.2), value: timer.timeText)
            }
            .frame(width: 120, height: 120)

            Text(MenuBarFocusPresentation.statusText(phase: timer.phase, isBreak: timer.isBreak))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)

            HStack(spacing: 8) {
                Button(LocalizedStringKey(primaryControl.titleKey)) {
                    performPrimary()
                }
                .buttonStyle(.borderedProminent)
                .frame(height: 28)

                Button("menubar.focus.open") {
                    AppWindowPresenter.openFocus(model: model)
                }
                .buttonStyle(.bordered)
                .frame(height: 28)
            }

            if MenuBarFocusPresentation.canComplete(timer.phase) {
                Button("menubar.focus.complete") {
                    timer.stop(completed: true)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.top, 14)
        .onAppear {
            timer.attach(model.moduleStore)
        }
    }

    private var primaryControl: MenuBarFocusControl {
        MenuBarFocusPresentation.primaryControl(for: timer.phase)
    }

    private func performPrimary() {
        switch timer.phase {
        case .idle, .finished:
            timer.start()
        case .running:
            timer.pause()
        case .paused:
            timer.resume()
        }
    }
}

// MARK: - Unavailable

private struct MenuBarUnavailableView: View {
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "checklist")
                .font(.system(size: 28, weight: .light))
                .foregroundStyle(.secondary)

            Text("menubar.unavailable")
                .font(.system(size: 12, weight: .medium))

            Text("menubar.unavailable.hint")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Button("menubar.open") {
                AppWindowPresenter.showMainWindow()
            }
            .controlSize(.small)
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(VeyraTheme.windowBackground)
    }
}
