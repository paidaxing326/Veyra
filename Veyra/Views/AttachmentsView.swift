import SwiftUI
import AppKit
import QuickLookUI
import UniformTypeIdentifiers

/// Attachment section of the task detail panel.
///
/// Mirrors TickTick's detail order (description → checklist → attachments): a section
/// header with the count, a drop target when empty, and one row per attachment with a
/// type icon, the file name and its size. Clicking a row previews it; the hover
/// `xmark` action and the context menu cover remove, reveal and open-with.
struct AttachmentsView: View {
    @EnvironmentObject private var model: AppModel
    let task: TaskItem
    /// The detail pane renders sections flat with a hairline; `false` keeps the
    /// rounded card for surfaces that still group content in cards.
    var chromeless = false

    @State private var items: [AttachmentItem] = []
    @State private var isTargeted = false
    @State private var hoveredID: UUID?
    @State private var pendingDelete: AttachmentItem?
    @State private var pendingDuplicates: [URL] = []
    @State private var previewItem: AttachmentItem?
    @State private var renamingItem: AttachmentItem?
    @State private var showingLinkSheet = false
    @State private var errorText: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header

            if items.isEmpty {
                dropZone
            } else {
                VStack(spacing: 2) {
                    ForEach(items) { item in
                        row(item)
                    }
                }
            }
        }
        .modifier(AttachmentSectionChrome(chromeless: chromeless, isTargeted: isTargeted))
        .onAppear(perform: reload)
        .onChange(of: task.id) { _, _ in reload() }
        .onChange(of: model.undoRevision) { _, _ in reload() }
        // Imports started from the detail `…` menu live outside this view and do not
        // bump `undoRevision`; the model posts this instead.
        .onReceive(NotificationCenter.default.publisher(for: .veyraAttachmentsDidChange)) { _ in
            reload()
        }
        // Attachment rows are never part of AppModel's published arrays, so the section
        // owns its reload signal.
        .task {
            // Housekeeping: rows whose task was purged from the Trash are unreferenced
            // by any view and can never be cleaned up from `permanentlyDeleteTask`
            // (which this workstream cannot edit). Idempotent and cheap.
            _ = model.purgeOrphanedAttachments()
        }
        .sheet(item: $previewItem) { item in
            AttachmentPreviewView(attachment: item) {
                previewItem = nil
                reload()
            }
            .environmentObject(model)
        }
        .sheet(isPresented: $showingLinkSheet) {
            AddLinkSheet { url, title in
                do {
                    try model.addLinkAttachment(to: task, url: url, title: title)
                    reload()
                } catch {
                    errorText = error.localizedDescription
                }
            }
            .environmentObject(model)
        }
        .sheet(item: $renamingItem) { item in
            AttachmentRenameSheet(item: item) {
                reload()
            }
            .environmentObject(model)
        }
        .alert(
            VeyraL10n.text("attachment.delete.title", en: "Remove attachment?", zh: "移除附件？"),
            isPresented: Binding(
                get: { pendingDelete != nil },
                set: { if !$0 { pendingDelete = nil } }
            ),
            presenting: pendingDelete
        ) { item in
            Button(VeyraL10n.text("attachment.delete.confirm", en: "Remove", zh: "移除"), role: .destructive) {
                model.removeAttachment(item)
                reload()
            }
            Button(VeyraL10n.text("action.cancel", en: "Cancel", zh: "取消"), role: .cancel) {}
        } message: { item in
            Text(
                String(
                    format: VeyraL10n.text(
                        "attachment.delete.message.format",
                        en: "“%@” will be removed from this task. You can undo this with ⌘Z.",
                        zh: "“%@”将从该任务中移除。你可以按 ⌘Z 撤销。"
                    ),
                    item.displayName
                )
            )
        }
        .alert(
            VeyraL10n.text("attachment.error.title", en: "Attachment", zh: "附件"),
            isPresented: Binding(
                get: { errorText != nil },
                set: { if !$0 { errorText = nil } }
            )
        ) {
            Button(VeyraL10n.text("action.ok", en: "OK", zh: "好"), role: .cancel) {}
        } message: {
            Text(errorText ?? "")
        }
        .alert(
            VeyraL10n.text("attachment.duplicate.title", en: "Attachment already exists", zh: "附件已存在"),
            isPresented: Binding(
                get: { !pendingDuplicates.isEmpty },
                set: { if !$0 { pendingDuplicates = [] } }
            )
        ) {
            Button(VeyraL10n.text("attachment.duplicate.addAnyway", en: "Add Anyway", zh: "仍然添加")) {
                addFiles(pendingDuplicates, allowDuplicate: true)
                pendingDuplicates = []
            }
            Button(VeyraL10n.text("action.cancel", en: "Cancel", zh: "取消"), role: .cancel) {
                pendingDuplicates = []
            }
        } message: {
            Text(
                VeyraL10n.text(
                    "attachment.duplicate.message",
                    en: "An attachment with this name is already on the task.",
                    zh: "任务中已存在同名附件。"
                )
            )
        }
        .dropDestination(for: URL.self) { urls, _ in
            let files = urls.filter(\.isFileURL)
            guard !files.isEmpty else { return false }
            addFiles(files, allowDuplicate: false)
            return true
        } isTargeted: { targeted in
            isTargeted = targeted
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 6) {
            SectionHeader(
                title: VeyraL10n.text("detail.attachments", en: "Attachments", zh: "附件")
            )

            if !items.isEmpty {
                Text(items.count, format: .number)
                    .font(.system(size: 10, weight: .semibold).monospacedDigit())
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(Capsule().fill(Color.primary.opacity(0.07)))
                    .accessibilityLabel(
                        Text(VeyraL10n.text("attachment.count.accessibility", en: "Attachments", zh: "附件"))
                    )
            }

            Spacer()

            addMenu
        }
    }

    private var addMenu: some View {
        Menu {
            Button {
                showOpenPanel()
            } label: {
                Label(
                    VeyraL10n.text("attachment.addFile", en: "Add File…", zh: "添加文件…"),
                    systemImage: "doc.badge.plus"
                )
            }

            Button {
                showingLinkSheet = true
            } label: {
                Label(
                    VeyraL10n.text("attachment.addLink", en: "Add Link…", zh: "添加链接…"),
                    systemImage: "link.badge.plus"
                )
            }
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 20, height: 20)
                .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel(
            Text(VeyraL10n.text("attachment.add", en: "Add attachment", zh: "添加附件"))
        )
    }

    // MARK: - Empty state

    /// Compact affordance when the task has no attachments. TickTick hides the
    /// section entirely, but then the first attachment has no entry point; one quiet
    /// row keeps the panel clean *and* discoverable.
    private var dropZone: some View {
        HStack(spacing: 8) {
            Image(systemName: "paperclip")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(isTargeted ? VeyraTheme.accent : Color.secondary)

            Text(
                VeyraL10n.text(
                    "attachment.add",
                    en: "Add attachment",
                    zh: "添加附件"
                )
            )
            .font(.system(size: 12))
            .foregroundStyle(isTargeted ? VeyraTheme.accent : Color.secondary)

            Spacer()

            Text(
                VeyraL10n.text(
                    "attachment.drop.title",
                    en: "Drop a file here to upload",
                    zh: "拖放文件到此处上传"
                )
            )
            .font(.system(size: 11))
            .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: VeyraRadius.control, style: .continuous)
                .fill(isTargeted ? VeyraTheme.accentSoft : Color.primary.opacity(0.035))
        )
        .overlay(
            RoundedRectangle(cornerRadius: VeyraRadius.control, style: .continuous)
                .strokeBorder(
                    style: StrokeStyle(lineWidth: 1, dash: [4, 3])
                )
                .foregroundStyle(isTargeted ? VeyraTheme.accent : Color.primary.opacity(0.16))
        )
        .contentShape(Rectangle())
        .onTapGesture { showOpenPanel() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            Text(VeyraL10n.text("attachment.add", en: "Add attachment", zh: "添加附件"))
        )
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { showOpenPanel() }
    }

    // MARK: - Rows

    private func row(_ item: AttachmentItem) -> some View {
        let hovering = hoveredID == item.id

        return HStack(spacing: 0) {
            Button {
                openPreview(item)
            } label: {
                HStack(spacing: 10) {
                    AttachmentIconView(item: item)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.displayName)
                            .font(.system(size: 13))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .truncationMode(.middle)

                        Text(subtitle(for: item))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 6)

                    if !item.isLink && !model.attachmentFileExists(item) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(.orange)
                            .help(
                                VeyraL10n.text(
                                    "attachment.missing",
                                    en: "File not found",
                                    zh: "文件缺失"
                                )
                            )
                            .accessibilityLabel(
                                Text(VeyraL10n.text("attachment.missing", en: "File not found", zh: "文件缺失"))
                            )
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(
                Text(VeyraL10n.text(
                    "attachment.row.open.accessibility",
                    en: "Open attachment",
                    zh: "打开附件"
                ))
            )

            if hovering {
                Button {
                    pendingDelete = item
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 20, height: 20)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.trailing, 6)
                .help(
                    VeyraL10n.text("attachment.delete.confirm", en: "Remove", zh: "移除")
                )
                .accessibilityLabel(
                    Text(VeyraL10n.text("attachment.delete.confirm", en: "Remove", zh: "移除"))
                )
            }
        }
        .background(
            RoundedRectangle(cornerRadius: VeyraRadius.small, style: .continuous)
                .fill(hovering ? Color.primary.opacity(0.05) : Color.clear)
        )
        .onHover { hovering in
            if hovering {
                hoveredID = item.id
            } else if hoveredID == item.id {
                hoveredID = nil
            }
        }
        .contextMenu {
            attachmentMenu(for: item)
        }
    }

    @ViewBuilder
    private func attachmentMenu(for item: AttachmentItem) -> some View {
        Button {
            openPreview(item)
        } label: {
            Label(
                VeyraL10n.text("attachment.preview", en: "Preview", zh: "预览"),
                systemImage: "eye"
            )
        }
        .accessibilityLabel(
            Text(VeyraL10n.text("attachment.preview", en: "Preview", zh: "预览"))
        )

        if !item.isLink {
            Button {
                quickLook(item)
            } label: {
                Label(
                    VeyraL10n.text("attachment.quickLook", en: "Quick Look", zh: "快速查看"),
                    systemImage: "eye.circle"
                )
            }
            .disabled(model.quickLookURL(for: item) == nil)
            .accessibilityLabel(
                Text(VeyraL10n.text("attachment.quickLook", en: "Quick Look", zh: "快速查看"))
            )
        }

        Divider()

        if item.isLink {
            Button {
                model.openAttachment(item)
            } label: {
                Label(
                    VeyraL10n.text("attachment.openLink", en: "Open Link", zh: "打开链接"),
                    systemImage: "arrow.up.right.square"
                )
            }
            .accessibilityLabel(
                Text(VeyraL10n.text("attachment.openLink", en: "Open Link", zh: "打开链接"))
            )

            Button {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(item.localPath, forType: .string)
            } label: {
                Label(
                    VeyraL10n.text("attachment.copyLink", en: "Copy Link", zh: "拷贝链接"),
                    systemImage: "doc.on.doc"
                )
            }
            .accessibilityLabel(
                Text(VeyraL10n.text("attachment.copyLink", en: "Copy Link", zh: "拷贝链接"))
            )
        } else {
            Button {
                if !model.openAttachment(item) {
                    errorText = AttachmentError.fileMissing.localizedDescription
                }
            } label: {
                Label(
                    VeyraL10n.text(
                        "attachment.openWithDefault",
                        en: "Open with Default App",
                        zh: "用默认应用打开"
                    ),
                    systemImage: "arrow.up.forward.app"
                )
            }
            .accessibilityLabel(
                Text(
                    VeyraL10n.text(
                        "attachment.openWithDefault",
                        en: "Open with Default App",
                        zh: "用默认应用打开"
                    )
                )
            )

            Button {
                if !model.revealAttachmentInFinder(item) {
                    errorText = AttachmentError.fileMissing.localizedDescription
                }
            } label: {
                Label(
                    VeyraL10n.text(
                        "attachment.revealInFinder",
                        en: "Reveal in Finder",
                        zh: "在 Finder 中显示"
                    ),
                    systemImage: "folder"
                )
            }
            .accessibilityLabel(
                Text(
                    VeyraL10n.text(
                        "attachment.revealInFinder",
                        en: "Reveal in Finder",
                        zh: "在 Finder 中显示"
                    )
                )
            )

            Button {
                saveCopy(item)
            } label: {
                Label(
                    VeyraL10n.text("attachment.saveCopy", en: "Save a Copy…", zh: "存储副本…"),
                    systemImage: "doc.on.doc"
                )
            }
            .accessibilityLabel(
                Text(VeyraL10n.text("attachment.saveCopy", en: "Save a Copy…", zh: "存储副本…"))
            )
        }

        Divider()

        Button {
            renamingItem = item
        } label: {
            Label(
                VeyraL10n.text("attachment.rename", en: "Rename…", zh: "重命名…"),
                systemImage: "pencil"
            )
        }
        .accessibilityLabel(
            Text(VeyraL10n.text("attachment.rename", en: "Rename…", zh: "重命名…"))
        )

        Divider()

        Button(role: .destructive) {
            pendingDelete = item
        } label: {
            Label(
                VeyraL10n.text("attachment.delete.confirm", en: "Remove", zh: "移除"),
                systemImage: "trash"
            )
        }
        .accessibilityLabel(
            Text(VeyraL10n.text("attachment.delete.confirm", en: "Remove", zh: "移除"))
        )
    }

    private func subtitle(for item: AttachmentItem) -> String {
        if item.isLink {
            return [item.kind.localizedTitle, item.linkHost ?? ""]
                .filter { !$0.isEmpty }
                .joined(separator: " · ")
        }
        var parts = [item.kind.localizedTitle]
        let size = item.formattedSize
        if !size.isEmpty { parts.append(size) }
        return parts.joined(separator: " · ")
    }

    // MARK: - Actions

    private func reload() {
        items = model.attachments(for: task)
    }

    private func openPreview(_ item: AttachmentItem) {
        if item.isLink {
            model.openAttachment(item)
            return
        }
        guard model.attachmentFileExists(item) else {
            errorText = AttachmentError.fileMissing.localizedDescription
            return
        }
        previewItem = item
    }

    private func showOpenPanel() {
        let urls = AttachmentFilePicker.pickFiles(
            title: VeyraL10n.text("attachment.addFile", en: "Add File…", zh: "添加文件…")
        )
        guard !urls.isEmpty else { return }
        addFiles(urls, allowDuplicate: false)
    }

    /// System Quick Look panel. Disabled (and a no-op) when the file is gone so the
    /// panel never opens on an empty document.
    private func quickLook(_ item: AttachmentItem) {
        guard let url = model.quickLookURL(for: item) else {
            errorText = AttachmentError.fileMissing.localizedDescription
            return
        }
        AttachmentQuickLookPresenter.shared.present(url: url, title: item.displayName)
    }

    private func saveCopy(_ item: AttachmentItem) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = item.displayName
        panel.canCreateDirectories = true
        panel.prompt = VeyraL10n.text("attachment.saveCopy", en: "Save a Copy…", zh: "存储副本…")
        panel.message = String(
            format: VeyraL10n.text(
                "attachment.saveCopy.message",
                en: "Choose where to save a copy of “%@”.",
                zh: "选择“%@”副本的存储位置。"
            ),
            item.displayName
        )

        guard panel.runModal() == .OK, let destination = panel.url else { return }

        do {
            try model.copyAttachment(item, to: destination)
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func addFiles(_ urls: [URL], allowDuplicate: Bool) {
        var duplicates: [URL] = []

        for url in urls {
            do {
                try model.addAttachment(to: task, fileURL: url, allowDuplicate: allowDuplicate)
            } catch AttachmentError.duplicateName {
                duplicates.append(url)
            } catch {
                errorText = error.localizedDescription
                break
            }
        }

        reload()

        if !duplicates.isEmpty {
            pendingDuplicates = duplicates
        }
    }
}

// MARK: - Add link sheet

private struct AddLinkSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var urlText = ""
    @State private var title = ""
    @State private var errorText: String?

    var onAdd: (URL, String?) -> Void

    private var trimmedURL: String { urlText.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var isValid: Bool {
        guard let url = URL(string: trimmedURL),
              let scheme = url.scheme?.lowercased() else { return false }
        return scheme == "http" || scheme == "https"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(VeyraL10n.text("attachment.addLink", en: "Add Link…", zh: "添加链接…"))
                .font(.system(size: 15, weight: .semibold))

            VStack(alignment: .leading, spacing: 6) {
                Text(VeyraL10n.text("attachment.link.url", en: "Link", zh: "链接"))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                TextField("https://", text: $urlText)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(add)

                Text(VeyraL10n.text("attachment.link.title", en: "Title", zh: "名称"))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .padding(.top, 4)
                TextField(
                    VeyraL10n.text("attachment.link.title.placeholder", en: "Optional", zh: "可选"),
                    text: $title
                )
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(add)
            }

            if let errorText {
                Text(errorText)
                    .font(.system(size: 11))
                    .foregroundStyle(.red)
            }

            HStack {
                Spacer()
                Button(VeyraL10n.text("action.cancel", en: "Cancel", zh: "取消")) {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Button(VeyraL10n.text("attachment.add", en: "Add", zh: "添加"), action: add)
                    .buttonStyle(.borderedProminent)
                    .disabled(trimmedURL.isEmpty)
            }
        }
        .padding(20)
        .frame(width: 380)
    }

    private func add() {
        guard let url = URL(string: trimmedURL) else {
            errorText = AttachmentError.invalidLink.localizedDescription
            return
        }
        guard isValid else {
            errorText = AttachmentError.invalidLink.localizedDescription
            return
        }
        onAdd(url, title)
        dismiss()
    }
}

// MARK: - Attachment icon

/// 30×30 type badge. Images try to show a real thumbnail; everything else uses the
/// kind's SF Symbol on a neutral tile.
struct AttachmentIconView: View {
    let item: AttachmentItem

    @State private var thumbnail: NSImage?

    private var tint: Color {
        switch item.kind {
        case .image: Color.blue
        case .pdf: Color.red
        case .text: Color.secondary
        case .audio: Color.purple
        case .video: Color.orange
        case .link: Color.blue
        case .file: Color.secondary
        }
    }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(tint.opacity(0.12))

            if let thumbnail {
                Image(nsImage: thumbnail)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 30, height: 30)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            } else {
                Image(systemName: item.kind.systemImage)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(tint)
            }
        }
        .frame(width: 30, height: 30)
        .task(id: item.id) {
            guard item.kind == .image else { return }
            thumbnail = await AttachmentThumbnailLoader.load(for: item)
        }
    }
}

/// Decodes image attachments off the main thread so a 40 MB screenshot never stalls
/// scrolling. `NSImage` is not `Sendable`, so the result crosses the boundary in a
/// box that transfers ownership exactly once.
@MainActor
private enum AttachmentThumbnailLoader {
    private struct Box: @unchecked Sendable {
        let image: NSImage?
    }

    static func load(for item: AttachmentItem) async -> NSImage? {
        // Resolve the container path on the main actor; only a plain `URL` (Sendable)
        // crosses into the detached decode.
        guard let fileURL = AttachmentStorage.url(forRelativePath: item.localPath) else {
            return nil
        }
        let box = await Task.detached(priority: .utility) { () -> Box in
            guard let data = try? Data(contentsOf: fileURL, options: .mappedIfSafe) else {
                return Box(image: nil)
            }
            return Box(image: NSImage(data: data))
        }.value
        return box.image
    }
}

// MARK: - Open panel

/// Shared file picker for both attachment entry points (the card's `+` menu and the
/// task-detail `…` → "Upload Attachment…"), so their prompts and settings cannot
/// drift apart.
@MainActor
enum AttachmentFilePicker {
    static func pickFiles(title: String) -> [URL] {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = true
        panel.resolvesAliases = true
        panel.title = title
        panel.message = VeyraL10n.text(
            "attachment.picker.message",
            en: "Choose the files to attach. They are copied into the app container.",
            zh: "选择要添加的文件，它们会被复制到应用容器中。"
        )
        panel.prompt = VeyraL10n.text("attachment.add", en: "Add", zh: "添加")

        guard panel.runModal() == .OK else { return [] }
        return panel.urls
    }
}

// MARK: - Rename

/// Renames an attachment's display name.
///
/// The file on disk keeps its original `<uuid>-<name>` name; only the metadata the
/// lists show changes. `AppModel.renameAttachment` documents why.
private struct AttachmentRenameSheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    let item: AttachmentItem
    var onRenamed: () -> Void = {}

    @State private var name = ""
    @State private var errorText: String?

    private var trimmed: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canRename: Bool {
        !trimmed.isEmpty && trimmed != item.displayName
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(
                VeyraL10n.text(
                    "attachment.rename.title",
                    en: "Rename Attachment",
                    zh: "重命名附件"
                )
            )
            .font(.system(size: 15, weight: .semibold))

            Text(
                VeyraL10n.text(
                    "attachment.rename.message",
                    en: "The name shown in the task changes. The file on disk keeps its original name.",
                    zh: "只更改任务中显示的名称，磁盘上的文件名保持不变。"
                )
            )
            .font(.system(size: 11))
            .foregroundStyle(.secondary)

            TextField(
                VeyraL10n.text("attachment.rename.placeholder", en: "Attachment name", zh: "附件名称"),
                text: $name
            )
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 13))
                .onSubmit(rename)
                .accessibilityLabel(
                    Text(
                        VeyraL10n.text(
                            "attachment.rename.placeholder",
                            en: "Attachment name",
                            zh: "附件名称"
                        )
                    )
                )

            if let errorText {
                Text(errorText)
                    .font(.system(size: 11))
                    .foregroundStyle(.red)
            }

            HStack {
                Spacer()
                Button(VeyraL10n.text("action.cancel", en: "Cancel", zh: "取消")) {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Button(VeyraL10n.text("attachment.rename", en: "Rename…", zh: "重命名…"), action: rename)
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!canRename)
            }
        }
        .padding(20)
        .frame(width: 380)
        .background(VeyraTheme.windowBackground)
        .onAppear { name = item.displayName }
    }

    private func rename() {
        guard canRename else { return }
        do {
            try model.renameAttachment(item, to: trimmed)
            onRenamed()
            dismiss()
        } catch {
            errorText = error.localizedDescription
        }
    }
}

// MARK: - Quick Look

/// Presents one attachment in the system Quick Look panel.
///
/// `QLPreviewPanel` asks its data source from the main thread, but the protocol
/// requirements are not actor-isolated; `MainActor.assumeIsolated` bridges that gap
/// without silencing the checker.
@MainActor
final class AttachmentQuickLookPresenter: NSObject, QLPreviewPanelDataSource {
    static let shared = AttachmentQuickLookPresenter()

    private var items: [AttachmentQuickLookItem] = []

    func present(url: URL, title: String) {
        items = [AttachmentQuickLookItem(url: url, title: title)]

        guard let panel = QLPreviewPanel.shared() else { return }
        panel.dataSource = self
        panel.reloadData()
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
    }

    nonisolated func numberOfPreviewItems(in panel: QLPreviewPanel!) -> Int {
        MainActor.assumeIsolated { items.count }
    }

    nonisolated func previewPanel(
        _ panel: QLPreviewPanel!,
        previewItemAt index: Int
    ) -> QLPreviewItem? {
        MainActor.assumeIsolated { items[index] }
    }
}

private final class AttachmentQuickLookItem: NSObject, QLPreviewItem, @unchecked Sendable {
    let previewItemURL: URL?
    let previewItemTitle: String?

    init(url: URL, title: String) {
        previewItemURL = url
        previewItemTitle = title
    }
}

/// Flat (TickTick-style) or card chrome for the attachment section.
private struct AttachmentSectionChrome: ViewModifier {
    let chromeless: Bool
    let isTargeted: Bool

    func body(content: Content) -> some View {
        if chromeless {
            content
                .padding(.top, 12)
                .overlay(alignment: .top) {
                    Divider()
                }
        } else {
            content
                .veyraCard()
                .overlay(
                    RoundedRectangle(cornerRadius: VeyraRadius.card, style: .continuous)
                        .strokeBorder(isTargeted ? VeyraTheme.accent : Color.clear, lineWidth: 1.5)
                )
        }
    }
}
