import SwiftUI
import AppKit
import PDFKit
import UniformTypeIdentifiers

/// Preview sheet for one attachment.
///
/// Images, PDFs and plain text render inline; links open in the browser; everything
/// else gets an explicit "open with the default app" path instead of a blank pane.
struct AttachmentPreviewView: View {
    @EnvironmentObject private var model: AppModel
    let attachment: AttachmentItem
    var onDismiss: () -> Void = {}

    @State private var image: NSImage?
    @State private var textContent: String?
    @State private var pdfDocument: PDFDocument?
    @State private var loadFailed = false

    private var fileExists: Bool { model.attachmentFileExists(attachment) }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            content
            Divider()
            footer
        }
        .frame(width: 680, height: 560)
        .background(VeyraTheme.windowBackground)
        .task { load() }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 10) {
            AttachmentIconView(item: attachment)

            VStack(alignment: .leading, spacing: 2) {
                Text(attachment.displayName)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                    .truncationMode(.middle)

                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            Button {
                onDismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.cancelAction)
            .accessibilityLabel(
                Text(VeyraL10n.text("action.close", en: "Close", zh: "关闭"))
            )
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var subtitle: String {
        var parts: [String] = []
        if attachment.isLink {
            parts.append(attachment.linkHost ?? "")
        } else {
            parts.append(attachment.kind.localizedTitle)
            let size = attachment.formattedSize
            if !size.isEmpty { parts.append(size) }
        }
        parts.append(
            attachment.createdAt.formatted(
                date: .abbreviated,
                time: .shortened
            )
        )
        return parts.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    // MARK: - Content

    @ViewBuilder
    private var content: some View {
        if attachment.isLink {
            linkContent
        } else if !fileExists {
            missingContent
        } else {
            switch attachment.kind {
            case .image:
                imageContent
            case .pdf:
                pdfContent
            case .text:
                textContentView
            case .audio, .video, .file:
                unsupportedContent
            case .link:
                EmptyView()
            }
        }
    }

    private var imageContent: some View {
        ZStack {
            Color.primary.opacity(0.04)
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFit()
                    .padding(16)
            } else if loadFailed {
                missingContent
            } else {
                ProgressView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var pdfContent: some View {
        Group {
            if let pdfDocument {
                PDFPreview(document: pdfDocument)
            } else if loadFailed {
                missingContent
            } else {
                ProgressView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var textContentView: some View {
        ScrollView {
            Text(textContent ?? "")
                .font(.system(size: 12, design: .monospaced))
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(VeyraTheme.cardBackground)
    }

    private var linkContent: some View {
        VStack(spacing: 12) {
            Image(systemName: "link")
                .font(.system(size: 26, weight: .medium))
                .foregroundStyle(VeyraTheme.accent)
                .frame(width: 56, height: 56)
                .background(Circle().fill(VeyraTheme.accentSoft))

            Text(attachment.localPath)
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .truncationMode(.middle)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)

            Button(VeyraL10n.text("attachment.openLink", en: "Open Link", zh: "打开链接")) {
                model.openAttachment(attachment)
            }
            .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var missingContent: some View {
        VStack(spacing: 10) {
            Image(systemName: "questionmark.folder")
                .font(.system(size: 28, weight: .medium))
                .foregroundStyle(.secondary)

            Text(
                VeyraL10n.text(
                    "attachment.error.missing",
                    en: "The file can’t be found. It may have been moved or deleted.",
                    zh: "找不到该文件，它可能已被移动或删除。"
                )
            )
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 48)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var unsupportedContent: some View {
        VStack(spacing: 10) {
            Image(systemName: attachment.kind.systemImage)
                .font(.system(size: 26, weight: .medium))
                .foregroundStyle(.secondary)

            Text(
                VeyraL10n.text(
                    "attachment.preview.unsupported",
                    en: "This file type can’t be previewed here.",
                    zh: "此文件类型无法在此预览。"
                )
            )
            .font(.system(size: 12))
            .foregroundStyle(.secondary)

            Button(
                VeyraL10n.text(
                    "attachment.openWithDefault",
                    en: "Open with Default App",
                    zh: "用默认应用打开"
                )
            ) {
                if !model.openAttachment(attachment) {
                    loadFailed = true
                }
            }
            .buttonStyle(.bordered)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Footer

    private var footer: some View {
        HStack(spacing: 10) {
            if !attachment.isLink && !fileExists {
                Label(
                    VeyraL10n.text("attachment.missing", en: "File not found", zh: "文件缺失"),
                    systemImage: "exclamationmark.triangle"
                )
                .font(.system(size: 11))
                .foregroundStyle(.orange)
            }

            Spacer()

            if !attachment.isLink {
                Button(
                    VeyraL10n.text(
                        "attachment.revealInFinder",
                        en: "Reveal in Finder",
                        zh: "在 Finder 中显示"
                    )
                ) {
                    if !model.revealAttachmentInFinder(attachment) {
                        loadFailed = true
                    }
                }
                .disabled(!fileExists)
            }

            Button(
                VeyraL10n.text("attachment.delete.confirm", en: "Remove", zh: "移除"),
                role: .destructive
            ) {
                model.removeAttachment(attachment)
                onDismiss()
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    // MARK: - Loading

    private func load() {
        guard !attachment.isLink else { return }
        guard fileExists, let url = model.resolvedURL(for: attachment) else {
            loadFailed = true
            return
        }

        switch attachment.kind {
        case .image:
            Task {
                image = await decodeImage(at: url)
                if image == nil { loadFailed = true }
            }
        case .pdf:
            pdfDocument = PDFDocument(url: url)
            if pdfDocument == nil { loadFailed = true }
        case .text:
            textContent = loadText(at: url)
            if textContent == nil { loadFailed = true }
        case .audio, .video, .file, .link:
            break
        }
    }

    private func loadText(at url: URL) -> String? {
        guard let data = try? Data(contentsOf: url, options: .mappedIfSafe) else { return nil }
        let decoded = String(data: data, encoding: .utf8)
            ?? String(data: data, encoding: .utf16)
            ?? String(decoding: data, as: UTF8.self)
        // Guard against multi-megabyte logs freezing the text view.
        return String(decoded.prefix(200_000))
    }
}

// MARK: - PDF

private struct PDFPreview: NSViewRepresentable {
    let document: PDFDocument

    func makeNSView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical
        view.pageShadowsEnabled = false
        view.backgroundColor = .clear
        view.document = document
        return view
    }

    func updateNSView(_ nsView: PDFView, context: Context) {
        if nsView.document !== document {
            nsView.document = document
        }
    }
}

// MARK: - Image decoding

private enum AttachmentPreviewLoader {
    private struct Box: @unchecked Sendable {
        let image: NSImage?
    }

    static func image(at url: URL) async -> NSImage? {
        let box = await Task.detached(priority: .userInitiated) { () -> Box in
            guard let data = try? Data(contentsOf: url, options: .mappedIfSafe) else {
                return Box(image: nil)
            }
            return Box(image: NSImage(data: data))
        }.value
        return box.image
    }
}

private func decodeImage(at url: URL) async -> NSImage? {
    await AttachmentPreviewLoader.image(at: url)
}
