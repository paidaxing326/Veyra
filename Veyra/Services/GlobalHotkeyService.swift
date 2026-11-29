import AppKit
import Carbon.HIToolbox
import Combine
import Foundation

// MARK: - Actions

/// The two system-wide shortcuts. `⌘⇧N` quick-adds and `⌥⌘V` toggles the main
/// window; both can be changed in Settings → Shortcuts.
enum GlobalHotkeyAction: String, CaseIterable, Identifiable {
    case quickAdd
    case toggleMainWindow

    var id: String { rawValue }

    var shortcutID: String {
        switch self {
        case .quickAdd: "global.quickAdd"
        case .toggleMainWindow: "global.toggleMainWindow"
        }
    }

    var defaultStorage: String {
        switch self {
        case .quickAdd: "cmd+shift+n"
        case .toggleMainWindow: "opt+cmd+v"
        }
    }

    var defaultCombo: ShortcutCombo {
        ShortcutCombo(storage: defaultStorage) ?? ShortcutCombo(key: "a", modifiers: [])
    }

    /// Stable Carbon id. Never reuse one id for two actions.
    var hotKeyID: UInt32 {
        switch self {
        case .quickAdd: 1
        case .toggleMainWindow: 2
        }
    }

    var titleKey: String {
        switch self {
        case .quickAdd: "shortcut.global.quickAdd"
        case .toggleMainWindow: "shortcut.global.toggleMainWindow"
        }
    }
}

// MARK: - Failure

struct GlobalHotkeyFailure: Equatable {
    enum Reason: Equatable {
        case registrationFailed
        case invalidKey
    }

    let action: GlobalHotkeyAction
    let combo: ShortcutCombo
    let reason: Reason

    var title: String {
        String(localized: "hotkey.registrationFailed")
    }

    var message: String {
        switch reason {
        case .registrationFailed:
            let base = NSLocalizedString("hotkey.registrationFailed.message", comment: "")
            return "\(base) \(combo.displayString)"
        case .invalidKey:
            return String(
                format: NSLocalizedString("hotkey.error.invalid", comment: ""),
                combo.displayString
            )
        }
    }
}

// MARK: - Key mapping

/// Translates the canonical `ShortcutCombo` key names to Carbon virtual key codes
/// and modifier flags. Virtual key codes are what `RegisterEventHotKey` expects.
enum CarbonKeyCode {
    private static let codes: [String: UInt32] = [
        "a": UInt32(kVK_ANSI_A), "b": UInt32(kVK_ANSI_B), "c": UInt32(kVK_ANSI_C),
        "d": UInt32(kVK_ANSI_D), "e": UInt32(kVK_ANSI_E), "f": UInt32(kVK_ANSI_F),
        "g": UInt32(kVK_ANSI_G), "h": UInt32(kVK_ANSI_H), "i": UInt32(kVK_ANSI_I),
        "j": UInt32(kVK_ANSI_J), "k": UInt32(kVK_ANSI_K), "l": UInt32(kVK_ANSI_L),
        "m": UInt32(kVK_ANSI_M), "n": UInt32(kVK_ANSI_N), "o": UInt32(kVK_ANSI_O),
        "p": UInt32(kVK_ANSI_P), "q": UInt32(kVK_ANSI_Q), "r": UInt32(kVK_ANSI_R),
        "s": UInt32(kVK_ANSI_S), "t": UInt32(kVK_ANSI_T), "u": UInt32(kVK_ANSI_U),
        "v": UInt32(kVK_ANSI_V), "w": UInt32(kVK_ANSI_W), "x": UInt32(kVK_ANSI_X),
        "y": UInt32(kVK_ANSI_Y), "z": UInt32(kVK_ANSI_Z),

        "0": UInt32(kVK_ANSI_0), "1": UInt32(kVK_ANSI_1), "2": UInt32(kVK_ANSI_2),
        "3": UInt32(kVK_ANSI_3), "4": UInt32(kVK_ANSI_4), "5": UInt32(kVK_ANSI_5),
        "6": UInt32(kVK_ANSI_6), "7": UInt32(kVK_ANSI_7), "8": UInt32(kVK_ANSI_8),
        "9": UInt32(kVK_ANSI_9),

        "space": UInt32(kVK_Space),
        "return": UInt32(kVK_Return),
        "tab": UInt32(kVK_Tab),
        "delete": UInt32(kVK_Delete),
        "escape": UInt32(kVK_Escape),
        "home": UInt32(kVK_Home),
        "end": UInt32(kVK_End),
        "pageup": UInt32(kVK_PageUp),
        "pagedown": UInt32(kVK_PageDown),
        "forwarddelete": UInt32(kVK_ForwardDelete),
        "leftarrow": UInt32(kVK_LeftArrow),
        "rightarrow": UInt32(kVK_RightArrow),
        "uparrow": UInt32(kVK_UpArrow),
        "downarrow": UInt32(kVK_DownArrow),

        "f1": UInt32(kVK_F1), "f2": UInt32(kVK_F2), "f3": UInt32(kVK_F3),
        "f4": UInt32(kVK_F4), "f5": UInt32(kVK_F5), "f6": UInt32(kVK_F6),
        "f7": UInt32(kVK_F7), "f8": UInt32(kVK_F8), "f9": UInt32(kVK_F9),
        "f10": UInt32(kVK_F10), "f11": UInt32(kVK_F11), "f12": UInt32(kVK_F12),

        "`": UInt32(kVK_ANSI_Grave),
        "-": UInt32(kVK_ANSI_Minus),
        "=": UInt32(kVK_ANSI_Equal),
        "[": UInt32(kVK_ANSI_LeftBracket),
        "]": UInt32(kVK_ANSI_RightBracket),
        "\\": UInt32(kVK_ANSI_Backslash),
        ";": UInt32(kVK_ANSI_Semicolon),
        "'": UInt32(kVK_ANSI_Quote),
        ",": UInt32(kVK_ANSI_Comma),
        ".": UInt32(kVK_ANSI_Period),
        "/": UInt32(kVK_ANSI_Slash)
    ]

    static func code(for key: String) -> UInt32? {
        codes[key.lowercased()]
    }

    static func modifierMask(for modifiers: Set<String>) -> UInt32 {
        var mask: UInt32 = 0
        if modifiers.contains("ctrl") { mask |= UInt32(controlKey) }
        if modifiers.contains("opt") { mask |= UInt32(optionKey) }
        if modifiers.contains("cmd") { mask |= UInt32(cmdKey) }
        if modifiers.contains("shift") { mask |= UInt32(shiftKey) }
        return mask
    }
}

// MARK: - Registrar

/// Abstraction over Carbon so tests never install a real system hotkey.
@MainActor
protocol HotkeyRegistering: AnyObject {
    func install(handler: @escaping @MainActor (UInt32) -> Void) -> Bool
    func register(keyCode: UInt32, modifiers: UInt32, id: UInt32) -> Bool
    func unregister(id: UInt32)
    func unregisterAll()
    func uninstall()
    var registeredIDs: [UInt32] { get }
}

/// Real Carbon implementation. `RegisterEventHotKey` is used instead of
/// `NSEvent.globalMonitor` because the latter requires Accessibility permission.
@MainActor
final class CarbonHotkeyRegistrar: HotkeyRegistering {
    private static let signature: OSType = 0x76657972 // 'veyr'
    private static weak var active: CarbonHotkeyRegistrar?

    private var eventHandlerRef: EventHandlerRef?
    private var hotKeyRefs: [UInt32: EventHotKeyRef] = [:]
    private var handler: (@MainActor (UInt32) -> Void)?

    var registeredIDs: [UInt32] {
        Array(hotKeyRefs.keys)
    }

    func install(handler: @escaping @MainActor (UInt32) -> Void) -> Bool {
        self.handler = handler
        guard eventHandlerRef == nil else { return true }

        Self.active = self
        var type = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let callback: EventHandlerUPP = { _, event, _ in
            guard let event else { return OSStatus(eventNotHandledErr) }

            var hotKeyID = EventHotKeyID()
            let status = GetEventParameter(
                event,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &hotKeyID
            )
            guard status == noErr else { return status }

            let id = hotKeyID.id
            MainActor.assumeIsolated {
                CarbonHotkeyRegistrar.active?.handler?(id)
            }
            return noErr
        }

        let status = InstallEventHandler(
            GetApplicationEventTarget(),
            callback,
            1,
            &type,
            nil,
            &eventHandlerRef
        )
        return status == noErr
    }

    func register(keyCode: UInt32, modifiers: UInt32, id: UInt32) -> Bool {
        guard hotKeyRefs[id] == nil else { return true }

        var hotKeyID = EventHotKeyID()
        hotKeyID.signature = Self.signature
        hotKeyID.id = id

        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(
            keyCode,
            modifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &ref
        )
        guard status == noErr, let ref else { return false }
        hotKeyRefs[id] = ref
        return true
    }

    func unregister(id: UInt32) {
        guard let ref = hotKeyRefs.removeValue(forKey: id) else { return }
        UnregisterEventHotKey(ref)
    }

    func unregisterAll() {
        for id in Array(hotKeyRefs.keys) {
            unregister(id: id)
        }
    }

    func uninstall() {
        unregisterAll()
        if let eventHandlerRef {
            RemoveEventHandler(eventHandlerRef)
            self.eventHandlerRef = nil
        }
        handler = nil
        if Self.active === self {
            Self.active = nil
        }
    }
}

// MARK: - Service

/// Owns the two global shortcuts, keeps them in sync with Settings → Shortcuts and
/// unregisters them when the app sleeps or terminates.
///
/// When a new combination cannot be registered (usually because another app owns
/// it), the previous combination is restored so a Settings edit never leaves the
/// user without a working shortcut.
@MainActor
final class GlobalHotkeyService: ObservableObject {
    static let shared = GlobalHotkeyService()

    @Published private(set) var lastFailure: GlobalHotkeyFailure?
    @Published private(set) var isRunning = false

    private let registrar: HotkeyRegistering
    private var defaultsObserver: NSObjectProtocol?
    private var sleepObserver: NSObjectProtocol?
    private var wakeObserver: NSObjectProtocol?
    private var lastCombos: [GlobalHotkeyAction: ShortcutCombo] = [:]
    private var lastReportedFailure: GlobalHotkeyFailure?
    private var installFailed = false

    var onQuickAdd: (() -> Void)?
    var onToggleMainWindow: (() -> Void)?
    var onFailure: ((GlobalHotkeyFailure) -> Void)?

    init(registrar: HotkeyRegistering = CarbonHotkeyRegistrar()) {
        self.registrar = registrar
    }

    func start() {
        guard !isRunning else { return }
        isRunning = true

        if !registrar.install(handler: { [weak self] id in
            self?.handle(id)
        }) {
            installFailed = true
            reportFailure(
                GlobalHotkeyFailure(
                    action: .quickAdd,
                    combo: currentCombo(for: .quickAdd),
                    reason: .registrationFailed
                )
            )
        }

        observeDefaults()
        observeSleepAndWake()
        refresh()
    }

    func stop() {
        registrar.unregisterAll()
        registrar.uninstall()
        removeObservers()
        isRunning = false
        installFailed = false
    }

    /// Called on `NSWorkspace.willSleepNotification`. Hotkeys are re-registered on
    /// wake; leaving them installed across sleep can make Carbon return
    /// `eventHotKeyExistsErr` on some machines.
    func suspend() {
        registrar.unregisterAll()
    }

    func resume() {
        guard isRunning else { return }
        refresh()
    }

    /// Re-reads Settings → Shortcuts and re-registers both actions. If a new
    /// combination is rejected, the previous one is restored before the failure is
    /// reported, so the user never loses the working binding.
    func refresh() {
        let requested = Dictionary(
            uniqueKeysWithValues: GlobalHotkeyAction.allCases.map {
                ($0, currentCombo(for: $0))
            }
        )
        let previous = lastCombos

        registrar.unregisterAll()

        var failures: [GlobalHotkeyFailure] = []
        for action in GlobalHotkeyAction.allCases {
            if let failure = register(action, combo: requested[action] ?? action.defaultCombo) {
                failures.append(failure)
            }
        }

        guard let firstFailure = failures.first else {
            lastCombos = requested
            if !installFailed {
                lastFailure = nil
                lastReportedFailure = nil
            }
            return
        }

        // Roll the rejected combinations back to the last known-good set. The
        // actions whose new combination registered fine keep it.
        registrar.unregisterAll()
        var restored: [GlobalHotkeyAction: ShortcutCombo] = [:]
        for action in GlobalHotkeyAction.allCases {
            let failed = failures.contains { $0.action == action }
            let combo = failed
                ? (previous[action] ?? requested[action] ?? action.defaultCombo)
                : (requested[action] ?? action.defaultCombo)
            if register(action, combo: combo) == nil {
                restored[action] = combo
            } else if let fallback = previous[action] {
                _ = register(action, combo: fallback)
                restored[action] = fallback
            }
        }

        lastCombos = restored
        lastFailure = firstFailure
        if lastReportedFailure != firstFailure {
            lastReportedFailure = firstFailure
            onFailure?(firstFailure)
        }
    }

    func clearFailure() {
        lastFailure = nil
        lastReportedFailure = nil
    }

    // MARK: - Internals

    private func currentCombo(for action: GlobalHotkeyAction) -> ShortcutCombo {
        let entry = ShortcutCatalog.entryByID[action.shortcutID]
            ?? ShortcutEntry(
                id: action.shortcutID,
                domain: .global,
                titleKey: action.titleKey,
                defaultCombo: action.defaultStorage
            )
        return ShortcutStore.combo(for: entry)
    }

    private func register(
        _ action: GlobalHotkeyAction,
        combo: ShortcutCombo
    ) -> GlobalHotkeyFailure? {
        guard let keyCode = CarbonKeyCode.code(for: combo.key) else {
            return GlobalHotkeyFailure(action: action, combo: combo, reason: .invalidKey)
        }

        let modifiers = CarbonKeyCode.modifierMask(for: combo.modifiers)
        if registrar.register(keyCode: keyCode, modifiers: modifiers, id: action.hotKeyID) {
            return nil
        }
        return GlobalHotkeyFailure(action: action, combo: combo, reason: .registrationFailed)
    }

    private func reportFailure(_ failure: GlobalHotkeyFailure) {
        lastFailure = failure
        if lastReportedFailure != failure {
            lastReportedFailure = failure
            onFailure?(failure)
        }
    }

    private func handle(_ id: UInt32) {
        switch id {
        case GlobalHotkeyAction.quickAdd.hotKeyID:
            onQuickAdd?()
        case GlobalHotkeyAction.toggleMainWindow.hotKeyID:
            onToggleMainWindow?()
        default:
            break
        }
    }

    private func observeDefaults() {
        guard defaultsObserver == nil else { return }
        defaultsObserver = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let quickAdd = self.currentCombo(for: .quickAdd)
                let toggle = self.currentCombo(for: .toggleMainWindow)
                if quickAdd != self.lastCombos[.quickAdd]
                    || toggle != self.lastCombos[.toggleMainWindow] {
                    self.refresh()
                }
            }
        }
    }

    private func observeSleepAndWake() {
        guard sleepObserver == nil, wakeObserver == nil else { return }

        sleepObserver = NotificationCenter.default.addObserver(
            forName: NSWorkspace.willSleepNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.suspend()
            }
        }

        wakeObserver = NotificationCenter.default.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.resume()
            }
        }
    }

    private func removeObservers() {
        for observer in [defaultsObserver, sleepObserver, wakeObserver] {
            if let observer {
                NotificationCenter.default.removeObserver(observer)
            }
        }
        defaultsObserver = nil
        sleepObserver = nil
        wakeObserver = nil
    }
}
