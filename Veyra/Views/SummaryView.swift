import SwiftUI

/// Glanceable "how am I doing" surface (SUM-01…SUM-06).
///
/// The page is deliberately read-mostly: numbers update live from the local store,
/// Plan My Day is the one place that acts, and the weekly review is a separate sheet so
/// the daily surface stays scannable.
struct SummaryView: View {
    @EnvironmentObject private var model: AppModel

    @State private var scope: Scope = .today
    @State private var showingWeeklyReview = false

    private enum Scope: String, CaseIterable, Identifiable {
        case today
        case week

        var id: String { rawValue }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                statGrid
                planMyDay
                recentSection
            }
            .padding(20)
        }
        .background(VeyraTheme.windowBackground)
        .navigationTitle("sidebar.summary")
        .sheet(isPresented: $showingWeeklyReview) {
            WeeklyReviewView()
                .environmentObject(model)
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(scopeTitleKey)
                    .font(.system(size: 22, weight: .semibold))
                Text(scopeSubtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            Picker("summary.scope", selection: $scope) {
                Text("summary.scope.today").tag(Scope.today)
                Text("summary.scope.week").tag(Scope.week)
            }
            .pickerStyle(.segmented)
            .frame(width: 160)
            .accessibilityLabel(Text("summary.scope"))

            Button {
                showingWeeklyReview = true
            } label: {
                Label("summary.weeklyReview", systemImage: "calendar.badge.clock")
            }
            .help("summary.weeklyReview")
        }
    }

    private var scopeTitleKey: LocalizedStringKey {
        scope == .today ? "summary.today.title" : "summary.week.title"
    }

    private var scopeSubtitle: String {
        switch scope {
        case .today:
            return Date.now.formatted(date: .complete, time: .omitted)
        case .week:
            let start = Calendar.current.dateInterval(of: .weekOfYear, for: .now)?.start ?? .now
            let end = Calendar.current.date(byAdding: .day, value: 6, to: start) ?? start
            return start.formatted(date: .abbreviated, time: .omitted)
                + " – "
                + end.formatted(date: .abbreviated, time: .omitted)
        }
    }

    // MARK: - Stats

    private var stats: SummaryStats { model.summaryStats() }

    private var statGrid: some View {
        LazyVGrid(
            columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)],
            alignment: .leading,
            spacing: 12
        ) {
            if scope == .today {
                statCard(
                    title: String(localized: "summary.completedToday"),
                    value: stats.completedToday,
                    systemImage: "checkmark.circle.fill",
                    tint: .green
                )
                statCard(
                    title: String(localized: "summary.createdToday"),
                    value: stats.createdToday,
                    systemImage: "plus.circle",
                    tint: VeyraTheme.accent
                )
                statCard(
                    title: String(localized: "summary.overdue"),
                    value: stats.overdue,
                    systemImage: "exclamationmark.circle.fill",
                    tint: VeyraTheme.priorityHigh
                )
                statCard(
                    title: String(localized: "summary.completionRate"),
                    value: Self.percentText(stats.completionRateToday),
                    systemImage: "chart.pie",
                    tint: .teal
                )
                statCard(
                    title: String(localized: "summary.open"),
                    value: stats.open,
                    systemImage: "circle.dashed",
                    tint: VeyraTheme.accent
                )
                statCard(
                    title: String(localized: "summary.dueToday"),
                    value: model.planMyDayTasks().count,
                    systemImage: "sun.max",
                    tint: VeyraTheme.priorityMedium
                )
            } else {
                statCard(
                    title: String(localized: "summary.completedThisWeek"),
                    value: stats.completedThisWeek,
                    systemImage: "checkmark.circle.fill",
                    tint: .green
                )
                statCard(
                    title: String(localized: "summary.createdThisWeek"),
                    value: stats.createdThisWeek,
                    systemImage: "plus.circle",
                    tint: VeyraTheme.accent
                )
                statCard(
                    title: String(localized: "summary.overdue"),
                    value: stats.overdue,
                    systemImage: "exclamationmark.circle.fill",
                    tint: VeyraTheme.priorityHigh
                )
                statCard(
                    title: String(localized: "summary.completionRate"),
                    value: Self.percentText(stats.completionRateWeek),
                    systemImage: "chart.pie",
                    tint: .teal
                )
                statCard(
                    title: String(localized: "summary.open"),
                    value: stats.open,
                    systemImage: "circle.dashed",
                    tint: VeyraTheme.accent
                )
                statCard(
                    title: String(localized: "summary.dueThisWeek"),
                    value: stats.openDueThisWeek,
                    systemImage: "calendar",
                    tint: VeyraTheme.priorityMedium
                )
            }
        }
    }

    private static func percentText(_ value: Double) -> String {
        value.formatted(.percent.precision(.fractionLength(0)))
    }

    private func statCard(
        title: String,
        value: Int,
        systemImage: String,
        tint: Color
    ) -> some View {
        statCard(title: title, value: String(value), systemImage: systemImage, tint: tint)
    }

    private func statCard(
        title: String,
        value: String,
        systemImage: String,
        tint: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Image(systemName: systemImage)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(tint)
                Spacer(minLength: 0)
            }

            Text(value)
                .font(.system(size: 28, weight: .semibold).monospacedDigit())
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: VeyraRadius.card, style: .continuous)
                .fill(VeyraTheme.cardBackground)
                .shadow(color: VeyraTheme.shadow, radius: 8, y: 2)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(verbatim: "\(title): \(value)"))
    }

    // MARK: - Plan My Day

    private var planMyDayTasks: [TaskItem] { Array(model.planMyDayTasks().prefix(8)) }

    private var planMyDay: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("summary.planMyDay.title")
                        .font(.system(size: 14, weight: .semibold))
                    Text("summary.planMyDay.subtitle")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button("summary.openToday") {
                    model.showingCalendar = false
                    model.selection = .today
                }
                .controlSize(.small)
            }

            if planMyDayTasks.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle")
                        .foregroundStyle(.green)
                    Text("summary.planMyDay.clear")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 10)
            } else {
                VStack(spacing: 2) {
                    ForEach(planMyDayTasks, id: \.id) { task in
                        planRow(task)
                    }
                }
            }
        }
        .veyraCard()
    }

    private func planRow(_ task: TaskItem) -> some View {
        HStack(spacing: 9) {
            CheckboxButton(isCompleted: task.isCompleted, size: 18) {
                TaskActions.complete([task], model: model)
            }

            Text(task.title)
                .font(.system(size: 12.5))
                .lineLimit(1)

            Spacer(minLength: 6)

            if let projectID = task.projectID,
               let project = model.projects.first(where: { $0.id == projectID }) {
                Text(project.name)
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }

            if let due = task.dueDate {
                if due < Calendar.current.startOfDay(for: .now) {
                    Text("task.due.overdue")
                        .font(.system(size: 10))
                        .foregroundStyle(VeyraTheme.priorityHigh)
                } else {
                    Text(due.formatted(date: .omitted, time: task.isAllDay ? .omitted : .shortened))
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                }
            }

            PriorityIndicator(priority: task.priority, style: .dot)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: VeyraRadius.control, style: .continuous)
                .fill(Color.primary.opacity(0.03))
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(task.title))
    }

    // MARK: - Recent

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: String(localized: "summary.recent.title"))

            let recent = model.recentlyCompletedTasks(limit: 8)

            if recent.isEmpty {
                Text("summary.empty")
                    .font(.system(size: 12))
                    .foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 12)
            } else {
                VStack(spacing: 2) {
                    ForEach(recent, id: \.id) { task in
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(.green)

                            Text(task.title)
                                .font(.system(size: 12.5))
                                .foregroundStyle(.secondary)
                                .strikethrough(color: .secondary)
                                .lineLimit(1)

                            Spacer(minLength: 8)

                            if let completed = task.completedAt {
                                Text(completed.formatted(date: .abbreviated, time: .shortened))
                                    .font(.system(size: 10))
                                    .foregroundStyle(.tertiary)
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(
                            RoundedRectangle(cornerRadius: VeyraRadius.control, style: .continuous)
                                .fill(Color.primary.opacity(0.035))
                        )
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
        .veyraCard()
    }
}
