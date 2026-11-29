import SwiftUI
import AppKit

// MARK: - Shortcut combination

/// A keyboard shortcut stored as canonical text, e.g. `cmd+shift+n`.
///
/// The storage form is stable and human-readable so it can live in
/// `UserDefaults` and be diffed in tests. `displayString` renders the macOS
/// symbols (`⌘⇧N`).
struct ShortcutCombo: Hashable, Sendable {
    let key: String
    let modifiers: Set<String>

    init(key: String, modifiers: Set<String>) {
        self.key = key.trimmingCharacters(in: .whitespaces)
        self.modifiers = Set(modifiers.map { token in
            let lowered = token.lowercased()
            return lowered == "alt" ? "opt" : lowered
        })
    }

    init?(storage: String) {
        let parts = storage
            .split(separator: "+")
            .map { String($0).trimmingCharacters(in: .whitespaces) }
        guard let key = parts.last, !key.isEmpty else { return nil }
        let modifiers = Set(parts.dropLast().map { $0.lowercased() })
        self.init(key: key, modifiers: modifiers)
    }

    static let modifierOrder = ["ctrl", "opt", "cmd", "shift"]

    static let modifierSymbols: [String: String] = [
        "ctrl": "⌃",
        "opt": "⌥",
        "shift": "⇧",
        "cmd": "⌘"
    ]

    static let keySymbols: [String: String] = [
        "leftArrow": "←",
        "rightArrow": "→",
        "upArrow": "↑",
        "downArrow": "↓",
        "space": "Space",
        "return": "↩",
        "tab": "⇥",
        "delete": "⌫",
        "escape": "Esc",
        "home": "Home",
        "end": "End",
        "pageUp": "Page Up",
        "pageDown": "Page Down",
        "forwardDelete": "⌦"
    ]

    /// Combinations macOS owns. Recording one of these is rejected outright.
    static let reserved: Set<String> = Set([
        "cmd+opt+escape",
        "cmd+space",
        "cmd+tab",
        "cmd+shift+3",
        "cmd+shift+4",
        "cmd+shift+5",
        "cmd+q",
        "cmd+shift+q",
        "cmd+h",
        "cmd+m"
    ].compactMap { ShortcutCombo(storage: $0)?.storageString })

    var storageString: String {
        (Self.modifierOrder.filter { modifiers.contains($0) } + [key]).joined(separator: "+")
    }

    var displayString: String {
        let prefix = Self.modifierOrder
            .filter { modifiers.contains($0) }
            .compactMap { Self.modifierSymbols[$0] }
            .joined()
        if let symbol = Self.keySymbols[key] { return prefix + symbol }
        return prefix + key.uppercased()
    }

    var isReserved: Bool {
        Self.reserved.contains(storageString)
    }

    var keyEquivalent: KeyEquivalent? {
        switch key {
        case "leftArrow": return KeyEquivalent.leftArrow
        case "rightArrow": return KeyEquivalent.rightArrow
        case "upArrow": return KeyEquivalent.upArrow
        case "downArrow": return KeyEquivalent.downArrow
        case "space": return KeyEquivalent.space
        case "return": return KeyEquivalent.`return`
        case "tab": return KeyEquivalent.tab
        case "delete": return KeyEquivalent.delete
        case "escape": return KeyEquivalent.escape
        case "home": return KeyEquivalent.home
        case "end": return KeyEquivalent.end
        case "pageUp": return KeyEquivalent.pageUp
        case "pageDown": return KeyEquivalent.pageDown
        case "forwardDelete": return KeyEquivalent.deleteForward
        default:
            guard key.count == 1, let scalar = key.unicodeScalars.first else { return nil }
            return KeyEquivalent(Character(scalar))
        }
    }

    var eventModifiers: EventModifiers {
        var result: EventModifiers = []
        if modifiers.contains("ctrl") { result.insert(.control) }
        if modifiers.contains("opt") { result.insert(.option) }
        if modifiers.contains("shift") { result.insert(.shift) }
        if modifiers.contains("cmd") { result.insert(.command) }
        return result
    }

    var keyboardShortcut: KeyboardShortcut? {
        guard let keyEquivalent else { return nil }
        return KeyboardShortcut(keyEquivalent, modifiers: eventModifiers)
    }
}

// MARK: - Catalog

enum ShortcutDomain: String, CaseIterable, Identifiable, Sendable {
    case global
    case task
    case navigation
    case view
    case edit

    var id: String { rawValue }
    var titleKey: String { "settings.shortcuts.domain.\(rawValue)" }
}

struct ShortcutEntry: Identifiable, Hashable, Sendable {
    let id: String
    let domain: ShortcutDomain
    let titleKey: String
    let defaultCombo: String

    /// The two Carbon hotkeys. They participate in the normal conflict graph, but
    /// get a "System-wide" badge in Settings → Shortcuts.
    var isGlobalHotkey: Bool {
        id == "global.quickAdd" || id == "global.toggleMainWindow"
    }
}

enum ShortcutCatalog {
    /// Every shortcut the app currently binds. Grouped in the order required by
    /// REQ-SET-004: global / task / navigation / view / edit.
    static let entries: [ShortcutEntry] = [
        .init(id: "global.toggleSidebar", domain: .global, titleKey: "shortcut.global.toggleSidebar", defaultCombo: "cmd+shift+s"),
        .init(id: "global.toggleCalendar", domain: .global, titleKey: "shortcut.global.toggleCalendar", defaultCombo: "cmd+shift+c"),
        .init(id: "global.search", domain: .global, titleKey: "shortcut.global.search", defaultCombo: "cmd+f"),
        .init(id: "global.quickAdd", domain: .global, titleKey: "shortcut.global.quickAdd", defaultCombo: "cmd+shift+n"),
        .init(id: "global.toggleMainWindow", domain: .global, titleKey: "shortcut.global.toggleMainWindow", defaultCombo: "opt+cmd+v"),

        .init(id: "task.newTask", domain: .task, titleKey: "shortcut.task.newTask", defaultCombo: "cmd+n"),
        .init(id: "task.deleteTask", domain: .task, titleKey: "shortcut.task.deleteTask", defaultCombo: "cmd+delete"),
        .init(id: "task.wontDo", domain: .task, titleKey: "shortcut.task.wontDo", defaultCombo: "cmd+shift+w"),

        .init(id: "navigation.inbox", domain: .navigation, titleKey: "shortcut.navigation.inbox", defaultCombo: "cmd+1"),
        .init(id: "navigation.today", domain: .navigation, titleKey: "shortcut.navigation.today", defaultCombo: "cmd+2"),
        .init(id: "navigation.upcoming", domain: .navigation, titleKey: "shortcut.navigation.upcoming", defaultCombo: "cmd+3"),
        .init(id: "navigation.all", domain: .navigation, titleKey: "shortcut.navigation.all", defaultCombo: "cmd+4"),
        .init(id: "navigation.calendarPrevious", domain: .navigation, titleKey: "shortcut.navigation.calendarPrevious", defaultCombo: "cmd+leftArrow"),
        .init(id: "navigation.calendarNext", domain: .navigation, titleKey: "shortcut.navigation.calendarNext", defaultCombo: "cmd+rightArrow"),
        .init(id: "navigation.calendarToday", domain: .navigation, titleKey: "shortcut.navigation.calendarToday", defaultCombo: "cmd+t"),
        .init(id: "navigation.calendarNewTask", domain: .navigation, titleKey: "shortcut.navigation.calendarNewTask", defaultCombo: "opt+cmd+n"),

        .init(id: "view.print", domain: .view, titleKey: "shortcut.view.print", defaultCombo: "cmd+p"),

        .init(id: "edit.undo", domain: .edit, titleKey: "shortcut.edit.undo", defaultCombo: "cmd+z"),
        .init(id: "edit.redo", domain: .edit, titleKey: "shortcut.edit.redo", defaultCombo: "cmd+shift+z"),
        .init(id: "edit.save", domain: .edit, titleKey: "shortcut.edit.save", defaultCombo: "cmd+s")
    ]

    static let entryByID: [String: ShortcutEntry] = Dictionary(
        uniqueKeysWithValues: entries.map { ($0.id, $0) }
    )

    static func entries(in domain: ShortcutDomain) -> [ShortcutEntry] {
        entries.filter { $0.domain == domain }
    }
}

// MARK: - Store

enum ShortcutStore {
    static func combo(for entry: ShortcutEntry) -> ShortcutCombo {
        if let raw = UserDefaults.standard.string(forKey: SettingsKeys.shortcut(entry.id)),
           let combo = ShortcutCombo(storage: raw) {
            return combo
        }
        return ShortcutCombo(storage: entry.defaultCombo)
            ?? ShortcutCombo(key: "a", modifiers: [])
    }

    static func storageString(for entry: ShortcutEntry) -> String {
        combo(for: entry).storageString
    }

    static func set(_ combo: ShortcutCombo?, for entry: ShortcutEntry) {
        if let combo {
            UserDefaults.standard.set(combo.storageString, forKey: SettingsKeys.shortcut(entry.id))
        } else {
            UserDefaults.standard.removeObject(forKey: SettingsKeys.shortcut(entry.id))
        }
        bumpRevision()
    }

    static func reset(_ entry: ShortcutEntry) {
        UserDefaults.standard.removeObject(forKey: SettingsKeys.shortcut(entry.id))
        bumpRevision()
    }

    static func resetAll() {
        for entry in ShortcutCatalog.entries {
            UserDefaults.standard.removeObject(forKey: SettingsKeys.shortcut(entry.id))
        }
        bumpRevision()
    }

    /// Resolved storage string -> entry ids that currently use it.
    ///
    /// The two Carbon hotkeys are included on purpose: after the calendar's
    /// new-task command moved to ⌘⌥N, ⌘⇧N is owned by global quick add, and any
    /// override that collides with it must be flagged like any other conflict.
    static func usage() -> [String: [String]] {
        var result: [String: [String]] = [:]
        for entry in ShortcutCatalog.entries {
            result[storageString(for: entry), default: []].append(entry.id)
        }
        return result
    }

    static func conflicts(excluding entryID: String? = nil) -> [String: [String]] {
        usage().filter { $0.value.count > 1 && $0.value.contains(where: { $0 != entryID }) }
    }

    static func conflictingEntries(for combo: ShortcutCombo, excluding entryID: String) -> [ShortcutEntry] {
        ShortcutCatalog.entries.filter { entry in
            entry.id != entryID && storageString(for: entry) == combo.storageString
        }
    }

    static func hasConflict(_ combo: ShortcutCombo, excluding entryID: String) -> Bool {
        !conflictingEntries(for: combo, excluding: entryID).isEmpty
    }

    private static func bumpRevision() {
        let current = UserDefaults.standard.integer(forKey: SettingsKeys.shortcutRevision)
        UserDefaults.standard.set(current + 1, forKey: SettingsKeys.shortcutRevision)
    }
}

// MARK: - Recorder

/// A first-responder view that turns one `keyDown` into a canonical shortcut.
struct ShortcutRecorder: NSViewRepresentable {
    var onCapture: (String) -> Void
    var onCancel: () -> Void

    func makeNSView(context: Context) -> ShortcutCaptureView {
        let view = ShortcutCaptureView()
        view.onCapture = onCapture
        view.onCancel = onCancel
        return view
    }

    func updateNSView(_ nsView: ShortcutCaptureView, context: Context) {
        nsView.onCapture = onCapture
        nsView.onCancel = onCancel
    }
}

final class ShortcutCaptureView: NSView {
    var onCapture: ((String) -> Void)?
    var onCancel: (() -> Void)?

    override var acceptsFirstResponder: Bool { true }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.window?.makeFirstResponder(self)
        }
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        // Command-key combinations are routed as key equivalents before keyDown.
        keyDown(with: event)
        return true
    }

    override func keyDown(with event: NSEvent) {
        let flags = event.modifierFlags
        var modifiers: Set<String> = []
        if flags.contains(.control) { modifiers.insert("ctrl") }
        if flags.contains(.option) { modifiers.insert("opt") }
        if flags.contains(.shift) { modifiers.insert("shift") }
        if flags.contains(.command) { modifiers.insert("cmd") }

        guard let key = Self.keyName(for: event) else { return }
        if key == "escape" && modifiers.isEmpty {
            onCancel?()
            return
        }

        let combo = ShortcutCombo(key: key, modifiers: modifiers)
        onCapture?(combo.storageString)
    }

    private static let keyCodeNames: [UInt16: String] = [
        48: "tab",
        49: "space",
        51: "delete",
        53: "escape",
        36: "return",
        76: "return",
        115: "home",
        119: "end",
        116: "pageUp",
        121: "pageDown",
        117: "forwardDelete",
        123: "leftArrow",
        124: "rightArrow",
        125: "downArrow",
        126: "upArrow"
    ]

    private static func keyName(for event: NSEvent) -> String? {
        if let special = keyCodeNames[event.keyCode] { return special }
        guard let characters = event.charactersIgnoringModifiers?
            .lowercased()
            .trimmingCharacters(in: .whitespaces),
            !characters.isEmpty else { return nil }
        // Shift+number produces a symbol; report the physical key instead.
        if event.modifierFlags.contains(.shift), characters.count == 1,
           let scalar = characters.unicodeScalars.first, scalar.properties.numericType == nil {
            return String(characters)
        }
        return String(characters.prefix(1))
    }
}

// MARK: - SwiftUI bridge

extension View {
    /// Applies a user-overridable shortcut. Reads `UserDefaults` at body time so a
    /// change in Settings takes effect on the next body evaluation.
    func veyraShortcut(
        _ id: String,
        default combo: String,
        revision: Int
    ) -> some View {
        let entry = ShortcutCatalog.entryByID[id]
            ?? ShortcutEntry(id: id, domain: .global, titleKey: id, defaultCombo: combo)
        let resolved = ShortcutStore.combo(for: entry)
        return modifier(ShortcutModifier(shortcut: resolved.keyboardShortcut ?? KeyboardShortcut(.escape)))
    }
}

private struct ShortcutModifier: ViewModifier {
    let shortcut: KeyboardShortcut

    func body(content: Content) -> some View {
        content.keyboardShortcut(shortcut)
    }
}
