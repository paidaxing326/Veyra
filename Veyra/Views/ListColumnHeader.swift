import SwiftUI

/// The header every list surface shares: `☰ name count ↕ …`.
///
/// TickTick puts the sidebar toggle, the list name and the two command menus at the
/// top of the *content column*, not in the window toolbar. Veyra used to keep them in
/// the toolbar, which meant the board and the timeline lost their header entirely as
/// soon as the toolbar was hidden.
struct ListColumnHeader: View {
    @EnvironmentObject private var model: AppModel
    @AppStorage("sidebar.listCollapsed") private var listCollapsed = false

    let title: String
    var subtitle: String?
    /// Closure so the header can host whichever menus the surface needs.
    private var trailingContent: () -> AnyView

    var body: some View {
        HStack(spacing: 8) {
            Button {
                withAnimation(.easeOut(duration: 0.18)) { listCollapsed.toggle() }
            } label: {
                Image(systemName: "sidebar.leading")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("sidebar.toggleList.help")
            .accessibilityLabel(Text("sidebar.toggleList"))
            .accessibilityIdentifier("list.toggleSidebar")

            Text(title)
                .font(.system(size: 20, weight: .semibold))
                .lineLimit(1)
                .accessibilityAddTraits(.isHeader)

            if let subtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(VeyraFont.scaled(11))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            trailingContent()
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 2)
    }
}

extension ListColumnHeader {
    init<Trailing: View>(
        title: String,
        subtitle: String? = nil,
        @ViewBuilder trailing: @escaping () -> Trailing
    ) {
        self.title = title
        self.subtitle = subtitle
        self.trailingContent = { AnyView(trailing()) }
    }
}
