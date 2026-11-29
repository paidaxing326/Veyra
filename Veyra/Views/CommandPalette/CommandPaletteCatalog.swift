import Foundation
import AppKit

// MARK: - Groups

/// Command domains in the order required by SPRINT_M16D §3.3.5.
enum CommandPaletteGroup: String, CaseIterable, Identifiable, Sendable {
    case task
    case list
    case navigation
    case view
    case module
    case data
    case window
    case help

    var id: String { rawValue }

    var titleKey: String { "palette.group.\(rawValue)" }

    var systemImage: String {
        switch self {
        case .task: "checklist"
        case .list: "folder"
        case .navigation: "safari"
        case .view: "square.grid.2x2"
        case .module: "square.grid.3x3"
        case .data: "externaldrive"
        case .window: "macwindow"
        case .help: "questionmark.circle"
        }
    }
}

// MARK: - Availability

/// Availability conditions from the command table. Kept as data (not a closure)
/// so `CommandCatalog` tests can assert every command's condition directly.
enum CommandAvailability: Sendable, Equatable {
    case always
    case needsTask
    case needsCompletedTask
    case needsOpenTask
    case needsList
    case needsListSurface
    case needsPrintableTasks

    var disabledReasonKey: String? {
        switch self {
        case .always: nil
        case .needsTask: "palette.disabled.needsTask"
        case .needsCompletedTask: "palette.disabled.needsCompletedTask"
        case .needsOpenTask: "palette.disabled.needsOpenTask"
        case .needsList: "palette.disabled.needsList"
        case .needsListSurface: "palette.disabled.needsListSurface"
        case .needsPrintableTasks: "palette.disabled.needsPrintableTasks"
        }
    }
}

// MARK: - Context

/// Availability snapshot plus every action the shell can perform.
///
/// The palette never owns an `AppModel`; the shell injects this value. Keeping the
/// availability data here means the same catalog can decide "is this command
/// enabled?" in a unit test without a view or a persistence stack.
struct CommandPaletteContext {
    // Availability snapshot
    var selectedTask: TaskItem? = nil
    var selectedList: ProjectItem? = nil
    var isListSurface: Bool = false
    var hasPrintableTasks: Bool = false

    // Actions
    var navigate: @MainActor (SidebarSelection) -> Void = { _ in }
    var openCalendar: @MainActor () -> Void = {}
    var openTrash: @MainActor () -> Void = {}
    var openSettings: @MainActor () -> Void = {}
    var searchTasks: @MainActor () -> Void = {}
    var toggleSidebar: @MainActor () -> Void = {}
    var sortBy: @MainActor () -> Void = {}
    var toggleAppearance: @MainActor () -> Void = {}
    var openWeeklyReview: @MainActor () -> Void = {}
    var newList: @MainActor () -> Void = {}
    var newFolder: @MainActor () -> Void = {}
    var renameList: @MainActor () -> Void = {}
    var archiveList: @MainActor () -> Void = {}

    var quickAdd: @MainActor () -> Void = {}
    var newTask: @MainActor () -> Void = {}
    var completeSelected: @MainActor () -> Void = {}
    var reopenSelected: @MainActor () -> Void = {}
    var abandonSelected: @MainActor () -> Void = {}
    var deleteSelected: @MainActor () -> Void = {}
    var duplicateSelected: @MainActor () -> Void = {}
    var togglePinSelected: @MainActor () -> Void = {}
    var moveSelectedToInbox: @MainActor () -> Void = {}
    var moveSelectedToToday: @MainActor () -> Void = {}
    var moveSelectedToTomorrow: @MainActor () -> Void = {}
    var toggleShowCompleted: @MainActor () -> Void = {}
    var print: @MainActor () -> Void = {}

    var export: @MainActor () -> Void = {}
    var importCSV: @MainActor () -> Void = {}
    var importICal: @MainActor () -> Void = {}
    var backup: @MainActor () -> Void = {}
    var restore: @MainActor () -> Void = {}
    var revealDataInFinder: @MainActor () -> Void = {}

    var toggleMainWindow: @MainActor () -> Void = {}
    var showMiniWindow: @MainActor () -> Void = {}
    var toggleCommandPalette: @MainActor () -> Void = {}
    var openShortcutsHelp: @MainActor () -> Void = {}
    var openAbout: @MainActor () -> Void = {}

    var undo: @MainActor () -> Void = {}
    var redo: @MainActor () -> Void = {}
    var setViewMode: @MainActor (TaskListMode) -> Void = { _ in }
    var setCalendarMode: @MainActor (CalendarMode) -> Void = { _ in }
    var setAppearance: @MainActor (AppearanceMode) -> Void = { _ in }

    // Kept for callers that used the earlier M1.6-E action names.
    var moveSelectedToList: @MainActor () -> Void = {}
    var addSubtaskToSelected: @MainActor () -> Void = {}
    var addTagToSelected: @MainActor () -> Void = {}
    var startFocus: @MainActor () -> Void = {}
    var saveSelectedAsTemplate: @MainActor () -> Void = {}
    var copyLinkToSelected: @MainActor () -> Void = {}
    var shareSelected: @MainActor () -> Void = {}
}

/// The sprint calls this `CommandContext`; keep both spellings so integration
/// code and acceptance tests can use the name they expect.
typealias CommandContext = CommandPaletteContext

// MARK: - Host actions

/// Requests the palette cannot satisfy with an `AppModel` alone.
///
/// `CommandPaletteContext.live(model:)` posts these on
/// `Notification.Name.veyraCommandPaletteHostAction` so the window shell can
/// react without the palette importing `ContentView`.
enum CommandPaletteHostAction {
    case quickAdd
    case newList
    case newFolder
    case renameList
    case archiveList
    case toggleSidebar
    case sortBy
    case openWeeklyReview
    case openTrash
    case moveSelectedToList
    case addSubtask
    case addTag
    case saveAsTemplate
    case share
    case print
    case export
    case importCSV
    case importICal
    case backup
    case restore
    case revealDataInFinder
    case toggleMainWindow
    case showMiniWindow
    case toggleCommandPalette
    case openShortcutsHelp
    case openAbout
    case setViewMode(TaskListMode)
    case setCalendarMode(CalendarMode)
}

extension Notification.Name {
    /// Posted by `CommandPaletteContext.live(model:)` for actions owned by the
    /// window shell (trash, view mode, list picker, data sheets, …).
    static let veyraCommandPaletteHostAction = Notification.Name(
        "veyra.commandPalette.hostAction"
    )
}

// MARK: - Item

/// One command row.
struct CommandPaletteItem: Identifiable {
    let id: String
    let titleKey: String
    let englishTitle: String
    let chineseTitle: String
    let systemImage: String
    let group: CommandPaletteGroup
    /// Identifier of a `ShortcutCatalog` entry, when the command has a shortcut.
    let shortcutID: String?
    let keywords: [String]
    let availability: CommandAvailability
    let action: @MainActor (CommandPaletteContext) -> Void

    /// Precomputed search fields. This is what keeps 10k filters under the 50ms
    /// budget: no string normalization happens inside the filter loop.
    let searchText: String
    let exactFields: [String]
    let wordStarts: [String]

    init(
        id: String,
        titleKey: String,
        englishTitle: String,
        chineseTitle: String,
        systemImage: String,
        group: CommandPaletteGroup,
        shortcutID: String? = nil,
        keywords: [String] = [],
        availability: CommandAvailability = .always,
        action: @escaping @MainActor (CommandPaletteContext) -> Void
    ) {
        self.id = id
        self.titleKey = titleKey
        self.englishTitle = englishTitle
        self.chineseTitle = chineseTitle
        self.systemImage = systemImage
        self.group = group
        self.shortcutID = shortcutID
        self.keywords = keywords
        self.availability = availability
        self.action = action

        let idTokens = Self.idTokens(id)
        let words = Self.words(in: [englishTitle, chineseTitle] + keywords + idTokens)
        self.exactFields = ([englishTitle, chineseTitle] + keywords + idTokens)
            .map(Self.normalized)
        self.wordStarts = words.map(Self.normalized)
        self.searchText = Self.normalized(
            ([englishTitle, chineseTitle] + keywords + idTokens + [group.rawValue, group.titleKey])
                .joined(separator: " ")
        )
    }

    /// `⌘⇧P`-style display string.
    ///
    /// A user override always wins. Otherwise the sprint's default is shown, even
    /// when an older `ShortcutCatalog` entry has a different default (the settings
    /// workstream will reconcile the two when it adds the new entries).
    var shortcutDisplayString: String? {
        if let shortcutID,
           let raw = UserDefaults.standard.string(forKey: SettingsKeys.shortcut(shortcutID)),
           let combo = ShortcutCombo(storage: raw) {
            return combo.displayString
        }
        if let defaultShortcut = CommandPaletteCatalog.defaultShortcuts[id],
           let combo = ShortcutCombo(storage: defaultShortcut) {
            return combo.displayString
        }
        if shortcutID == CommandPaletteCatalog.commandPaletteShortcutID {
            return CommandPaletteCatalog.commandPaletteShortcut.displayString
        }
        guard let shortcutID, let entry = ShortcutCatalog.entryByID[shortcutID] else { return nil }
        return ShortcutStore.combo(for: entry).displayString
    }

    var localizedTitle: String {
        VeyraPanelLocale.string(titleKey, fallback: englishTitle)
    }

    var disabledReasonKey: String? {
        availability.disabledReasonKey
    }

    func isAvailable(in context: CommandContext) -> Bool {
        switch availability {
        case .always:
            return true
        case .needsTask:
            return context.selectedTask != nil
        case .needsCompletedTask:
            return context.selectedTask?.isCompleted == true
        case .needsOpenTask:
            guard let task = context.selectedTask else { return false }
            return !task.isCompleted && task.status != .wontDo && !task.isTrashed
        case .needsList:
            return context.selectedList != nil
        case .needsListSurface:
            return context.isListSurface
        case .needsPrintableTasks:
            return context.hasPrintableTasks
        }
    }

    // MARK: - Search field helpers

    private static func normalized(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .lowercased()
    }

    private static func idTokens(_ id: String) -> [String] {
        id
            .split(whereSeparator: { $0 == "." || $0 == "_" })
            .flatMap { splitCamelCase(String($0)) }
    }

    private static func splitCamelCase(_ word: String) -> [String] {
        var result: [String] = []
        var current = ""
        for character in word {
            if character.isUppercase, !current.isEmpty {
                result.append(current)
                current = String(character).lowercased()
            } else {
                current.append(character)
            }
        }
        if !current.isEmpty { result.append(current) }
        return result
    }

    private static func words(in values: [String]) -> [String] {
        var result: [String] = []
        for value in values {
            result.append(
                contentsOf: value.split(whereSeparator: { $0.isWhitespace || $0.isPunctuation })
                    .map(String.init)
            )
        }
        return result
    }
}

// MARK: - Catalog

/// The complete command set, in display order.
///
/// SPRINT_M16D §3.3.5 lists 48 commands. The order below follows the table, and
/// every ID is stable so acceptance tests can assert against it.
enum CommandPaletteCatalog {
    /// The palette's own shortcut. It is intentionally *not* added to
    /// `ShortcutCatalog.entries` (that file belongs to the settings workstream), but
    /// `ShortcutStore` still reads a user override from
    /// `veyra.settings.shortcuts.global.commandPalette`.
    static let commandPaletteShortcutID = "global.commandPalette"
    static let commandPaletteShortcutEntry = ShortcutEntry(
        id: commandPaletteShortcutID,
        domain: .global,
        titleKey: "shortcut.global.commandPalette",
        defaultCombo: "cmd+shift+p"
    )

    static var commandPaletteShortcut: ShortcutCombo {
        ShortcutStore.combo(for: commandPaletteShortcutEntry)
    }

    /// Sprint §3.3.5 default shortcuts. Stored as canonical text so a user
    /// override in `ShortcutStore` can still win.
    static let defaultShortcuts: [String: String] = [
        "task.newTask": "cmd+n",
        "task.quickAdd": "cmd+shift+n",
        "task.complete": "space",
        "task.wontDo": "cmd+shift+w",
        "task.delete": "cmd+delete",
        "task.duplicate": "cmd+d",
        "list.showCompleted": "cmd+shift+h",
        "nav.today": "cmd+t",
        "nav.inbox": "cmd+1",
        "nav.upcoming": "cmd+3",
        "nav.all": "cmd+4",
        "nav.search": "cmd+f",
        "nav.calendar": "cmd+shift+c",
        "view.toggleSidebar": "cmd+shift+s",
        "view.printList": "cmd+p",
        "data.export": "shift+cmd+e",
        "data.backup": "cmd+shift+b",
        "window.main": "opt+cmd+v",
        "window.mini": "ctrl+cmd+m",
        "window.commandPalette": "cmd+shift+p",
        "window.settings": "cmd+,",
        "help.shortcuts": "cmd+shift+/"
    ]

    static let items: [CommandPaletteItem] = [
        // MARK: 任务 (11)

        .init(
            id: "task.newTask",
            titleKey: "palette.command.task.newTask",
            englishTitle: "New Task",
            chineseTitle: "新建任务",
            systemImage: "plus.circle",
            group: .task,
            shortcutID: "task.newTask",
            keywords: ["new", "create", "add", "task", "新建", "创建", "新增", "添加", "任务"]
        ) { $0.newTask() },

        .init(
            id: "task.quickAdd",
            titleKey: "palette.command.task.quickAdd",
            englishTitle: "Quick Add",
            chineseTitle: "快速添加",
            systemImage: "bolt.badge.plus",
            group: .task,
            keywords: ["quick", "add", "capture", "快速", "添加", "捕获"]
        ) { $0.quickAdd() },

        .init(
            id: "task.complete",
            titleKey: "palette.command.task.complete",
            englishTitle: "Complete Task",
            chineseTitle: "完成所选任务",
            systemImage: "checkmark.circle",
            group: .task,
            keywords: ["complete", "done", "finish", "selected", "完成", "选中", "任务"],
            availability: .needsTask
        ) { $0.completeSelected() },

        .init(
            id: "task.reopen",
            titleKey: "palette.command.task.reopen",
            englishTitle: "Reopen Task",
            chineseTitle: "重新打开所选任务",
            systemImage: "arrow.uturn.backward.circle",
            group: .task,
            keywords: ["reopen", "restore", "completed", "重新打开", "恢复", "已完成", "任务"],
            availability: .needsCompletedTask
        ) { $0.reopenSelected() },

        .init(
            id: "task.wontDo",
            titleKey: "palette.command.task.wontDo",
            englishTitle: "Won't Do",
            chineseTitle: "标记为“不做”",
            systemImage: "xmark.circle",
            group: .task,
            shortcutID: "task.wontDo",
            keywords: ["wont", "do", "abandon", "give", "up", "不做", "放弃", "任务"],
            availability: .needsOpenTask
        ) { $0.abandonSelected() },

        .init(
            id: "task.delete",
            titleKey: "palette.command.task.delete",
            englishTitle: "Delete Task",
            chineseTitle: "删除所选任务",
            systemImage: "trash",
            group: .task,
            shortcutID: "task.deleteTask",
            keywords: ["delete", "remove", "trash", "删除", "移除", "回收站", "任务"],
            availability: .needsTask
        ) { $0.deleteSelected() },

        .init(
            id: "task.duplicate",
            titleKey: "palette.command.task.duplicate",
            englishTitle: "Duplicate Task",
            chineseTitle: "复制所选任务",
            systemImage: "plus.square.on.square",
            group: .task,
            keywords: ["duplicate", "copy", "clone", "复制", "副本", "任务"],
            availability: .needsTask
        ) { $0.duplicateSelected() },

        .init(
            id: "task.pin",
            titleKey: "palette.command.task.pin",
            englishTitle: "Pin Task",
            chineseTitle: "置顶/取消置顶",
            systemImage: "pin",
            group: .task,
            keywords: ["pin", "unpin", "sticky", "置顶", "取消置顶", "任务"],
            availability: .needsTask
        ) { $0.togglePinSelected() },

        .init(
            id: "task.moveToInbox",
            titleKey: "palette.command.task.moveToInbox",
            englishTitle: "Move to Inbox",
            chineseTitle: "移到收件箱",
            systemImage: "tray.and.arrow.down",
            group: .task,
            keywords: ["move", "inbox", "收件箱", "移动", "任务"],
            availability: .needsTask
        ) { $0.moveSelectedToInbox() },

        .init(
            id: "task.moveToToday",
            titleKey: "palette.command.task.moveToToday",
            englishTitle: "Due Today",
            chineseTitle: "今天到期",
            systemImage: "sun.max",
            group: .task,
            keywords: ["due", "today", "今天", "到期", "任务"],
            availability: .needsTask
        ) { $0.moveSelectedToToday() },

        .init(
            id: "task.moveToTomorrow",
            titleKey: "palette.command.task.moveToTomorrow",
            englishTitle: "Due Tomorrow",
            chineseTitle: "明天到期",
            systemImage: "calendar.badge.clock",
            group: .task,
            keywords: ["due", "tomorrow", "明天", "到期", "任务"],
            availability: .needsTask
        ) { $0.moveSelectedToTomorrow() },

        // MARK: 清单 (5)

        .init(
            id: "list.new",
            titleKey: "palette.command.list.new",
            englishTitle: "New List…",
            chineseTitle: "新建清单…",
            systemImage: "folder.badge.plus",
            group: .list,
            keywords: ["new", "list", "新建", "清单", "列表"]
        ) { $0.newList() },

        .init(
            id: "list.newFolder",
            titleKey: "palette.command.list.newFolder",
            englishTitle: "New Folder…",
            chineseTitle: "新建文件夹…",
            systemImage: "folder.badge.plus",
            group: .list,
            keywords: ["new", "folder", "group", "新建", "文件夹", "分组"]
        ) { $0.newFolder() },

        .init(
            id: "list.rename",
            titleKey: "palette.command.list.rename",
            englishTitle: "Rename List…",
            chineseTitle: "重命名当前清单…",
            systemImage: "pencil.and.list.clipboard",
            group: .list,
            keywords: ["rename", "list", "重命名", "清单", "列表"],
            availability: .needsList
        ) { $0.renameList() },

        .init(
            id: "list.archive",
            titleKey: "palette.command.list.archive",
            englishTitle: "Archive List",
            chineseTitle: "归档当前清单",
            systemImage: "archivebox",
            group: .list,
            keywords: ["archive", "list", "归档", "清单", "列表"],
            availability: .needsList
        ) { $0.archiveList() },

        .init(
            id: "list.showCompleted",
            titleKey: "palette.command.list.showCompleted",
            englishTitle: "Show Completed",
            chineseTitle: "显示/隐藏已完成",
            systemImage: "checkmark.circle.badge.xmark",
            group: .list,
            keywords: ["show", "hide", "completed", "显示", "隐藏", "已完成"],
            availability: .always
        ) { $0.toggleShowCompleted() },

        // MARK: 导航 (8)

        .init(
            id: "nav.today",
            titleKey: "palette.command.nav.today",
            englishTitle: "Go to Today",
            chineseTitle: "前往今天",
            systemImage: "sun.max",
            group: .navigation,
            shortcutID: "navigation.today",
            keywords: ["go", "today", "今天", "前往", "导航"]
        ) { $0.navigate(.today) },

        .init(
            id: "nav.inbox",
            titleKey: "palette.command.nav.inbox",
            englishTitle: "Inbox",
            chineseTitle: "收件箱",
            systemImage: "tray",
            group: .navigation,
            shortcutID: "navigation.inbox",
            keywords: ["inbox", "收件箱", "导航", "前往"]
        ) { $0.navigate(.inbox) },

        .init(
            id: "nav.upcoming",
            titleKey: "palette.command.nav.upcoming",
            englishTitle: "Next 7 Days",
            chineseTitle: "未来 7 天",
            systemImage: "calendar.badge.clock",
            group: .navigation,
            shortcutID: "navigation.upcoming",
            keywords: ["next", "seven", "7", "days", "upcoming", "未来", "7天", "七天", "导航"]
        ) { $0.navigate(.upcoming) },

        .init(
            id: "nav.all",
            titleKey: "palette.command.nav.all",
            englishTitle: "All Tasks",
            chineseTitle: "全部任务",
            systemImage: "tray.full",
            group: .navigation,
            shortcutID: "navigation.all",
            keywords: ["all", "tasks", "全部", "所有", "任务", "导航"]
        ) { $0.navigate(.all) },

        .init(
            id: "nav.completed",
            titleKey: "palette.command.nav.completed",
            englishTitle: "Completed",
            chineseTitle: "已完成",
            systemImage: "checkmark.circle",
            group: .navigation,
            keywords: ["completed", "done", "已完成", "完成", "导航"]
        ) { $0.navigate(.completed) },

        .init(
            id: "nav.trash",
            titleKey: "palette.command.nav.trash",
            englishTitle: "Trash",
            chineseTitle: "垃圾桶",
            systemImage: "trash",
            group: .navigation,
            keywords: ["trash", "deleted", "垃圾桶", "回收站", "已删除", "导航"]
        ) { $0.openTrash() },

        .init(
            id: "nav.search",
            titleKey: "palette.command.nav.search",
            englishTitle: "Search Tasks…",
            chineseTitle: "搜索任务…",
            systemImage: "magnifyingglass",
            group: .navigation,
            keywords: ["search", "find", "搜索", "查找", "导航"]
        ) { $0.searchTasks() },

        .init(
            id: "nav.calendar",
            titleKey: "palette.command.nav.calendar",
            englishTitle: "Calendar",
            chineseTitle: "日历",
            systemImage: "calendar",
            group: .navigation,
            keywords: ["calendar", "schedule", "日历", "日程", "导航"]
        ) { $0.openCalendar() },

        // MARK: 视图 (4)

        .init(
            id: "view.toggleSidebar",
            titleKey: "palette.command.view.toggleSidebar",
            englishTitle: "Toggle Sidebar",
            chineseTitle: "显示/隐藏侧边栏",
            systemImage: "sidebar.leading",
            group: .view,
            shortcutID: "global.toggleSidebar",
            keywords: ["toggle", "sidebar", "show", "hide", "侧边栏", "显示", "隐藏", "视图"]
        ) { $0.toggleSidebar() },

        .init(
            id: "view.sortBy",
            titleKey: "palette.command.view.sortBy",
            englishTitle: "Sort By…",
            chineseTitle: "排序方式…",
            systemImage: "arrow.up.arrow.down",
            group: .view,
            keywords: ["sort", "order", "排序", "顺序", "视图"],
            availability: .needsListSurface
        ) { $0.sortBy() },

        .init(
            id: "view.printList",
            titleKey: "palette.command.view.printList",
            englishTitle: "Print Task List…",
            chineseTitle: "打印任务列表…",
            systemImage: "printer",
            group: .view,
            shortcutID: "view.print",
            keywords: ["print", "list", "打印", "列表", "视图"],
            availability: .needsPrintableTasks
        ) { $0.print() },

        .init(
            id: "view.appearance",
            titleKey: "palette.command.view.appearance",
            englishTitle: "Toggle Appearance",
            chineseTitle: "切换浅色/深色",
            systemImage: "circle.lefthalf.filled",
            group: .view,
            keywords: ["toggle", "appearance", "light", "dark", "theme", "外观", "浅色", "深色", "主题", "视图"]
        ) { $0.toggleAppearance() },

        // MARK: 模块 (8)

        .init(
            id: "module.notes",
            titleKey: "palette.command.module.notes",
            englishTitle: "Open Notes",
            chineseTitle: "打开笔记",
            systemImage: "note.text",
            group: .module,
            keywords: ["open", "notes", "note", "打开", "笔记", "模块"]
        ) { $0.navigate(.notes) },

        .init(
            id: "module.templates",
            titleKey: "palette.command.module.templates",
            englishTitle: "Manage Templates",
            chineseTitle: "管理模板",
            systemImage: "doc.badge.gearshape",
            group: .module,
            keywords: ["manage", "templates", "template", "管理", "模板", "模块"]
        ) { $0.navigate(.templates) },

        .init(
            id: "module.matrix",
            titleKey: "palette.command.module.matrix",
            englishTitle: "Eisenhower Matrix",
            chineseTitle: "四象限",
            systemImage: "square.grid.3x3",
            group: .module,
            keywords: ["eisenhower", "matrix", "quadrant", "四象限", "矩阵", "模块"]
        ) { $0.navigate(.matrix) },

        .init(
            id: "module.habits",
            titleKey: "palette.command.module.habits",
            englishTitle: "Habits",
            chineseTitle: "习惯",
            systemImage: "repeat",
            group: .module,
            keywords: ["habits", "habit", "checkin", "习惯", "打卡", "模块"]
        ) { $0.navigate(.habit) },

        .init(
            id: "module.focus",
            titleKey: "palette.command.module.focus",
            englishTitle: "Focus",
            chineseTitle: "专注",
            systemImage: "timer",
            group: .module,
            keywords: ["focus", "pomodoro", "专注", "番茄", "模块"]
        ) { $0.navigate(.focus) },

        .init(
            id: "module.countdown",
            titleKey: "palette.command.module.countdown",
            englishTitle: "Countdown",
            chineseTitle: "倒数日",
            systemImage: "hourglass",
            group: .module,
            keywords: ["countdown", "倒数", "倒计时", "模块"]
        ) { $0.navigate(.countdown) },

        .init(
            id: "module.summary",
            titleKey: "palette.command.module.summary",
            englishTitle: "Summary",
            chineseTitle: "摘要",
            systemImage: "chart.bar.doc.horizontal",
            group: .module,
            keywords: ["summary", "digest", "摘要", "总结", "模块"]
        ) { $0.navigate(.summary) },

        .init(
            id: "module.weeklyReview",
            titleKey: "palette.command.module.weeklyReview",
            englishTitle: "Weekly Review",
            chineseTitle: "每周回顾",
            systemImage: "calendar.badge.checkmark",
            group: .module,
            keywords: ["weekly", "review", "每周", "回顾", "模块"]
        ) { $0.openWeeklyReview() },

        // MARK: 数据 (6)

        .init(
            id: "data.export",
            titleKey: "palette.command.data.export",
            englishTitle: "Export Tasks…",
            chineseTitle: "导出任务…",
            systemImage: "square.and.arrow.up",
            group: .data,
            keywords: ["export", "csv", "markdown", "导出", "任务", "数据"]
        ) { $0.export() },

        .init(
            id: "data.importCSV",
            titleKey: "palette.command.data.importCSV",
            englishTitle: "Import CSV…",
            chineseTitle: "导入 CSV…",
            systemImage: "square.and.arrow.down",
            group: .data,
            keywords: ["import", "csv", "导入", "数据"]
        ) { $0.importCSV() },

        .init(
            id: "data.importICal",
            titleKey: "palette.command.data.importICal",
            englishTitle: "Import iCal…",
            chineseTitle: "导入 iCal…",
            systemImage: "calendar.badge.plus",
            group: .data,
            keywords: ["import", "ical", "calendar", "导入", "日历", "数据"]
        ) { $0.importICal() },

        .init(
            id: "data.backup",
            titleKey: "palette.command.data.backup",
            englishTitle: "Back Up Now…",
            chineseTitle: "立即备份…",
            systemImage: "externaldrive.badge.timemachine",
            group: .data,
            keywords: ["backup", "back", "up", "备份", "数据"]
        ) { $0.backup() },

        .init(
            id: "data.restore",
            titleKey: "palette.command.data.restore",
            englishTitle: "Restore from Backup…",
            chineseTitle: "从备份恢复…",
            systemImage: "arrow.counterclockwise.circle",
            group: .data,
            keywords: ["restore", "backup", "恢复", "从备份恢复", "数据"]
        ) { $0.restore() },

        .init(
            id: "data.reveal",
            titleKey: "palette.command.data.reveal",
            englishTitle: "Reveal Data in Finder",
            chineseTitle: "在 Finder 中显示数据",
            systemImage: "folder",
            group: .data,
            keywords: ["reveal", "finder", "data", "显示", "数据", "文件夹"]
        ) { $0.revealDataInFinder() },

        // MARK: 窗口 (4)

        .init(
            id: "window.main",
            titleKey: "palette.command.window.main",
            englishTitle: "Toggle Main Window",
            chineseTitle: "显示/隐藏主窗口",
            systemImage: "macwindow",
            group: .window,
            keywords: ["toggle", "main", "window", "show", "hide", "主窗口", "显示", "隐藏"]
        ) { $0.toggleMainWindow() },

        .init(
            id: "window.mini",
            titleKey: "palette.command.window.mini",
            englishTitle: "Show Mini Window",
            chineseTitle: "显示 Mini 窗口",
            systemImage: "rectangle.in.rectangle",
            group: .window,
            keywords: ["show", "mini", "window", "显示", "小窗", "窗口"]
        ) { $0.showMiniWindow() },

        .init(
            id: "window.commandPalette",
            titleKey: "palette.command.window.commandPalette",
            englishTitle: "Command Palette",
            chineseTitle: "命令面板",
            systemImage: "command.square",
            group: .window,
            shortcutID: "global.commandPalette",
            keywords: ["command", "palette", "命令", "面板", "窗口"]
        ) { $0.toggleCommandPalette() },

        .init(
            id: "window.settings",
            titleKey: "palette.command.window.settings",
            englishTitle: "Settings…",
            chineseTitle: "设置…",
            systemImage: "gearshape",
            group: .window,
            keywords: ["settings", "preferences", "设置", "偏好", "窗口"]
        ) { $0.openSettings() },

        // MARK: 帮助 (2)

        .init(
            id: "help.shortcuts",
            titleKey: "palette.command.help.shortcuts",
            englishTitle: "Keyboard Shortcuts",
            chineseTitle: "键盘快捷键",
            systemImage: "keyboard",
            group: .help,
            keywords: ["keyboard", "shortcuts", "help", "快捷键", "键盘", "帮助"]
        ) { $0.openShortcutsHelp() },

        .init(
            id: "help.about",
            titleKey: "palette.command.help.about",
            englishTitle: "About Veyra",
            chineseTitle: "关于 Veyra",
            systemImage: "info.circle",
            group: .help,
            keywords: ["about", "info", "关于", "帮助"]
        ) { $0.openAbout() }
    ]

    static var all: [CommandPaletteItem] { items }

    static func items(in group: CommandPaletteGroup) -> [CommandPaletteItem] {
        items.filter { $0.group == group }
    }

    static func item(id: String) -> CommandPaletteItem? {
        items.first { $0.id == id }
    }
}

/// Sprint naming: `CommandCatalog` is the unique command list.
typealias CommandCatalog = CommandPaletteCatalog

// MARK: - Live context

extension CommandPaletteContext {
    /// Builds the production context from the app model.
    ///
    /// Model-backed actions are wired directly. Actions that belong to the window
    /// shell (trash, list picker, data sheets, view-mode switches) are posted as
    /// `CommandPaletteHostAction` notifications so the host can implement them
    /// without the palette importing `ContentView`.
    @MainActor
    static func live(model: AppModel) -> CommandPaletteContext {
        func host(_ action: CommandPaletteHostAction) {
            NotificationCenter.default.post(
                name: .veyraCommandPaletteHostAction,
                object: action
            )
        }

        var context = CommandPaletteContext(
            selectedTask: model.selectedTask,
            selectedList: Self.currentList(in: model),
            isListSurface: Self.isListSurface(model.selection),
            hasPrintableTasks: !model.filteredTasks.isEmpty
        )

        context.navigate = { [weak model] selection in
            model?.selection = selection
            model?.showingCalendar = false
        }
        context.openCalendar = { [weak model] in
            model?.selection = .today
            model?.showingCalendar = true
        }
        context.openTrash = { host(.openTrash) }
        context.openSettings = {
            NSApp.activate(ignoringOtherApps: true)
            if !NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil) {
                NSApp.sendAction(Selector(("showPreferencesWindow:")), to: nil, from: nil)
            }
        }
        context.searchTasks = { [weak model] in
            model?.showingCalendar = false
            model?.searchFocusRequest += 1
        }
        context.toggleSidebar = { host(.toggleSidebar) }
        context.sortBy = { host(.sortBy) }
        context.toggleAppearance = {
            let current = SettingsStore.appearance
            let next: AppearanceMode
            switch current {
            case "light": next = .dark
            case "dark": next = .system
            default: next = .light
            }
            UserDefaults.standard.set(next.rawValue, forKey: SettingsKeys.appearance)
        }
        context.openWeeklyReview = { host(.openWeeklyReview) }
        context.newList = { host(.newList) }
        context.newFolder = { host(.newFolder) }
        context.renameList = { host(.renameList) }
        context.archiveList = { host(.archiveList) }

        context.quickAdd = { host(.quickAdd) }
        context.newTask = { [weak model] in model?.showingNewTask = true }
        context.completeSelected = { [weak model] in model?.toggleSelectedTask() }
        context.reopenSelected = { [weak model] in
            guard let task = model?.selectedTask else { return }
            model?.updateTask(task, name: "Reopen task") { $0.status = .normal }
        }
        context.abandonSelected = { [weak model] in
            guard let task = model?.selectedTask else { return }
            model?.setWontDo(task.status != .wontDo, for: task)
        }
        context.deleteSelected = { [weak model] in
            guard let task = model?.selectedTask else { return }
            model?.requestDelete(task)
        }
        context.duplicateSelected = { [weak model] in
            guard let model, let task = model.selectedTask else { return }
            model.addTask(
                title: task.title,
                notes: task.notes,
                dueDate: task.dueDate,
                startDate: task.startDate,
                isAllDay: task.isAllDay,
                priority: task.priority,
                projectID: task.projectID,
                tags: task.tags,
                recurrence: task.recurrenceRule,
                reminderMinutesBefore: task.reminderMinutesBefore,
                sectionID: task.sectionID,
                kind: task.kind,
                reminderOffsets: task.reminderOffsets
            )
        }
        context.togglePinSelected = { [weak model] in
            guard let task = model?.selectedTask else { return }
            model?.updateTask(task, name: "Pin task") { $0.isPinned.toggle() }
        }
        context.moveSelectedToInbox = { [weak model] in
            guard let task = model?.selectedTask else { return }
            model?.moveTask(task, toProjectID: nil)
        }
        context.moveSelectedToToday = { [weak model] in
            guard let task = model?.selectedTask else { return }
            let due = Calendar.current.startOfDay(for: .now)
            model?.updateTask(task, name: "Due today") {
                $0.dueDate = due
                $0.isAllDay = true
            }
        }
        context.moveSelectedToTomorrow = { [weak model] in
            guard let task = model?.selectedTask else { return }
            let due = Calendar.current.date(byAdding: .day, value: 1, to: .now) ?? .now
            let start = Calendar.current.startOfDay(for: due)
            model?.updateTask(task, name: "Due tomorrow") {
                $0.dueDate = start
                $0.isAllDay = true
            }
        }
        context.toggleShowCompleted = { [weak model] in model?.showCompleted.toggle() }
        context.print = { host(.print) }

        context.export = { host(.export) }
        context.importCSV = { host(.importCSV) }
        context.importICal = { host(.importICal) }
        context.backup = { host(.backup) }
        context.restore = { host(.restore) }
        context.revealDataInFinder = { host(.revealDataInFinder) }

        context.toggleMainWindow = { host(.toggleMainWindow) }
        context.showMiniWindow = { host(.showMiniWindow) }
        context.toggleCommandPalette = { host(.toggleCommandPalette) }
        context.openShortcutsHelp = { host(.openShortcutsHelp) }
        context.openAbout = { host(.openAbout) }

        context.undo = { [weak model] in model?.undo() }
        context.redo = { [weak model] in model?.redo() }
        context.setViewMode = { host(.setViewMode($0)) }
        context.setCalendarMode = { host(.setCalendarMode($0)) }
        context.setAppearance = { mode in
            UserDefaults.standard.set(mode.rawValue, forKey: SettingsKeys.appearance)
        }

        context.moveSelectedToList = { host(.moveSelectedToList) }
        context.addSubtaskToSelected = { host(.addSubtask) }
        context.addTagToSelected = { host(.addTag) }
        context.startFocus = { [weak model] in
            guard let task = model?.selectedTask else { return }
            TaskDetailActions.startFocus(on: task)
        }
        context.saveSelectedAsTemplate = { host(.saveAsTemplate) }
        context.copyLinkToSelected = { [weak model] in
            guard let task = model?.selectedTask else { return }
            TaskDetailActions.copyLink(for: task)
        }
        context.shareSelected = { host(.share) }

        return context
    }

    @MainActor
    private static func currentList(in model: AppModel) -> ProjectItem? {
        if case .project(let id) = model.selection {
            return model.projects.first { $0.id == id }
        }
        return nil
    }

    @MainActor
    private static func isListSurface(_ selection: SidebarSelection) -> Bool {
        switch selection {
        case .inbox, .today, .tomorrow, .upcoming, .all, .completed, .project, .tag, .filter:
            return true
        default:
            return false
        }
    }
}
