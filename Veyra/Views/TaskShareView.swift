import SwiftUI
import AppKit

// MARK: - Card

/// The shareable card: a light-background tile with the task's title, date, priority,
/// tags, notes and checklist.
///
/// Everything is drawn with fixed light colors (not `VeyraTheme`) because a shared image
/// must look the same whether it is rendered from a dark or a light window. Layout is
/// driven by `width`, so the same view renders the 1200pt share image and the small
/// preview inside `TaskShareSheet` without a second implementation.
struct TaskShareCard: View {
    let task: TaskItem
    let checklist: [ChecklistItem]
    var width: CGFloat = TaskShareMetrics.imageWidth

    private var scale: CGFloat { width / TaskShareMetrics.imageWidth }

    private let ink = Color(red: 0.11, green: 0.12, blue: 0.16)
    private let muted = Color(red: 0.45, green: 0.47, blue: 0.54)
    private let line = Color(red: 0.88, green: 0.90, blue: 0.94)
    private let paper = Color.white

    private var displayTitle: String {
        let trimmed = task.title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty
            ? VeyraL10n.text("detail.untitled", en: "Untitled Task", zh: "未命名任务")
            : trimmed
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14 * scale) {
            header

            Text(displayTitle)
                .font(.system(size: 28 * scale, weight: .bold))
                .foregroundStyle(ink)
                .lineLimit(4)
                .fixedSize(horizontal: false, vertical: true)

            meta

            notesBlock

            checklistBlock
        }
        .padding(36 * scale)
        .frame(width: width, alignment: .topLeading)
        .frame(minHeight: TaskShareMetrics.imageHeight * scale, alignment: .topLeading)
        .background(background)
    }

    private var background: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.949, green: 0.957, blue: 0.988),
                    Color(red: 0.988, green: 0.973, blue: 0.949)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            RoundedRectangle(cornerRadius: 20 * scale, style: .continuous)
                .fill(paper)
                .padding(16 * scale)
                .shadow(color: Color.black.opacity(0.10), radius: 12 * scale, y: 6 * scale)
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("Veyra")
                .font(.system(size: 11 * scale, weight: .semibold))
                .tracking(1.8 * scale)
                .foregroundStyle(muted)

            Spacer()

            Text(Date.now.formatted(date: .abbreviated, time: .omitted))
                .font(.system(size: 10 * scale, weight: .medium))
                .foregroundStyle(muted)
        }
    }

    // MARK: Meta

    private struct Chip: Identifiable {
        let id: String
        let title: String
        let color: Color
    }

    private var chips: [Chip] {
        var result: [Chip] = []

        if let due = task.dueDate {
            let text = task.isAllDay
                ? due.formatted(date: .abbreviated, time: .omitted)
                : due.formatted(date: .abbreviated, time: .shortened)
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

        for tag in task.tags {
            result.append(Chip(id: "tag-\(tag)", title: "#\(tag)", color: VeyraTheme.tagColor(tag)))
        }

        return result
    }

    private var accent: Color { Color(red: 0.36, green: 0.36, blue: 0.86) }

    @ViewBuilder
    private var meta: some View {
        let items = chips
        if !items.isEmpty {
            HStack(spacing: 6 * scale) {
                ForEach(items) { chip in
                    Text(chip.title)
                        .font(.system(size: 10.5 * scale, weight: .medium))
                        .foregroundStyle(chip.color)
                        .lineLimit(1)
                        .padding(.horizontal, 9 * scale)
                        .padding(.vertical, 4.5 * scale)
                        .background(
                            Capsule().fill(chip.color.opacity(0.12))
                        )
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
                .font(.system(size: 12.5 * scale))
                .foregroundStyle(muted)
                .lineSpacing(3 * scale)
                .lineLimit(5)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Checklist

    private var visibleChecklist: [ChecklistItem] {
        Array(checklist.sorted { $0.sortOrder < $1.sortOrder }.prefix(8))
    }

    @ViewBuilder
    private var checklistBlock: some View {
        let items = visibleChecklist
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 6 * scale) {
                ForEach(items, id: \.id) { item in
                    HStack(alignment: .firstTextBaseline, spacing: 6 * scale) {
                        Text(item.isCompleted ? "☑" : "☐")
                            .font(.system(size: 11 * scale, weight: .medium))
                            .foregroundStyle(item.isCompleted ? muted : accent)
                        Text(item.title)
                            .font(.system(size: 11.5 * scale))
                            .foregroundStyle(item.isCompleted ? muted : ink)
                            .strikethrough(item.isCompleted, color: muted)
                    }
                }

                if checklist.count > items.count {
                    Text(
                        String(
                            format: VeyraL10n.text(
                                "share.card.more.format",
                                en: "%d more",
                                zh: "还有 %d 项"
                            ),
                            checklist.count - items.count
                        )
                    )
                    .font(.system(size: 10.5 * scale, weight: .medium))
                    .foregroundStyle(muted)
                }
            }
            .padding(.top, 1 * scale)
        }
    }
}

// MARK: - Sheet

/// "Share…" — pick a text format, then hand the task to the system share sheet as text
/// or as a rendered image.
struct TaskShareSheet: View {
    @Environment(\.dismiss) private var dismiss

    let task: TaskItem
    let checklist: [ChecklistItem]

    @State private var format: TaskExportFormat = .markdown
    @State private var errorText: String?

    /// The preview is the real 540×675 card scaled down, so what the user sees is
    /// exactly what gets shared (a second layout at a smaller width would re-wrap).
    private let previewScale: CGFloat = 0.35

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header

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
            .accessibilityLabel(Text(VeyraL10n.text("export.format", en: "Format", zh: "格式")))

            preview

            errorLabel

            actions
        }
        .padding(20)
        .frame(width: 540)
        .background(VeyraTheme.windowBackground)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(VeyraL10n.text("share.title", en: "Share Task", zh: "分享任务"))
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

    private var preview: some View {
        TaskShareCard(task: task, checklist: checklist)
            .scaleEffect(previewScale)
            // Centre the scaled card in a container of exactly its scaled size; the
            // scale anchor is the card's centre, so any other alignment slides it out.
            .frame(
                width: TaskShareMetrics.imageWidth * previewScale,
                height: TaskShareMetrics.imageHeight * previewScale
            )
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: VeyraRadius.control, style: .continuous)
                    .fill(Color.primary.opacity(0.045))
            )
            .frame(maxWidth: .infinity)
            .accessibilityLabel(
                Text(VeyraL10n.text("share.image.preview", en: "Image preview", zh: "图片预览"))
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
                shareText()
            } label: {
                Label(
                    VeyraL10n.text("share.text", en: "Share Text…", zh: "分享文本…"),
                    systemImage: "doc.text"
                )
            }
            .help(VeyraL10n.text("share.text", en: "Share Text…", zh: "分享文本…"))

            Button {
                shareImage()
            } label: {
                Label(
                    VeyraL10n.text("share.image", en: "Share Image…", zh: "分享图片…"),
                    systemImage: "photo"
                )
            }
            .buttonStyle(.borderedProminent)
            .tint(VeyraTheme.accent)
            .help(VeyraL10n.text("share.image", en: "Share Image…", zh: "分享图片…"))
        }
    }

    // MARK: Actions

    private func shareText() {
        let text = TaskShareService.text(for: task, checklist: checklist, format: format)
        let filename = TaskShareService.filename(for: task, format: format)
        present(.text(text, filename: filename))
    }

    private func shareImage() {
        guard let data = TaskShareService.pngData(for: task, checklist: checklist) else {
            errorText = VeyraL10n.text(
                "share.error.render",
                en: "The image couldn’t be created. Try again.",
                zh: "图片生成失败，请重试。"
            )
            return
        }
        present(.image(data, filename: TaskShareService.imageFilename(for: task)))
    }

    private func present(_ payload: TaskSharePayload) {
        // Anchor to the window *behind* the sheet: a popover attached to the sheet's own
        // window would close the moment the sheet is dismissed below.
        let anchor = (NSApp.keyWindow?.sheetParent ?? NSApp.keyWindow ?? NSApp.mainWindow)?.contentView
        guard TaskShareService.share(payload: payload, from: anchor) else {
            errorText = VeyraL10n.text(
                "share.error.unavailable",
                en: "Sharing isn’t available right now.",
                zh: "当前无法使用分享。"
            )
            return
        }
        dismiss()
    }
}
