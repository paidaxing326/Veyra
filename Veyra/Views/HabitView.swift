import SwiftUI

// MARK: - Shared module chrome

/// One title layer per surface: module pages own the heading in-content and clear
/// the navigation title, so the toolbar never repeats it (Rubric v2, G3).
enum ModulePageMetrics {
    static let titleSize: CGFloat = 20
    static let subtitleSize: CGFloat = 11
    static let headerSpacing: CGFloat = 12
}

/// Title + optional subtitle + trailing actions, on the same 20pt page inset the
/// three module screens share (DESIGN §4.1).
struct ModulePageHeader<Trailing: View>: View {
    let title: String
    var subtitle: String?
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: ModulePageMetrics.titleSize, weight: .semibold))
                    .lineLimit(1)
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: ModulePageMetrics.subtitleSize))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }

            Spacer(minLength: 8)

            trailing()
        }
    }
}

/// A compact stat tile used by the Habit / Focus / Countdown pages.
struct ModuleStatTile: View {
    let title: String
    let value: String
    var caption: String?
    var systemImage: String = "chart.bar"
    var tint: Color = VeyraTheme.accent

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: systemImage)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(tint)
                Spacer(minLength: 0)
            }

            Text(value)
                .font(.system(size: 22, weight: .semibold).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                if let caption {
                    Text(caption)
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: VeyraRadius.card, style: .continuous)
                .fill(VeyraTheme.cardBackground)
                .shadow(color: VeyraTheme.shadow, radius: 8, y: 2)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title): \(value)")
    }
}

/// The small "flame + number" streak pill.
struct StreakBadge: View {
    let count: Int
    var tint: Color = .orange

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: "flame.fill")
                .font(.system(size: 10, weight: .semibold))
            Text(count, format: .number)
                .font(.system(size: 11, weight: .semibold).monospacedDigit())
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(Capsule().fill(tint.opacity(0.12)))
        .accessibilityLabel(Text(String(
            format: String(localized: "habit.streak.accessibility"),
            count
        )))
    }
}

// MARK: - Habit list

struct HabitView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        HabitListView(store: model.moduleStore)
    }
}

private struct HabitEditorTarget: Identifiable {
    let id = UUID()
    let habit: HabitItem?
}

private enum HabitFilter: String, CaseIterable, Identifiable {
    case active
    case archived
    case all

    var id: String { rawValue }
}

private struct HabitListView: View {
    @ObservedObject var store: ModuleStore

    @State private var filter: HabitFilter = .active
    @State private var weekAnchor = Date.now
    @State private var editorTarget: HabitEditorTarget?
    @State private var checkInTarget: HabitItem?
    @State private var detailTarget: HabitItem?
    @State private var deleteTarget: HabitItem?
    @State private var showError = false

    /// Width of the habit label column. The week strip and every row must use the
    /// same value so the check-in circles line up under their day headers.
    private let labelWidth: CGFloat = 220

    private var visibleHabits: [HabitItem] {
        switch filter {
        case .active: store.activeHabits
        case .archived: store.archivedHabits
        case .all: store.habits
        }
    }

    private var weekDays: [Date] { HabitWeek.days(containing: weekAnchor) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                filterBar

                if visibleHabits.isEmpty {
                    emptyState
                } else {
                    weekStrip
                    habitGrid
                }
            }
            .padding(20)
        }
        .background(VeyraTheme.windowBackground)
        .navigationTitle("")
        .sheet(item: $editorTarget) { target in
            HabitEditorView(store: store, habit: target.habit)
        }
        .sheet(item: $checkInTarget) { habit in
            HabitCheckInView(store: store, habit: habit)
        }
        .sheet(item: $detailTarget) { habit in
            HabitDetailView(store: store, habit: habit)
        }
        .confirmationDialog(
            HabitL10n.deleteTitle,
            isPresented: Binding(
                get: { deleteTarget != nil },
                set: { if !$0 { deleteTarget = nil } }
            ),
            titleVisibility: .visible,
            presenting: deleteTarget
        ) { habit in
            Button(role: .destructive) {
                store.deleteHabit(habit)
            } label: {
                Text(HabitL10n.delete)
            }
            Button(role: .cancel) {
                deleteTarget = nil
            } label: {
                Text(String(localized: "action.cancel"))
            }
        } message: { habit in
            Text(String(
                format: String(localized: "habit.delete.confirm.message"),
                habit.name
            ))
        }
        .alert(
            HabitL10n.errorTitle,
            isPresented: $showError,
            actions: {
                Button(role: .cancel) {
                    store.errorMessage = nil
                } label: {
                    Text(String(localized: "action.ok"))
                }
            },
            message: {
                Text(store.errorMessage ?? "")
            }
        )
        .onChange(of: store.errorMessage) { _, newValue in
            showError = newValue != nil
        }
    }

    // MARK: - Header

    private var header: some View {
        ModulePageHeader(title: HabitL10n.title, subtitle: HabitL10n.subtitle) {
            HStack(spacing: 8) {
                Menu {
                    Button {
                        weekAnchor = .now
                    } label: {
                        Label(String(localized: "weeklyReview.thisWeek"), systemImage: "calendar")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .foregroundStyle(.secondary)
                }
                .menuStyle(.borderlessButton)
                .frame(width: 26)
                .accessibilityLabel(Text(String(localized: "habit.moreActions")))

                Button {
                    editorTarget = HabitEditorTarget(habit: nil)
                } label: {
                    Label(HabitL10n.add, systemImage: "plus")
                }
                .buttonStyle(.borderedProminent)
                .accessibilityLabel(Text(HabitL10n.add))
            }
        }
    }

    private var filterBar: some View {
        HStack(spacing: 4) {
            PillPicker(
                options: HabitFilter.allCases,
                labels: [
                    .active: HabitL10n.filterActive,
                    .archived: HabitL10n.filterArchived,
                    .all: HabitL10n.filterAll
                ],
                selection: $filter
            )

            Spacer(minLength: 0)

            Text(String(format: String(localized: "habit.count.format"), visibleHabits.count))
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)
        }
    }

    // MARK: - Week strip

    private var weekStrip: some View {
        HStack(spacing: 0) {
            HStack(spacing: 4) {
                Button {
                    weekAnchor = HabitWeek.shift(weekAnchor, by: -1)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 9, weight: .semibold))
                        .frame(width: 18, height: 18)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .accessibilityLabel(Text(String(localized: "weeklyReview.previousWeek")))

                Text(weekTitle)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Button {
                    weekAnchor = HabitWeek.shift(weekAnchor, by: 1)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .semibold))
                        .frame(width: 18, height: 18)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .accessibilityLabel(Text(String(localized: "weeklyReview.nextWeek")))
            }
            .frame(width: labelWidth, alignment: .leading)

            ForEach(weekDays, id: \.self) { day in
                let isToday = Calendar.current.isDateInToday(day)
                VStack(spacing: 2) {
                    Text(day.formatted(.dateTime.weekday(.narrow)))
                        .font(.system(size: 9.5, weight: .medium))
                        .foregroundStyle(.secondary)
                    Text(Calendar.current.component(.day, from: day), format: .number)
                        .font(.system(size: 14, weight: isToday ? .semibold : .regular).monospacedDigit())
                        .foregroundStyle(isToday ? VeyraTheme.accent : .primary)
                        .frame(width: 24, height: 24)
                        .background(Circle().fill(isToday ? VeyraTheme.accentSoft : .clear))
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
                .accessibilityLabel(day.formatted(date: .complete, time: .omitted))
            }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(VeyraTheme.cardBackground)
        )
    }

    private var weekTitle: String {
        guard let first = weekDays.first, let last = weekDays.last else { return "" }
        return "\(first.formatted(.dateTime.month(.defaultDigits).day())) – \(last.formatted(.dateTime.month(.defaultDigits).day()))"
    }

    // MARK: - Grid

    private var habitGrid: some View {
        VStack(spacing: 0) {
            ForEach(Array(visibleHabits.enumerated()), id: \.element.id) { index, habit in
                HabitRow(
                    habit: habit,
                    store: store,
                    days: weekDays,
                    labelWidth: labelWidth,
                    onOpen: { detailTarget = habit },
                    onCheckIn: { checkInTarget = habit },
                    onBackfill: { date in store.checkIn(habit, on: date) },
                    onUndo: { date in store.undoCheckIn(for: habit, on: date) },
                    onEdit: { editorTarget = HabitEditorTarget(habit: habit) },
                    onSkip: { store.skip(habit) },
                    onArchive: { store.setArchived(!habit.isArchived, for: habit) },
                    onDelete: { deleteTarget = habit }
                )

                if index < visibleHabits.count - 1 {
                    Divider()
                        .padding(.leading, labelWidth)
                }
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(VeyraTheme.cardBackground)
                .shadow(color: VeyraTheme.shadow, radius: 8, y: 2)
        )
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var emptyState: some View {
        EmptyStateView(
            title: filter == .archived ? HabitL10n.emptyArchivedTitle : HabitL10n.emptyTitle,
            subtitle: filter == .archived ? HabitL10n.emptyArchivedSubtitle : HabitL10n.emptySubtitle,
            systemImage: "checklist",
            actionTitle: filter == .archived ? nil : HabitL10n.emptyAction,
            action: filter == .archived ? nil : { editorTarget = HabitEditorTarget(habit: nil) }
        )
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
    }
}

// MARK: - Week maths

/// Pure week helpers so the strip's day list is unit-testable.
enum HabitWeek {
    static func startOfWeek(containing date: Date, calendar: Calendar = .current) -> Date {
        calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? calendar.startOfDay(for: date)
    }

    static func days(containing date: Date, calendar: Calendar = .current) -> [Date] {
        let start = startOfWeek(containing: date, calendar: calendar)
        return (0..<7).map { calendar.date(byAdding: .day, value: $0, to: start) ?? start }
    }

    static func shift(_ anchor: Date, by weeks: Int, calendar: Calendar = .current) -> Date {
        calendar.date(byAdding: .weekOfYear, value: weeks, to: anchor) ?? anchor
    }
}

// MARK: - Habit row

private struct HabitRow: View {
    let habit: HabitItem
    let store: ModuleStore
    let days: [Date]
    let labelWidth: CGFloat
    var onOpen: () -> Void
    var onCheckIn: () -> Void
    var onBackfill: (Date) -> Void
    var onUndo: (Date) -> Void
    var onEdit: () -> Void
    var onSkip: () -> Void
    var onArchive: () -> Void
    var onDelete: () -> Void

    @State private var isHovering = false

    private var color: Color { VeyraTheme.projectColor(habit.colorHex) }
    private var streak: Int {
        HabitMath.currentStreak(habit, checkins: store.checkins)
    }

    var body: some View {
        HStack(spacing: 0) {
            Button(action: onOpen) {
                HStack(spacing: 8) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(color.opacity(0.14))
                        Text(habit.emoji)
                            .font(.system(size: 14))
                    }
                    .frame(width: 28, height: 28)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(habit.name)
                            .font(.system(size: 12.5, weight: .semibold))
                            .lineLimit(1)
                            .foregroundStyle(habit.isArchived ? .secondary : .primary)

                        Text(frequencyText)
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 2)

                    if streak > 0 {
                        StreakBadge(count: streak)
                    }
                }
                .padding(.horizontal, 12)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .frame(width: labelWidth, alignment: .leading)
            .accessibilityLabel(Text(habit.name))
            .accessibilityHint(Text(HabitL10n.openDetails))

            ForEach(days, id: \.self) { day in
                DayCheckCircle(
                    habit: habit,
                    store: store,
                    day: day,
                    onCheckIn: onCheckIn,
                    onBackfill: onBackfill,
                    onUndo: onUndo
                )
                .frame(maxWidth: .infinity)
            }
        }
        .frame(minHeight: 54)
        .background(isHovering ? Color.primary.opacity(0.03) : Color.clear)
        .onHover { isHovering = $0 }
        .contextMenu {
            Button(action: onCheckIn) {
                Label(HabitL10n.checkIn, systemImage: "checkmark.circle")
            }
            Button(action: onSkip) {
                Label(HabitL10n.skip, systemImage: "forward.fill")
            }
            Divider()
            Button(action: onEdit) {
                Label(HabitL10n.edit, systemImage: "pencil")
            }
            Button(action: onArchive) {
                Label(
                    habit.isArchived ? HabitL10n.unarchive : HabitL10n.archive,
                    systemImage: habit.isArchived ? "tray.and.arrow.up" : "archivebox"
                )
            }
            Divider()
            Button(role: .destructive, action: onDelete) {
                Label(HabitL10n.delete, systemImage: "trash")
            }
        }
        .accessibilityElement(children: .contain)
    }

    private var frequencyText: String {
        switch habit.frequency {
        case .daily:
            return habit.targetCount > 1
                ? String(format: String(localized: "habit.frequency.dailyTarget.format"), habit.targetCount)
                : String(localized: "habit.frequency.daily")
        case .weekly:
            if habit.daysOfWeek.isEmpty {
                return habit.targetCount > 1
                    ? String(format: String(localized: "habit.frequency.weeklyTarget.format"), habit.targetCount)
                    : String(localized: "habit.frequency.weekly")
            }
            return "\(String(localized: "habit.frequency.weekly")) · \(weekdaySummary)"
        case .monthly:
            return habit.targetCount > 1
                ? String(format: String(localized: "habit.frequency.monthlyTarget.format"), habit.targetCount)
                : String(localized: "habit.frequency.monthly")
        case .everyNDays:
            return String(format: String(localized: "habit.frequency.everyNDays.format"), habit.interval)
        }
    }

    private var weekdaySummary: String {
        let symbols = Calendar.current.shortWeekdaySymbols
        return habit.daysOfWeek.compactMap { day -> String? in
            guard (1...7).contains(day) else { return nil }
            return symbols[day - 1]
        }.joined(separator: " ")
    }
}

// MARK: - Day circle

/// One check-in circle in the week grid. Tapping a past day backfills it, tapping
/// today opens the check-in sheet, tapping a completed day undoes the newest record.
private struct DayCheckCircle: View {
    let habit: HabitItem
    let store: ModuleStore
    let day: Date
    var onCheckIn: () -> Void
    var onBackfill: (Date) -> Void
    var onUndo: (Date) -> Void

    @State private var isHovering = false

    private var calendar: Calendar { Calendar.current }
    private var color: Color { VeyraTheme.projectColor(habit.colorHex) }
    private var isToday: Bool { calendar.isDateInToday(day) }
    private var isFuture: Bool {
        calendar.startOfDay(for: day) > calendar.startOfDay(for: .now)
    }
    private var dayValue: Double {
        HabitMath.dayValue(habit, checkins: store.checkins, on: day)
    }
    private var isCompleted: Bool { dayValue > 0 }
    private var progress: Double {
        min(1, dayValue / Double(max(1, habit.targetCount)))
    }

    var body: some View {
        Button {
            if isFuture { return }
            if isCompleted {
                onUndo(day)
            } else if isToday {
                onCheckIn()
            } else {
                onBackfill(day)
            }
        } label: {
            ZStack {
                Circle()
                    .strokeBorder(strokeColor, lineWidth: isToday ? 2 : 1.5)
                Circle()
                    .fill(fillColor)

                if isCompleted {
                    Image(systemName: "checkmark")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.white)
                }
            }
            .frame(width: 26, height: 26)
        }
        .buttonStyle(.plain)
        .disabled(isFuture)
        .opacity(isFuture ? 0.30 : 1)
        .onHover { isHovering = $0 }
        .help(helpText)
        .accessibilityLabel(Text(helpText))
    }

    private var strokeColor: Color {
        if isCompleted { return color }
        if isToday { return color.opacity(isHovering ? 0.95 : 0.70) }
        if isFuture { return Color.primary.opacity(0.10) }
        return color.opacity(isHovering ? 0.70 : 0.32)
    }

    private var fillColor: Color {
        if isCompleted { return color }
        if progress > 0 { return color.opacity(0.22) }
        if isToday { return color.opacity(isHovering ? 0.22 : 0.10) }
        return .clear
    }

    private var helpText: String {
        let date = day.formatted(date: .abbreviated, time: .omitted)
        if isCompleted {
            return "\(date) · \(String(localized: "weeklyReview.completed"))"
        }
        return "\(date) · \(String(localized: "habit.checkIn"))"
    }
}

// MARK: - Editor

struct HabitEditorView: View {
    let store: ModuleStore
    let habit: HabitItem?

    @Environment(\.dismiss) private var dismiss

    @State private var name: String
    @State private var emoji: String
    @State private var colorHex: String
    @State private var frequency: HabitFrequency
    @State private var daysOfWeek: Set<Int>
    @State private var interval: Int
    @State private var targetCount: Int
    @State private var startDate: Date
    @State private var reminderEnabled: Bool
    @State private var reminderTime: Date
    @State private var pendingDelete = false

    private let emojis = [
        "✓", "📚", "🏃", "💧", "🧘", "💪", "🛌", "🌅", "🥗", "✍️",
        "🎵", "🧹", "💊", "🎯", "🌱", "🔥", "🧠", "❤️", "🚶", "🚭"
    ]

    init(store: ModuleStore, habit: HabitItem?) {
        self.store = store
        self.habit = habit

        let calendar = Calendar.current
        let defaultReminderMinutes = habit == nil
            ? SettingsStore.habitReminderMinutes
            : 9 * 60
        var reminder = calendar.date(
            bySettingHour: defaultReminderMinutes / 60,
            minute: defaultReminderMinutes % 60,
            second: 0,
            of: .now
        ) ?? .now
        if let minutes = habit?.reminderMinutes {
            reminder = calendar.date(
                bySettingHour: minutes / 60,
                minute: minutes % 60,
                second: 0,
                of: .now
            ) ?? reminder
        }

        _name = State(initialValue: habit?.name ?? "")
        _emoji = State(initialValue: habit?.emoji ?? "✓")
        _colorHex = State(initialValue: habit?.colorHex ?? "#5B5BD6")
        _frequency = State(initialValue: habit?.frequency ?? .daily)
        _daysOfWeek = State(initialValue: Set(habit?.daysOfWeek ?? []))
        _interval = State(initialValue: habit?.interval ?? 1)
        _targetCount = State(initialValue: habit?.targetCount ?? SettingsStore.habitDailyGoal)
        _startDate = State(initialValue: calendar.startOfDay(for: habit?.startDate ?? .now))
        _reminderEnabled = State(initialValue: habit?.reminderMinutes != nil)
        _reminderTime = State(initialValue: reminder)
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    nameSection
                    iconSection
                    frequencySection
                    targetSection
                    scheduleSection
                    reminderSection
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
            }

            footer
        }
        .frame(width: 540, height: 660)
        .background(VeyraTheme.windowBackground)
        .confirmationDialog(
            HabitL10n.deleteTitle,
            isPresented: $pendingDelete,
            titleVisibility: .visible
        ) {
            Button(role: .destructive) {
                if let habit {
                    store.deleteHabit(habit)
                }
                dismiss()
            } label: {
                Text(HabitL10n.delete)
            }
            Button(role: .cancel) {
                pendingDelete = false
            } label: {
                Text(String(localized: "action.cancel"))
            }
        } message: {
            Text(habit.map { String(format: HabitL10n.deleteMessage, $0.name) } ?? "")
        }
    }

    private var header: some View {
        HStack {
            Text(habit == nil ? HabitL10n.createTitle : HabitL10n.editTitle)
                .font(.system(size: 20, weight: .semibold))
            Spacer()
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 17))
                    .foregroundStyle(.tertiary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(String(localized: "action.cancel")))
        }
        .padding(20)
    }

    private func section<Content: View>(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: title)
            content()
        }
    }

    private var nameSection: some View {
        section(HabitL10n.fieldName) {
            TextField(HabitL10n.fieldNamePlaceholder, text: $name, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(1...2)
                .font(.system(size: 14))
        }
    }

    private var iconSection: some View {
        section(HabitL10n.fieldIconColor) {
            HStack(alignment: .top, spacing: 16) {
                LazyVGrid(
                    columns: Array(repeating: GridItem(.fixed(28), spacing: 4), count: 10),
                    spacing: 4
                ) {
                    ForEach(emojis, id: \.self) { candidate in
                        Button {
                            emoji = candidate
                        } label: {
                            Text(candidate)
                                .font(.system(size: 14))
                                .frame(width: 26, height: 26)
                                .background(
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .fill(emoji == candidate ? VeyraTheme.accentSoft : .clear)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .strokeBorder(
                                            emoji == candidate ? VeyraTheme.accent : .clear,
                                            lineWidth: 1.5
                                        )
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }

                LazyVGrid(
                    columns: Array(repeating: GridItem(.fixed(26), spacing: 6), count: 4),
                    spacing: 6
                ) {
                    ForEach(VeyraTheme.projectPalette, id: \.self) { hex in
                        ColorSwatch(hex: hex, selectedHex: $colorHex)
                    }
                }
            }
        }
    }

    private var frequencySection: some View {
        section(HabitL10n.fieldFrequency) {
            VStack(alignment: .leading, spacing: 10) {
                Picker(HabitL10n.fieldFrequency, selection: $frequency) {
                    ForEach(HabitFrequency.allCases, id: \.self) { value in
                        Text(HabitL10n.frequencyTitle(value)).tag(value)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()

                if frequency == .weekly {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(daysOfWeek.isEmpty ? HabitL10n.weeklyAnyDay : HabitL10n.weeklyOnDays)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                        WeekdayPicker(selection: $daysOfWeek)
                    }
                }

                if frequency == .everyNDays {
                    Stepper(value: $interval, in: 1...365) {
                        Text(String(format: HabitL10n.everyNDaysFormat, interval))
                            .font(.system(size: 12))
                    }
                }
            }
        }
    }

    private var targetSection: some View {
        section(HabitL10n.fieldTarget) {
            Stepper(value: $targetCount, in: 1...20) {
                Text(String(
                    format: HabitL10n.targetLabelFormat(frequency),
                    targetCount
                ))
                .font(.system(size: 12))
            }
        }
    }

    private var scheduleSection: some View {
        section(HabitL10n.fieldStartDate) {
            DatePicker(
                HabitL10n.fieldStartDate,
                selection: $startDate,
                displayedComponents: .date
            )
            .datePickerStyle(.field)
            .labelsHidden()
        }
    }

    private var reminderSection: some View {
        section(HabitL10n.fieldReminder) {
            VStack(alignment: .leading, spacing: 8) {
                Toggle(HabitL10n.fieldReminderToggle, isOn: $reminderEnabled)
                    .font(.system(size: 12))
                if reminderEnabled {
                    DatePicker(
                        HabitL10n.fieldReminderTime,
                        selection: $reminderTime,
                        displayedComponents: .hourAndMinute
                    )
                    .datePickerStyle(.field)
                    .labelsHidden()
                }
            }
        }
    }

    private var footer: some View {
        HStack {
            if habit != nil {
                Button(role: .destructive) {
                    pendingDelete = true
                } label: {
                    Text(HabitL10n.delete)
                }
            }

            Spacer()

            Button {
                dismiss()
            } label: {
                Text(String(localized: "action.cancel"))
            }
            .keyboardShortcut(.cancelAction)

            Button {
                save()
            } label: {
                Text(HabitL10n.save)
            }
            .buttonStyle(.borderedProminent)
            .disabled(!canSave)
            .keyboardShortcut(.defaultAction)
        }
        .padding(20)
        .background(Color.primary.opacity(0.03))
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        var minutes: Int?
        if reminderEnabled {
            let components = Calendar.current.dateComponents([.hour, .minute], from: reminderTime)
            minutes = (components.hour ?? 0) * 60 + (components.minute ?? 0)
            HabitReminderScheduler.requestAuthorization()
        }

        if let habit {
            habit.name = trimmed
            habit.emoji = emoji
            habit.colorHex = colorHex
            habit.frequency = frequency
            habit.daysOfWeek = Array(daysOfWeek).sorted()
            habit.interval = interval
            habit.targetCount = targetCount
            habit.startDate = Calendar.current.startOfDay(for: startDate)
            habit.reminderMinutes = minutes
            store.saveHabit(habit)
        } else {
            store.addHabit(
                name: trimmed,
                emoji: emoji,
                colorHex: colorHex,
                frequency: frequency,
                daysOfWeek: Array(daysOfWeek).sorted(),
                interval: interval,
                targetCount: targetCount,
                startDate: Calendar.current.startOfDay(for: startDate),
                reminderMinutes: minutes
            )
        }
        dismiss()
    }
}

/// A round color swatch with a white ring on the selected color.
struct ColorSwatch: View {
    let hex: String
    @Binding var selectedHex: String

    var body: some View {
        Button {
            selectedHex = hex
        } label: {
            ZStack {
                Circle()
                    .fill(VeyraTheme.projectColor(hex))
                    .frame(width: 22, height: 22)
                if selectedHex == hex {
                    Circle()
                        .strokeBorder(Color.primary.opacity(0.18), lineWidth: 1)
                        .frame(width: 26, height: 26)
                    Image(systemName: "checkmark")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.white)
                }
            }
            .frame(width: 26, height: 26)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(hex))
        .accessibilityAddTraits(selectedHex == hex ? [.isSelected] : [])
    }
}

// MARK: - Check-in sheet

struct HabitCheckInView: View {
    let store: ModuleStore
    let habit: HabitItem

    @Environment(\.dismiss) private var dismiss

    @State private var value: Double = 1
    @State private var note = ""
    @State private var date = Date.now

    private var maxDate: Date { Calendar.current.startOfDay(for: .now) }
    private var minDate: Date {
        Calendar.current.date(byAdding: .day, value: -90, to: maxDate) ?? maxDate
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(HabitL10n.checkInTitle)
                        .font(.system(size: 18, weight: .semibold))
                    Text(habit.name)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 12) {
                Stepper(value: $value, in: 1...max(1, Double(habit.targetCount))) {
                    Text(String(format: HabitL10n.checkInValueFormat, Int(value)))
                        .font(.system(size: 14, weight: .medium).monospacedDigit())
                }
                .frame(maxWidth: .infinity)

                VStack(alignment: .leading, spacing: 2) {
                    Text(HabitL10n.fieldDate)
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                    DatePicker("", selection: $date, in: minDate...maxDate, displayedComponents: .date)
                        .datePickerStyle(.field)
                        .labelsHidden()
                }
            }

            TextField(HabitL10n.checkInNotePlaceholder, text: $note, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(1...3)
                .font(.system(size: 13))

            HStack {
                Button(role: .destructive) {
                    store.skip(habit, on: date)
                    dismiss()
                } label: {
                    Text(HabitL10n.skip)
                }

                Spacer()

                Button {
                    dismiss()
                } label: {
                    Text(String(localized: "action.cancel"))
                }
                .keyboardShortcut(.cancelAction)

                Button {
                    store.checkIn(habit, on: date, value: value, note: note)
                    dismiss()
                } label: {
                    Text(HabitL10n.save)
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 440)
        .background(VeyraTheme.windowBackground)
    }
}

// MARK: - Localization

enum HabitL10n {
    static var title: String { String(localized: "habit.title") }
    static var subtitle: String { String(localized: "habit.subtitle") }
    static var add: String { String(localized: "habit.add") }
    static var filterActive: String { String(localized: "habit.filter.active") }
    static var filterArchived: String { String(localized: "habit.filter.archived") }
    static var filterAll: String { String(localized: "habit.filter.all") }
    static var countFormat: String { String(localized: "habit.count.format") }
    static var emptyTitle: String { String(localized: "habit.empty.title") }
    static var emptySubtitle: String { String(localized: "habit.empty.subtitle") }
    static var emptyAction: String { String(localized: "habit.empty.action") }
    static var emptyArchivedTitle: String { String(localized: "habit.empty.archived.title") }
    static var emptyArchivedSubtitle: String { String(localized: "habit.empty.archived.subtitle") }
    static var checkIn: String { String(localized: "habit.checkIn") }
    static var openDetails: String { String(localized: "habit.openDetails") }
    static var skip: String { String(localized: "habit.skip") }
    static var undoCheckIn: String { String(localized: "habit.undoCheckIn") }
    static var edit: String { String(localized: "habit.edit") }
    static var archive: String { String(localized: "habit.archive") }
    static var unarchive: String { String(localized: "habit.unarchive") }
    static var delete: String { String(localized: "habit.delete") }
    static var deleteTitle: String { String(localized: "habit.delete.confirm.title") }
    static var deleteMessage: String { String(localized: "habit.delete.confirm.message") }
    static var errorTitle: String { String(localized: "habit.error.title") }
    static var save: String { String(localized: "habit.save") }

    static var daily: String { String(localized: "habit.frequency.daily") }
    static var weekly: String { String(localized: "habit.frequency.weekly") }
    static var monthly: String { String(localized: "habit.frequency.monthly") }
    static var dailyTargetFormat: String { String(localized: "habit.frequency.dailyTarget.format") }
    static var weeklyTargetFormat: String { String(localized: "habit.frequency.weeklyTarget.format") }
    static var monthlyTargetFormat: String { String(localized: "habit.frequency.monthlyTarget.format") }
    static var everyNDaysFormat: String { String(localized: "habit.frequency.everyNDays.format") }

    static var dueToday: String { String(localized: "habit.progress.dueToday") }
    static var completedToday: String { String(localized: "habit.progress.completedToday") }
    static var completedHelp: String { String(localized: "habit.progress.completedHelp") }

    static var createTitle: String { String(localized: "habit.editor.create") }
    static var editTitle: String { String(localized: "habit.editor.edit") }
    static var fieldName: String { String(localized: "habit.editor.name") }
    static var fieldNamePlaceholder: String { String(localized: "habit.editor.name.placeholder") }
    static var fieldIconColor: String { String(localized: "habit.editor.iconColor") }
    static var fieldFrequency: String { String(localized: "habit.editor.frequency") }
    static var fieldTarget: String { String(localized: "habit.editor.target") }
    static var fieldStartDate: String { String(localized: "habit.editor.startDate") }
    static var fieldReminder: String { String(localized: "habit.editor.reminder") }
    static var fieldReminderToggle: String { String(localized: "habit.editor.reminder.toggle") }
    static var fieldReminderTime: String { String(localized: "habit.editor.reminder.time") }
    static var fieldDate: String { String(localized: "habit.editor.date") }
    static var weeklyAnyDay: String { String(localized: "habit.editor.weekly.anyDay") }
    static var weeklyOnDays: String { String(localized: "habit.editor.weekly.onDays") }

    static var checkInTitle: String { String(localized: "habit.checkin.title") }
    static var checkInValueFormat: String { String(localized: "habit.checkin.value.format") }
    static var checkInNotePlaceholder: String { String(localized: "habit.checkin.note.placeholder") }

    static func frequencyTitle(_ frequency: HabitFrequency) -> String {
        switch frequency {
        case .daily: daily
        case .weekly: weekly
        case .monthly: monthly
        case .everyNDays: String(localized: "habit.frequency.title.everyNDays")
        }
    }

    static func targetLabelFormat(_ frequency: HabitFrequency) -> String {
        switch frequency {
        case .daily: String(localized: "habit.target.daily.format")
        case .weekly: String(localized: "habit.target.weekly.format")
        case .monthly: String(localized: "habit.target.monthly.format")
        case .everyNDays: String(localized: "habit.target.everyNDays.format")
        }
    }

}
