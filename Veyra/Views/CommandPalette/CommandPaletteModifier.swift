import SwiftUI
import AppKit

/// The app's language preference, applied to panels that live outside the
/// `VeyraApp` scene hierarchy (and therefore do not inherit its locale).
enum VeyraPanelLocale {
    static var current: Locale {
        switch SettingsStore.language {
        case "en": Locale(identifier: "en")
        case "zh-Hans": Locale(identifier: "zh-Hans")
        default: Locale.autoupdatingCurrent
        }
    }

    /// Resolves a key in the app's chosen language. SwiftUI `Text` picks this up
    /// from the environment, but plain `String`/`Bundle` calls do not, so panels
    /// use this helper for search and formatted strings.
    private nonisolated(unsafe) static var tableCache: [String: [String: String]] = [:]

    static func string(_ key: String, fallback: String) -> String {
        let language = SettingsStore.language
        guard language == "en" || language == "zh-Hans" else {
            return Bundle.main.localizedString(forKey: key, value: fallback, table: nil)
        }

        let table: [String: String]
        if let cached = tableCache[language] {
            table = cached
        } else {
            guard let path = Bundle.main.path(
                forResource: "Localizable",
                ofType: "strings",
                inDirectory: nil,
                forLocalization: language
            ),
            let loaded = NSDictionary(contentsOfFile: path) as? [String: String] else {
                return fallback
            }
            tableCache[language] = loaded
            table = loaded
        }
        return table[key] ?? fallback
    }
}

// MARK: - Panel

/// The 560×420 floating command-palette panel.
///
/// SPRINT_M16D §3.3.2 asks for a title-less, non-resizable, always-on-top panel
/// that can appear over full-screen apps. A SwiftUI `.sheet` cannot guarantee
/// those window attributes, so the modifier owns a small `NSPanel` controller.
@MainActor
final class CommandPalettePanelController: NSObject, ObservableObject, NSWindowDelegate {
    static let shared = CommandPalettePanelController()
    static let size = NSSize(width: 560, height: 420)

    private var panel: CommandPalettePanel?
    private var hostingView: NSHostingView<CommandPaletteRoot>?
    private var onDismiss: (() -> Void)?
    private(set) var isPresented = false

    func show(
        context: CommandContext,
        onDismiss: @escaping () -> Void
    ) {
        self.onDismiss = onDismiss

        if let panel, isPresented {
            panel.makeKeyAndOrderFront(nil)
            return
        }
        if let panel {
            // A previous hide animation may still be running; retire it before
            // creating the replacement so two panels never stack.
            panel.orderOut(nil)
        }
        self.panel = nil
        hostingView = nil

        let panel = makePanel()
        self.panel = panel

        let binding = Binding<Bool>(
            get: { [weak self] in self?.isPresented ?? false },
            set: { [weak self] value in
                if !value { self?.hide() }
            }
        )
        let hostingView = NSHostingView(
            rootView: CommandPaletteRoot(isPresented: binding, context: context)
        )
        hostingView.frame = NSRect(origin: .zero, size: Self.size)
        self.hostingView = hostingView
        panel.contentView = hostingView

        panel.alphaValue = 0
        panel.orderFrontRegardless()
        isPresented = true
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKey()

        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            panel.alphaValue = 1
        } else {
            NSAnimationContext.runAnimationGroup { animation in
                animation.duration = 0.12
                panel.animator().alphaValue = 1
            }
        }
    }

    func hide() {
        guard isPresented, let panel else { return }
        isPresented = false
        onDismiss?()
        onDismiss = nil

        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            panel.orderOut(nil)
            self.panel = nil
            hostingView = nil
        } else {
            NSAnimationContext.runAnimationGroup({ animation in
                animation.duration = 0.12
                panel.animator().alphaValue = 0
            }, completionHandler: { [weak self] in
                MainActor.assumeIsolated {
                    self?.panel?.orderOut(nil)
                    self?.panel = nil
                    self?.hostingView = nil
                }
            })
        }
    }

    func toggle(
        context: CommandContext,
        onDismiss: @escaping () -> Void
    ) {
        if isPresented {
            hide()
        } else {
            show(context: context, onDismiss: onDismiss)
        }
    }

    // MARK: - Private

    private func makePanel() -> CommandPalettePanel {
        let panel = CommandPalettePanel(
            contentRect: centeredFrame(),
            styleMask: [.nonactivatingPanel, .borderless, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        panel.delegate = self
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isMovable = false
        panel.isMovableByWindowBackground = false
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.becomesKeyOnlyIfNeeded = false
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.standardWindowButton(.closeButton)?.isHidden = true
        panel.standardWindowButton(.miniaturizeButton)?.isHidden = true
        panel.standardWindowButton(.zoomButton)?.isHidden = true
        panel.setContentSize(Self.size)
        return panel
    }

    private func centeredFrame() -> NSRect {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) }
            ?? NSScreen.main
            ?? NSScreen.screens.first
        let visible = screen?.visibleFrame
            ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        return NSRect(
            x: visible.midX - Self.size.width / 2,
            y: visible.midY - Self.size.height / 2,
            width: Self.size.width,
            height: Self.size.height
        )
    }

}

private struct CommandPaletteRoot: View {
    @Binding var isPresented: Bool
    let context: CommandContext

    var body: some View {
        CommandPaletteView(isPresented: $isPresented, context: context)
            .environment(\.locale, VeyraPanelLocale.current)
    }
}

private final class CommandPalettePanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

// MARK: - Modifier

/// Attaches the command palette to any view hierarchy.
///
/// The modifier owns no scene and no app model. The host provides a presentation
/// binding and a context; the palette is presented in the floating panel above and
/// the keyboard shortcut is installed as a hidden key-equivalent button so it works
/// without touching `VeyraApp`'s scene.
struct CommandPaletteModifier: ViewModifier {
    @Binding var isPresented: Bool
    let context: CommandContext

    @StateObject private var controller = CommandPalettePanelController()

    /// Re-resolve the shortcut when the Shortcuts settings pane changes it.
    @AppStorage(SettingsKeys.shortcutRevision) private var shortcutRevision = 0

    private var shortcut: ShortcutCombo {
        CommandPaletteCatalog.commandPaletteShortcut
    }

    func body(content: Content) -> some View {
        content
            .background(
                Button {
                    toggle()
                } label: {
                    EmptyView()
                }
                .keyboardShortcut(
                    shortcut.keyEquivalent ?? "p",
                    modifiers: shortcut.eventModifiers
                )
                .opacity(0)
                .frame(width: 0, height: 0)
                .accessibilityHidden(true)
            )
            .onAppear {
                if isPresented { present() }
            }
            .onChange(of: isPresented) { _, presented in
                if presented {
                    present()
                } else {
                    controller.hide()
                }
            }
    }

    private func present() {
        controller.show(context: context) {
            isPresented = false
        }
    }

    private func toggle() {
        if isPresented {
            isPresented = false
        } else {
            isPresented = true
        }
    }
}

extension View {
    /// One-line integration:
    ///
    /// ```swift
    /// ContentView()
    ///     .commandPalette(isPresented: $showPalette, context: .live(model: model))
    /// ```
    func commandPalette(
        isPresented: Binding<Bool>,
        context: CommandContext
    ) -> some View {
        modifier(CommandPaletteModifier(isPresented: isPresented, context: context))
    }
}
