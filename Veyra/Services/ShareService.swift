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

/// The two things a task can be shared as (§4.3A.2: 文本 / 图片).
enum TaskShareKind: String, CaseIterable, Identifiable {
    case text
    case image

    var id: String { rawValue }

    var localizedTitle: String {
        switch self {
        case .text: VeyraL10n.text("share.text", en: "Text", zh: "文本")
        case .image: VeyraL10n.text("share.image", en: "Image", zh: "图片")
        }
    }
}

/// Fixed geometry for the shared card (§4.3A.2), kept outside the `@MainActor`
/// service so a `View` default argument can read it.
enum TaskShareMetrics {
    /// 540×675 pt — the 4:5 card the spec asks for.
    static let imageWidth: CGFloat = 540
    static let imageHeight: CGFloat = 675
    /// Corner radius and padding, also from the spec.
    static let cornerRadius: CGFloat = 24
    static let padding: CGFloat = 48
}

// MARK: - Service

/// IMP-11: turns one task into text or an image and hands it to `NSSharingServicePicker`.
///
/// Content generation is split from presentation so both halves stay testable: the
/// text and the PNG can be produced without a window, while `share` only wraps the
/// picker.
@MainActor
enum TaskShareService {
    // MARK: Content

    /// Markdown or plain text in the fixed §4.3A.2 shape.
    ///
    /// `includeLink` appends a blank line and `veyra://task/<uuid>`; it is ignored for
    /// a task that is not in the store yet (no UUID can be resolved then).
    static func text(
        for task: TaskItem,
        checklist: [ChecklistItem],
        format: TaskExportFormat,
        listName: String? = nil,
        includeLink: Bool = false
    ) -> String {
        var result = TaskTextExporter.text(
            for: task,
            checklist: checklist,
            format: format,
            listName: listName,
            includesNonePriority: false
        )

        if includeLink, let link = TaskDetailActions.linkURL(for: task) {
            result += "\n" + link.absoluteString + "\n"
        }

        return result
    }

    /// The task rendered as a 540×675 card in the given appearance.
    ///
    /// The card is a fixed size: long titles, notes, tag lists and checklists are
    /// truncated with an ellipsis instead of growing the image, so every share has the
    /// same shape (§4.3A.2).
    static func image(
        for task: TaskItem,
        checklist: [ChecklistItem],
        listName: String? = nil,
        colorScheme: ColorScheme = .light,
        scale: CGFloat = 2
    ) -> NSImage? {
        let card = TaskShareCard(
            task: task,
            checklist: checklist,
            listName: listName,
            colorScheme: colorScheme
        )
        let renderer = ImageRenderer(content: card)
        renderer.scale = scale
        renderer.proposedSize = ProposedViewSize(
            width: TaskShareMetrics.imageWidth,
            height: TaskShareMetrics.imageHeight
        )
        return renderer.nsImage
    }

    static func pngData(
        for task: TaskItem,
        checklist: [ChecklistItem],
        listName: String? = nil,
        colorScheme: ColorScheme = .light,
        scale: CGFloat = 2
    ) -> Data? {
        guard let image = image(
            for: task,
            checklist: checklist,
            listName: listName,
            colorScheme: colorScheme,
            scale: scale
        ),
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

    /// `Veyra-Task-<short title>.png`, as the spec names the shared item.
    static func imageFilename(for task: TaskItem) -> String {
        let base = baseFilename(for: task)
        let shortened = base.count > 40 ? String(base.prefix(40)) : base
        return "Veyra-Task-\(shortened).png"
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

    /// `<NSTemporaryDirectory>/Veyra-Share/<uuid>/Veyra-Task-<title>.png`
    ///
    /// One directory per share, so two shares of the same task can never overwrite each
    /// other while a share extension is still reading the file.
    static func temporaryFile(data: Data, filename: String) -> URL? {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("Veyra-Share", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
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

    /// Removes every share image left behind by earlier sheets.
    ///
    /// Called when the share sheet goes away: by then the system picker is closed, so
    /// nothing else can still be reading the file. Deleting at the *start* of a share
    /// would race with the extension that is about to read it.
    static func purgeTemporaryFiles() {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("Veyra-Share", isDirectory: true)
        try? FileManager.default.removeItem(at: directory)
    }
}
