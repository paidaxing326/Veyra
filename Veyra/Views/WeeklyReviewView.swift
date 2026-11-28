import SwiftUI

/// Weekly review sheet (SUM-03 / SUM-04 / SUM-05).
///
/// TickTick's weekly review is a reflective surface, not another dashboard: the week's
/// numbers sit next to the completed / overdue / upcoming lists, and the right column
/// asks four fixed questions. The reflection is local, survives a relaunch, and can be
/// exported as a note without leaving the sheet.
struct WeeklyReviewView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var weekStart: Date = Calendar.current.dateInterval(
        of: .weekOfYear, for: .now
    )?.start ?? .now
    @State private var reflection = WeeklyReflection()
    @State private var savedAsNote = false
    @State private var confirmingClear = false

    private var stats: WeeklyReviewStats {
        model.weeklyReviewStats(weekStart: weekStart)
    }

    private var weekRange: String {
        let end = Calendar.current.date(byAdding: .day, value: 6, to: weekStart) ?? weekStart
        return weekStart.formatted(date: .abbreviated, time: .omitted)
            + " – "
            + end.formatted(date: .abbreviated, time: .omitted)
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()

            HStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        statGrid
                        taskList(
                            titleKey: "weeklyReview.completed",
                            tasks: stats.completedTasks,
                            emptyKey: "weeklyReview.completed.empty",
                            isCompleted: true
                        )
                        taskList(
                            titleKey: "weeklyReview.overdue",
                            tasks: stats.overdueTasks,
                            emptyKey: "weeklyReview.overdue.empty"
                        )
                        taskList(
                            titleKey: "weeklyReview.upcoming",
                            tasks: stats.upcomingTasks,
                            emptyKey: "weeklyReview.upcoming.empty"
                        )
                        suggestions
                    }
                    .padding(18)
                }

                Divider()

                reflectionPanel
                    .frame(width: 300)
            }
        }
        .frame(minWidth: 840, minHeight: 600)
        .background(VeyraTheme.windowBackground)
        .onAppear {
            reflection = model.weeklyReflection(weekStart: weekStart)
        }
        .onChange(of: weekStart) { _, newStart in
            reflection = model.weeklyReflection(weekStart: newStart)
            savedAsNote = false
        }
        .onChange(of: reflection) { _, value in
            model.setWeeklyReflection(value, weekStart: weekStart)
        }
        .confirmationDialog(
            "weeklyReview.clear.confirm",
            isPresented: $confirmingClear,
            titleVisibility: .visible
        ) {
            Button("action.delete", role: .destructive) {
                reflection = WeeklyReflection()
                model.clearWeeklyReflection(weekStart: weekStart)
            }
            Button("action.cancel", role: .cancel) {}
        } message: {
            Text("weeklyReview.clear.message")
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("weeklyReview.title")
                    .font(.system(size: 18, weight: .semibold))
                Text(weekRange)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button {
                shiftWeek(-1)
            } label: {
                Image(systemName: "chevron.left")
            }
            .help("weeklyReview.previousWeek")

            Button("weeklyReview.thisWeek") {
                weekStart = Calendar.current.dateInterval(of: .weekOfYear, for: .now)?.start ?? .now
            }
            .disabled(Calendar.current.isDate(weekStart, equalTo: .now, toGranularity: .weekOfYear))

            Button {
                shiftWeek(1)
            } label: {
                Image(systemName: "chevron.right")
            }
            .help("weeklyReview.nextWeek")

            Divider()
                .frame(height: 18)

            Button("action.done") { dismiss() }
                .keyboardShortcut(.cancelAction)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
    }

    private func shiftWeek(_ delta: Int) {
        weekStart = Calendar.current.date(byAdding: .day, value: 7 * delta, to: weekStart) ?? weekStart
    }

    // MARK: - Stats

    private var statGrid: some View {
        LazyVGrid(
            columns: [GridItem(.flexible()), GridItem(.flexible())],
            alignment: .leading,
            spacing: 10
        ) {
            statCard(
                title: String(localized: "weeklyReview.completed"),
                value: stats.completed,
                tint: .green
            )
            statCard(
                title: String(localized: "weeklyReview.created"),
                value: stats.created,
                tint: VeyraTheme.accent
            )
            statCard(
                title: String(localized: "weeklyReview.overdue"),
                value: stats.overdue,
                tint: VeyraTheme.priorityHigh
            )
            statCard(
                title: String(localized: "weeklyReview.completionRate"),
                value: stats.completionRate.formatted(.percent.precision(.fractionLength(0))),
                tint: .teal
            )
        }
    }

    private func statCard(title: String, value: Int, tint: Color) -> some View {
        statCard(title: title, value: String(value), tint: tint)
    }

    private func statCard(title: String, value: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value)
                .font(.system(size: 20, weight: .semibold).monospacedDigit())
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: VeyraRadius.control, style: .continuous)
                .fill(VeyraTheme.cardBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: VeyraRadius.control, style: .continuous)
                .strokeBorder(tint.opacity(0.18), lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(verbatim: "\(title): \(value)"))
    }

    // MARK: - Lists

    private func taskList(
        titleKey: LocalizedStringKey,
        tasks: [TaskItem],
        emptyKey: LocalizedStringKey,
        isCompleted: Bool = false
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(titleKey)
                    .font(.system(size: 12, weight: .semibold))
                Text(tasks.count, format: .number)
                    .font(.system(size: 10, weight: .medium).monospacedDigit())
                    .foregroundStyle(.tertiary)
            }

            if tasks.isEmpty {
                Text(emptyKey)
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
                    .padding(.vertical, 6)
            } else {
                VStack(spacing: 2) {
                    ForEach(tasks.prefix(8), id: \.id) { task in
                        HStack(spacing: 8) {
                            Image(systemName: isCompleted ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 11))
                                .foregroundStyle(isCompleted ? .green : Color.secondary.opacity(0.5))

                            Text(task.title)
                                .font(.system(size: 12))
                                .foregroundStyle(isCompleted ? Color.secondary : Color.primary)
                                .strikethrough(isCompleted, color: .secondary)
                                .lineLimit(1)

                            Spacer(minLength: 6)

                            PriorityIndicator(priority: task.priority, style: .dot)

                            if let due = task.dueDate {
                                Text(due.formatted(date: .abbreviated, time: .omitted))
                                    .font(.system(size: 10))
                                    .foregroundStyle(.tertiary)
                            }
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(
                            RoundedRectangle(cornerRadius: VeyraRadius.small, style: .continuous)
                                .fill(Color.primary.opacity(0.03))
                        )
                    }
                }
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: VeyraRadius.card, style: .continuous)
                .fill(VeyraTheme.cardBackground)
        )
    }

    private var suggestions: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("weeklyReview.suggestions")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(VeyraTheme.accent)

            if stats.suggestions.isEmpty {
                Text("weeklyReview.suggestions.empty")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
                    .padding(.vertical, 6)
            } else {
                VStack(spacing: 2) {
                    ForEach(stats.suggestions, id: \.id) { task in
                        HStack(spacing: 8) {
                            Image(systemName: "arrow.right.circle")
                                .font(.system(size: 11))
                                .foregroundStyle(VeyraTheme.accent)
                            Text(task.title)
                                .font(.system(size: 12))
                                .lineLimit(1)
                            Spacer(minLength: 6)
                            if let due = task.dueDate {
                                Text(due.formatted(date: .abbreviated, time: .omitted))
                                    .font(.system(size: 10))
                                    .foregroundStyle(.tertiary)
                            }
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                    }
                }
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: VeyraRadius.card, style: .continuous)
                .fill(VeyraTheme.accentSoft.opacity(0.5))
        )
    }

    // MARK: - Reflection

    private var reflectionPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("weeklyReview.reflection")
                .font(.system(size: 13, weight: .semibold))
                .padding(.top, 18)

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    reflectionField(
                        promptKey: "weeklyReview.prompt.fulfilling",
                        text: $reflection.fulfilling
                    )
                    reflectionField(
                        promptKey: "weeklyReview.prompt.obstacles",
                        text: $reflection.obstacles
                    )
                    reflectionField(
                        promptKey: "weeklyReview.prompt.milestones",
                        text: $reflection.milestones
                    )
                    reflectionField(
                        promptKey: "weeklyReview.prompt.takeaways",
                        text: $reflection.takeaways
                    )
                }
                .padding(.bottom, 8)
            }

            if savedAsNote {
                Label("weeklyReview.savedAsNote", systemImage: "checkmark.circle")
                    .font(.system(size: 10))
                    .foregroundStyle(.green)
            }

            HStack {
                Button("weeklyReview.clear") {
                    confirmingClear = true
                }
                .buttonStyle(.link)
                .foregroundStyle(.secondary)

                Spacer()

                Button {
                    if model.saveWeeklyReflectionAsNote(weekStart: weekStart) != nil {
                        savedAsNote = true
                    }
                } label: {
                    Label("weeklyReview.saveAsNote", systemImage: "doc.text")
                }
                .controlSize(.small)
                .disabled(reflection.isEmpty)
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 16)
        .background(VeyraTheme.cardBackground.opacity(0.5))
    }

    private func reflectionField(
        promptKey: LocalizedStringKey,
        text: Binding<String>
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(promptKey)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.secondary)

            TextEditor(text: text)
                .font(.system(size: 12))
                .frame(minHeight: 62, maxHeight: 90)
                .padding(6)
                .scrollContentBackground(.hidden)
                .background(
                    RoundedRectangle(cornerRadius: VeyraRadius.small, style: .continuous)
                        .fill(Color.primary.opacity(0.035))
                )
                .accessibilityLabel(Text(promptKey))
        }
    }
}
