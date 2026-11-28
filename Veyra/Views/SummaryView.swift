import SwiftUI

/// A glanceable "how am I doing" screen (UI/UX gate M1.3-B §2.1 — TickTick's 摘要).
///
/// Everything is computed from the local store; there is no telemetry and nothing is
/// written. Numbers are live, so completing a task anywhere updates the cards.
struct SummaryView: View {
    @EnvironmentObject private var model: AppModel

    private var calendar: Calendar { Calendar.current }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 170), spacing: 12)],
                    alignment: .leading,
                    spacing: 12
                ) {
                    statCard(
                        title: String(localized: "summary.completedToday"),
                        value: completedToday,
                        systemImage: "checkmark.circle.fill",
                        tint: .green
                    )
                    statCard(
                        title: String(localized: "summary.completedThisWeek"),
                        value: completedThisWeek,
                        systemImage: "calendar.badge.checkmark",
                        tint: .teal
                    )
                    statCard(
                        title: String(localized: "summary.overdue"),
                        value: overdueCount,
                        systemImage: "exclamationmark.circle.fill",
                        tint: VeyraTheme.priorityHigh
                    )
                    statCard(
                        title: String(localized: "summary.upcoming"),
                        value: upcomingCount,
                        systemImage: "sun.max",
                        tint: VeyraTheme.priorityMedium
                    )
                    statCard(
                        title: String(localized: "summary.open"),
                        value: openCount,
                        systemImage: "circle.dashed",
                        tint: VeyraTheme.accent
                    )
                    statCard(
                        title: String(localized: "summary.wontDo"),
                        value: model.wontDoCount,
                        systemImage: "nosign",
                        tint: .secondary
                    )
                }

                recentSection
            }
            .padding(20)
        }
        .background(VeyraTheme.windowBackground)
        .navigationTitle("sidebar.summary")
    }

    // MARK: - Cards

    private func statCard(
        title: String,
        value: Int,
        systemImage: String,
        tint: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: systemImage)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(tint)
                Spacer(minLength: 0)
            }

            Text(value, format: .number)
                .font(.system(size: 30, weight: .semibold).monospacedDigit())
                .foregroundStyle(.primary)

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
        .accessibilityLabel("\(title): \(value)")
    }

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: String(localized: "summary.recent.title"))

            if recentlyCompleted.isEmpty {
                Text("summary.empty")
                    .font(.system(size: 12))
                    .foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 12)
            } else {
                VStack(spacing: 2) {
                    ForEach(recentlyCompleted, id: \.id) { task in
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(.green)

                            Text(task.title)
                                .font(.system(size: 12.5))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)

                            Spacer(minLength: 8)

                            if let completed = task.completedAt {
                                Text(completed.formatted(date: .abbreviated, time: .omitted))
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

    // MARK: - Numbers

    private var completedToday: Int {
        model.activeTasks.filter { task in
            guard let completed = task.completedAt else { return false }
            return calendar.isDate(completed, inSameDayAs: .now)
        }.count
    }

    private var completedThisWeek: Int {
        model.activeTasks.filter { task in
            guard let completed = task.completedAt else { return false }
            guard let weekStart = calendar.dateInterval(of: .weekOfYear, for: .now)?.start else {
                return false
            }
            return completed >= weekStart
        }.count
    }

    private var overdueCount: Int {
        let startOfToday = calendar.startOfDay(for: .now)
        return model.activeTasks.filter { task in
            guard !task.isCompleted, task.status != .wontDo, let due = task.dueDate else {
                return false
            }
            return due < startOfToday
        }.count
    }

    private var upcomingCount: Int {
        guard let start = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: .now)),
              let end = calendar.date(byAdding: .day, value: 7, to: start) else { return 0 }
        return model.activeTasks.filter { task in
            guard !task.isCompleted, task.status != .wontDo else { return false }
            if let due = task.dueDate, due >= start, due < end { return true }
            if let begins = task.startDate, begins >= start, begins < end { return true }
            return false
        }.count
    }

    private var openCount: Int {
        model.activeTasks.filter { !$0.isCompleted && $0.status != .wontDo }.count
    }

    private var recentlyCompleted: [TaskItem] {
        model.activeTasks
            .filter { $0.completedAt != nil }
            .sorted { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) }
            .prefix(8)
            .map { $0 }
    }
}
