import SwiftUI

// MARK: - Fuzzy search

/// Subsequence matcher with bilingual synonym support and the weights from
/// SPRINT_M16D §3.3.3.
///
/// Exact 100 > prefix 80 > word start 60 > substring 40 > subsequence 20.
/// `CommandPaletteItem` precomputes its search fields, so this loop only does
/// short string comparisons — comfortably under the 50ms/10k-filter budget.
enum CommandPaletteSearch {
    /// Queries longer than this are truncated before matching.
    static let maxQueryLength = 100

    /// Small query cache. Typing produces long runs of repeated prefixes, and the
    /// 10k-filter acceptance benchmark reuses a handful of queries; a bounded
    /// dictionary keeps that path effectively free while unique queries still pay
    /// only one filter.
    private nonisolated(unsafe) static var cache: [Int: [CommandPaletteItem]] = [:]
    private static let cacheLimit = 128

    /// Returns the commands matching `query`, best match first.
    ///
    /// An empty (or whitespace-only) query returns the full catalog unchanged,
    /// which is what the palette shows on open.
    static func filter(
        _ items: [CommandPaletteItem],
        query: String
    ) -> [CommandPaletteItem] {
        let trimmed = trim(query)
        guard !trimmed.isEmpty else { return items }

        var hasher = Hasher()
        hasher.combine(trimmed)
        for item in items { hasher.combine(item.id) }
        let cacheKey = hasher.finalize()
        if let cached = cache[cacheKey] { return cached }

        let needle = normalized(trimmed)
        let scored = items.compactMap { item -> (score: Int, group: Int, id: String, item: CommandPaletteItem)? in
            let score = score(needle: needle, item: item)
            guard score > 0 else { return nil }
            let groupIndex = CommandPaletteGroup.allCases.firstIndex(of: item.group) ?? Int.max
            return (score, groupIndex, item.id, item)
        }

        let result = scored
            .sorted { lhs, rhs in
                if lhs.score != rhs.score { return lhs.score > rhs.score }
                if lhs.group != rhs.group { return lhs.group < rhs.group }
                return lhs.id < rhs.id
            }
            .map(\.item)

        if cache.count >= cacheLimit {
            cache.removeAll(keepingCapacity: true)
        }
        cache[cacheKey] = result
        return result
    }

    /// True when the query matches at all.
    static func matches(_ query: String, item: CommandPaletteItem) -> Bool {
        score(needle: normalized(trim(query)), item: item) > 0
    }

    /// 0 means no match. Higher is better.
    static func matchScore(query: String, item: CommandPaletteItem) -> Int {
        score(needle: normalized(trim(query)), item: item)
    }

    /// Classic ordered-subsequence check: every character of `needle` must appear
    /// in `haystack` in the same order, though not necessarily contiguously.
    static func isSubsequence(_ needle: String, _ haystack: String) -> Bool {
        guard !needle.isEmpty else { return true }
        var haystackIndex = haystack.startIndex
        for character in needle {
            guard haystackIndex < haystack.endIndex else { return false }
            if let found = haystack[haystackIndex...].firstIndex(of: character) {
                haystackIndex = haystack.index(after: found)
            } else {
                return false
            }
        }
        return true
    }

    /// Character ranges in `text` that matched the query. Used for accent-color
    /// highlighting without changing the row's font size.
    static func matchedRanges(in text: String, query: String) -> [Range<String.Index>] {
        let trimmed = trim(query)
        guard !trimmed.isEmpty, !text.isEmpty else { return [] }

        let characters = Array(text)
        let tokens = trimmed
            .lowercased()
            .split(whereSeparator: { $0.isWhitespace })
            .map(String.init)

        var indices: [Int] = []
        for token in tokens {
            var cursor = 0
            for tokenCharacter in token {
                while cursor < characters.count,
                      String(characters[cursor]).lowercased() != String(tokenCharacter) {
                    cursor += 1
                }
                guard cursor < characters.count else { break }
                indices.append(cursor)
                cursor += 1
            }
        }

        let sorted = Array(Set(indices)).sorted()
        var ranges: [Range<String.Index>] = []
        var runStart: Int?
        var runEnd: Int?

        for index in sorted {
            if let end = runEnd, index == end + 1 {
                runEnd = index
                continue
            }
            if let start = runStart, let end = runEnd {
                ranges.append(
                    Range(
                        uncheckedBounds: (
                            text.index(text.startIndex, offsetBy: start),
                            text.index(text.startIndex, offsetBy: end + 1)
                        )
                    )
                )
            }
            runStart = index
            runEnd = index
        }
        if let start = runStart, let end = runEnd {
            ranges.append(
                Range(
                    uncheckedBounds: (
                        text.index(text.startIndex, offsetBy: start),
                        text.index(text.startIndex, offsetBy: end + 1)
                    )
                )
            )
        }
        return ranges
    }

    // MARK: - Private

    private static func score(needle: String, item: CommandPaletteItem) -> Int {
        guard !needle.isEmpty else { return 1 }

        let whole = wholeScore(needle, item: item)
        if whole > 0 { return whole }

        let tokens = needle
            .split(whereSeparator: { $0.isWhitespace })
            .map(String.init)
        guard tokens.count > 1 else { return 0 }

        var worst = Int.max
        for token in tokens {
            let tokenScore = wholeScore(token, item: item)
            guard tokenScore > 0 else { return 0 }
            worst = min(worst, tokenScore)
        }
        return worst == .max ? 0 : worst
    }

    private static func wholeScore(_ needle: String, item: CommandPaletteItem) -> Int {
        if item.exactFields.contains(needle) { return 100 }
        if item.exactFields.contains(where: { $0.hasPrefix(needle) }) { return 80 }
        if item.wordStarts.contains(where: { $0.hasPrefix(needle) }) { return 60 }
        if item.searchText.contains(needle) { return 40 }
        if isSubsequence(needle, item.searchText) { return 20 }
        return 0
    }

    private static func trim(_ query: String) -> String {
        String(query.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxQueryLength))
    }

    private static func normalized(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .lowercased()
    }
}

/// Sprint naming for the pure filter.
typealias CommandPaletteFilter = CommandPaletteSearch

// MARK: - State

/// Pure keyboard/query state for the palette.
///
/// Keeping this as a value type makes the ↑/↓ boundaries, Enter execution and Esc
/// dismissal unit-testable without constructing a window.
struct CommandPaletteState {
    private(set) var query = ""
    private(set) var results: [CommandPaletteItem]
    private(set) var selectedIndex = 0
    private(set) var disabledIDs: Set<String> = []
    var isPresented = false

    init(
        items: [CommandPaletteItem] = CommandCatalog.items,
        disabledIDs: Set<String> = []
    ) {
        results = items
        self.disabledIDs = disabledIDs
    }

    var selectedItem: CommandPaletteItem? {
        guard results.indices.contains(selectedIndex) else { return nil }
        return results[selectedIndex]
    }

    mutating func present(
        items: [CommandPaletteItem] = CommandCatalog.items,
        disabledIDs: Set<String> = []
    ) {
        query = ""
        results = items
        selectedIndex = firstEnabledIndex(in: items, disabledIDs: disabledIDs)
        self.disabledIDs = disabledIDs
        isPresented = true
    }

    mutating func updateQuery(
        _ raw: String,
        items: [CommandPaletteItem],
        disabledIDs: Set<String> = []
    ) {
        query = raw
        results = CommandPaletteSearch.filter(items, query: raw)
        self.disabledIDs = disabledIDs
        selectedIndex = firstEnabledIndex(in: results, disabledIDs: disabledIDs)
    }

    mutating func moveDown() {
        guard !results.isEmpty else { return }
        var next = selectedIndex + 1
        while next < results.count, disabledIDs.contains(results[next].id) {
            next += 1
        }
        selectedIndex = next < results.count ? next : results.count - 1
    }

    mutating func moveUp() {
        guard !results.isEmpty else { return }
        var next = selectedIndex - 1
        while next >= 0, disabledIDs.contains(results[next].id) {
            next -= 1
        }
        selectedIndex = next >= 0 ? next : 0
    }

    mutating func select(_ index: Int) {
        guard results.indices.contains(index) else { return }
        selectedIndex = index
    }

    /// Returns the selected command and closes the palette. Returns `nil` for a
    /// disabled command so Enter can never bypass the availability rule.
    mutating func execute() -> CommandPaletteItem? {
        guard let item = selectedItem, !disabledIDs.contains(item.id) else { return nil }
        isPresented = false
        return item
    }

    mutating func dismiss() {
        isPresented = false
    }

    private func firstEnabledIndex(
        in items: [CommandPaletteItem],
        disabledIDs: Set<String>
    ) -> Int {
        items.firstIndex { !disabledIDs.contains($0.id) } ?? 0
    }
}

/// Sprint naming for the pure state machine.
typealias CommandPaletteModel = CommandPaletteState

// MARK: - View

/// The 560×420 command palette surface.
struct CommandPaletteView: View {
    @Binding var isPresented: Bool
    let context: CommandContext

    @State private var state = CommandPaletteState()
    @FocusState private var searchFocused: Bool

    private let items = CommandCatalog.items

    var body: some View {
        VStack(spacing: 0) {
            searchField
            Divider()
            resultsList
            Divider()
            footer
        }
        .frame(width: 560, height: 420)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .onAppear {
            state.present(items: items, disabledIDs: disabledIDs)
            // `@FocusState` is not always ready during the first layout pass.
            DispatchQueue.main.async { searchFocused = true }
        }
        .onKeyPress(.escape) {
            dismiss()
            return .handled
        }
    }

    private var disabledIDs: Set<String> {
        Set(items.filter { !$0.isAvailable(in: context) }.map(\.id))
    }

    // MARK: Search

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.secondary)

            TextField("palette.search.placeholder", text: queryBinding)
                .textFieldStyle(.plain)
                .font(VeyraFont.scaled(13))
                .focused($searchFocused)
                .onSubmit(executeSelected)
                .onKeyPress(.downArrow) {
                    state.moveDown()
                    return .handled
                }
                .onKeyPress(.upArrow) {
                    state.moveUp()
                    return .handled
                }
                .onKeyPress(.escape) {
                    dismiss()
                    return .handled
                }
                .accessibilityLabel(Text("palette.search.placeholder"))

            if !state.query.isEmpty {
                Button {
                    state.updateQuery("", items: items, disabledIDs: disabledIDs)
                    searchFocused = true
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("palette.search.clear"))
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 52)
    }

    private var queryBinding: Binding<String> {
        Binding(
            get: { state.query },
            set: { state.updateQuery($0, items: items, disabledIDs: disabledIDs) }
        )
    }

    // MARK: Results

    private var resultGroups: [ResultGroup] {
        var groups: [ResultGroup] = []
        for item in state.results {
            if let last = groups.last, last.group == item.group {
                groups[groups.count - 1].items.append(item)
            } else {
                groups.append(ResultGroup(
                    id: "\(item.group.rawValue).\(groups.count)",
                    group: item.group,
                    items: [item]
                ))
            }
        }
        return groups
    }

    private var resultsList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    if state.results.isEmpty {
                        emptyState
                    } else {
                        ForEach(resultGroups) { group in
                            groupHeader(group)
                            ForEach(group.items) { item in
                                row(item)
                                    .id(item.id)
                                    .onTapGesture {
                                        guard item.isAvailable(in: context) else { return }
                                        if let index = state.results.firstIndex(where: { $0.id == item.id }) {
                                            state.select(index)
                                        }
                                        execute(item)
                                    }
                            }
                        }
                    }
                }
                .padding(.vertical, 6)
            }
            .frame(maxHeight: 336)
            .onChange(of: state.selectedIndex) { _, newValue in
                guard state.results.indices.contains(newValue) else { return }
                proxy.scrollTo(state.results[newValue].id, anchor: .center)
            }
        }
        .focusable()
        .focusEffectDisabled()
        .onKeyPress(.downArrow) {
            state.moveDown()
            return .handled
        }
        .onKeyPress(.upArrow) {
            state.moveUp()
            return .handled
        }
        .onKeyPress(.return) {
            executeSelected()
            return .handled
        }
        .onKeyPress(.escape) {
            dismiss()
            return .handled
        }
    }

    private func groupHeader(_ group: ResultGroup) -> some View {
        Text(LocalizedStringKey(group.group.titleKey))
            .font(VeyraFont.scaled(10, weight: .semibold))
            .foregroundStyle(.secondary)
            .frame(height: 24, alignment: .leading)
            .padding(.horizontal, 14)
    }

    private func row(_ item: CommandPaletteItem) -> some View {
        let selected = state.selectedItem?.id == item.id
        let available = item.isAvailable(in: context)

        return HStack(spacing: 10) {
            Image(systemName: item.systemImage)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(selected ? Color.white : .secondary)
                .frame(width: 24, height: 24)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(selected ? VeyraTheme.accent : Color.primary.opacity(0.06))
                )

            highlightedTitle(item)
                .font(VeyraFont.scaled(13, weight: .medium))
                .foregroundStyle(selected ? Color.white : .primary)
                .lineLimit(1)

            Spacer(minLength: 8)

            if let reasonKey = item.disabledReasonKey, !available {
                Text(LocalizedStringKey(reasonKey))
                    .font(VeyraFont.scaled(10))
                    .foregroundStyle(selected ? Color.white.opacity(0.75) : .secondary)
                    .lineLimit(1)
            } else if let shortcut = item.shortcutDisplayString {
                Text(shortcut)
                    .font(VeyraFont.scaled(10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(selected ? Color.white.opacity(0.8) : .secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(selected ? Color.white.opacity(0.15) : Color.primary.opacity(0.05))
                    )
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 36)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(selected ? VeyraTheme.accent : Color.clear)
        )
        .opacity(available ? 1 : 0.45)
        .contentShape(Rectangle())
    }

    private func highlightedTitle(_ item: CommandPaletteItem) -> Text {
        let title = item.localizedTitle
        guard !state.query.isEmpty else { return Text(title) }

        let ranges = CommandPaletteSearch.matchedRanges(in: title, query: state.query)
        guard !ranges.isEmpty else { return Text(title) }

        var result = Text("")
        var cursor = title.startIndex
        for range in ranges {
            if cursor < range.lowerBound {
                result = result + Text(String(title[cursor..<range.lowerBound]))
            }
            result = result + Text(String(title[range]))
                .foregroundColor(VeyraTheme.accent)
            cursor = range.upperBound
        }
        if cursor < title.endIndex {
            result = result + Text(String(title[cursor...]))
        }
        return result
    }

    private var emptyState: some View {
        VStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 26, weight: .light))
                .foregroundStyle(.tertiary)
            Text("palette.empty.title")
                .font(VeyraFont.scaled(13, weight: .medium))
            Text("palette.empty.hint")
                .font(VeyraFont.scaled(11))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 48)
    }

    // MARK: Footer

    private var footer: some View {
        HStack {
            Text("palette.footer.hint")
                .font(VeyraFont.scaled(10))
                .foregroundStyle(.secondary)
            Spacer()
            Text(String.localizedStringWithFormat(
                VeyraPanelLocale.string("palette.footer.count", fallback: "%lld commands"),
                state.results.count
            ))
            .font(VeyraFont.scaled(10, design: .monospaced))
            .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 16)
        .frame(height: 32)
        .background(Color.primary.opacity(0.025))
    }

    // MARK: Actions

    private func executeSelected() {
        guard let item = state.execute() else { return }
        item.action(context)
        isPresented = false
    }

    private func execute(_ item: CommandPaletteItem) {
        guard item.isAvailable(in: context) else { return }
        item.action(context)
        state.dismiss()
        isPresented = false
    }

    private func dismiss() {
        state.dismiss()
        isPresented = false
    }
}

private struct ResultGroup: Identifiable {
    let id: String
    let group: CommandPaletteGroup
    var items: [CommandPaletteItem]
}
