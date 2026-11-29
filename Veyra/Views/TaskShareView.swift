import SwiftUI
import AppKit

// MARK: - Card

/// The shareable card, 540×675 pt, laid out to §4.3A.2.
///
/// Everything is drawn with explicit light/dark colours (resolved from the
/// `colorScheme` the caller passes) rather than dynamic ones, because the image is
/// rendered offscreen: a dynamic colour would resolve against the renderer's
/// appearance and the card would not match the window it was shared from.
struct TaskShareCard: View {
    let task: TaskItem
    let checklist: [ChecklistItem]
    var listName: String?
    var colorScheme: ColorScheme = .light

    private var isDark: Bool { colorScheme == .dark }

    private var paper: Color {
        isDark ? Color(hex: "#1C1C1E")! : Color(hex: "#F7F7FA")!
    }
    private var ink: Color {
        isDark ? Color(hex: "#F2F2F7")! : Color(hex: "#14141A")!
    }
    private var secondary: Color {
        isDark ? Color(hex: "#A0A0A8")! : Color(hex: "#6E6E73")!
    }
    private var tertiary: Color {
        isDark ? Color(hex: "#6C6C72")! : Color(hex: "#8E8E93")!
    }
    private var accent: Color {
        isDark ? Color(hex: "#8B8BF0")! : Color(hex: "#5B5BD6")!
    }
    private var separator: Color {
        isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.08)
    }

    private var displayTitle: String {
        let trimmed = task.title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty
            ? VeyraL10n.text("detail.untitled", en: "Untitled Task", zh: "未命名任务")
            : trimmed
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .padding(.bottom, 18)

            Text(displayTitle)
                .font(.system(size: 40, weight: .semibold))
                .foregroundStyle(ink)
                .lineLimit(2)
                .truncationMode(.tail)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 16)

            Rectangle()
                .fill(separator)
                .frame(height: 1)
                .padding(.bottom, 16)

            meta

            notesBlock
                .padding(.top, 14)

            checklistBlock
                .padding(.top, 14)

            Spacer(minLength: 0)

            footer
        }
        .padding(TaskShareMetrics.padding)
        .frame(
            width: TaskShareMetrics.imageWidth,
            height: TaskShareMetrics.imageHeight,
            alignment: .topLeading
        )
        .background(
            RoundedRectangle(
                cornerRadius: TaskShareMetrics.cornerRadius,
                style: .continuous
            )
            .fill(paper)
        )
        .clipShape(
            RoundedRectangle(
                cornerRadius: TaskShareMetrics.cornerRadius,
                style: .continuous
            )
        )
    }

    // MARK: Header / footer

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            HStack(spacing: 6) {
                Text("Veyra")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(secondary)
                if let listName, !listName.isEmpty {
                    Text("· \(listName)")
                        .font(.system(size: 13))
                        .foregroundStyle(secondary)
                        .lineLimit(1)
                }
            }

            Spacer()

            Text(Date.now.formatted(date: .abbreviated, time: .omitted))
                .font(.system(size: 11))
                .foregroundStyle(tertiary)
        }
    }

    private var footer: some View {
        HStack {
            Text("Veyra")
                .font(.system(size: 10))
                .foregroundStyle(tertiary)
            Spacer()
            Text(
                VeyraL10n.text("share.footer.local", en: "Local data", zh: "本地数据")
            )
            .font(.system(size: 10))
            .foregroundStyle(tertiary)
        }
    }

    // MARK: Meta

    private struct Chip: Identifiable {
        let id: String
        let title: String
        let color: Color
    }

    /// Due date + priority + the first three tags; the rest collapse into `+N`
    /// (§4.3A.2: 最多 3 个标签，超出 `+N`).
    private var chips: [Chip] {
        var result: [Chip] = []

        if let due = task.dueDate {
            // Compact on purpose: the chip is one line, and the long form truncates.
            let text = task.isAllDay
                ? due.formatted(.dateTime.month(.abbreviated).day())
                : due.formatted(.dateTime.month(.abbreviated).day().hour().minute())
            result.append(Chip(id: "due", title: text, color: accent))
        }

        if task.priority > 0 {
            result.append(
                Chip(
                    id: "priority",
                    title: VeyraTheme.priorityTitle(task.priority),
                    color: VeyraTheme.priorityColor(task.priority)
                )
            )
        }

        for tag in task.tags.prefix(3) {
            result.append(Chip(id: "tag-\(tag)", title: "#\(tag)", color: accent))
        }

        if task.tags.count > 3 {
            result.append(
                Chip(
                    id: "more-tags",
                    title: String(
                        format: VeyraL10n.text("share.moreTags", en: "+%d", zh: "+%d"),
                        task.tags.count - 3
                    ),
                    color: secondary
                )
            )
        }

        return result
    }

    @ViewBuilder
    private var meta: some View {
        let items = chips
        if !items.isEmpty {
            // A wrapping layout: five chips (due + priority + three tags + `+N`) do not
            // fit on one 444pt row, and an HStack would run past the card edge.
            FlowLayout(spacing: 6) {
                ForEach(items) { chip in
                    Text(chip.title)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(chip.color)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(maxWidth: 220)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(chip.color.opacity(0.12)))
                }
            }
        }
    }

    // MARK: Notes

    @ViewBuilder
    private var notesBlock: some View {
        let notes = task.notes.trimmingCharacters(in: .whitespacesAndNewlines)
        if !notes.isEmpty {
            Text(notes)
                .font(.system(size: 20))
                .foregroundStyle(secondary)
                .lineSpacing(4)
                .lineLimit(6)
                .truncationMode(.tail)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Checklist

    /// At most six subtasks; the rest are summarised (§4.3A.2).
    private var visibleChecklist: [ChecklistItem] {
        Array(checklist.sorted { $0.sortOrder < $1.sortOrder }.prefix(6))
    }

    @ViewBuilder
    private var checklistBlock: some View {
        let items = visibleChecklist
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(items, id: \.id) { item in
                    HStack(alignment: .firstTextBaseline, spacing: 7) {
                        Text(item.isCompleted ? "☑" : "☐")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(item.isCompleted ? tertiary : accent)
                        Text(item.title)
                            .font(.system(size: 13))
                            .foregroundStyle(item.isCompleted ? secondary : ink)
                            .strikethrough(item.isCompleted, color: secondary)
                            .lineLimit(1)
                    }
                }

                if checklist.count > items.count {
                    Text(
                        String(
                            format: VeyraL10n.text(
                                "share.moreChecklist",
                                en: "%d more",
                                zh: "还有 %d 项"
                            ),
                            checklist.count - items.count
                        )
                    )
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(tertiary)
                }
            }
        }
    }
}

// MARK: - Sheet

/// "分享任务" — pick text or image, preview it, and hand it to the system share sheet.
struct TaskShareSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    let task: TaskItem
    let checklist: [ChecklistItem]
    var listName: String?

    @State private var kind: TaskShareKind = .text
    @State private var format: TaskExportFormat = .markdown
    @State private var includeLink = false
    @State private var errorText: String?

    /// The thumbnail is the real 540×675 card scaled down, so what the user sees is
    /// exactly what gets shared (a second layout at another width would re-wrap).
    private let thumbnailScale: CGFloat = 0.44

    private var previewText: String {
        TaskShareService.text(
            for: task,
            checklist: checklist,
            format: format,
            listName: listName,
            includeLink: includeLink
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header

            Picker(
                VeyraL10n.text("share.task", en: "Share Task", zh: "分享任务"),
                selection: $kind
            ) {
                ForEach(TaskShareKind.allCases) { kind in
                    Text(kind.localizedTitle).tag(kind)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 200)
            .accessibilityLabel(Text(VeyraL10n.text("share.task", en: "Share Task", zh: "分享任务")))

            if kind == .text {
                Picker(
                    VeyraL10n.text("export.format", en: "Format", zh: "格式"),
                    selection: $format
                ) {
                    ForEach(TaskExportFormat.allCases) { format in
                        Text(format.localizedTitle).tag(format)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 200)
                .accessibilityLabel(Text(VeyraL10n.text("export.format", en: "Format", zh: "格式")))

                textPreview

                Toggle(
                    VeyraL10n.text("share.includeLink", en: "Include local link", zh: "包含本地链接"),
                    isOn: $includeLink
                )
                .toggleStyle(.checkbox)
                .font(.system(size: 11))
                .disabled(task.modelContext == nil)
            } else {
                imagePreview

                Text(
                    VeyraL10n.text(
                        "share.temp.note",
                        en: "The temporary image is deleted when this panel closes.",
                        zh: "关闭面板后会删除临时图片。"
                    )
                )
                .font(.system(size: 10))
                .foregroundStyle(.tertiary)
            }

            errorLabel

            actions
        }
        .padding(20)
        .frame(width: 480)
        .background(VeyraTheme.windowBackground)
        .onDisappear {
            // The picker is closed by now, so nothing can still be reading the file.
            TaskShareService.purgeTemporaryFiles()
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(VeyraL10n.text("share.task", en: "Share Task", zh: "分享任务"))
                .font(.system(size: 15, weight: .semibold))

            Text(
                String(
                    format: VeyraL10n.text(
                        "share.subtitle.format",
                        en: "“%@” as text or as an image",
                        zh: "“%@”以文本或图片分享"
                    ),
                    task.title.isEmpty
                        ? VeyraL10n.text("detail.untitled", en: "Untitled Task", zh: "未命名任务")
                        : task.title
                )
            )
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }
    }

    // MARK: Previews

    /// Monospace, at most twelve lines, scrollable (§4.3A.3).
    private var textPreview: some View {
        ScrollView {
            Text(previewText)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.primary)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(8)
        }
        .frame(height: 140)
        .background(
            RoundedRectangle(cornerRadius: VeyraRadius.control, style: .continuous)
                .fill(Color.primary.opacity(0.045))
        )
        .accessibilityLabel(
            Text(VeyraL10n.text("share.preview", en: "Preview", zh: "预览"))
        )
    }

    private var imagePreview: some View {
        let width = TaskShareMetrics.imageWidth * thumbnailScale
        let height = TaskShareMetrics.imageHeight * thumbnailScale

        return ZStack {
            // A hairline so the card reads as a card even when the sheet and the card
            // share the same light background.
            RoundedRectangle(
                cornerRadius: TaskShareMetrics.cornerRadius * thumbnailScale,
                style: .continuous
            )
            .strokeBorder(Color.primary.opacity(0.10), lineWidth: 0.5)

            TaskShareCard(
                task: task,
                checklist: checklist,
                listName: listName,
                colorScheme: colorScheme
            )
            .scaleEffect(thumbnailScale)
        }
        .frame(width: width, height: height)
        .frame(maxWidth: .infinity)
        .accessibilityLabel(
            Text(VeyraL10n.text("share.preview", en: "Preview", zh: "预览"))
        )
    }

    @ViewBuilder
    private var errorLabel: some View {
        if let errorText {
            Text(errorText)
                .font(.system(size: 11))
                .foregroundStyle(.red)
        }
    }

    private var actions: some View {
        HStack(spacing: 8) {
            Button(VeyraL10n.text("action.cancel", en: "Cancel", zh: "取消")) {
                dismiss()
            }
            .keyboardShortcut(.cancelAction)

            Spacer()

            Button {
                share()
            } label: {
                Label(
                    VeyraL10n.text("share.action", en: "Share…", zh: "分享…"),
                    systemImage: "square.and.arrow.up"
                )
            }
            .buttonStyle(.borderedProminent)
            .tint(VeyraTheme.accent)
        }
    }

    // MARK: Actions

    private func share() {
        // The sheet can outlive its task (the task was deleted while the panel was open).
        guard task.modelContext != nil else {
            errorText = VeyraL10n.text(
                "share.taskMissing",
                en: "This task no longer exists.",
                zh: "任务已不存在。"
            )
            return
        }

        let payload: TaskSharePayload
        switch kind {
        case .text:
            payload = .text(
                previewText,
                filename: TaskShareService.filename(for: task, format: format)
            )
        case .image:
            guard let data = TaskShareService.pngData(
                for: task,
                checklist: checklist,
                listName: listName,
                colorScheme: colorScheme
            ) else {
                errorText = VeyraL10n.text(
                    "share.image.error",
                    en: "Unable to generate the image.",
                    zh: "无法生成图片。"
                )
                return
            }
            payload = .image(data, filename: TaskShareService.imageFilename(for: task))
        }

        // Anchor to the window *behind* the sheet: a popover attached to the sheet's own
        // window would close the moment the sheet is dismissed.
        let anchor = (NSApp.keyWindow?.sheetParent ?? NSApp.keyWindow ?? NSApp.mainWindow)?.contentView
        guard TaskShareService.share(payload: payload, from: anchor) else {
            errorText = VeyraL10n.text(
                "share.temp.error",
                en: "Unable to create a temporary image file.",
                zh: "无法创建临时图片文件。"
            )
            return
        }
    }
}


// MARK: - Wrapping chip row

/// A minimal flow layout: wraps children onto a new row instead of overflowing.
///
/// `HStack` cannot wrap and `LazyVGrid` would force equal cell widths, neither of which
/// suits a row of chips whose widths depend on their text.
private struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) -> CGSize {
        arrange(proposal: proposal, subviews: subviews).size
    }

    func placeSubviews(
        in bounds: CGRect,
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) {
        let arranged = arrange(proposal: proposal, subviews: subviews)
        for (index, subview) in subviews.enumerated() {
            let position = arranged.positions[index]
            subview.place(
                at: CGPoint(x: bounds.minX + position.x, y: bounds.minY + position.y),
                proposal: .unspecified
            )
        }
    }

    private func arrange(
        proposal: ProposedViewSize,
        subviews: Subviews
    ) -> (size: CGSize, positions: [CGPoint]) {
        let available = proposal.width ?? 444
        var positions: [CGPoint] = []
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var widest: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > available {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            positions.append(CGPoint(x: x, y: y))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            widest = max(widest, x - spacing)
        }

        return (size: CGSize(width: widest, height: y + rowHeight), positions: positions)
    }
}
