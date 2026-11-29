import SwiftUI
import AppKit

// MARK: - Tabs

/// REQ-SET-001: exactly these nine pages, in this order.
enum SettingsTab: String, CaseIterable, Identifiable, Hashable {
    case general
    case appearance
    case notifications
    case shortcuts
    case calendar
    case focus
    case habits
    case data
    case about

    var id: String { rawValue }

    var titleKey: String { "settings.tab.\(rawValue)" }

    var systemImage: String {
        switch self {
        case .general: "gearshape"
        case .appearance: "paintpalette"
        case .notifications: "bell"
        case .shortcuts: "keyboard"
        case .calendar: "calendar"
        case .focus: "timer"
        case .habits: "checkmark.circle"
        case .data: "externaldrive"
        case .about: "info.circle"
        }
    }
}

/// REQ-SET-001 UI/UX: 640×480 default, resizable, and the frame is restored on
/// the next launch through `NSWindow.setFrameAutosaveName`.
enum SettingsWindowMetrics {
    static let defaultWidth: CGFloat = 640
    static let defaultHeight: CGFloat = 480
    static let autosaveName = "veyra.settings.window"

    /// The centered 640×480 content frame inside `visible`.
    static func defaultFrame(in visible: NSRect) -> NSRect {
        NSRect(
            x: visible.midX - defaultWidth / 2,
            y: visible.midY - defaultHeight / 2,
            width: defaultWidth,
            height: defaultHeight
        )
    }
}

// MARK: - Search highlight

struct SettingsHighlightKey: EnvironmentKey {
    static let defaultValue: String? = nil
}

extension EnvironmentValues {
    var settingsHighlightKey: String? {
        get { self[SettingsHighlightKey.self] }
        set { self[SettingsHighlightKey.self] = newValue }
    }
}

// MARK: - Window container

struct SettingsWindowView: View {
    @EnvironmentObject private var model: AppModel
    @AppStorage(SettingsKeys.selectedTab) private var selectedTabRaw = SettingsTab.general.rawValue
    @AppStorage(SettingsKeys.appearance) private var appearance = "system"

    @State private var searchText = ""
    @State private var highlightKey: String?

    private var selectedTab: SettingsTab {
        SettingsTab(rawValue: selectedTabRaw) ?? .general
    }

    var body: some View {
        GeometryReader { proxy in
            HStack(spacing: 0) {
                sidebar
                Divider()
                detail
                    .environment(\.settingsHighlightKey, highlightKey)
            }
            .frame(width: max(SettingsWindowMetrics.defaultWidth, proxy.size.width),
                   height: max(SettingsWindowMetrics.defaultHeight, proxy.size.height))
        }
        .frame(
            minWidth: SettingsWindowMetrics.defaultWidth,
            idealWidth: SettingsWindowMetrics.defaultWidth,
            maxWidth: .infinity,
            minHeight: SettingsWindowMetrics.defaultHeight,
            idealHeight: SettingsWindowMetrics.defaultHeight,
            maxHeight: .infinity
        )
        .background(SettingsWindowConfigurator())
        .preferredColorScheme(AppearanceMode(rawValue: appearance)?.colorScheme)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 6) {
            searchField

            if searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                tabList
            } else {
                searchResultsList
            }

            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(width: 196)
        .background(Color.primary.opacity(0.025))
    }

    private var tabList: some View {
        ForEach(SettingsTab.allCases) { tab in
            SettingsSidebarRow(
                tab: tab,
                isSelected: tab == selectedTab
            ) {
                selectedTabRaw = tab.rawValue
            }
        }
    }

    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)

            TextField("settings.search.placeholder", text: $searchText)
                .textFieldStyle(.plain)
                .font(.system(size: 12))

            if !searchText.isEmpty {
                Button {
                    searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("settings.search.clear"))
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: VeyraRadius.small, style: .continuous)
                .fill(Color.primary.opacity(0.05))
        )
    }

    private var searchResultsList: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 2) {
                if searchResults.isEmpty {
                    Text("settings.search.empty")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 8)
                } else {
                    ForEach(searchResults) { entry in
                        Button {
                            select(entry)
                        } label: {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(LocalizedStringKey(entry.titleKey))
                                    .font(.system(size: 12))
                                    .lineLimit(1)
                                Text(LocalizedStringKey(entry.tab.titleKey))
                                    .font(.system(size: 9))
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(Color.primary.opacity(0.05))
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var searchResults: [SettingsSearchEntry] {
        SettingsSearchIndex.search(searchText)
    }

    private func select(_ entry: SettingsSearchEntry) {
        selectedTabRaw = entry.tab.rawValue
        searchText = ""

        guard let itemKey = entry.itemKey else { return }
        highlightKey = itemKey
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2.5))
            if highlightKey == itemKey {
                highlightKey = nil
            }
        }
    }

    @ViewBuilder
    private var detail: some View {
        switch selectedTab {
        case .general: SettingsGeneralView()
        case .appearance: SettingsAppearanceView()
        case .notifications: SettingsNotificationsView()
        case .shortcuts: SettingsShortcutsView()
        case .calendar: SettingsCalendarView()
        case .focus: SettingsFocusView()
        case .habits: SettingsHabitsView()
        case .data: SettingsDataView()
        case .about: SettingsAboutView()
        }
    }
}

// MARK: - Sidebar row

private struct SettingsSidebarRow: View {
    let tab: SettingsTab
    let isSelected: Bool
    let action: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: tab.systemImage)
                    .font(.system(size: 16, weight: .medium))
                    .frame(width: 18)
                    .foregroundStyle(isSelected ? VeyraTheme.accent : Color.secondary)

                Text(LocalizedStringKey(tab.titleKey))
                    .font(.system(size: 13))
                    .foregroundStyle(isSelected ? Color.primary : Color.primary.opacity(0.8))
                    .lineLimit(1)

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: VeyraRadius.small, style: .continuous)
                    .fill(
                        isSelected
                            ? VeyraTheme.sidebarSelection
                            : (isHovering ? Color.primary.opacity(0.05) : Color.clear)
                    )
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityLabel(Text(LocalizedStringKey(tab.titleKey)))
    }
}

// MARK: - Window frame persistence

private struct SettingsWindowConfigurator: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            guard let window = view.window else { return }
            window.minSize = NSSize(
                width: SettingsWindowMetrics.defaultWidth,
                height: SettingsWindowMetrics.defaultHeight
            )
            window.isRestorable = true

            // `setFrameAutosaveName` restores the last user size. On the very first
            // launch there is no saved frame, so pin the required 640×480 default.
            let frameKey = "NSWindow Frame \(SettingsWindowMetrics.autosaveName)"
            let hasSavedFrame = UserDefaults.standard.string(forKey: frameKey) != nil
            window.setFrameAutosaveName(SettingsWindowMetrics.autosaveName)
            if !hasSavedFrame {
                let screen = window.screen ?? NSScreen.main
                let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
                window.setFrame(
                    SettingsWindowMetrics.defaultFrame(in: visible),
                    display: false
                )
            }
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}

extension View {
    /// Applies a scroll-target id only when a highlight key exists, so cards
    /// without a key do not all share the same empty id.
    @ViewBuilder
    func settingsHighlightID(_ key: String?) -> some View {
        if let key {
            id(key)
        } else {
            self
        }
    }
}

// MARK: - Shared page chrome

/// Every page uses the same title + card rhythm. Cards are 12pt rounded as
/// required by REQ-SET-001 UI/UX.
struct SettingsPageLayout<Content: View>: View {
    let titleKey: String
    @ViewBuilder var content: Content

    @Environment(\.settingsHighlightKey) private var highlightKey

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(LocalizedStringKey(titleKey))
                        .font(.system(size: 20, weight: .semibold))
                        .padding(.bottom, 2)

                    content

                    Text("settings.autosave.note")
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                        .padding(.top, 4)
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 18)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(VeyraTheme.windowBackground)
            .onChange(of: highlightKey) { _, newValue in
                guard let key = newValue else { return }
                withAnimation(.easeInOut(duration: 0.2)) {
                    proxy.scrollTo(key, anchor: .center)
                }
            }
        }
    }
}

struct SettingsCard<Content: View>: View {
    var titleKey: String?
    var highlightKey: String?
    @ViewBuilder var content: Content

    @Environment(\.settingsHighlightKey) private var activeHighlight

    init(_ titleKey: String? = nil, highlightKey: String? = nil, @ViewBuilder content: () -> Content) {
        self.titleKey = titleKey
        self.highlightKey = highlightKey ?? titleKey
        self.content = content()
    }

    private var isHighlighted: Bool {
        highlightKey != nil && highlightKey == activeHighlight
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let titleKey {
                Text(LocalizedStringKey(titleKey))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .textCase(.uppercase)
            }
            content
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: VeyraRadius.settingsCard, style: .continuous)
                .fill(isHighlighted ? VeyraTheme.accent.opacity(0.14) : VeyraTheme.cardBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: VeyraRadius.settingsCard, style: .continuous)
                .stroke(isHighlighted ? VeyraTheme.accent : VeyraTheme.separator, lineWidth: isHighlighted ? 2 : 1)
        )
        .settingsHighlightID(highlightKey)
    }
}

struct SettingsRow<Content: View>: View {
    let titleKey: String
    var hintKey: String?
    @ViewBuilder var content: Content

    init(_ titleKey: String, hintKey: String? = nil, @ViewBuilder content: () -> Content) {
        self.titleKey = titleKey
        self.hintKey = hintKey
        self.content = content()
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(LocalizedStringKey(titleKey))
                    .font(.system(size: 13))
                if let hintKey {
                    Text(LocalizedStringKey(hintKey))
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 12)
            content
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Common controls

struct SettingsSegmentPicker<T: Hashable>: View {
    let options: [T]
    let selection: Binding<T>
    let title: (T) -> String

    var body: some View {
        Picker("", selection: selection) {
            ForEach(options, id: \.self) { option in
                Text(title(option)).tag(option)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .fixedSize()
    }
}
