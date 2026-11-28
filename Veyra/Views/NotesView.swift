import SwiftUI

// MARK: - Localization

/// Every string on the notes surface.
///
/// K owns `Localizable.xcstrings`; until the keys land there, `VeyraL10n` supplies the
/// English and Simplified Chinese copy so the surface is never half-translated.
enum ContentL10n {
    // Notes list
    static var notesTitle: String {
        VeyraL10n.text("notes.title", en: "Notes", zh: "笔记")
    }
    static var notesSearchPlaceholder: String {
        VeyraL10n.text("notes.search.placeholder", en: "Search notes", zh: "搜索笔记")
    }
    static var notesNew: String {
        VeyraL10n.text("notes.new", en: "New Note", zh: "新建笔记")
    }
    static var notesFilterAll: String {
        VeyraL10n.text("notes.filter.all", en: "All", zh: "全部")
    }
    static var notesFilterPinned: String {
        VeyraL10n.text("notes.filter.pinned", en: "Pinned", zh: "已置顶")
    }
    static var notesFilterTrash: String {
        VeyraL10n.text("notes.filter.trash", en: "Trash", zh: "垃圾桶")
    }
    static var notesEmptyTitle: String {
        VeyraL10n.text("notes.empty.title", en: "No notes yet", zh: "还没有笔记")
    }
    static var notesEmptySubtitle: String {
        VeyraL10n.text(
            "notes.empty.subtitle",
            en: "Keep ideas, meeting notes and long-form text out of your task list.",
            zh: "把想法、会议纪要和长文本从任务列表里解放出来。"
        )
    }
    static var notesTrashEmptyTitle: String {
        VeyraL10n.text("notes.trash.empty.title", en: "Trash is empty", zh: "垃圾桶是空的")
    }
    static var notesTrashEmptySubtitle: String {
        VeyraL10n.text(
            "notes.trash.empty.subtitle",
            en: "Notes you delete stay here for 30 days.",
            zh: "删除的笔记会在这里保留 30 天。"
        )
    }
    static var notesSelectTitle: String {
        VeyraL10n.text("notes.select.title", en: "No note selected", zh: "未选择笔记")
    }
    static var notesSelectSubtitle: String {
        VeyraL10n.text(
            "notes.select.subtitle",
            en: "Choose a note from the list, or create a new one.",
            zh: "从列表中选择一篇笔记，或新建一篇。"
        )
    }
    static var notesNoResultsTitle: String {
        VeyraL10n.text("notes.noResults.title", en: "No matching notes", zh: "没有匹配的笔记")
    }
    static var notesNoResultsSubtitle: String {
        VeyraL10n.text(
            "notes.noResults.subtitle",
            en: "Try a different search.",
            zh: "换个关键词试试。"
        )
    }
    static var notesClearSearch: String {
        VeyraL10n.text("notes.search.clear", en: "Clear search", zh: "清除搜索")
    }
    static var notesEmptyTrash: String {
        VeyraL10n.text("notes.emptyTrash", en: "Empty Trash", zh: "清空垃圾桶")
    }

    // Note editor
    static var noteUntitled: String {
        VeyraL10n.text("note.untitled", en: "New Note", zh: "新建笔记")
    }
    static var noteTitlePlaceholder: String {
        VeyraL10n.text("note.title.placeholder", en: "Title", zh: "标题")
    }
    static var noteBodyPlaceholder: String {
        VeyraL10n.text("note.body.placeholder", en: "Start writing…", zh: "开始写点什么…")
    }
    static var noteModeEdit: String {
        VeyraL10n.text("note.mode.edit", en: "Edit", zh: "编辑")
    }
    static var noteModePreview: String {
        VeyraL10n.text("note.mode.preview", en: "Preview", zh: "预览")
    }
    static var notePin: String {
        VeyraL10n.text("note.pin", en: "Pin", zh: "置顶")
    }
    static var noteUnpin: String {
        VeyraL10n.text("note.unpin", en: "Unpin", zh: "取消置顶")
    }
    static var noteDelete: String {
        VeyraL10n.text("note.delete", en: "Move to Trash", zh: "移到垃圾桶")
    }
    static var noteRestore: String {
        VeyraL10n.text("note.restore", en: "Restore", zh: "恢复")
    }
    static var noteDeleteForever: String {
        VeyraL10n.text("note.deleteForever", en: "Delete Permanently", zh: "永久删除")
    }
    static var noteTrashedBanner: String {
        VeyraL10n.text(
            "note.trashed.banner",
            en: "This note is in the Trash.",
            zh: "这篇笔记在垃圾桶里。"
        )
    }
    static var noteList: String {
        VeyraL10n.text("note.list", en: "List", zh: "清单")
    }
    static var noteInbox: String {
        VeyraL10n.text("note.inbox", en: "Inbox", zh: "收件箱")
    }
    static var noteAddTag: String {
        VeyraL10n.text("note.tags.add", en: "Add tag", zh: "添加标签")
    }
    static var noteTagPlaceholder: String {
        VeyraL10n.text("note.tags.placeholder", en: "Tag name", zh: "标签名称")
    }
    static var noteEdited: String {
        VeyraL10n.text("note.edited", en: "Edited %@", zh: "编辑于 %@")
    }
    static var noteDeleteConfirm: String {
        VeyraL10n.text(
            "note.delete.confirm",
            en: "Move this note to the Trash? You can restore it later.",
            zh: "把这篇笔记移到垃圾桶？之后可以恢复。"
        )
    }
    static var noteDeleteForeverConfirm: String {
        VeyraL10n.text(
            "note.deleteForever.confirm",
            en: "Delete this note permanently? This can't be undone.",
            zh: "永久删除这篇笔记？此操作无法撤销。"
        )
    }
    static var noteEmptyTrashConfirm: String {
        VeyraL10n.text(
            "note.emptyTrash.confirm",
            en: "Permanently delete every note in the Trash?",
            zh: "永久删除垃圾桶里的所有笔记？"
        )
    }

    // Shared task actions
    static var saveAsTemplate: String {
        VeyraL10n.text("template.saveFromTask", en: "Save as Template…", zh: "存为模板…")
    }
}

// MARK: - Notes screen

/// Entry point used by `ContentView` once Workstream K wires `.notes`.
struct NotesView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        NotesSplitView(store: model.contentStore, model: model)
    }
}

// MARK: - Split layout

private enum NoteFilter: String, CaseIterable, Identifiable {
    case all
    case pinned
    case trash

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: ContentL10n.notesFilterAll
        case .pinned: ContentL10n.notesFilterPinned
        case .trash: ContentL10n.notesFilterTrash
        }
    }
}

private struct NotesSplitView: View {
    @ObservedObject var store: ContentStore
    @ObservedObject var model: AppModel

    @State private var searchText = ""
    @State private var filter: NoteFilter = .all
    @State private var selectedID: UUID?
    @State private var pendingDelete: NoteItem?
    @State private var pendingDeleteForever: NoteItem?
    @State private var confirmEmptyTrash = false
    @State private var showError = false
    @FocusState private var listFocused: Bool

    private var visibleNotes: [NoteItem] {
        let pool: [NoteItem]
        switch filter {
        case .all: pool = store.searchNotes(searchText)
        case .pinned: pool = store.searchNotes(searchText).filter(\.isPinned)
        case .trash: pool = store.trashedNotes.filter(matchesSearch)
        }
        return pool
    }

    private func matchesSearch(_ note: NoteItem) -> Bool {
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return true }
        return note.title.localizedStandardContains(trimmed)
            || note.body.localizedStandardContains(trimmed)
            || note.tags.contains { $0.localizedStandardContains(trimmed) }
    }

    private var selectedNote: NoteItem? {
        guard let selectedID else { return nil }
        return store.note(withID: selectedID)
    }

    var body: some View {
        Group {
            // With no notes at all there is nothing to split: a single, full-width
            // empty state reads better than two half-width ones side by side. A blank
            // draft still needs the editor, so it counts as "something to show".
            if store.notes.isEmpty && store.draftNote == nil {
                emptyLibrary
            } else {
                split
            }
        }
        .background(VeyraTheme.windowBackground)
        .navigationTitle(Text(ContentL10n.notesTitle))
        .onAppear {
            // Opening the notes screen with nothing selected would waste the whole
            // right-hand pane, so land on the top note like Apple Notes does.
            if selectedID == nil { selectedID = store.activeNotes.first?.id }
        }
        .confirmationDialog(
            ContentL10n.noteDelete,
            isPresented: Binding(
                get: { pendingDelete != nil },
                set: { if !$0 { pendingDelete = nil } }
            ),
            titleVisibility: .visible,
            presenting: pendingDelete
        ) { note in
            Button(role: .destructive) {
                store.softDeleteNote(note)
            } label: {
                Text(ContentL10n.noteDelete)
            }
            Button(role: .cancel) {
                pendingDelete = nil
            } label: {
                Text(String(localized: "action.cancel"))
            }
        } message: { _ in
            Text(ContentL10n.noteDeleteConfirm)
        }
        .confirmationDialog(
            ContentL10n.noteDeleteForever,
            isPresented: Binding(
                get: { pendingDeleteForever != nil },
                set: { if !$0 { pendingDeleteForever = nil } }
            ),
            titleVisibility: .visible,
            presenting: pendingDeleteForever
        ) { note in
            Button(role: .destructive) {
                store.permanentlyDeleteNote(note)
            } label: {
                Text(ContentL10n.noteDeleteForever)
            }
            Button(role: .cancel) {
                pendingDeleteForever = nil
            } label: {
                Text(String(localized: "action.cancel"))
            }
        } message: { _ in
            Text(ContentL10n.noteDeleteForeverConfirm)
        }
        .confirmationDialog(
            ContentL10n.notesEmptyTrash,
            isPresented: $confirmEmptyTrash,
            titleVisibility: .visible
        ) {
            Button(role: .destructive) {
                store.emptyTrash()
            } label: {
                Text(ContentL10n.notesEmptyTrash)
            }
            Button("action.cancel", role: .cancel) {}
        } message: {
            Text(ContentL10n.noteEmptyTrashConfirm)
        }
        .alert(
            String(localized: "error.general"),
            isPresented: $showError,
            actions: {
                Button(String(localized: "action.ok")) { store.errorMessage = nil }
            },
            message: {
                Text(store.errorMessage ?? "")
            }
        )
        .onChange(of: store.errorMessage) { _, newValue in
            showError = newValue != nil
        }
        // A note deleted by an empty-trash sweep must not stay selected.
        .onChange(of: store.notes) { _, _ in
            if let selectedID, store.note(withID: selectedID) == nil {
                self.selectedID = nil
            }
        }
    }

    private var split: some View {
        HStack(spacing: 0) {
            listColumn
            Divider()
            if let note = selectedNote {
                NoteDetailView(store: store, model: model, note: note)
                    .id(note.id)
            } else {
                emptyDetail
            }
        }
    }

    /// First-launch state: one empty state across the whole surface. The primary call
    /// to action lives here, so the header keeps only its title.
    private var emptyLibrary: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                Text(ContentL10n.notesTitle)
                    .font(.system(size: 20, weight: .semibold))
                    .padding(.horizontal, 20)
                    .padding(.top, 16)
                    .padding(.bottom, 12)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            EmptyStateView(
                title: ContentL10n.notesEmptyTitle,
                subtitle: ContentL10n.notesEmptySubtitle,
                systemImage: "note.text",
                actionTitle: ContentL10n.notesNew,
                action: { createNote() }
            )
        }
        .background(VeyraTheme.windowBackground)
    }

    // MARK: List column

    private var listColumn: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center, spacing: 8) {
                    Text(ContentL10n.notesTitle)
                        .font(.system(size: 20, weight: .semibold))
                    Spacer(minLength: 0)
                    Button {
                        createNote()
                    } label: {
                        Label(ContentL10n.notesNew, systemImage: "plus")
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .accessibilityLabel(Text(ContentL10n.notesNew))
                }

                searchField
                filterBar
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 10)

            Divider()

            notesList
        }
        .frame(width: 320)
        .background(VeyraTheme.cardBackground)
    }

    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.tertiary)

            TextField(ContentL10n.notesSearchPlaceholder, text: $searchText)
                .textFieldStyle(.plain)
                .font(.system(size: 12.5))
                .accessibilityLabel(Text(ContentL10n.notesSearchPlaceholder))

            if !searchText.isEmpty {
                Button {
                    searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(ContentL10n.notesClearSearch))
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: VeyraRadius.small, style: .continuous)
                .fill(Color.primary.opacity(0.05))
        )
    }

    private var filterBar: some View {
        HStack(spacing: 4) {
            PillPicker(
                options: NoteFilter.allCases,
                labels: Dictionary(uniqueKeysWithValues: NoteFilter.allCases.map { ($0, $0.title) }),
                selection: $filter
            )

            Spacer(minLength: 0)

            if filter == .trash, !store.trashedNotes.isEmpty {
                Button {
                    confirmEmptyTrash = true
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help(Text(ContentL10n.notesEmptyTrash))
                .accessibilityLabel(Text(ContentL10n.notesEmptyTrash))
            } else {
                Text(visibleNotes.count, format: .number)
                    .font(.system(size: 10, weight: .medium).monospacedDigit())
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color.primary.opacity(0.06)))
                    .accessibilityLabel(Text(ContentL10n.notesTitle))
            }
        }
        .onChange(of: filter) { _, _ in
            listFocused = true
        }
    }

    private var notesList: some View {
        Group {
            if visibleNotes.isEmpty {
                if filter == .trash {
                    EmptyStateView(
                        title: ContentL10n.notesTrashEmptyTitle,
                        subtitle: ContentL10n.notesTrashEmptySubtitle,
                        systemImage: "trash"
                    )
                } else {
                    if searchText.isEmpty {
                        EmptyStateView(
                            title: ContentL10n.notesEmptyTitle,
                            subtitle: ContentL10n.notesEmptySubtitle,
                            systemImage: "note.text",
                            actionTitle: ContentL10n.notesNew,
                            action: { createNote() }
                        )
                    } else {
                        EmptyStateView(
                            title: ContentL10n.notesNoResultsTitle,
                            subtitle: ContentL10n.notesNoResultsSubtitle,
                            systemImage: "magnifyingglass"
                        )
                    }
                }
            } else {
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(visibleNotes) { note in
                            NoteRow(
                                note: note,
                                isSelected: note.id == selectedID,
                                projectName: projectName(for: note),
                                projectColor: projectColor(for: note),
                                onSelect: {
                                    selectedID = note.id
                                    listFocused = true
                                },
                                onPin: { store.setPinned(!note.isPinned, for: note) },
                                onDelete: { pendingDelete = note },
                                onRestore: { store.restoreNote(note) },
                                onDeleteForever: { pendingDeleteForever = note }
                            )
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                }
                .focusable()
                .focused($listFocused)
                .onKeyPress(.downArrow) { moveSelection(1) }
                .onKeyPress(.upArrow) { moveSelection(-1) }
            }
        }
    }

    // MARK: Detail placeholder

    /// Selection prompt. No call-to-action: the header already has "New Note", and
    /// the list right next to it is the thing to click.
    private var emptyDetail: some View {
        EmptyStateView(
            title: ContentL10n.notesSelectTitle,
            subtitle: ContentL10n.notesSelectSubtitle,
            systemImage: "note.text"
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(VeyraTheme.cardBackground)
    }

    // MARK: Actions

    private func createNote() {
        let note = store.addBlankNote()
        selectedID = note.id
        filter = .all
        searchText = ""
    }

    private func moveSelection(_ delta: Int) -> KeyPress.Result {
        let pool = visibleNotes
        guard !pool.isEmpty else { return .ignored }

        guard let current = selectedID,
              let index = pool.firstIndex(where: { $0.id == current }) else {
            selectedID = pool[0].id
            return .handled
        }

        let next = index + delta
        guard pool.indices.contains(next) else { return .handled }
        selectedID = pool[next].id
        return .handled
    }

    private func projectName(for note: NoteItem) -> String? {
        guard let projectID = note.projectID else { return ContentL10n.noteInbox }
        return model.projects.first { $0.id == projectID }?.name
    }

    private func projectColor(for note: NoteItem) -> Color {
        guard let projectID = note.projectID,
              let project = model.projects.first(where: { $0.id == projectID }) else {
            return .secondary
        }
        return VeyraTheme.projectColor(project.colorHex)
    }
}

// MARK: - Row

private struct NoteRow: View {
    let note: NoteItem
    let isSelected: Bool
    let projectName: String?
    let projectColor: Color
    let onSelect: () -> Void
    let onPin: () -> Void
    let onDelete: () -> Void
    let onRestore: () -> Void
    let onDeleteForever: () -> Void

    @State private var isHovering = false

    private var snippet: String {
        NoteText.snippet(note.body, maxLength: 140)
    }

    private var background: Color {
        if isSelected { return VeyraTheme.sidebarSelection }
        if isHovering { return Color.primary.opacity(0.04) }
        return .clear
    }

    var body: some View {
        Button(action: onSelect) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(note.title.isEmpty ? ContentL10n.noteUntitled : note.title)
                        .font(.system(size: 12.5, weight: .semibold))
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .foregroundStyle(.primary)

                    Spacer(minLength: 2)

                    if note.isPinned {
                        Image(systemName: "pin.fill")
                            .font(.system(size: 8.5, weight: .semibold))
                            .foregroundStyle(VeyraTheme.accent)
                            .accessibilityHidden(true)
                    }
                }

                if !snippet.isEmpty {
                    Text(snippet)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }

                HStack(spacing: 5) {
                    if let projectName {
                        Circle()
                            .fill(projectColor)
                            .frame(width: 5, height: 5)
                        Text(projectName)
                            .lineLimit(1)
                    }
                    Text(note.modifiedAt.formatted(.relative(presentation: .named)))
                        .lineLimit(1)
                }
                .font(.system(size: 10.5))
                .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .background(
                RoundedRectangle(cornerRadius: VeyraRadius.small, style: .continuous)
                    .fill(background)
            )
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(accessibilityLabel))
        .contextMenu {
            if note.isTrashed {
                Button(action: onRestore) {
                    Label(ContentL10n.noteRestore, systemImage: "arrow.uturn.backward")
                }
                Button(role: .destructive, action: onDeleteForever) {
                    Label(ContentL10n.noteDeleteForever, systemImage: "trash")
                }
            } else {
                Button(action: onPin) {
                    Label(
                        note.isPinned ? ContentL10n.noteUnpin : ContentL10n.notePin,
                        systemImage: note.isPinned ? "pin.slash" : "pin"
                    )
                }
                Divider()
                Button(role: .destructive, action: onDelete) {
                    Label(ContentL10n.noteDelete, systemImage: "trash")
                }
            }
        }
    }

    private var accessibilityLabel: String {
        var parts = [note.title.isEmpty ? ContentL10n.noteUntitled : note.title]
        if !snippet.isEmpty { parts.append(snippet) }
        return parts.joined(separator: ", ")
    }
}
