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

            if let count {
                Text(count, format: .number)
                    .font(.system(size: 11, weight: .medium).monospacedDigit())
                    .foregroundStyle(isSelected ? tint : Color.secondary)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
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
    var size: CGFloat = 22
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(isCompleted ? VeyraTheme.accent : Color.clear)
                Circle()
                    .strokeBorder(
                        isCompleted ? VeyraTheme.accent : Color.secondary.opacity(0.45),
                        lineWidth: 1.5
                    )
                if isCompleted {
                    Image(systemName: "checkmark")
                        .font(.system(size: size * 0.48, weight: .bold))
                        .foregroundStyle(.white)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .frame(width: size, height: size)
            .animation(
                reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.55),
                value: isCompleted
            )
        }
        .buttonStyle(SpringPressStyle())
        .accessibilityLabel(
            isCompleted ? Text("task.row.incomplete") : Text("task.row.complete")
        )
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
        Text(title)
            .font(.system(size: 11, weight: .semibold))
            .kerning(0.6)
            .textCase(.uppercase)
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
