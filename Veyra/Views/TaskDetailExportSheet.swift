import SwiftUI
import AppKit
import UniformTypeIdentifiers

/// "Export as Text…" sheet: pick Markdown or plain text, then save a file or hand the
/// same text to the system share sheet.
struct TaskExportSheet: View {
    @Environment(\.dismiss) private var dismiss

    let task: TaskItem
    let checklist: [ChecklistItem]

    @State private var format: TaskExportFormat = .markdown
    @State private var errorText: String?

    private var exportText: String {
        TaskTextExporter.text(for: task, checklist: checklist, format: format)
    }

    private var suggestedFilename: String {
        let base = AttachmentStorage.sanitizeFilename(task.title)
        return "\(base).\(format.fileExtension)"
    }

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
        .frame(width: 520)
        .background(VeyraTheme.windowBackground)
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(VeyraL10n.text("export.title", en: "Export as Text", zh: "导出为文本"))
                .font(.system(size: 15, weight: .semibold))

            Text(
                String(
                    format: VeyraL10n.text(
                        "export.subtitle.format",
                        en: "“%@” as %@",
                        zh: "“%@”（%@）"
                    ),
                    task.title.isEmpty
                        ? VeyraL10n.text("detail.untitled", en: "Untitled Task", zh: "未命名任务")
                        : task.title,
                    format.localizedTitle
                )
            )
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }
    }

    // MARK: - Preview

    private var preview: some View {
        ScrollView {
            Text(exportText)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.primary)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
        }
        .frame(height: 230)
        .background(
            RoundedRectangle(cornerRadius: VeyraRadius.control, style: .continuous)
                .fill(Color.primary.opacity(0.045))
        )
        .accessibilityLabel(
            Text(VeyraL10n.text("export.preview.accessibility", en: "Export preview", zh: "导出预览"))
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

    // MARK: - Actions

    private var actions: some View {
        HStack(spacing: 8) {
            Button(VeyraL10n.text("action.cancel", en: "Cancel", zh: "取消")) {
                dismiss()
            }
            .keyboardShortcut(.cancelAction)

            Spacer()

            ShareLink(item: exportText) {
                Label(
                    VeyraL10n.text("export.share", en: "Share…", zh: "分享…"),
                    systemImage: "square.and.arrow.up"
                )
            }
            .help(VeyraL10n.text("export.share", en: "Share…", zh: "分享…"))

            Button {
                save()
            } label: {
                Label(
                    VeyraL10n.text("export.save", en: "Save…", zh: "存储…"),
                    systemImage: "folder.badge.plus"
                )
            }
            .buttonStyle(.borderedProminent)
        }
    }

    private func save() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [format.contentType]
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = suggestedFilename
        panel.prompt = VeyraL10n.text("export.save", en: "Save…", zh: "存储…")
        panel.title = VeyraL10n.text("export.title", en: "Export as Text", zh: "导出为文本")

        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            try exportText.write(to: url, atomically: true, encoding: .utf8)
            dismiss()
            // TickTick reveals the exported file; that is the clearest confirmation
            // that the export actually happened.
            NSWorkspace.shared.activateFileViewerSelecting([url])
        } catch {
            errorText = String(
                format: VeyraL10n.text(
                    "export.error.write.format",
                    en: "The file couldn’t be saved (%@).",
                    zh: "文件存储失败（%@）。"
                ),
                error.localizedDescription
            )
        }
    }
}

// MARK: - Printing

/// Prints one task with `NSPrintOperation`.
///
/// The view is exactly one page tall and `TaskPrintPaginator` decides which character
/// range belongs to each page, so every page draws only its own slice instead of
/// re-drawing the whole document (which repeated or truncated text on page 2+).
@MainActor
enum TaskPrintJob {
    static func print(task: TaskItem, checklist: [ChecklistItem]) {
        let info = NSPrintInfo.shared.copy() as? NSPrintInfo ?? NSPrintInfo.shared
        info.topMargin = 36
        info.bottomMargin = 36
        info.leftMargin = 36
        info.rightMargin = 36
        info.horizontalPagination = .automatic
        info.verticalPagination = .automatic

        let pageWidth = info.paperSize.width - info.leftMargin - info.rightMargin
        let pageHeight = info.paperSize.height - info.topMargin - info.bottomMargin
        let text = TaskPrintDocument.attributedString(for: task, checklist: checklist)
        let pages = TaskPrintPaginator.pages(
            for: text,
            pageWidth: pageWidth,
            pageHeight: pageHeight
        )

        let view = TaskPrintView(
            text: text,
            pages: pages,
            pageSize: NSSize(width: pageWidth, height: pageHeight)
        )

        let operation = NSPrintOperation(view: view, printInfo: info)
        operation.showsProgressPanel = true

        // The SDK exposes only the window-scoped modal entry point; attach the print
        // panel to the key window when there is one, otherwise run without a sheet.
        if let window = NSApp.keyWindow ?? NSApp.mainWindow {
            operation.runModal(for: window, delegate: nil, didRun: nil, contextInfo: nil)
        } else {
            _ = operation.run()
        }
    }
}

/// A one-page-tall print view.
///
/// `knowsPageRange` reports the paginator's page count and `rectForPage` always
/// returns the same page-sized rect, so AppKit asks for exactly `pages.count` draws.
/// Each draw renders the current page's character range from scratch; nothing depends
/// on AppKit translating the coordinate system per page.
private final class TaskPrintView: NSView {
    private let text: NSAttributedString
    private let pages: [TaskPrintPage]
    private let pageSize: NSSize

    override var isFlipped: Bool { true }
    override var isOpaque: Bool { true }

    init(text: NSAttributedString, pages: [TaskPrintPage], pageSize: NSSize) {
        self.text = text
        self.pages = pages
        self.pageSize = pageSize
        super.init(frame: NSRect(origin: .zero, size: pageSize))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func knowsPageRange(_ range: NSRangePointer) -> Bool {
        range.pointee = NSRange(location: 1, length: max(1, pages.count))
        return true
    }

    override func rectForPage(_ page: Int) -> NSRect {
        NSRect(origin: .zero, size: pageSize)
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.white.setFill()
        NSRect(origin: .zero, size: pageSize).fill()

        let page = NSPrintOperation.current?.currentPage ?? 1
        guard pages.indices.contains(page - 1) else { return }
        let range = pages[page - 1].characterRange
        guard range.length > 0 else { return }

        text.attributedSubstring(from: range).draw(
            with: NSRect(origin: .zero, size: pageSize),
            options: [.usesLineFragmentOrigin, .usesFontLeading]
        )
    }
}
