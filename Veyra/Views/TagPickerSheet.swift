import SwiftUI

/// Tag chooser behind the task-detail "Add Tags…" menu item.
///
/// Toggling a row writes through `AppModel` immediately (the same `addTag` /
/// `removeTag` calls the tag pills in the detail header use), so the sheet and the
/// header can never disagree. A new tag is created in the tag index and attached in
/// one step.
struct TagPickerSheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @Bindable var task: TaskItem

    @State private var newTagName = ""
    @State private var filter = ""

    private var trimmedNewName: String {
        newTagName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var selectedKeys: Set<String> {
        Set(task.tags.map { $0.lowercased() })
    }

    private var visibleTags: [TagItem] {
        let query = filter.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let tags = model.tags.sorted {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
        guard !query.isEmpty else { return tags }
        return tags.filter { $0.name.lowercased().contains(query) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            searchField

            Divider()

            tagList

            Divider()

            newTagRow
        }
        .padding(20)
        .frame(width: 380)
        .background(VeyraTheme.windowBackground)
    }

    // MARK: - Header

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(VeyraL10n.text("detail.tags", en: "Tags", zh: "标签"))
                    .font(.system(size: 15, weight: .semibold))
                Text(
                    VeyraL10n.text(
                        "tags.picker.subtitle",
                        en: "Pick one or more tags for this task.",
                        zh: "为这个任务选择一个或多个标签。"
                    )
                )
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            }

            Spacer()

            Button(VeyraL10n.text("tags.picker.done", en: "Done", zh: "完成")) {
                dismiss()
            }
            .keyboardShortcut(.cancelAction)
        }
    }

    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)

            TextField(
                VeyraL10n.text("tags.picker.search", en: "Filter tags", zh: "筛选标签"),
                text: $filter
            )
                .textFieldStyle(.plain)
                .font(.system(size: 12))
                .accessibilityLabel(
                    Text(VeyraL10n.text("tags.picker.search", en: "Filter tags", zh: "筛选标签"))
                )
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: VeyraRadius.control, style: .continuous)
                .fill(Color.primary.opacity(0.045))
        )
    }

    // MARK: - List

    private var tagList: some View {
        ScrollView {
            if visibleTags.isEmpty {
                emptyState
            } else {
                VStack(spacing: 2) {
                    ForEach(visibleTags, id: \.id) { tag in
                        tagRow(tag)
                    }
                }
                .padding(.vertical, 2)
            }
        }
        .frame(height: 240)
    }

    private func tagRow(_ tag: TagItem) -> some View {
        let isSelected = selectedKeys.contains(tag.name.lowercased())

        return Button {
            _ = model.toggleTag(tag.name, on: task)
        } label: {
            HStack(spacing: 8) {
                Circle()
                    .fill(VeyraTheme.tagColor(tag.name))
                    .frame(width: 8, height: 8)

                Text(tag.name)
                    .font(.system(size: 13))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Spacer()

                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(VeyraTheme.accent)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: VeyraRadius.control, style: .continuous)
                    .fill(isSelected ? VeyraTheme.accentSoft : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
            Text(
                String(
                    format: VeyraL10n.text(
                        "tags.picker.row.accessibility.format",
                        en: "%@, %@",
                        zh: "%@，%@"
                    ),
                    tag.name,
                    isSelected
                        ? VeyraL10n.text("tags.picker.selected", en: "selected", zh: "已选择")
                        : VeyraL10n.text("tags.picker.unselected", en: "not selected", zh: "未选择")
                )
            )
        )
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    private var emptyState: some View {
        VStack(spacing: 6) {
            Image(systemName: "tag")
                .font(.system(size: 18))
                .foregroundStyle(.tertiary)

            Text(
                filter.isEmpty
                    ? VeyraL10n.text("tags.picker.empty.title", en: "No tags yet", zh: "还没有标签")
                    : VeyraL10n.text("tags.picker.empty.search", en: "No matching tags", zh: "没有匹配的标签")
            )
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)

            Text(
                VeyraL10n.text(
                    "tags.picker.empty.hint",
                    en: "Type a name below to create one.",
                    zh: "在下方输入名称即可创建。"
                )
            )
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
    }

    // MARK: - New tag

    private var newTagRow: some View {
        HStack(spacing: 8) {
            TextField(
                VeyraL10n.text("tags.picker.new", en: "New tag", zh: "新建标签"),
                text: $newTagName
            )
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 12))
                .onSubmit(createAndAttach)
                .accessibilityLabel(
                    Text(VeyraL10n.text("tags.picker.new", en: "New tag", zh: "新建标签"))
                )

            Button(VeyraL10n.text("action.add", en: "Add", zh: "添加"), action: createAndAttach)
                .disabled(trimmedNewName.isEmpty)
        }
    }

    private func createAndAttach() {
        guard !trimmedNewName.isEmpty else { return }
        model.addTag(trimmedNewName, to: task)
        newTagName = ""
        filter = ""
    }
}
