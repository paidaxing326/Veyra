import SwiftUI

// MARK: - Countdown list

struct CountdownView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        CountdownListView(store: model.moduleStore)
    }
}

private enum CountdownFilter: String, CaseIterable, Identifiable {
    case active
    case archived

    var id: String { rawValue }
}

private struct CountdownEditorTarget: Identifiable {
    let id = UUID()
    let countdown: CountdownItem?
}

private struct CountdownListView: View {
    @ObservedObject var store: ModuleStore

    @State private var filter: CountdownFilter = .active
    @State private var editorTarget: CountdownEditorTarget?
    @State private var detailTarget: CountdownItem?
    @State private var deleteTarget: CountdownItem?

    private var visibleCountdowns: [CountdownItem] {
        switch filter {
        case .active: store.activeCountdowns
        case .archived: store.archivedCountdowns
        }
    }

    private var sortedCountdowns: [CountdownItem] {
        visibleCountdowns.sorted { lhs, rhs in
            if lhs.isPinned != rhs.isPinned { return lhs.isPinned }
            let left = lhs.daysUntil()
            let right = rhs.daysUntil()
            if left != right { return left < right }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                filterBar

                if sortedCountdowns.isEmpty {
                    emptyState
                } else {
                    LazyVGrid(
                        columns: [GridItem(.adaptive(minimum: 250, maximum: 330), spacing: 12)],
                        alignment: .leading,
                        spacing: 12
                    ) {
                        ForEach(sortedCountdowns, id: \.id) { countdown in
                            CountdownCard(
                                countdown: countdown,
                                onOpen: { detailTarget = countdown },
                                onEdit: { editorTarget = CountdownEditorTarget(countdown: countdown) },
                                onArchive: { store.setArchived(!countdown.isArchived, for: countdown) },
                                onPin: {
                                    countdown.isPinned.toggle()
                                    store.saveCountdown(countdown)
                                },
                                onDelete: { deleteTarget = countdown }
                            )
                        }
                    }
                }
            }
            .padding(20)
        }
        .background(VeyraTheme.windowBackground)
        .navigationTitle(Text(CountdownL10n.title))
        .sheet(item: $editorTarget) { target in
            CountdownEditorView(store: store, countdown: target.countdown)
        }
        .sheet(item: $detailTarget) { countdown in
            CountdownDetailView(store: store, countdown: countdown)
        }
        .confirmationDialog(
            CountdownL10n.deleteTitle,
            isPresented: Binding(
                get: { deleteTarget != nil },
                set: { if !$0 { deleteTarget = nil } }
            ),
            titleVisibility: .visible,
            presenting: deleteTarget
        ) { countdown in
            Button(role: .destructive) {
                store.deleteCountdown(countdown)
            } label: {
                Text(CountdownL10n.delete)
            }
            Button(role: .cancel) {
                deleteTarget = nil
            } label: {
                Text(VeyraL10n.text("action.cancel", en: "Cancel", zh: "取消"))
            }
        } message: { countdown in
            Text(String(format: CountdownL10n.deleteMessage, countdown.name))
        }
    }

    private var header: some View {
        ModulePageHeader(title: CountdownL10n.title, subtitle: CountdownL10n.subtitle) {
            Button {
                editorTarget = CountdownEditorTarget(countdown: nil)
            } label: {
                Label(CountdownL10n.add, systemImage: "plus")
            }
            .buttonStyle(.borderedProminent)
            .accessibilityLabel(Text(CountdownL10n.add))
        }
    }

    private var filterBar: some View {
        HStack(spacing: 4) {
            PillPicker(
                options: CountdownFilter.allCases,
                labels: [
                    .active: CountdownL10n.filterActive,
                    .archived: CountdownL10n.filterArchived
                ],
                selection: $filter
            )

            Spacer(minLength: 0)

            Text(String(format: CountdownL10n.countFormat, visibleCountdowns.count))
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)
        }
    }

    private var emptyState: some View {
        EmptyStateView(
            title: filter == .archived ? CountdownL10n.emptyArchivedTitle : CountdownL10n.emptyTitle,
            subtitle: filter == .archived ? CountdownL10n.emptyArchivedSubtitle : CountdownL10n.emptySubtitle,
            systemImage: "hourglass",
            actionTitle: filter == .archived ? nil : CountdownL10n.emptyAction,
            action: filter == .archived ? nil : { editorTarget = CountdownEditorTarget(countdown: nil) }
        )
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
    }
}

// MARK: - Card

private struct CountdownCard: View {
    let countdown: CountdownItem
    var onOpen: () -> Void
    var onEdit: () -> Void
    var onArchive: () -> Void
    var onPin: () -> Void
    var onDelete: () -> Void

    @State private var isHovering = false

    private var color: Color { VeyraTheme.projectColor(countdown.colorHex) }
    private var days: Int { countdown.daysUntil() }
    private var target: Date { countdown.effectiveTargetDate() }

    var body: some View {
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 10) {
                    iconTile

                    VStack(alignment: .leading, spacing: 2) {
                        Text(countdown.name)
                            .font(.system(size: 13, weight: .semibold))
                            .lineLimit(1)
                        if countdown.repeatYearly {
                            Label(CountdownL10n.repeatYearly, systemImage: "repeat")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(.secondary)
                        }
                    }

                    Spacer(minLength: 2)

                    if countdown.isPinned {
                        Image(systemName: "pin.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    }
                }

                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text("\(abs(days))")
                        .font(.system(size: 36, weight: .semibold).monospacedDigit())
                        .foregroundStyle(color)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text(unitText)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                }

                Text(target.formatted(date: .abbreviated, time: .omitted))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                if days == 0 {
                    Text(CountdownL10n.today)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(color)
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
                        Color.primary.opacity(isHovering ? 0.10 : 0.04),
                        lineWidth: 1
                    )
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(countdown.name))
        .accessibilityHint(Text(CountdownL10n.openDetails))
        .onHover { isHovering = $0 }
        .contextMenu {
            Button(action: onPin) {
                Label(
                    countdown.isPinned ? CountdownL10n.unpin : CountdownL10n.pin,
                    systemImage: countdown.isPinned ? "pin.slash" : "pin"
                )
            }
            Divider()
            Button(action: onEdit) {
                Label(CountdownL10n.edit, systemImage: "pencil")
            }
            Button(action: onArchive) {
                Label(
                    countdown.isArchived ? CountdownL10n.unarchive : CountdownL10n.archive,
                    systemImage: countdown.isArchived ? "tray.and.arrow.up" : "archivebox"
                )
            }
            Divider()
            Button(role: .destructive, action: onDelete) {
                Label(CountdownL10n.delete, systemImage: "trash")
            }
        }
    }

    private var iconTile: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(color.opacity(0.14))
            Image(systemName: countdown.icon)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(color)
        }
        .frame(width: 34, height: 34)
    }

    private var unitText: String {
        days < 0 ? CountdownL10n.unitAgo : CountdownL10n.unitDays
    }
}

// MARK: - Detail

private struct CountdownDetailView: View {
    @ObservedObject var store: ModuleStore
    let countdown: CountdownItem

    @Environment(\.dismiss) private var dismiss

    @State private var showEditor = false
    @State private var pendingDelete = false

    private var color: Color { VeyraTheme.projectColor(countdown.colorHex) }
    private var days: Int { countdown.daysUntil() }
    private var target: Date { countdown.effectiveTargetDate() }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(CountdownL10n.detailTitle)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 17))
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(VeyraL10n.text("action.close", en: "Close", zh: "关闭")))
            }
            .padding(20)

            VStack(spacing: 18) {
                Image(systemName: countdown.icon)
                    .font(.system(size: 30, weight: .medium))
                    .foregroundStyle(color)
                    .frame(width: 64, height: 64)
                    .background(Circle().fill(color.opacity(0.12)))

                Text(countdown.name)
                    .font(.system(size: 24, weight: .semibold))
                    .lineLimit(2)
                    .multilineTextAlignment(.center)

                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(abs(days))")
                        .font(.system(size: 56, weight: .semibold).monospacedDigit())
                        .foregroundStyle(color)
                    Text(days < 0 ? CountdownL10n.unitAgo : CountdownL10n.unitDays)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(.secondary)
                }

                VStack(spacing: 6) {
                    Text(target.formatted(date: .long, time: .omitted))
                        .font(.system(size: 13))
                    Text(breakdown)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }

                if countdown.repeatYearly {
                    Label(CountdownL10n.repeatYearly, systemImage: "repeat")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 10) {
                    Button {
                        showEditor = true
                    } label: {
                        Label(CountdownL10n.edit, systemImage: "pencil")
                    }

                    Button {
                        store.setArchived(!countdown.isArchived, for: countdown)
                        dismiss()
                    } label: {
                        Label(
                            countdown.isArchived ? CountdownL10n.unarchive : CountdownL10n.archive,
                            systemImage: countdown.isArchived ? "tray.and.arrow.up" : "archivebox"
                        )
                    }

                    Button(role: .destructive) {
                        pendingDelete = true
                    } label: {
                        Label(CountdownL10n.delete, systemImage: "trash")
                    }
                }
                .padding(.top, 6)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(width: 460, height: 460)
        .background(VeyraTheme.windowBackground)
        .sheet(isPresented: $showEditor) {
            CountdownEditorView(store: store, countdown: countdown)
        }
        .confirmationDialog(
            CountdownL10n.deleteTitle,
            isPresented: $pendingDelete,
            titleVisibility: .visible
        ) {
            Button(role: .destructive) {
                store.deleteCountdown(countdown)
                dismiss()
            } label: {
                Text(CountdownL10n.delete)
            }
            Button(role: .cancel) {
                pendingDelete = false
            } label: {
                Text(VeyraL10n.text("action.cancel", en: "Cancel", zh: "取消"))
            }
        } message: {
            Text(String(format: CountdownL10n.deleteMessage, countdown.name))
        }
    }

    private var breakdown: String {
        let totalDays = abs(days)
        let weeks = totalDays / 7
        let remainder = totalDays % 7
        if weeks == 0 {
            return String(format: CountdownL10n.breakdownDays, totalDays)
        }
        if remainder == 0 {
            return String(format: CountdownL10n.breakdownWeeks, weeks)
        }
        return String(format: CountdownL10n.breakdownMix, weeks, remainder)
    }
}

// MARK: - Editor

private struct CountdownEditorView: View {
    let store: ModuleStore
    let countdown: CountdownItem?

    @Environment(\.dismiss) private var dismiss

    @State private var name: String
    @State private var targetDate: Date
    @State private var repeatYearly: Bool
    @State private var colorHex: String
    @State private var icon: String

    private let icons = [
        "hourglass", "birthday.cake", "graduationcap", "airplane", "heart",
        "star", "flag", "bell", "gift", "calendar", "clock", "sparkles",
        "figure.run", "cup.and.saucer", "camera", "book"
    ]

    init(store: ModuleStore, countdown: CountdownItem?) {
        self.store = store
        self.countdown = countdown

        _name = State(initialValue: countdown?.name ?? "")
        _targetDate = State(initialValue: countdown?.targetDate ?? .now)
        _repeatYearly = State(initialValue: countdown?.repeatYearly ?? false)
        _colorHex = State(initialValue: countdown?.colorHex ?? "#0A84FF")
        _icon = State(initialValue: countdown?.icon ?? "hourglass")
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(countdown == nil ? CountdownL10n.createTitle : CountdownL10n.editTitle)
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

            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 8) {
                    SectionHeader(title: CountdownL10n.fieldName)
                    TextField(CountdownL10n.fieldNamePlaceholder, text: $name, axis: .vertical)
                        .textFieldStyle(.roundedBorder)
                        .lineLimit(1...2)
                        .font(.system(size: 14))
                }

                VStack(alignment: .leading, spacing: 8) {
                    SectionHeader(title: CountdownL10n.fieldDate)
                    DatePicker(
                        CountdownL10n.fieldDate,
                        selection: $targetDate,
                        displayedComponents: .date
                    )
                    .datePickerStyle(.field)
                    .labelsHidden()
                }

                Toggle(CountdownL10n.fieldRepeat, isOn: $repeatYearly)
                    .font(.system(size: 12))

                VStack(alignment: .leading, spacing: 8) {
                    SectionHeader(title: CountdownL10n.fieldIconColor)
                    HStack(alignment: .top, spacing: 20) {
                        LazyVGrid(
                            columns: Array(repeating: GridItem(.fixed(30), spacing: 4), count: 8),
                            spacing: 4
                        ) {
                            ForEach(icons, id: \.self) { candidate in
                                Button {
                                    icon = candidate
                                } label: {
                                    Image(systemName: candidate)
                                        .font(.system(size: 12))
                                        .frame(width: 28, height: 28)
                                        .background(
                                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                                .fill(icon == candidate ? VeyraTheme.accentSoft : .clear)
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                                .strokeBorder(
                                                    icon == candidate ? VeyraTheme.accent : .clear,
                                                    lineWidth: 1.5
                                                )
                                        )
                                        .foregroundStyle(icon == candidate ? VeyraTheme.accent : .secondary)
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        VStack(spacing: 4) {
                            ForEach(VeyraTheme.projectPalette, id: \.self) { hex in
                                ColorButton(hex: hex, selectedHex: $colorHex)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)

            Spacer(minLength: 0)

            HStack {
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
                    Text(CountdownL10n.save)
                }
                .buttonStyle(.borderedProminent)
                .disabled(!canSave)
                .keyboardShortcut(.defaultAction)
            }
            .padding(20)
            .background(Color.primary.opacity(0.03))
        }
        .frame(width: 520, height: 540)
        .background(VeyraTheme.windowBackground)
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let day = Calendar.current.startOfDay(for: targetDate)
        if let countdown {
            countdown.name = trimmed
            countdown.targetDate = day
            countdown.repeatYearly = repeatYearly
            countdown.colorHex = colorHex
            countdown.icon = icon
            store.saveCountdown(countdown)
        } else {
            store.addCountdown(
                name: trimmed,
                targetDate: day,
                repeatYearly: repeatYearly,
                colorHex: colorHex,
                icon: icon
            )
        }
        dismiss()
    }
}

// MARK: - Localization

private enum CountdownL10n {
    static var title: String { t("countdown.title", "Countdowns", "倒数日") }
    static var subtitle: String { t("countdown.subtitle", "Days until the moments that matter.", "倒数着每一个重要日子。") }
    static var add: String { t("countdown.add", "New Countdown", "新建倒数日") }
    static var filterActive: String { t("countdown.filter.active", "Active", "进行中") }
    static var filterArchived: String { t("countdown.filter.archived", "Archived", "已归档") }
    static var countFormat: String { t("countdown.count.format", "%d countdowns", "%d 个倒数日") }
    static var emptyTitle: String { t("countdown.empty.title", "No countdowns yet", "还没有倒数日") }
    static var emptySubtitle: String { t("countdown.empty.subtitle", "Add a birthday, an exam or a launch date.", "添加生日、考试或发布日期。") }
    static var emptyAction: String { t("countdown.empty.action", "Add a Countdown", "新建倒数日") }
    static var emptyArchivedTitle: String { t("countdown.empty.archived.title", "No archived countdowns", "没有已归档的倒数日") }
    static var emptyArchivedSubtitle: String { t("countdown.empty.archived.subtitle", "Archived countdowns stay out of the way.", "归档的倒数日不会出现在列表里。") }
    static var unitDays: String { t("countdown.unit.days", "days", "天") }
    static var unitAgo: String { t("countdown.unit.ago", "days ago", "天前") }
    static var today: String { t("countdown.today", "Today", "就是今天") }
    static var repeatYearly: String { t("countdown.repeatYearly", "Every year", "每年重复") }
    static var edit: String { t("countdown.edit", "Edit", "编辑") }
    static var openDetails: String { t("countdown.openDetails", "Open details", "打开详情") }
    static var archive: String { t("countdown.archive", "Archive", "归档") }
    static var unarchive: String { t("countdown.unarchive", "Unarchive", "取消归档") }
    static var delete: String { t("countdown.delete", "Delete", "删除") }
    static var pin: String { t("countdown.pin", "Pin", "置顶") }
    static var unpin: String { t("countdown.unpin", "Unpin", "取消置顶") }
    static var deleteTitle: String { t("countdown.delete.confirm.title", "Delete this countdown?", "删除这个倒数日？") }
    static var deleteMessage: String { t("countdown.delete.confirm.message", "“%@” will be removed.", "“%@”将被移除。") }
    static var save: String { t("countdown.save", "Save", "保存") }
    static var createTitle: String { t("countdown.editor.create", "New Countdown", "新建倒数日") }
    static var editTitle: String { t("countdown.editor.edit", "Edit Countdown", "编辑倒数日") }
    static var fieldName: String { t("countdown.editor.name", "Name", "名称") }
    static var fieldNamePlaceholder: String { t("countdown.editor.name.placeholder", "e.g. Graduation", "例如：毕业") }
    static var fieldDate: String { t("countdown.editor.date", "Date", "日期") }
    static var fieldRepeat: String { t("countdown.editor.repeat", "Repeat every year", "每年重复") }
    static var fieldIconColor: String { t("countdown.editor.iconColor", "Icon & color", "图标与颜色") }
    static var detailTitle: String { t("countdown.detail.title", "Countdown", "倒数日") }
    static var breakdownDays: String { t("countdown.breakdown.days", "%d days", "%d 天") }
    static var breakdownWeeks: String { t("countdown.breakdown.weeks", "%d weeks", "%d 周") }
    static var breakdownMix: String { t("countdown.breakdown.mix", "%d weeks %d days", "%d 周 %d 天") }

    private static func t(_ key: String, _ en: String, _ zh: String) -> String {
        VeyraL10n.text(key, en: en, zh: zh)
    }
}
