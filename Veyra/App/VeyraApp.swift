import Combine
import SwiftUI
import SwiftData
import UserNotifications

@main
struct VeyraApp: App {
    @StateObject private var model = AppModel()
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    @AppStorage(SettingsKeys.appearance) private var appearance = "system"
    @AppStorage(SettingsKeys.language) private var language = "system"
    @AppStorage(SettingsKeys.notificationBadgeSource) private var badgeSource = "today"
    @AppStorage(SettingsKeys.shortcutRevision) private var shortcutRevision = 0
    @AppStorage(SettingsKeys.accent) private var accent = "indigo"
    @AppStorage(SettingsKeys.fontSize) private var fontSize = "standard"
    /// IMP-05/06: the File → Print… command opens the list print options when there is
    /// no task to print.
    @State private var showingListPrintOptions = false

    private var colorScheme: ColorScheme? {
        switch appearance {
        case "light": .light
        case "dark": .dark
        default: nil
        }
    }

    private var undoTitle: String {
        let prefix = String(localized: "edit.undo")
        if let name = model.undoStack.nextUndoName {
            return "\(prefix) \(name)"
        }
        return prefix
    }

    /// REQ-TASK-007 entry point: ⌘⇧W toggles "Won't Do" for the selected task.
    private var wontDoTitle: String {
        if model.selectedTask?.status == .wontDo {
            return String(localized: "task.wontDo.reopen")
        }
        return String(localized: "task.wontDo")
    }

    /// File → Print… follows the surface the user is working in, not the selection: the
    /// detail pane prints its task, the list prints the current scope. The menu title
    /// says which one it will be before the user presses anything.
    private var printTarget: PrintTarget {
        PrintRouting.target(scope: PrintRouting.shared.scope) { id in
            model.tasks.contains { $0.id == id && !$0.isTrashed }
        }
    }

    private var printTitle: String {
        printTarget == .list
            ? VeyraL10n.text("print.list.action", en: "Print Task List…", zh: "打印任务列表…")
            : VeyraL10n.text("print.task", en: "Print Task…", zh: "打印任务…")
    }

    private func printFromMenu() {
        switch printTarget {
        case .task(let id):
            guard let task = model.tasks.first(where: { $0.id == id }) else {
                showingListPrintOptions = true
                return
            }
            TaskPrintJob.print(task: task, checklist: model.subtasks(of: task))
        case .list:
            showingListPrintOptions = true
        }
    }

    private func toggleSelectedWontDo() {
        guard let task = model.selectedTask else { return }
        model.setWontDo(task.status != .wontDo, for: task)
    }

    private var redoTitle: String {
        let prefix = String(localized: "edit.redo")
        if let name = model.undoStack.nextRedoName {
            return "\(prefix) \(name)"
        }
        return prefix
    }

    private var locale: Locale {
        switch language {
        case "en": Locale(identifier: "en")
        case "zh-Hans": Locale(identifier: "zh-Hans")
        default: Locale.autoupdatingCurrent
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(model)
                .modelContainer(model.container)
                .preferredColorScheme(colorScheme)
                .environment(\.locale, locale)
                .tint(VeyraTheme.accent)
                .background(MainWindowAccessor())
                .onAppear {
                    NotificationRouter.model = model
                    NotificationRouter.consumePending()
                    AppWindowPresenter.model = model
                    DockBadge.update(tasks: model.tasks)

                    // REQ-UX-001: the two Carbon hotkeys are owned by the app shell,
                    // not by a view, so they keep working when the main window is
                    // closed or another app is frontmost.
                    GlobalHotkeyService.shared.onQuickAdd = {
                        AppWindowPresenter.openQuickAdd()
                    }
                    GlobalHotkeyService.shared.onToggleMainWindow = {
                        AppWindowPresenter.toggleMainWindow()
                    }
                    GlobalHotkeyService.shared.onFailure = { failure in
                        AppWindowPresenter.showHotkeyFailure(failure)
                    }
                    GlobalHotkeyService.shared.start()
                }
                // REQ-IMP-001: `veyra://add?title=…` prefills Quick Add and
                // `veyra://task/<uuid>` opens a task. The scheme has to be registered
                // in the app's Info.plist for macOS to route a link here at all.
                .onOpenURL { url in
                    model.handle(url: url)
                }
                .sheet(isPresented: $showingListPrintOptions) {
                    TaskListPrintOptionSheet()
                        .environmentObject(model)
                }
                .task { await model.syncReminders() }
                .onChange(of: model.tasks.count) { _, _ in
                    DockBadge.update(tasks: model.tasks)
                }
                // Completing a task keeps the array count unchanged, so observe the
                // published array itself as well; the Dock badge must drop immediately.
                .onReceive(model.$tasks) { tasks in
                    DockBadge.update(tasks: tasks)
                }
                .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
                    DockBadge.update(tasks: model.tasks)
                }
                .onReceive(
                    NotificationCenter.default.publisher(for: NSNotification.Name.NSSystemTimeZoneDidChange)
                ) { _ in
                    DockBadge.update(tasks: model.tasks)
                }
                .onChange(of: badgeSource) { _, _ in
                    DockBadge.update(tasks: model.tasks)
                }
                .onChange(of: shortcutRevision) { _, _ in
                    GlobalHotkeyService.shared.refresh()
                }
                // The rail and the sidebar tree are owned by views that cannot be
                // modified in this workstream; publishing the model change makes
                // every @EnvironmentObject observer redraw with the new accent/type.
                .onChange(of: accent) { _, _ in
                    model.objectWillChange.send()
                }
                .onChange(of: fontSize) { _, _ in
                    model.objectWillChange.send()
                }
        }
        .defaultSize(width: 1200, height: 780)
        .commands {
            // REQ-TASK-013: ⌘Z / ⇧⌘Z must reach the app's own undo stack instead of the
            // responder chain (nothing in the UI is a first responder that can undo).
            CommandGroup(replacing: .undoRedo) {
                Button(undoTitle) {
                    model.undo()
                }
                .veyraShortcut("edit.undo", default: "cmd+z", revision: shortcutRevision)
                .disabled(!model.canUndo)

                Button(redoTitle) {
                    model.redo()
                }
                .veyraShortcut("edit.redo", default: "cmd+shift+z", revision: shortcutRevision)
                .disabled(!model.canRedo)
            }

            CommandGroup(replacing: .newItem) {
                Button("action.newTask") {
                    model.showingNewTask = true
                }
                .veyraShortcut("task.newTask", default: "cmd+n", revision: shortcutRevision)

                Button("toolbar.calendar") {
                    model.showingCalendar.toggle()
                }
                .veyraShortcut("global.toggleCalendar", default: "cmd+shift+c", revision: shortcutRevision)

                Button(wontDoTitle) {
                    toggleSelectedWontDo()
                }
                .veyraShortcut("task.wontDo", default: "cmd+shift+w", revision: shortcutRevision)
                .disabled(model.selectedTask == nil)

                Divider()

                Button("action.delete") {
                    model.deleteSelectedTask()
                }
                .veyraShortcut("task.deleteTask", default: "cmd+delete", revision: shortcutRevision)
                .disabled(model.selectedTask == nil)
            }

            // The stock "Toggle Sidebar" command hides the whole navigation column,
            // rail included. Replace it so the module rail always stays on screen and
            // only the list tree folds away (TickTick parity).
            CommandGroup(replacing: .sidebar) {
                Button("sidebar.toggleList") {
                    let key = "sidebar.listCollapsed"
                    UserDefaults.standard.set(
                        !UserDefaults.standard.bool(forKey: key),
                        forKey: key
                    )
                }
                .veyraShortcut("global.toggleSidebar", default: "cmd+shift+s", revision: shortcutRevision)
            }

            CommandGroup(after: .windowArrangement) {
                Button("mini.window.show") {
                    MiniWindowController.shared.show(model: model) {
                        AppWindowPresenter.showMainWindow()
                    }
                }
                .keyboardShortcut("m", modifiers: [.command, .shift])
            }

            CommandGroup(after: .sidebar) {
                Button("sidebar.inbox") { model.selection = .inbox }
                    .veyraShortcut("navigation.inbox", default: "cmd+1", revision: shortcutRevision)
                Button("sidebar.today") { model.selection = .today }
                    .veyraShortcut("navigation.today", default: "cmd+2", revision: shortcutRevision)
                Button("sidebar.upcoming") { model.selection = .upcoming }
                    .veyraShortcut("navigation.upcoming", default: "cmd+3", revision: shortcutRevision)
                Button("sidebar.all") { model.selection = .all }
                    .veyraShortcut("navigation.all", default: "cmd+4", revision: shortcutRevision)
            }

            // IMP-05: File → Print… (⌘P). The stock item is replaced so the menu has
            // exactly one Print command. The task-detail `…` menu keeps its own ⌘P;
            // both routes check the selected task first, so whichever one AppKit
            // dispatches to produces the same printout (detail context wins).
            CommandGroup(replacing: .printItem) {
                Button(printTitle) {
                    printFromMenu()
                }
                .keyboardShortcut("p", modifiers: .command)
            }

            CommandGroup(after: .textEditing) {
                Button("toolbar.search") {
                    model.showingCalendar = false
                    model.searchFocusRequest += 1
                }
                .veyraShortcut("global.search", default: "cmd+f", revision: shortcutRevision)
            }
        }

        Settings {
            SettingsView()
                .environmentObject(model)
                .preferredColorScheme(colorScheme)
                .environment(\.locale, locale)
        }

        // REQ-UX-001: the menu-bar icon is a peer scene, not a view inside the
        // WindowGroup. `MenuBarExtra` does not inherit the window environment, so
        // the model is passed explicitly and the panel degrades gracefully if the
        // scene is ever instantiated without one.
        MenuBarExtra("menubar.title", systemImage: "checklist") {
            MenuBarPanelView(model: model)
                .preferredColorScheme(colorScheme)
                .environment(\.locale, locale)
        }
        .menuBarExtraStyle(.window)
    }
}

// MARK: - Notification routing

@MainActor
enum NotificationRouter {
    static weak var model: AppModel?
    static var pendingTaskID: UUID?

    static func handle(taskID: UUID) {
        if let model {
            model.selectedTaskID = taskID
        } else {
            pendingTaskID = taskID
        }
    }

    static func consumePending() {
        guard let taskID = pendingTaskID else { return }
        pendingTaskID = nil
        model?.selectedTaskID = taskID
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        UNUserNotificationCenter.current().delegate = self
        // SwiftUI installs its own "Toggle Sidebar" command (action `toggleSidebar:`).
        // On this app it lands in the Help menu and hides the *whole* navigation
        // column — rail included — which breaks TickTick's "rail always visible"
        // behaviour. Our own command (⌘⇧S) only folds the list tree, so drop the
        // system one once the menu is built.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            Self.removeSystemSidebarToggle()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        GlobalHotkeyService.shared.stop()
    }

    /// REQ-UX-001: Dock right-click menu — New Task / Open Today / Quit.
    func applicationDockMenu(_ sender: NSApplication) -> NSMenu? {
        let menu = NSMenu()
        for entry in DockMenuEntry.allCases {
            let item = NSMenuItem(
                title: entry.title,
                action: #selector(dockMenuAction(_:)),
                keyEquivalent: entry.keyEquivalent
            )
            item.target = self
            item.representedObject = entry.rawValue
            item.image = NSImage(
                systemSymbolName: entry.systemImage,
                accessibilityDescription: entry.title
            )
            menu.addItem(item)
        }
        return menu
    }

    @objc private func dockMenuAction(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let entry = DockMenuEntry(rawValue: raw) else { return }
        switch entry {
        case .newTask:
            AppWindowPresenter.openQuickAdd()
        case .openToday:
            AppWindowPresenter.openToday()
        case .quit:
            NSApp.terminate(nil)
        }
    }

    private static func removeSystemSidebarToggle() {
        // 1) The menu command in the Help menu.
        let selector = NSSelectorFromString("toggleSidebar:")
        if let mainMenu = NSApp.mainMenu {
            for menu in mainMenu.items.compactMap(\.submenu) {
                for item in menu.items where item.action == selector {
                    menu.removeItem(item)
                }
            }
        }

        // 2) The toolbar item NavigationSplitView injects on its own. SwiftUI's
        //    `.toolbar(removing: .sidebarToggle)` only covers the command, not this
        //    item, so remove it from every window toolbar by identifier.
        let stockIdentifier = NSToolbarItem.Identifier(
            "com.apple.SwiftUI.navigationSplitView.toggleSidebar"
        )
        for window in NSApp.windows {
            guard let toolbar = window.toolbar else { continue }
            let indices = toolbar.items.indices.filter { index in
                let id = toolbar.items[index].itemIdentifier.rawValue
                // SwiftUI injects an empty "split view separator" pill into the
                // toolbar. It carries no action and reads as a stray circle next to
                // our controls, so drop it along with the stock sidebar toggle.
                return toolbar.items[index].itemIdentifier == stockIdentifier
                    || id.hasPrefix("com.apple.SwiftUI.splitViewSeparator")
            }
            for index in indices.reversed() {
                toolbar.removeItem(at: index)
            }
        }
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let userInfo = response.notification.request.content.userInfo
        guard let idString = userInfo["taskID"] as? String,
              let taskID = UUID(uuidString: idString) else { return }
        Task { @MainActor in
            NotificationRouter.handle(taskID: taskID)
        }
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
}
