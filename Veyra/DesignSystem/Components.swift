import SwiftUI

// MARK: - Card background

struct CardBackground: ViewModifier {
    var padding: CGFloat = VeyraSpacing.lg
    var cornerRadius: CGFloat = VeyraRadius.card

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(VeyraTheme.cardBackground)
                    .shadow(color: VeyraTheme.shadow, radius: 12, y: 4)
            )
    }
}

extension View {
    func veyraCard(
        padding: CGFloat = VeyraSpacing.lg,
        cornerRadius: CGFloat = VeyraRadius.card
    ) -> some View {
        modifier(CardBackground(padding: padding, cornerRadius: cornerRadius))
    }
}

// MARK: - Sidebar row

struct SidebarRow: View {
    @AppStorage(SettingsKeys.accent) private var accent = "indigo"
    @AppStorage(SettingsKeys.fontSize) private var fontSize = "standard"

    let title: String
    var systemImage: String = "circle"
    var tint: Color = VeyraTheme.accent
    var projectColor: Color?
    var count: Int?
    var isSelected = false
    var accessibilityLabel: String?

    @State private var isHovering = false

    var body: some View {
        HStack(spacing: 9) {
            if let projectColor {
                Circle()
                    .fill(projectColor)
                    .frame(width: 9, height: 9)
                    .padding(.horizontal, 5)
            } else {
                Image(systemName: systemImage)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(isSelected ? tint : tint.opacity(0.78))
                    .frame(width: 19)
            }

            Text(title)
                .font(.system(size: 13, weight: isSelected ? .medium : .regular))
                .foregroundStyle(isSelected ? Color.primary : Color.primary.opacity(0.86))
                .lineLimit(1)
                .minimumScaleFactor(0.85)

            Spacer(minLength: 4)

            // TickTick's sidebar rows carry no counters — the count lives in the list
            // header, and a number on every row makes the tree noisy.
            if isSelected, count != nil {
                Circle()
                    .fill(tint)
                    .frame(width: 6, height: 6)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: VeyraRadius.small, style: .continuous)
                .fill(
                    isSelected
                        ? VeyraTheme.sidebarSelection
                        : (isHovering ? Color.primary.opacity(0.05) : Color.clear)
                )
        )
        .contentShape(Rectangle())
        .onHover { isHovering = $0 }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabel ?? title)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

// MARK: - Tag pill

struct TagPill: View {
    let title: String
    var color: Color = .secondary
    var onRemove: (() -> Void)?

    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(color)
                .frame(width: 6, height: 6)

            Text(title)
                .font(.system(size: 11, weight: .medium))
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            if let onRemove {
                Button(action: onRemove) {
                    Image(systemName: "xmark")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("detail.tag.remove"))
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Capsule().fill(color.opacity(0.13)))
        .foregroundStyle(.primary)
    }
}

// MARK: - Priority

struct PriorityIndicator: View {
    enum Style {
        case dot
        case bar
        case badge
    }

    let priority: Int
    var style: Style = .dot

    private var color: Color { VeyraTheme.priorityColor(priority) }

    var body: some View {
        switch style {
        case .dot:
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
                .accessibilityLabel(Text(VeyraTheme.priorityTitle(priority)))
        case .bar:
            Capsule()
                .fill(color)
                .frame(width: 3)
                .accessibilityHidden(true)
        case .badge:
            HStack(spacing: 4) {
                Circle()
                    .fill(color)
                    .frame(width: 6, height: 6)
                Text(VeyraTheme.priorityTitle(priority))
                    .font(.system(size: 10, weight: .medium))
                    .lineLimit(1)
            }
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(Capsule().fill(color.opacity(0.12)))
            .accessibilityElement(children: .combine)
            .accessibilityLabel(Text(VeyraTheme.priorityTitle(priority)))
        }
    }
}

// MARK: - Checkbox

struct CheckboxButton: View {
    let isCompleted: Bool
    /// Won't Do is a terminal state that must not read as "done": a muted circle with
    /// a `nosign` glyph instead of the accent checkmark (REQ-TASK-007).
    var isWontDo = false
    var size: CGFloat = 22
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isMarked: Bool { isCompleted || isWontDo }

    private var fill: Color {
        if isCompleted { return VeyraTheme.accent }
        if isWontDo { return Color.secondary.opacity(0.18) }
        return .clear
    }

    private var stroke: Color {
        if isCompleted { return VeyraTheme.accent }
        if isWontDo { return Color.secondary.opacity(0.55) }
        return Color.secondary.opacity(0.45)
    }

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(fill)
                Circle()
                    .strokeBorder(stroke, lineWidth: 1.5)
                if isCompleted {
                    Image(systemName: "checkmark")
                        .font(.system(size: size * 0.48, weight: .bold))
                        .foregroundStyle(.white)
                        .transition(.scale.combined(with: .opacity))
                } else if isWontDo {
                    Image(systemName: "nosign")
                        .font(.system(size: size * 0.44, weight: .bold))
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: size, height: size)
            .animation(
                reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.55),
                value: isCompleted
            )
            .animation(.easeOut(duration: 0.14), value: isWontDo)
        }
        .buttonStyle(SpringPressStyle())
        .accessibilityLabel(accessibilityLabel)
    }

    private var accessibilityLabel: Text {
        if isWontDo { return Text("task.wontDo") }
        return isCompleted ? Text("task.row.incomplete") : Text("task.row.complete")
    }
}

private struct SpringPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.86 : 1)
            .animation(.spring(response: 0.2, dampingFraction: 0.5), value: configuration.isPressed)
    }
}

// MARK: - Empty state

struct EmptyStateView: View {
    let title: String
    let subtitle: String
    var systemImage: String = "sparkles"
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [
                                VeyraTheme.accent.opacity(0.42),
                                VeyraTheme.accentSoft.opacity(0.02)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 136, height: 136)
                    .blur(radius: 18)

                Circle()
                    .fill(VeyraTheme.accentSoft)
                    .frame(width: 88, height: 88)
                    .overlay(
                        Circle().strokeBorder(VeyraTheme.accent.opacity(0.12), lineWidth: 1)
                    )

                Image(systemName: systemImage)
                    .font(.system(size: 34, weight: .medium))
                    .foregroundStyle(VeyraTheme.accent)
            }

            VStack(spacing: 5) {
                Text(title)
                    .font(.system(size: 17, weight: .semibold))
                    .multilineTextAlignment(.center)

                Text(subtitle)
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 320)
            }

            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .controlSize(.large)
                    .buttonStyle(.borderedProminent)
                    .tint(VeyraTheme.accent)
            }
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Section header

struct SectionHeader: View {
    let title: String

    var body: some View {
        // TickTick's sidebar group labels are plain grey sentence-case text, not
        // tracked small-caps — the caps treatment was a Veyra-only affectation.
        Text(title)
            .font(.system(size: 12, weight: .regular))
            .foregroundStyle(.secondary)
            .lineLimit(1)
    }
}

// MARK: - Pill picker

struct PillPicker<Option: Hashable>: View {
    let options: [Option]
    let labels: [Option: String]
    @Binding var selection: Option

    var body: some View {
        HStack(spacing: 3) {
            ForEach(options, id: \.self) { option in
                let isSelected = option == selection
                Button {
                    selection = option
                } label: {
                    Text(labels[option] ?? "")
                        .font(.system(size: 11, weight: .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .background(
                            Capsule().fill(
                                isSelected
                                    ? VeyraTheme.accent
                                    : VeyraTheme.accentSoft.opacity(0.5)
                            )
                        )
                        .foregroundStyle(isSelected ? .white : .secondary)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? [.isSelected] : [])
            }
        }
    }
}

// MARK: - Weekday picker

struct WeekdayPicker: View {
    @Binding var selection: Set<Int>

    private var weekdays: [Int] {
        (0..<7).map { offset in
            (Calendar.current.firstWeekday - 1 + offset) % 7 + 1
        }
    }

    var body: some View {
        HStack(spacing: 6) {
            ForEach(weekdays, id: \.self) { weekday in
                let isSelected = selection.contains(weekday)
                Button {
                    if isSelected {
                        selection.remove(weekday)
                    } else {
                        selection.insert(weekday)
                    }
                } label: {
                    Text(symbol(for: weekday))
                        .font(.system(size: 11, weight: .semibold))
                        .frame(width: 30, height: 30)
                        .background(
                            Circle().fill(
                                isSelected
                                    ? VeyraTheme.accent
                                    : VeyraTheme.accentSoft.opacity(0.55)
                            )
                        )
                        .foregroundStyle(isSelected ? .white : .secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(weekdayName(for: weekday))
                .accessibilityAddTraits(isSelected ? [.isSelected] : [])
            }
        }
    }

    private func symbol(for weekday: Int) -> String {
        let symbols = Calendar.current.veryShortStandaloneWeekdaySymbols
        guard (1...7).contains(weekday), weekday - 1 < symbols.count else { return "" }
        return symbols[weekday - 1]
    }

    private func weekdayName(for weekday: Int) -> String {
        let symbols = Calendar.current.standaloneWeekdaySymbols
        guard (1...7).contains(weekday), weekday - 1 < symbols.count else { return "" }
        return symbols[weekday - 1]
    }
}

// MARK: - Month-day picker

struct MonthDayPicker: View {
    @Binding var selection: Set<Int>

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)

    var body: some View {
        LazyVGrid(columns: columns, spacing: 4) {
            ForEach(1...31, id: \.self) { day in
                dayButton(day, label: String(day), accessibility: String(day))
            }
            dayButton(
                -1,
                label: String(localized: "recurrence.lastDay.short"),
                accessibility: String(localized: "recurrence.lastDay")
            )
        }
    }

    private func dayButton(_ value: Int, label: String, accessibility: String) -> some View {
        let isSelected = selection.contains(value)
        return Button {
            if isSelected {
                selection.remove(value)
            } else {
                selection.insert(value)
            }
        } label: {
            Text(label)
                .font(.system(size: 11, weight: isSelected ? .semibold : .regular))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)
                .frame(height: 24)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(isSelected ? VeyraTheme.accent : VeyraTheme.accentSoft.opacity(0.5))
                )
                .foregroundStyle(isSelected ? .white : .secondary)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibility)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

// MARK: - Monthly weekday picker

/// "Nth weekday of the month" editor used by the monthly recurrence branch.
struct MonthlyWeekdayPicker: View {
    @Binding var ordinal: Int
    @Binding var weekday: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Picker("recurrence.monthly.ordinal", selection: $ordinal) {
                ForEach(1...5, id: \.self) { value in
                    Text(String(format: String(localized: "recurrence.monthly.ordinal.format"), value))
                        .tag(value)
                }
                Text("recurrence.monthly.ordinal.last").tag(-1)
            }

            Picker("recurrence.monthly.weekday", selection: $weekday) {
                ForEach(1...7, id: \.self) { value in
                    Text(weekdayName(value)).tag(value)
                }
            }
        }
    }

    private func weekdayName(_ weekday: Int) -> String {
        let symbols = Calendar.current.standaloneWeekdaySymbols
        guard (1...7).contains(weekday), weekday - 1 < symbols.count else { return "" }
        return symbols[weekday - 1]
    }
}

// MARK: - Row action button (hover quick actions)

/// 20×20 icon button used inside the task-row hover action bar.
///
/// Hidden until the parent row is hovered; `tint` only applies while the
/// pointer is over the button so the resting bar stays quiet (DESIGN §12.5 D-27).
struct RowActionButton: View {
    let systemImage: String
    var tint: Color = VeyraTheme.accent
    var isDestructive = false
    let label: LocalizedStringKey
    let action: () -> Void

    @State private var isHovering = false

    private var resolvedTint: Color {
        isDestructive ? VeyraTheme.priorityHigh : tint
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(isHovering ? resolvedTint : Color.secondary)
                .frame(width: 20, height: 20)
                .background(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(isHovering ? Color.primary.opacity(0.08) : Color.clear)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .help(label)
        .accessibilityLabel(label)
    }
}

// MARK: - Hover action bar

/// Floating pill that holds a row's quick actions (DESIGN §4.2 / REQ-VIEW-006).
struct HoverActionBar<Content: View>: View {
    private let content: () -> Content

    init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    var body: some View {
        HStack(spacing: 2) {
            content()
        }
        .padding(.horizontal, 3)
        .padding(.vertical, 2)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(VeyraTheme.cardBackground)
                .shadow(color: Color.black.opacity(0.10), radius: 4, y: 1)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5)
        )
    }
}

// MARK: - Localization bridge

/// Bridge for strings that are not in `Localizable.xcstrings` *yet*.
///
/// Workstream B is not allowed to touch the string catalog, but the app must stay
/// bilingual in the meantime. The catalog always wins: as soon as a key is added
/// there (both `en` and `zh-Hans`, which the localization tests enforce), this
/// helper returns the catalog value and the inline copy becomes dead weight that
/// can be deleted in the same commit.
enum VeyraL10n {
    private static let missing = "\u{0}"

    static var prefersChinese: Bool {
        (Locale.preferredLanguages.first ?? "").lowercased().hasPrefix("zh")
    }

    static func text(_ key: String, en: String, zh: String) -> String {
        let fromCatalog = Bundle.main.localizedString(forKey: key, value: missing, table: nil)
        if fromCatalog != missing { return fromCatalog }
        return prefersChinese ? zh : en
    }
}

// MARK: - Task actions (view-layer helpers)

/// High-frequency task mutations that are not on `AppModel` yet.
///
/// Workstream A owns `Veyra/Persistence/`, so these stay in the view layer for
/// M1.3-A. They only use public `AppModel` surface (`save()`, `refresh()`,
/// `addTask`, `touch`, `scheduleReminderIfNeeded`). Move them onto `AppModel`
/// once the data-foundation PR lands.
@MainActor
enum TaskActions {
    /// "Due today" / "Due tomorrow" quick actions.
    ///
    /// Goes through `AppModel.updateTask` so the edit lands on the undo stack
    /// (REQ-TASK-013 AC-1) instead of mutating the model and calling `save()`.
    static func setDue(_ task: TaskItem, to date: Date?, isAllDay: Bool? = nil, model: AppModel) {
        model.updateTask(task, name: "Reschedule task") { edited in
            edited.dueDate = date
            if let isAllDay { edited.isAllDay = isAllDay }
        }

        if date != nil {
            model.scheduleReminderIfNeeded(for: task)
        } else {
            ReminderService.shared.cancel(taskID: task.id, occurrenceIndex: task.occurrenceIndex)
        }
    }

    /// Keeps the current time-of-day when moving a task to another calendar day.
    static func reschedule(_ task: TaskItem, toDay day: Date, model: AppModel) {
        let calendar = Calendar.current
        var components = calendar.dateComponents([.year, .month, .day], from: day)

        if task.isAllDay {
            components.hour = 0
            components.minute = 0
        } else if let due = task.dueDate {
            let time = calendar.dateComponents([.hour, .minute], from: due)
            components.hour = time.hour
            components.minute = time.minute
        } else {
            components.hour = 9
            components.minute = 0
        }

        guard let date = calendar.date(from: components) else { return }
        setDue(task, to: date, isAllDay: task.isAllDay || task.dueDate == nil, model: model)
    }

    static func togglePin(_ task: TaskItem, model: AppModel) {
        model.updateTask(task, name: "Pin task") { $0.isPinned.toggle() }
    }

    static func move(_ task: TaskItem, toProject projectID: UUID?, model: AppModel) {
        model.moveTask(task, toProjectID: projectID)
    }

    static func move(_ tasks: [TaskItem], toProject projectID: UUID?, model: AppModel) {
        model.bulkMove(tasks, toProjectID: projectID)
    }

    /// Copies title, notes, schedule, priority, tags, list, recurrence, reminder and
    /// the unfinished checklist (REQ-TASK-009 AC2). The copy becomes its own series.
    @discardableResult
    static func duplicate(_ task: TaskItem, model: AppModel) -> TaskItem? {
        let previousSelection = model.selectedTaskID
        model.addTask(
            title: task.title,
            notes: task.notes,
            dueDate: task.dueDate,
            startDate: task.startDate,
            isAllDay: task.isAllDay,
            priority: task.priority,
            projectID: task.projectID,
            tags: task.tags,
            recurrence: task.recurrenceRule,
            reminderMinutesBefore: task.reminderMinutesBefore
        )

        guard let newID = model.selectedTaskID,
              let copy = model.tasks.first(where: { $0.id == newID }) else {
            model.selectedTaskID = previousSelection
            return nil
        }

        model.updateTask(copy, name: "Duplicate task") { edited in
            edited.isPinned = task.isPinned
            edited.sectionID = task.sectionID
            edited.endDate = task.endDate
            edited.kind = task.kind
            edited.reminderOffsets = task.reminderOffsets
        }

        for item in model.checklistItems where item.taskID == task.id && !item.isCompleted {
            model.addChecklistItem(to: copy, title: item.title)
        }

        model.selectedTaskID = previousSelection
        return copy
    }

    /// One undoable batch command (REQ-TASK-013 AC-2): looping `toggleCompletion`
    /// would push one entry per task and only restore one of them on ⌘Z.
    static func complete(_ tasks: [TaskItem], model: AppModel) {
        model.bulkSetCompleted(tasks, completed: true)
    }

    /// The Trash is the only user-facing delete path (REQ-TASK-008 AC-1).
    static func delete(_ tasks: [TaskItem], model: AppModel) {
        model.bulkSoftDelete(tasks)
    }
}
