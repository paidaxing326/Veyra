import SwiftUI
import AppKit

// MARK: - Payload

/// What the system share sheet receives for one task.
enum TaskSharePayload: Equatable {
    /// Markdown or plain-text export, handed over as a string so "Copy", Notes and
    /// Messages all get usable text instead of an opaque attachment.
    case text(String, filename: String)
    /// A rendered PNG, handed over as a temporary file so the receiver keeps a name
    /// and an extension (AirDrop, Mail and "Save to Files" all need one).
    case image(Data, filename: String)

    var filename: String {
        switch self {
        case .text(_, let filename), .image(_, let filename):
            filename
        }
    }
}

/// The two things a task can be shared as.
enum TaskShareKind: String, CaseIterable, Identifiable {
    case text
    case image

    var id: String { rawValue }

    var localizedTitle: String {
        switch self {
        case .text: VeyraL10n.text("share.kind.text", en: "Text", zh: "文本")
        case .image: VeyraL10n.text("share.kind.image", en: "Image", zh: "图片")
        }
    }
}

/// Fixed geometry for the shared card, kept outside the `@MainActor` service so a
/// `View` default argument can read it.
enum TaskShareMetrics {
    /// PM spec: 540×675 pt, i.e. 1080×1350 px at 2x.
    static let imageWidth: CGFloat = 540
    /// The card is 675 pt tall unless the content needs more, so a shared image is
    /// always the same shape regardless of how long the task is.
    static let imageHeight: CGFloat = 675
}

// MARK: - Service

/// IMP-11: turns one task into text or an image and hands it to `NSSharingServicePicker`.
///
/// Content generation is split from presentation so both halves stay testable: the
/// text and the PNG can be produced on a machine with no window server interaction,
/// while `share` only wraps the picker.
@MainActor
enum TaskShareService {
    // MARK: Content

    /// Markdown or plain text, identical to what "Export as Text…" writes.
    static func text(
        for task: TaskItem,
        checklist: [ChecklistItem],
        format: TaskExportFormat
    ) -> String {
        TaskTextExporter.text(for: task, checklist: checklist, format: format)
    }

    /// The task rendered as a light-background card.
    ///
    /// The card is laid out at `width` points and is at least
    /// `TaskShareMetrics.imageHeight` tall, so every shared image has the same shape;
    /// content that does not fit makes it taller instead of being clipped.
    static func image(
        for task: TaskItem,
        checklist: [ChecklistItem],
        width: CGFloat = TaskShareMetrics.imageWidth,
        scale: CGFloat = 2
    ) -> NSImage? {
        let card = TaskShareCard(task: task, checklist: checklist, width: width)
        let renderer = ImageRenderer(content: card)
        renderer.scale = scale
        renderer.proposedSize = ProposedViewSize(width: width, height: nil)
        return renderer.nsImage
    }

    static func pngData(
        for task: TaskItem,
        checklist: [ChecklistItem],
        width: CGFloat = TaskShareMetrics.imageWidth,
        scale: CGFloat = 2
    ) -> Data? {
        guard let image = image(for: task, checklist: checklist, width: width, scale: scale),
              let tiff = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff) else {
            return nil
        }
        return bitmap.representation(using: .png, properties: [:])
    }

    /// A file name that is safe on both APFS and the receiving app's sanitizer.
    static func filename(for task: TaskItem, format: TaskExportFormat) -> String {
        "\(baseFilename(for: task)).\(format.fileExtension)"
    }

    static func imageFilename(for task: TaskItem) -> String {
        "\(baseFilename(for: task)).png"
    }

    private static func baseFilename(for task: TaskItem) -> String {
        let trimmed = task.title.trimmingCharacters(in: .whitespacesAndNewlines)
        let base = trimmed.isEmpty
            ? VeyraL10n.text("detail.untitled", en: "Untitled Task", zh: "未命名任务")
            : trimmed
        return AttachmentStorage.sanitizeFilename(base)
    }

    // MARK: Presentation

    /// Shows the system share sheet for `payload`.
    ///
    /// `NSSharingServicePicker` needs an `NSView` inside a window to anchor its popover;
    /// SwiftUI owns that view, so the anchor is looked up from the key window when the
    /// caller does not supply one.
    @discardableResult
    static func share(payload: TaskSharePayload, from view: NSView? = nil) -> Bool {
        guard let picker = picker(for: payload) else { return false }
        guard let anchor = view ?? NSApp.keyWindow?.contentView ?? NSApp.mainWindow?.contentView else {
            return false
        }
        picker.show(
            relativeTo: NSRect(
                x: anchor.bounds.midX,
                y: anchor.bounds.midY,
                width: 1,
                height: 1
            ),
            of: anchor,
            preferredEdge: .minY
        )
        return true
    }

    private static func picker(for payload: TaskSharePayload) -> NSSharingServicePicker? {
        switch payload {
        case .text(let text, _):
            return NSSharingServicePicker(items: [text])
        case .image(let data, let filename):
            guard let url = temporaryFile(data: data, filename: filename) else { return nil }
            return NSSharingServicePicker(items: [url])
        }
    }

    private static func temporaryFile(data: Data, filename: String) -> URL? {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("veyra-share", isDirectory: true)
        do {
            try FileManager.default.createDirectory(
                at: directory,
                withIntermediateDirectories: true
            )
            let url = directory.appendingPathComponent(filename)
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }
}
