import SwiftUI

/// Habit detail: streaks, a 12-week heatmap and the check-in history.
///
/// Mirrors the TickTick habit detail's three questions — "am I keeping it up?",
/// "what does the last quarter look like?" and "what did I record?" — without
/// copying its chrome.
struct HabitDetailView: View {
    @ObservedObject var store: ModuleStore
    let habit: HabitItem

    @Environment(\.dismiss) private var dismiss

    @State private var showCheckIn = false
    @State private var showEditor = false
    @State private var pendingDeleteCheckIn: HabitCheckinItem?
    @State private var pendingDeleteHabit = false

    private var color: Color { VeyraTheme.projectColor(habit.colorHex) }
    private var calendar: Calendar { Calendar.current }

    private var records: [HabitCheckinItem] {
        store.checkins(for: habit)
    }

    var body: some View {
        VStack(spacing: 0) {
            header

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    statsRow
                    heatmapCard
                    historyCard
                }
                .padding(20)
            }
        }
        .frame(width: 800, height: 660)
        .background(VeyraTheme.windowBackground)
        .sheet(isPresented: $showCheckIn) {
            HabitCheckInView(store: store, habit: habit)
        }
        .sheet(isPresented: $showEditor) {
            HabitEditorView(store: store, habit: habit)
        }
        .confirmationDialog(
            HabitL10n.deleteCheckInTitle,
            isPresented: Binding(
                get: { pendingDeleteCheckIn != nil },
                set: { if !$0 { pendingDeleteCheckIn = nil } }
            ),
            titleVisibility: .visible,
            presenting: pendingDeleteCheckIn
        ) { record in
            Button(role: .destructive) {
                store.deleteCheckIn(record)
            } label: {
                Text(HabitL10n.delete)
            }
            Button(role: .cancel) {
                pendingDeleteCheckIn = nil
            } label: {
                Text(VeyraL10n.text("action.cancel", en: "Cancel", zh: "取消"))
            }
        } message: { _ in
            Text(HabitL10n.deleteCheckInMessage)
        }
        .confirmationDialog(
            HabitL10n.deleteTitle,
            isPresented: $pendingDeleteHabit,
            titleVisibility: .visible
        ) {
            Button(role: .destructive) {
                store.deleteHabit(habit)
                dismiss()
            } label: {
                Text(HabitL10n.delete)
            }
            Button(role: .cancel) {
                pendingDeleteHabit = false
            } label: {
                Text(VeyraL10n.text("action.cancel", en: "Cancel", zh: "取消"))
            }
        } message: {
            Text(String(format: HabitL10n.deleteMessage, habit.name))
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(color.opacity(0.14))
                Text(habit.emoji)
                    .font(.system(size: 22))
            }
            .frame(width: 44, height: 44)

            VStack(alignment: .leading, spacing: 3) {
                Text(habit.name)
                    .font(.system(size: 21, weight: .semibold))
                    .lineLimit(1)
                Text(frequencyText)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            Button {
                showCheckIn = true
            } label: {
                Label(HabitL10n.checkIn, systemImage: "checkmark.circle.fill")
            }
            .buttonStyle(.borderedProminent)

            Menu {
                Button {
                    showCheckIn = true
                } label: {
                    Label(HabitL10n.checkIn, systemImage: "checkmark.circle")
                }
                Button {
                    store.skip(habit)
                } label: {
                    Label(HabitL10n.skip, systemImage: "forward.fill")
                }
                if HabitMath.isCompleted(habit, checkins: store.checkins, on: .now) {
                    Button {
                        store.undoCheckIn(for: habit)
                    } label: {
                        Label(HabitL10n.undoCheckIn, systemImage: "arrow.uturn.backward")
                    }
                }
                Divider()
                Button {
                    showEditor = true
                } label: {
                    Label(HabitL10n.edit, systemImage: "pencil")
                }
                Button {
                    store.setArchived(!habit.isArchived, for: habit)
                } label: {
                    Label(
                        habit.isArchived ? HabitL10n.unarchive : HabitL10n.archive,
                        systemImage: habit.isArchived ? "tray.and.arrow.up" : "archivebox"
                    )
                }
                Divider()
                Button(role: .destructive) {
                    pendingDeleteHabit = true
                } label: {
                    Label(HabitL10n.delete, systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .font(.system(size: 18))
                    .foregroundStyle(.secondary)
            }
            .menuStyle(.borderlessButton)
            .frame(width: 28)
            .accessibilityLabel(Text(VeyraL10n.text("habit.moreActions", en: "More actions", zh: "更多操作")))

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(.tertiary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(VeyraL10n.text("action.close", en: "Close", zh: "关闭")))
        }
        .padding(20)
        .background(VeyraTheme.cardBackground)
    }

    private var frequencyText: String {
        switch habit.frequency {
        case .daily:
            return String(format: HabitL10n.dailyTargetFormat, habit.targetCount)
        case .weekly:
            if habit.daysOfWeek.isEmpty {
                return String(format: HabitL10n.weeklyTargetFormat, habit.targetCount)
            }
            return "\(HabitL10n.weekly) · \(weekdaySummary)"
        case .monthly:
            return String(format: HabitL10n.monthlyTargetFormat, habit.targetCount)
        case .everyNDays:
            return String(format: HabitL10n.everyNDaysFormat, habit.interval)
        }
    }

    private var weekdaySummary: String {
        let symbols = calendar.shortWeekdaySymbols
        return habit.daysOfWeek.compactMap { day -> String? in
            guard (1...7).contains(day) else { return nil }
            return symbols[day - 1]
        }.joined(separator: " ")
    }

    // MARK: - Stats

    private var statsRow: some View {
        HStack(spacing: 12) {
            ModuleStatTile(
                title: HabitL10n.statCurrent,
                value: String(
                    format: HabitL10n.streakFormat(frequency: habit.frequency),
                    HabitMath.currentStreak(habit, checkins: records)
                ),
                caption: HabitL10n.statCurrentCaption,
                systemImage: "flame.fill",
                tint: .orange
            )
            ModuleStatTile(
                title: HabitL10n.statBest,
                value: String(
                    format: HabitL10n.streakFormat(frequency: habit.frequency),
                    HabitMath.bestStreak(habit, checkins: records)
                ),
                caption: HabitL10n.statBestCaption,
                systemImage: "trophy",
                tint: VeyraTheme.priorityMedium
            )
            ModuleStatTile(
                title: HabitL10n.statTotal,
                value: String(
                    format: HabitL10n.checkInsCountFormat,
                    HabitMath.totalCheckins(habit, checkins: records)
                ),
                caption: HabitL10n.statTotalCaption,
                systemImage: "checkmark.seal.fill",
                tint: VeyraTheme.accent
            )
            ModuleStatTile(
                title: HabitL10n.statRate,
                value: Self.percentFormatter.string(
                    from: NSNumber(value: HabitMath.completionRate(habit, checkins: records, days: 30))
                ) ?? "0%",
                caption: HabitL10n.statRateCaption,
                systemImage: "chart.pie",
                tint: .teal
            )
        }
    }

    private static let percentFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .percent
        formatter.maximumFractionDigits = 0
        return formatter
    }()

    // MARK: - Heatmap

    private var heatmapCard: some View {
        GeometryReader { proxy in
            let weekCount = max(12, min(52, Int((proxy.size.width - 28) / 19)))
            let weeks = makeWeeks(count: weekCount)

            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    SectionHeader(
                        title: weekCount >= 40
                            ? HabitL10n.heatmapYearTitle
                            : HabitL10n.heatmapTitle
                    )
                    Spacer()
                    HStack(spacing: 6) {
                        Text(HabitL10n.heatmapLess)
                            .font(.system(size: 10))
                            .foregroundStyle(.tertiary)
                        ForEach(0..<4, id: \.self) { level in
                            RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                                .fill(color.opacity([0.12, 0.36, 0.64, 1.0][level]))
                                .frame(width: 11, height: 11)
                        }
                        Text(HabitL10n.heatmapMore)
                            .font(.system(size: 10))
                            .foregroundStyle(.tertiary)
                    }
                }

                HStack(alignment: .top, spacing: 6) {
                    VStack(spacing: 3) {
                        ForEach(0..<7, id: \.self) { row in
                            Text(weekdayLabel(row))
                                .font(.system(size: 9))
                                .foregroundStyle(.tertiary)
                                .frame(width: 22, height: 16, alignment: .trailing)
                        }
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 3) {
                            ForEach(Array(weeks.enumerated()), id: \.offset) { index, week in
                                Text(monthLabel(for: week, index: index, in: weeks))
                                    .font(.system(size: 9))
                                    .foregroundStyle(.tertiary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.6)
                                    .frame(width: 19, alignment: .leading)
                            }
                        }

                        ForEach(0..<7, id: \.self) { row in
                            HStack(spacing: 3) {
                                ForEach(0..<weeks.count, id: \.self) { column in
                                    let day = weeks[column][row]
                                    HeatmapCell(
                                        color: cellColor(for: day),
                                        isFuture: day > calendar.startOfDay(for: .now)
                                    )
                                    .help(cellHelp(for: day))
                                }
                            }
                        }
                    }
                }
            }
        }
        .frame(height: 190)
        .veyraCard()
    }

    private func makeWeeks(count: Int) -> [[Date]] {
        let today = calendar.startOfDay(for: .now)
        let thisWeek = calendar.dateInterval(of: .weekOfYear, for: today)?.start ?? today
        let firstWeek = calendar.date(byAdding: .weekOfYear, value: -(count - 1), to: thisWeek) ?? thisWeek

        return (0..<count).map { weekOffset in
            let weekStart = calendar.date(byAdding: .weekOfYear, value: weekOffset, to: firstWeek) ?? firstWeek
            return (0..<7).map { dayOffset in
                calendar.date(byAdding: .day, value: dayOffset, to: weekStart) ?? weekStart
            }
        }
    }

    private func weekdayLabel(_ row: Int) -> String {
        // Only label Mon / Wed / Fri so the gutter stays quiet.
        let symbols = calendar.veryShortWeekdaySymbols
        let first = calendar.firstWeekday - 1
        let index = (first + row) % 7
        return row % 2 == 0 ? symbols[index] : ""
    }

    private func monthLabel(for week: [Date], index: Int, in weeks: [[Date]]) -> String {
        guard let first = week.first else { return "" }
        let month = calendar.component(.month, from: first)
        if index == 0 { return calendar.shortMonthSymbols[month - 1] }
        guard let previousFirst = weeks[index - 1].first else { return "" }
        let previousMonth = calendar.component(.month, from: previousFirst)
        return month == previousMonth ? "" : calendar.shortMonthSymbols[month - 1]
    }

    private func cellColor(for day: Date) -> Color {
        guard day <= calendar.startOfDay(for: .now) else { return .clear }
        guard HabitMath.isDue(habit, on: day, calendar: calendar) else {
            return Color.primary.opacity(0.035)
        }

        let intensity = HabitMath.intensity(habit, checkins: records, on: day, calendar: calendar)
        if intensity > 0 {
            return color.opacity(0.15 + 0.85 * intensity)
        }

        if let interval = HabitMath.period(for: habit, containing: day, calendar: calendar),
           HabitMath.hasSkip(habit, checkins: records, in: interval) {
            return Color.secondary.opacity(0.28)
        }

        return color.opacity(0.10)
    }

    private func cellHelp(for day: Date) -> String {
        let date = day.formatted(date: .abbreviated, time: .omitted)
        guard day <= calendar.startOfDay(for: .now),
              HabitMath.isDue(habit, on: day, calendar: calendar),
              let interval = HabitMath.period(for: habit, containing: day, calendar: calendar) else {
            return date
        }
        let value = HabitMath.value(habit, checkins: records, in: interval)
        return "\(date) · \(Int(value))/\(habit.targetCount)"
    }

    // MARK: - History

    private var historyCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: HabitL10n.historyTitle)

            if records.isEmpty {
                Text(HabitL10n.historyEmpty)
                    .font(.system(size: 12))
                    .foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 12)
            } else {
                VStack(spacing: 2) {
                    ForEach(records.prefix(40), id: \.id) { record in
                        historyRow(record)
                    }
                }
            }
        }
        .veyraCard()
    }

    private func historyRow(_ record: HabitCheckinItem) -> some View {
        HStack(spacing: 10) {
            Image(systemName: record.kind == .skip ? "nosign" : "checkmark.circle.fill")
                .font(.system(size: 12))
                .foregroundStyle(record.kind == .skip ? Color.secondary : color)

            VStack(alignment: .leading, spacing: 2) {
                Text(record.date.formatted(date: .abbreviated, time: .omitted))
                    .font(.system(size: 12, weight: .medium))
                if !record.note.isEmpty {
                    Text(record.note)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 8)

            Text(record.kind == .skip
                ? HabitL10n.skip
                : String(format: HabitL10n.checkInValueFormat, Int(record.value)))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)

            Button {
                pendingDeleteCheckIn = record
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
            }
            .buttonStyle(.plain)
            .help(HabitL10n.delete)
            .accessibilityLabel(Text(HabitL10n.deleteCheckInTitle))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: VeyraRadius.control, style: .continuous)
                .fill(Color.primary.opacity(0.03))
        )
    }
}

private struct HeatmapCell: View {
    let color: Color
    let isFuture: Bool

    var body: some View {
        RoundedRectangle(cornerRadius: 3.5, style: .continuous)
            .fill(color)
            .frame(width: 16, height: 16)
            .opacity(isFuture ? 0 : 1)
    }
}

// MARK: - Localization

extension HabitL10n {
    static var deleteCheckInMessage: String { t("habit.history.delete.message", "The check-in will be removed from your history.", "这条打卡记录将从历史中移除。") }
    static var statCurrent: String { t("habit.stat.current", "Current streak", "当前连续") }
    static var statCurrentCaption: String { t("habit.stat.current.caption", "Days in a row", "连续打卡") }
    static var statBest: String { t("habit.stat.best", "Best streak", "最佳连续") }
    static var statBestCaption: String { t("habit.stat.best.caption", "Personal record", "个人纪录") }
    static var statTotal: String { t("habit.stat.total", "Check-ins", "打卡次数") }
    static var statTotalCaption: String { t("habit.stat.total.caption", "All time", "累计") }
    static var statRate: String { t("habit.stat.rate", "Completion", "完成率") }
    static var statRateCaption: String { t("habit.stat.rate.caption", "Last 30 days", "最近 30 天") }
    static var heatmapTitle: String { t("habit.heatmap.title", "Last 12 weeks", "最近 12 周") }
    static var heatmapYearTitle: String { t("habit.heatmap.year", "Last year", "最近一年") }
    static var heatmapLess: String { t("habit.heatmap.less", "Less", "少") }
    static var heatmapMore: String { t("habit.heatmap.more", "More", "多") }
    static var historyTitle: String { t("habit.history.title", "Check-in history", "打卡记录") }
    static var checkInsCountFormat: String { t("habit.stat.checkIns.format", "%d", "%d") }
    static var historyEmpty: String { t("habit.history.empty", "No check-ins yet.", "还没有打卡记录。") }
    static var deleteCheckInTitle: String { t("habit.history.delete.title", "Delete this record?", "删除这条记录？") }

    static func streakFormat(frequency: HabitFrequency) -> String {
        switch frequency {
        case .daily, .everyNDays:
            t("habit.streak.days.format", "%d days", "%d 天")
        case .weekly:
            t("habit.streak.weeks.format", "%d weeks", "%d 周")
        case .monthly:
            t("habit.streak.months.format", "%d months", "%d 个月")
        }
    }
}
