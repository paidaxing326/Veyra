import SwiftUI
import AppKit

// MARK: - Markdown model

/// One rendered block. Block-level Markdown is parsed here; inline emphasis, code,
/// links and strikethrough are left to `AttributedString`, which SwiftUI already knows
/// how to render.
enum MarkdownBlock: Equatable {
    case heading(level: Int, text: String)
    case paragraph(String)
    case list(items: [MarkdownListItem])
    case code(language: String?, code: String)
    case quote(String)
    case rule
}

struct MarkdownListItem: Equatable {
    let ordered: Bool
    let text: String
}

/// The parsed representation of a note body.
///
/// The raw `source` is the single source of truth and is never rewritten: the editor
/// stores exactly what the user typed, so switching to the preview and back can never
/// lose content (REQ-NOTE-002 AC-2).
struct MarkdownDocument: Equatable {
    let source: String
    let blocks: [MarkdownBlock]

    init(source: String) {
        self.source = source
        self.blocks = MarkdownParser.parse(source)
    }

    var isEmpty: Bool { blocks.isEmpty }
}

enum MarkdownParser {
    static func parse(_ source: String) -> [MarkdownBlock] {
        var blocks: [MarkdownBlock] = []
        // `CharacterSet.newlines` treats the "\r" and "\n" of a CRLF pair as two
        // separators and injects a phantom blank line between them, which would turn
        // every CRLF line into its own paragraph. Normalise first; `source` itself is
        // never rewritten.
        let normalised = source
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        let lines = normalised.components(separatedBy: "\n")
        var index = 0

        while index < lines.count {
            let line = lines[index]
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if trimmed.isEmpty {
                index += 1
                continue
            }

            // Fenced code block: everything up to the closing fence is verbatim.
            if trimmed.hasPrefix("```") {
                let language = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                index += 1
                var code: [String] = []
                while index < lines.count {
                    let candidate = lines[index].trimmingCharacters(in: .whitespaces)
                    if candidate.hasPrefix("```") {
                        index += 1
                        break
                    }
                    code.append(lines[index])
                    index += 1
                }
                blocks.append(.code(
                    language: language.isEmpty ? nil : language,
                    code: code.joined(separator: "\n")
                ))
                continue
            }

            if isRule(trimmed) {
                blocks.append(.rule)
                index += 1
                continue
            }

            if let heading = parseHeading(trimmed) {
                blocks.append(heading)
                index += 1
                continue
            }

            if trimmed.hasPrefix(">") {
                var quoted: [String] = []
                while index < lines.count {
                    let candidate = lines[index].trimmingCharacters(in: .whitespaces)
                    guard candidate.hasPrefix(">") else { break }
                    var text = String(candidate.dropFirst())
                    if text.hasPrefix(" ") { text.removeFirst() }
                    quoted.append(text)
                    index += 1
                }
                blocks.append(.quote(quoted.joined(separator: "\n")))
                continue
            }

            if let first = parseListItem(trimmed) {
                var items = [first]
                index += 1
                // A change of marker starts a *new* list in Markdown. Without this the
                // bullet block and the numbered block merge, and the renderer numbers
                // the first ordered item "3." instead of "1.".
                while index < lines.count,
                      let next = parseListItem(lines[index].trimmingCharacters(in: .whitespaces)),
                      next.ordered == first.ordered {
                    items.append(next)
                    index += 1
                }
                blocks.append(.list(items: items))
                continue
            }

            // Paragraph: consecutive lines are soft-wrapped into one block.
            var paragraph = [trimmed]
            index += 1
            while index < lines.count {
                let candidate = lines[index].trimmingCharacters(in: .whitespaces)
                if candidate.isEmpty
                    || isRule(candidate)
                    || parseHeading(candidate) != nil
                    || parseListItem(candidate) != nil
                    || candidate.hasPrefix("```")
                    || candidate.hasPrefix(">") {
                    break
                }
                paragraph.append(candidate)
                index += 1
            }
            blocks.append(.paragraph(paragraph.joined(separator: " ")))
        }

        return blocks
    }

    /// Inline Markdown for one run of text.
    static func inline(_ text: String) -> AttributedString {
        if let attributed = try? AttributedString(
            markdown: text,
            options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        ) {
            return attributed
        }
        return AttributedString(text)
    }

    // MARK: Private

    private static func isRule(_ trimmed: String) -> Bool {
        guard trimmed.count >= 3, let first = trimmed.first else { return false }
        guard first == "-" || first == "*" || first == "_" else { return false }
        return trimmed.allSatisfy { $0 == first }
    }

    private static func parseHeading(_ trimmed: String) -> MarkdownBlock? {
        guard let first = trimmed.first, first == "#" else { return nil }
        let hashes = trimmed.prefix(while: { $0 == "#" })
        guard hashes.count <= 6 else { return nil }
        let rest = trimmed.dropFirst(hashes.count)
        guard rest.isEmpty || rest.first?.isWhitespace == true else { return nil }
        return .heading(level: hashes.count, text: rest.trimmingCharacters(in: .whitespaces))
    }

    private static func parseListItem(_ trimmed: String) -> MarkdownListItem? {
        for marker in ["- ", "* ", "+ "] where trimmed.hasPrefix(marker) {
            return MarkdownListItem(
                ordered: false,
                text: String(trimmed.dropFirst(2)).trimmingCharacters(in: .whitespaces)
            )
        }

        let digits = trimmed.prefix(while: { $0.isNumber })
        guard !digits.isEmpty, digits.count <= 9 else { return nil }
        let afterDigits = trimmed.dropFirst(digits.count)
        guard afterDigits.first == "." || afterDigits.first == ")" else { return nil }
        let afterMarker = afterDigits.dropFirst()
        guard afterMarker.first?.isWhitespace == true else { return nil }

        return MarkdownListItem(
            ordered: true,
            text: afterMarker.trimmingCharacters(in: .whitespaces)
        )
    }
}

// MARK: - Preview

struct MarkdownPreviewView: View {
    let document: MarkdownDocument

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(document.blocks.enumerated()), id: \.offset) { _, block in
                    MarkdownBlockView(block: block)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 18)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(VeyraTheme.cardBackground)
        .textSelection(.enabled)
        .environment(\.openURL, OpenURLAction { url in
            let scheme = url.scheme?.lowercased()
            if scheme == "http" || scheme == "https" {
                NSWorkspace.shared.open(url)
                return .handled
            }
            return .systemAction
        })
    }
}

private struct MarkdownBlockView: View {
    let block: MarkdownBlock

    var body: some View {
        switch block {
        case let .heading(level, text):
            Text(MarkdownParser.inline(text))
                .font(headingFont(level))
                .padding(.top, level <= 2 ? 6 : 3)
                .frame(maxWidth: .infinity, alignment: .leading)

        case let .paragraph(text):
            Text(MarkdownParser.inline(text))
                .font(.system(size: 13.5))
                .lineSpacing(5)
                .frame(maxWidth: .infinity, alignment: .leading)

        case let .list(items):
            VStack(alignment: .leading, spacing: 3) {
                ForEach(Array(items.enumerated()), id: \.offset) { offset, item in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(item.ordered ? "\(ordinal(offset, in: items))." : "•")
                            .font(.system(size: 12.5).monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(width: item.ordered ? 20 : 12, alignment: .trailing)

                        Text(MarkdownParser.inline(item.text))
                            .font(.system(size: 13.5))
                            .lineSpacing(4)

                        Spacer(minLength: 0)
                    }
                }
            }

        case let .code(language, code):
            VStack(alignment: .leading, spacing: 0) {
                if let language, !language.isEmpty {
                    Text(language)
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(.tertiary)
                        .padding(.horizontal, 10)
                        .padding(.top, 8)
                }

                Text(verbatim: code)
                    .font(.system(size: 11.5, design: .monospaced))
                    .lineSpacing(3)
                    .textSelection(.enabled)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(
                RoundedRectangle(cornerRadius: VeyraRadius.small, style: .continuous)
                    .fill(Color.primary.opacity(0.045))
            )

        case let .quote(text):
            HStack(alignment: .top, spacing: 10) {
                RoundedRectangle(cornerRadius: 1, style: .continuous)
                    .fill(VeyraTheme.accent.opacity(0.55))
                    .frame(width: 2)

                Text(MarkdownParser.inline(text))
                    .font(.system(size: 13.5))
                    .lineSpacing(4)
                    .foregroundStyle(.secondary)
            }

        case .rule:
            Divider()
        }
    }

    /// Numbers each ordered item inside its own contiguous run, so a list that starts
    /// after a bullet block (or after a paragraph) always restarts at 1.
    private func ordinal(_ index: Int, in items: [MarkdownListItem]) -> Int {
        guard items[index].ordered else { return 0 }
        var count = 0
        var cursor = index
        while cursor >= 0, items[cursor].ordered {
            count += 1
            cursor -= 1
        }
        return count
    }

    private func headingFont(_ level: Int) -> Font {
        switch level {
        case 1: .system(size: 20, weight: .semibold)
        case 2: .system(size: 17, weight: .semibold)
        case 3: .system(size: 15, weight: .semibold)
        case 4: .system(size: 13.5, weight: .semibold)
        default: .system(size: 12.5, weight: .semibold)
        }
    }
}

// MARK: - Note editor

struct NoteDetailView: View {
    @ObservedObject var store: ContentStore
    @ObservedObject var model: AppModel
    let note: NoteItem

    enum Mode: Hashable {
        case edit
        case preview
    }

    @State private var title: String
    @State private var bodyText: String
    @State private var mode: Mode = .edit
    @State private var saveTask: Task<Void, Never>?
    @State private var addingTag = false
    @State private var newTag = ""
    @State private var confirmDelete = false
    @State private var confirmDeleteForever = false
    @FocusState private var titleFocused: Bool
    @FocusState private var bodyFocused: Bool

    init(store: ContentStore, model: AppModel, note: NoteItem) {
        _store = ObservedObject(wrappedValue: store)
        _model = ObservedObject(wrappedValue: model)
        self.note = note
        _title = State(initialValue: note.title)
        _bodyText = State(initialValue: note.body)
    }

    private var isTrashed: Bool { note.isTrashed }

    var body: some View {
        VStack(spacing: 0) {
            if isTrashed { trashedBanner }
            header
            Divider()
            content
        }
        .background(VeyraTheme.cardBackground)
        .background(
            Button {
                mode = (mode == .edit) ? .preview : .edit
            } label: {
                EmptyView()
            }
            .keyboardShortcut("r", modifiers: [.command, .shift])
            .opacity(0)
            .frame(width: 0, height: 0)
            .accessibilityHidden(true)
        )
        .onAppear {
            // A brand-new note has no title yet: put the cursor straight into it so the
            // first keystroke names the note instead of appending to a placeholder.
            if note.title.isEmpty { titleFocused = true }
        }
        .onDisappear { flushSave() }
        .confirmationDialog(
            ContentL10n.noteDelete,
            isPresented: $confirmDelete,
            titleVisibility: .visible
        ) {
            Button(role: .destructive) {
                flushSave()
                store.softDeleteNote(note)
            } label: {
                Text(ContentL10n.noteDelete)
            }
            Button("action.cancel", role: .cancel) {}
        } message: {
            Text(ContentL10n.noteDeleteConfirm)
        }
        .confirmationDialog(
            ContentL10n.noteDeleteForever,
            isPresented: $confirmDeleteForever,
            titleVisibility: .visible
        ) {
            Button(role: .destructive) {
                store.permanentlyDeleteNote(note)
            } label: {
                Text(ContentL10n.noteDeleteForever)
            }
            Button("action.cancel", role: .cancel) {}
        } message: {
            Text(ContentL10n.noteDeleteForeverConfirm)
        }
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                TextField(ContentL10n.noteTitlePlaceholder, text: $title)
                    .textFieldStyle(.plain)
                    .font(.system(size: 22, weight: .semibold))
                    .focused($titleFocused)
                    .disabled(isTrashed)
                    .onChange(of: title) { _, _ in scheduleSave() }
                    .accessibilityLabel(Text(ContentL10n.noteTitlePlaceholder))

                Spacer(minLength: 8)

                Picker(ContentL10n.noteModeEdit, selection: $mode) {
                    Text(ContentL10n.noteModeEdit).tag(Mode.edit)
                    Text(ContentL10n.noteModePreview).tag(Mode.preview)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 148)
                .disabled(isTrashed)
            }

            HStack(spacing: 8) {
                projectMenu
                tagChips

                Spacer(minLength: 8)

                Text(String(
                    format: ContentL10n.noteEdited,
                    note.modifiedAt.formatted(date: .abbreviated, time: .shortened)
                ))
                .font(.system(size: 10.5))
                .foregroundStyle(.tertiary)
                .lineLimit(1)

                Button {
                    store.setPinned(!note.isPinned, for: note)
                } label: {
                    Image(systemName: note.isPinned ? "pin.fill" : "pin")
                        .font(.system(size: 11, weight: .medium))
                        .frame(width: 18, height: 18)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(note.isPinned ? VeyraTheme.accent : Color.secondary)
                .help(Text(note.isPinned ? ContentL10n.noteUnpin : ContentL10n.notePin))
                .accessibilityLabel(Text(note.isPinned ? ContentL10n.noteUnpin : ContentL10n.notePin))
                .disabled(isTrashed)

                Button(role: .destructive) {
                    confirmDelete = true
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 11, weight: .medium))
                        .frame(width: 18, height: 18)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help(Text(ContentL10n.noteDelete))
                .accessibilityLabel(Text(ContentL10n.noteDelete))
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
    }

    private var trashedBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "trash")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)

            Text(ContentL10n.noteTrashedBanner)
                .font(.system(size: 11.5))

            Spacer(minLength: 8)

            Button(ContentL10n.noteRestore) {
                flushSave()
                store.restoreNote(note)
            }
            .controlSize(.small)

            Button(role: .destructive) {
                confirmDeleteForever = true
            } label: {
                Text(ContentL10n.noteDeleteForever)
            }
            .controlSize(.small)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.primary.opacity(0.04))
    }

    // MARK: Metadata controls

    private var projectMenu: some View {
        Menu {
            Button {
                store.setProject(nil, for: note)
            } label: {
                Label(ContentL10n.noteInbox, systemImage: "tray")
            }

            ForEach(model.projects) { project in
                Button {
                    store.setProject(project.id, for: note)
                } label: {
                    Label(project.name, systemImage: "circle.fill")
                }
            }
        } label: {
            HStack(spacing: 5) {
                Circle()
                    .fill(projectColor)
                    .frame(width: 7, height: 7)

                Text(projectName)
                    .font(.system(size: 11.5))
                    .lineLimit(1)

                Image(systemName: "chevron.down")
                    .font(.system(size: 8, weight: .semibold))
            }
            .foregroundStyle(.secondary)
            .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .disabled(isTrashed)
        .accessibilityLabel(Text(ContentL10n.noteList))
    }

    private var tagChips: some View {
        HStack(spacing: 6) {
            ForEach(note.tags, id: \.self) { tag in
                Button {
                    store.setTags(note.tags.filter { $0 != tag }, for: note)
                } label: {
                    TagPill(title: tag, color: VeyraTheme.tagColor(tag))
                }
                .buttonStyle(.plain)
                .help(Text("detail.tag.remove"))
                .accessibilityLabel(Text("detail.tag.remove"))
            }

            if addingTag {
                TextField(ContentL10n.noteTagPlaceholder, text: $newTag)
                    .textFieldStyle(.plain)
                    .font(.system(size: 11.5))
                    .frame(width: 110)
                    .onSubmit { commitNewTag() }
                    .onExitCommand {
                        addingTag = false
                        newTag = ""
                    }
            } else {
                Button {
                    addingTag = true
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 18, height: 18)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(Text(ContentL10n.noteAddTag))
                .accessibilityLabel(Text(ContentL10n.noteAddTag))
                .disabled(isTrashed)
            }
        }
    }

    // MARK: Content

    private var content: some View {
        ZStack(alignment: .topLeading) {
            if isTrashed || mode == .preview {
                MarkdownPreviewView(document: MarkdownDocument(source: bodyText))
            } else {
                TextEditor(text: $bodyText)
                    .font(.system(size: 13.5))
                    .lineSpacing(4)
                    .scrollContentBackground(.hidden)
                    .background(VeyraTheme.cardBackground)
                    .focused($bodyFocused)
                    .onChange(of: bodyText) { _, _ in scheduleSave() }
                    .accessibilityLabel(Text(ContentL10n.noteBodyPlaceholder))

                if bodyText.isEmpty {
                    Text(ContentL10n.noteBodyPlaceholder)
                        .font(.system(size: 13.5))
                        .foregroundStyle(.tertiary)
                        .padding(.top, 8)
                        .padding(.leading, 5)
                        .allowsHitTesting(false)
                }
            }
        }
        .background(VeyraTheme.cardBackground)
    }

    // MARK: Helpers

    private var projectName: String {
        guard let projectID = note.projectID,
              let project = model.projects.first(where: { $0.id == projectID }) else {
            return ContentL10n.noteInbox
        }
        return project.name
    }

    private var projectColor: Color {
        guard let projectID = note.projectID,
              let project = model.projects.first(where: { $0.id == projectID }) else {
            return .secondary
        }
        return VeyraTheme.projectColor(project.colorHex)
    }

    private func commitNewTag() {
        let trimmed = newTag.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            addingTag = false
            return
        }
        if !note.tags.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) {
            store.setTags(note.tags + [trimmed], for: note)
        }
        newTag = ""
        addingTag = false
    }

    /// Debounced autosave: one write per pause in typing instead of one per keystroke.
    private func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(450))
            guard !Task.isCancelled else { return }
            store.updateNote(note, title: title, body: bodyText)
        }
    }

    /// Writes the pending draft immediately (used when leaving the note).
    private func flushSave() {
        saveTask?.cancel()
        saveTask = nil
        store.updateNote(note, title: title, body: bodyText)
    }
}
