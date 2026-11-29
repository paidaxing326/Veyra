# Sprint M1.4 — Notes, Templates, Attachments, Folders & Sections

## Goal

Continue V1.0 execution with three parallel workstreams:

- **Workstream I — Notes & Templates**: Markdown notes, note editor, task/note templates.
- **Workstream J — Attachments**: file attachments on tasks, preview, delete, container storage.
- **Workstream K — Folders, Sections & Navigation**: project groups (folders), list sections / board columns, navigation entries for Notes/Templates.

## Hard UI/UX acceptance gate

Testing must compare Veyra against `/Applications/TickTick.app` and use `docs/acceptance/UIUX_SIMILARITY_RUBRIC.md`:

- Core surfaces ≥ 85%.
- Secondary surfaces ≥ 80%.
- Any dimension < 60% → REJECT.
- Any Blocker/Major → REJECT.

## Workstream I — Notes & Templates

Write set:

- `Veyra/Views/NotesView.swift` (new)
- `Veyra/Views/NoteDetailView.swift` (new)
- `Veyra/Views/TemplatesView.swift` (new)
- `Veyra/Views/TemplateEditorView.swift` (new)
- `Veyra/Persistence/AppModel+Content.swift` (new extension)
- `Veyra/Models/NoteItem.swift`, `TemplateItem.swift`
- `VeyraTests/M14Content/`

Tasks:

1. **Notes**
   - List notes by project/inbox; search; pin; delete/restore.
   - Note editor: title, body, project, tags, pin.
   - Markdown preview (headings, lists, bold/italic, code, links) with edit/preview toggle.
   - Create note from task detail or from notes list.
2. **Templates**
   - List templates; create/edit/delete.
   - Template fields: name, task title, notes, checklist, tags, priority, project, due offset.
   - Apply template → create task with copied fields/checklist.
   - Save current task as template.
3. **Localization**
   - All new strings en + zh-Hans. If K owns `Localizable.xcstrings`, use `VeyraL10n` fallback and report keys.
4. **Tests**
   - CRUD, Markdown round-trip, template apply.

## Workstream J — Attachments

Write set:

- `Veyra/Views/AttachmentsView.swift` (new)
- `Veyra/Views/AttachmentPreviewView.swift` (new)
- `Veyra/Views/TaskDetailView.swift` (only attachment section)
- `Veyra/Persistence/AppModel+Attachments.swift` (new extension)
- `Veyra/Models/AttachmentItem.swift`
- `VeyraTests/M14Attachments/`

Tasks:

1. **Attachment UI**
   - Add attachments via `NSOpenPanel` (files/images).
   - Copy into app container; store relative path.
   - List attachments on task detail with icon, filename, size.
   - Preview images/PDF/text; Quick Look optional.
   - Delete with confirmation; soft delete.
2. **Data safety**
   - Never store absolute user paths outside the container.
   - Handle missing files gracefully.
3. **Localization**
   - All new strings en + zh-Hans; use `VeyraL10n` fallback and report keys.
4. **Tests**
   - Add/remove/soft-delete, path normalization, missing file.

## Workstream K — Folders, Sections & Navigation

Write set:

- `Veyra/Views/ContentView.swift`
- `Veyra/Views/SidebarView.swift`
- `Veyra/Views/SidebarRailView.swift`
- `Veyra/Views/BoardView.swift`
- `Veyra/Persistence/AppModel.swift` (only navigation cases/counts)
- `Veyra/Resources/Localizable.xcstrings`
- `VeyraTests/M14Organization/`

Tasks:

1. **Folders (ProjectGroup)**
   - Sidebar section for folders; create/rename/delete.
   - Move lists into folders; show hierarchy; collapse/expand.
   - Folder context menu.
   - Ungrouped lists.
2. **Sections / Board columns**
   - Board: add/rename/delete columns, move tasks between columns.
   - List view: section headers if sections exist.
3. **Navigation**
   - Add `SidebarSelection.notes`, `.templates`; wire to `NotesView()` / `TemplatesView()`.
   - Rail entries for Notes/Templates.
   - Keep existing navigation and counts.
4. **Localization**
   - All new strings en + zh-Hans; you own `Localizable.xcstrings`.
5. **Tests**
   - Folder/section CRUD, navigation, counts.

## Build/test

- K owns `make generate` (new view files).
- I/J do not run `make generate`; K's generate will include their files.
- All run:
  ```bash
  xcodebuild -project Veyra.xcodeproj -scheme Veyra -configuration Debug -derivedDataPath .build/DerivedData<letter> test
  ```
- Target: existing 754 tests + new tests, 0 failures.

## Testing role

Testing starts only after the coding PR is committed.

Testing must:

1. Run build/tests.
2. Add acceptance tests under `VeyraTests/Acceptance/M14/`.
3. Compare Veyra against `/Applications/TickTick.app`, read-only, same window size/language.
4. Score every core/secondary surface using `docs/acceptance/UIUX_SIMILARITY_RUBRIC.md`.
5. Write `docs/acceptance/TEST_REPORT_M14.md` and `docs/acceptance/UIUX_COMPARISON_M14.md`.
6. Any core <85%, secondary <80%, dimension <60%, or Blocker/Major → REJECT.
