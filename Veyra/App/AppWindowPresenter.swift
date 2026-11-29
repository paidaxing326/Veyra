import AppKit
import SwiftUI

/// Shows, hides and routes to the main window from surfaces that are not part of
/// the window hierarchy: the Dock menu, the menu-bar panel and global hotkeys.
@MainActor
enum AppWindowPresenter {
    private static weak var mainWindow: NSWindow?
    private static weak var storedModel: AppModel?

    /// The app model, set when the main window appears. Every action takes an
    /// optional model so the Dock menu can still open the window before the first
    /// frame (and so tests can call these helpers without a live model).
    static var model: AppModel? {
        get { storedModel }
        set { storedModel = newValue }
    }

    static func register(_ window: NSWindow) {
        mainWindow = window
    }

    static func unregister(_ window: NSWindow) {
        guard mainWindow === window else { return }
        mainWindow = nil
    }

    static func showMainWindow() {
        guard let window = targetWindow() ?? fallbackWindow() else {
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        if window.isMiniaturized {
            window.deminiaturize(nil)
        }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    /// Global `⌥⌘V`: hide when the main window is frontmost, otherwise show it.
    static func toggleMainWindow() {
        guard let window = targetWindow() ?? fallbackWindow() else {
            showMainWindow()
            return
        }

        if window.isVisible && NSApp.isActive {
            window.orderOut(nil)
        } else {
            showMainWindow()
        }
    }

    /// Picks the window the user would call "the main window".
    ///
    /// SwiftUI can restore more than one `WindowGroup` window after a relaunch, and
    /// the last one that hosted `ContentView` is not necessarily the visible one.
    /// Prefer the key window, then a visible registered window, then any visible
    /// full-size standard window. Status-bar windows and the settings window are
    /// excluded by size.
    private static func targetWindow() -> NSWindow? {
        if let key = NSApp.keyWindow,
           key.isVisible,
           key.contentView != nil,
           !key.className.contains("StatusBar"),
           key.frame.width > 700 {
            return key
        }

        if let mainWindow, mainWindow.isVisible {
            return mainWindow
        }

        for window in NSApp.windows {
            if window.isVisible,
               window.contentView != nil,
               !window.className.contains("StatusBar"),
               window.frame.width > 700 {
                return window
            }
        }

        return mainWindow
    }

    static func openQuickAdd(model: AppModel? = AppWindowPresenter.model) {
        showMainWindow()
        model?.showingNewTask = true
    }

    static func openToday(model: AppModel? = AppWindowPresenter.model) {
        showMainWindow()
        model?.selection = .today
        model?.showingCalendar = false
    }

    static func openTask(_ task: TaskItem, model: AppModel) {
        showMainWindow()
        model.selection = task.projectID.map { .project($0) } ?? .inbox
        model.selectedTaskID = task.id
        model.showingCalendar = false
    }

    static func openFocus(model: AppModel) {
        showMainWindow()
        model.selection = .focus
    }

    static func openCalendarDay(_ day: Date, model: AppModel) {
        showMainWindow()
        model.selection = .today
        model.showingCalendar = true
        _ = day
    }

    /// Registration failures are reported once per combination. The alert is skipped
    /// under XCTest so a taken system shortcut can never block the test host.
    static func showHotkeyFailure(_ failure: GlobalHotkeyFailure) {
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else {
            return
        }
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = failure.title
        alert.informativeText = failure.message
        alert.addButton(withTitle: NSLocalizedString("action.ok", comment: ""))
        alert.runModal()
    }

    private static func fallbackWindow() -> NSWindow? {
        for window in NSApp.windows {
            if window.canBecomeMain, window.contentView != nil {
                return window
            }
        }
        return nil
    }
}

// MARK: - Main window discovery

/// A zero-size background view that reports the window hosting the main UI.
/// SwiftUI does not expose `NSWindow` through the environment on macOS 14.
struct MainWindowAccessor: NSViewRepresentable {
    func makeNSView(context: Context) -> AccessorView {
        AccessorView()
    }

    func updateNSView(_ nsView: AccessorView, context: Context) {}
}

final class AccessorView: NSView {
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let window {
            AppWindowPresenter.register(window)
        }
    }

    override var isOpaque: Bool { false }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}
