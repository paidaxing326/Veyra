import SwiftUI

// MARK: - Shared module chrome

/// Title + optional subtitle + trailing actions, on the same 20pt page inset the
/// three module screens share (DESIGN §4.1).
struct ModulePageHeader<Trailing: View>: View {
    let title: String
    var subtitle: String?
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 26, weight: .semibold))
                    .lineLimit(1)
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 12))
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
        .accessibilityLabel(Text(VeyraL10n.text(
            "habit.streak.accessibility",
            en: "\(count) day streak",
            zh: "连续 \(count) 天"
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
    @State private var editorTarget: HabitEditorTarget?
    @State private var checkInTarget: HabitItem?
    @State private var detailTarget: HabitItem?
    @State private var deleteTarget: HabitItem?
    @State private var showError = false

    private var visibleHabits: [HabitItem] {
        switch filter {
        case .active: store.activeHabits
        case .archived: store.archivedHabits
        case .all: store.habits
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                filterBar

                if visibleHabits.isEmpty {
                    emptyState
                } else {
                    LazyVGrid(
                        columns: [GridItem(.adaptive(minimum: 272, maximum: 360), spacing: 12)],
                        alignment: .leading,
                        spacing: 12
                    ) {
                        ForEach(visibleHabits, id: \.id) { habit in
                            HabitCard(
                                habit: habit,
                                store: store,
                                onOpen: { detailTarget = habit },
                                onCheckIn: { checkInTarget = habit },
                                onEdit: { editorTarget = HabitEditorTarget(habit: habit) },
                                onSkip: { store.skip(habit) },
                                onUndo: { store.undoCheckIn(for: habit) },
                                onArchive: { store.setArchived(!habit.isArchived, for: habit) },
                                onDelete: { deleteTarget = habit }
                            )
                        }
                    }
                }
            }
            .padding(20)
        }
        .background(VeyraTheme.windowBackground)
        .navigationTitle(Text(HabitL10n.title))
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
                Text(VeyraL10n.text("action.cancel", en: "Cancel", zh: "取消"))
            }
        } message: { habit in
            Text(String(
                format: HabitL10n.deleteMessage,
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
                    Text(VeyraL10n.text("action.ok", en: "OK", zh: "好"))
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
            Button {
                editorTarget = HabitEditorTarget(habit: nil)
            } label: {
                Label(HabitL10n.add, systemImage: "plus")
            }
            .buttonStyle(.borderedProminent)
            .accessibilityLabel(Text(HabitL10n.add))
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

            Text(String(format: HabitL10n.countFormat, visibleHabits.count))
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)
        }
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

// MARK: - Habit card

private struct HabitCard: View {
    let habit: HabitItem
    let store: ModuleStore
    var onOpen: () -> Void
    var onCheckIn: () -> Void
    var onEdit: () -> Void
    var onSkip: () -> Void
    var onUndo: () -> Void
    var onArchive: () -> Void
    var onDelete: () -> Void

    @State private var isHovering = false

    private var color: Color { VeyraTheme.projectColor(habit.colorHex) }
    private var isCompleted: Bool {
        HabitMath.isCompleted(habit, checkins: store.checkins, on: .now)
    }
    private var streak: Int {
        HabitMath.currentStreak(habit, checkins: store.checkins)
    }
    private var todayValue: Double {
        guard let interval = Calendar.current.dateInterval(of: .day, for: .now) else { return 0 }
        return HabitMath.value(habit, checkins: store.checkins, in: interval)
    }

    var body: some View {
        // The card itself is one button so keyboard focus and VoiceOver can open the
        // detail; the check-in control is a sibling layered on top rather than a
        // nested button, which keeps both hit targets independent.
        ZStack(alignment: .bottomTrailing) {
            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .top, spacing: 10) {
                        emojiTile

                        VStack(alignment: .leading, spacing: 3) {
                            Text(habit.name)
                                .font(.system(size: 13.5, weight: .semibold))
                                .lineLimit(1)
                                .foregroundStyle(habit.isArchived ? .secondary : .primary)

                            Text(frequencyText)
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }

                        Spacer(minLength: 4)

                        if streak > 0 {
                            StreakBadge(count: streak)
                        }
                    }

                    Rectangle()
                        .fill(Color.primary.opacity(0.06))
                        .frame(height: 1)

                    HStack(spacing: 8) {
                        Text(progressText)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(isCompleted ? .green : .secondary)
                            .lineLimit(1)

                        Spacer(minLength: 4)

                        // Reserves the corner the check button occupies.
                        Color.clear.frame(width: 28, height: 28)
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(VeyraTheme.cardBackground)
                        .shadow(color: VeyraTheme.shadow, radius: 8, y: 2)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(
                            isCompleted
                                ? color.opacity(0.35)
                                : Color.primary.opacity(isHovering ? 0.10 : 0.04),
                            lineWidth: 1
                        )
                )
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(habit.name))
            .accessibilityHint(Text(HabitL10n.openDetails))

            checkButton
                .padding(.trailing, 14)
                .padding(.bottom, 14)
        }
        .onHover { isHovering = $0 }
        .contextMenu {
            Button(action: onCheckIn) {
                Label(HabitL10n.checkIn, systemImage: "checkmark.circle")
            }
            Button(action: onSkip) {
                Label(HabitL10n.skip, systemImage: "forward.fill")
            }
            if isCompleted {
                Button(action: onUndo) {
                    Label(HabitL10n.undoCheckIn, systemImage: "arrow.uturn.backward")
                }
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

    private var emojiTile: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(color.opacity(0.14))
            Text(habit.emoji)
                .font(.system(size: 17))
        }
        .frame(width: 34, height: 34)
    }

    private var checkButton: some View {
        Button {
            if isCompleted {
                onOpen()
            } else {
                onCheckIn()
            }
        } label: {
            ZStack {
                Circle()
                    .strokeBorder(
                        isCompleted ? color : color.opacity(isHovering ? 0.65 : 0.40),
                        lineWidth: 2
                    )
                    .background(
                        Circle().fill(isCompleted ? color : color.opacity(isHovering ? 0.20 : 0.10))
                    )

                if isCompleted {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                }
            }
            .frame(width: 28, height: 28)
        }
        .buttonStyle(.plain)
        .help(isCompleted ? HabitL10n.completedHelp : HabitL10n.checkIn)
        .accessibilityLabel(Text(isCompleted ? HabitL10n.completedHelp : HabitL10n.checkIn))
    }

    private var frequencyText: String {
        switch habit.frequency {
        case .daily:
            return habit.targetCount > 1
                ? String(format: HabitL10n.dailyTargetFormat, habit.targetCount)
                : HabitL10n.daily
        case .weekly:
            if habit.daysOfWeek.isEmpty {
                return habit.targetCount > 1
                    ? String(format: HabitL10n.weeklyTargetFormat, habit.targetCount)
                    : HabitL10n.weekly
            }
            return "\(HabitL10n.weekly) · \(weekdaySummary)"
        case .monthly:
            return habit.targetCount > 1
                ? String(format: HabitL10n.monthlyTargetFormat, habit.targetCount)
                : HabitL10n.monthly
        case .everyNDays:
            return String(format: HabitL10n.everyNDaysFormat, habit.interval)
        }
    }

    private var weekdaySummary: String {
        let symbols = Calendar.current.shortWeekdaySymbols
        return habit.daysOfWeek.compactMap { day -> String? in
            guard (1...7).contains(day) else { return nil }
            return symbols[day - 1]
        }.joined(separator: " ")
    }

    private var progressText: String {
        if isCompleted { return HabitL10n.completedToday }
        if habit.targetCount > 1 {
            return "\(Int(todayValue))/\(habit.targetCount)"
        }
        return HabitL10n.dueToday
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
        var reminder = calendar.date(
            bySettingHour: 9,
            minute: 0,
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
        _targetCount = State(initialValue: habit?.targetCount ?? 1)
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
        .frame(width: 540, height: 620)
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
                Text(VeyraL10n.text("action.cancel", en: "Cancel", zh: "取消"))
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
            .accessibilityLabel(Text(VeyraL10n.text("action.cancel", en: "Cancel", zh: "取消")))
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

                VStack(alignment: .leading, spacing: 6) {
                    ForEach(VeyraTheme.projectPalette, id: \.self) { hex in
                        ColorButton(hex: hex, selectedHex: $colorHex)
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
                Text(VeyraL10n.text("action.cancel", en: "Cancel", zh: "取消"))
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

struct ColorButton: View {
    let hex: String
    @Binding var selectedHex: String

    var body: some View {
        Button {
            selectedHex = hex
        } label: {
            HStack(spacing: 8) {
                Circle()
                    .fill(VeyraTheme.projectColor(hex))
                    .frame(width: 14, height: 14)
                    .overlay(
                        Circle().strokeBorder(
                            selectedHex == hex ? Color.primary : .clear,
                            lineWidth: 1.5
                        )
                    )
                Text(selectedHex == hex ? VeyraL10n.text("habit.color.selected", en: "Selected", zh: "已选") : " ")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
            .frame(width: 72, alignment: .leading)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(hex))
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
                    Text(VeyraL10n.text("action.cancel", en: "Cancel", zh: "取消"))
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
    static var title: String { t("habit.title", "Habits", "习惯") }
    static var subtitle: String { t("habit.subtitle", "Small actions, repeated until they stick.", "把小行动重复成习惯。") }
    static var add: String { t("habit.add", "New Habit", "新建习惯") }
    static var filterActive: String { t("habit.filter.active", "Active", "进行中") }
    static var filterArchived: String { t("habit.filter.archived", "Archived", "已归档") }
    static var filterAll: String { t("habit.filter.all", "All", "全部") }
    static var countFormat: String { t("habit.count.format", "%d habits", "%d 个习惯") }
    static var emptyTitle: String { t("habit.empty.title", "No habits yet", "还没有习惯") }
    static var emptySubtitle: String { t("habit.empty.subtitle", "Create your first habit and start a streak.", "创建第一个习惯，开始连续打卡。") }
    static var emptyAction: String { t("habit.empty.action", "Create a Habit", "新建习惯") }
    static var emptyArchivedTitle: String { t("habit.empty.archived.title", "No archived habits", "没有已归档的习惯") }
    static var emptyArchivedSubtitle: String { t("habit.empty.archived.subtitle", "Archived habits keep their history.", "归档的习惯会保留历史记录。") }
    static var checkIn: String { t("habit.checkIn", "Check in", "打卡") }
    static var openDetails: String { t("habit.openDetails", "Open details", "打开详情") }
    static var skip: String { t("habit.skip", "Skip", "跳过") }
    static var undoCheckIn: String { t("habit.undoCheckIn", "Undo check-in", "撤销打卡") }
    static var edit: String { t("habit.edit", "Edit", "编辑") }
    static var archive: String { t("habit.archive", "Archive", "归档") }
    static var unarchive: String { t("habit.unarchive", "Unarchive", "取消归档") }
    static var delete: String { t("habit.delete", "Delete", "删除") }
    static var deleteTitle: String { t("habit.delete.confirm.title", "Delete this habit?", "删除这个习惯？") }
    static var deleteMessage: String { t("habit.delete.confirm.message", "“%@” and its check-in history will be hidden.", "“%@”及其打卡记录将被隐藏。") }
    static var errorTitle: String { t("habit.error.title", "Something went wrong", "出了点问题") }
    static var save: String { t("habit.save", "Save", "保存") }

    static var daily: String { t("habit.frequency.daily", "Daily", "每天") }
    static var weekly: String { t("habit.frequency.weekly", "Weekly", "每周") }
    static var monthly: String { t("habit.frequency.monthly", "Monthly", "每月") }
    static var dailyTargetFormat: String { t("habit.frequency.dailyTarget.format", "Daily · %d times", "每天 · %d 次") }
    static var weeklyTargetFormat: String { t("habit.frequency.weeklyTarget.format", "Weekly · %d times", "每周 · %d 次") }
    static var monthlyTargetFormat: String { t("habit.frequency.monthlyTarget.format", "Monthly · %d times", "每月 · %d 次") }
    static var everyNDaysFormat: String { t("habit.frequency.everyNDays.format", "Every %d days", "每 %d 天") }

    static var dueToday: String { t("habit.progress.dueToday", "Due today", "今日待打卡") }
    static var completedToday: String { t("habit.progress.completedToday", "Done today", "今日已完成") }
    static var completedHelp: String { t("habit.progress.completedHelp", "Completed — open details", "今日已完成，打开详情") }

    static var createTitle: String { t("habit.editor.create", "New Habit", "新建习惯") }
    static var editTitle: String { t("habit.editor.edit", "Edit Habit", "编辑习惯") }
    static var fieldName: String { t("habit.editor.name", "Name", "名称") }
    static var fieldNamePlaceholder: String { t("habit.editor.name.placeholder", "e.g. Read 20 minutes", "例如：阅读 20 分钟") }
    static var fieldIconColor: String { t("habit.editor.iconColor", "Icon & color", "图标与颜色") }
    static var fieldFrequency: String { t("habit.editor.frequency", "Frequency", "频率") }
    static var fieldTarget: String { t("habit.editor.target", "Target", "目标") }
    static var fieldStartDate: String { t("habit.editor.startDate", "Start date", "开始日期") }
    static var fieldReminder: String { t("habit.editor.reminder", "Reminder", "提醒") }
    static var fieldReminderToggle: String { t("habit.editor.reminder.toggle", "Remind me every due day", "在每个打卡日提醒我") }
    static var fieldReminderTime: String { t("habit.editor.reminder.time", "Time", "时间") }
    static var fieldDate: String { t("habit.editor.date", "Date", "日期") }
    static var weeklyAnyDay: String { t("habit.editor.weekly.anyDay", "Any day of the week", "一周中的任意一天") }
    static var weeklyOnDays: String { t("habit.editor.weekly.onDays", "Repeat on these days", "在这些天重复") }

    static var checkInTitle: String { t("habit.checkin.title", "Check in", "打卡") }
    static var checkInValueFormat: String { t("habit.checkin.value.format", "%d times", "%d 次") }
    static var checkInNotePlaceholder: String { t("habit.checkin.note.placeholder", "Add a note (optional)", "添加备注（可选）") }

    static func frequencyTitle(_ frequency: HabitFrequency) -> String {
        switch frequency {
        case .daily: daily
        case .weekly: weekly
        case .monthly: monthly
        case .everyNDays: t("habit.frequency.title.everyNDays", "Interval", "间隔")
        }
    }

    static func targetLabelFormat(_ frequency: HabitFrequency) -> String {
        switch frequency {
        case .daily: t("habit.target.daily.format", "Target %d times per day", "每天目标 %d 次")
        case .weekly: t("habit.target.weekly.format", "Target %d times per week", "每周目标 %d 次")
        case .monthly: t("habit.target.monthly.format", "Target %d times per month", "每月目标 %d 次")
        case .everyNDays: t("habit.target.everyNDays.format", "Target %d times per due day", "每个打卡日目标 %d 次")
        }
    }

    static func t(_ key: String, _ en: String, _ zh: String) -> String {
        VeyraL10n.text(key, en: en, zh: zh)
    }
}
