import SwiftUI

/// TickTick's sort/group control: `分组` and `排序` are siblings, each opening its own
/// submenu, with the direction as two trailing rows.
struct ListSortGroupMenu: View {
    @EnvironmentObject private var model: AppModel

    @AppStorage(ListDisplaySettings.groupingKey) private var groupingRaw = TaskGrouping.none.rawValue

    private var grouping: Binding<TaskGrouping> {
        Binding(
            get: { TaskGrouping(rawValue: groupingRaw) ?? .none },
            set: { groupingRaw = $0.rawValue }
        )
    }

    var body: some View {
        Menu {
            Picker(selection: grouping) {
                ForEach(TaskGrouping.allCases) { option in
                    Text(LocalizedStringKey(option.titleKey)).tag(option)
                }
            } label: {
                Label("list.group.by", systemImage: "rectangle.3.group")
            }

            Divider()

            Picker(selection: $model.sort.option) {
                ForEach(TaskSortOption.allCases, id: \.self) { option in
                    Text(option.localizedTitle).tag(option)
                }
            } label: {
                Label("toolbar.sortBy", systemImage: "arrow.up.arrow.down")
            }

            Picker(selection: $model.sort.direction) {
                Text("toolbar.ascending").tag(TaskSortDirection.ascending)
                Text("toolbar.descending").tag(TaskSortDirection.descending)
            } label: {
                Label("toolbar.direction", systemImage: "arrow.up.and.down.text.horizontal")
            }
        } label: {
            // Icon only: TickTick's sort affordance is a bare glyph in the list
            // header, not a bordered button with a title.
            Image(systemName: "arrow.up.arrow.down")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 26, height: 24)
                .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("toolbar.sort.help")
        .accessibilityLabel(Text("toolbar.sort"))
    }
}
