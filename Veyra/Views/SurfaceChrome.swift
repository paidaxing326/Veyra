import Foundation

/// How much chrome a surface gets around its content.
///
/// TickTick is not uniformly four-pane: the list/detail screens keep a list tree and
/// an inspector, while the matrix, the board and the module pages are full-bleed —
/// the module rail plus the content, nothing else. Treating four panes as a global
/// rule squeezed the matrix into ~36% of the window (UIUX audit 2026-11-29, G1).
enum SurfaceChrome: String, Sendable, Equatable {
    /// rail + list tree + content + inspector
    case fourPane
    /// rail + content
    case fullBleed

    var showsSidebar: Bool { self == .fourPane }
    var showsInspector: Bool { self == .fourPane }
}

extension SidebarSelection {
    /// Surfaces that TickTick renders without a list tree or an inspector.
    var chrome: SurfaceChrome {
        switch self {
        case .matrix, .habit, .focus, .countdown, .summary, .notes, .templates,
             .archivedProjects:
            .fullBleed
        default:
            .fourPane
        }
    }
}

/// Resolves which panels are visible for a given app state.
///
/// Extracted from `ContentView` so the rule can be unit-tested without hosting the
/// split view: the audit's G1 gate is about *which panels exist*, not how they look.
struct ChromeComposition: Equatable {
    let showsSidebar: Bool
    let showsInspector: Bool
    /// The rail is never hidden — it survives both module switching and the manual
    /// list-tree collapse (M1.5 rail parity).
    let showsRail: Bool = true

    static func resolve(
        selection: SidebarSelection,
        showingTrash: Bool,
        showingCalendar: Bool,
        boardVisible: Bool,
        listCollapsed: Bool
    ) -> ChromeComposition {
        // The calendar owns its own left rail (mini-month + list filter), so the
        // list tree and the inspector would only duplicate it. TickTick renders the
        // calendar full-bleed: rail + calendar, nothing else.
        if showingCalendar {
            return ChromeComposition(showsSidebar: false, showsInspector: false)
        }
        // Trash is still a list: it keeps the tree and the inspector.
        if showingTrash {
            return ChromeComposition(showsSidebar: !listCollapsed, showsInspector: true)
        }
        // A board is full-bleed: it needs the horizontal room for its columns.
        if boardVisible, case .project = selection {
            return ChromeComposition(showsSidebar: false, showsInspector: false)
        }
        let chrome = selection.chrome
        return ChromeComposition(
            showsSidebar: chrome.showsSidebar && !listCollapsed,
            showsInspector: chrome.showsInspector
        )
    }
}

// MARK: - Sidebar structure

/// The sidebar's row set, declared once so it can be asserted.
///
/// TickTick's sidebar is a *navigation* surface, not a feature catalogue: three smart
/// rows above 清单, then the list tree, then filters and tags, then two terminal rows.
/// Veyra used to append a row for every capability it had (全部任务 / 明天 / 摘要 /
/// 笔记 / 已归档 / 已放弃), which at a one-task library turned the sidebar into
/// fifteen rows of chrome around a single item. The rows below are the contract.
enum SidebarStructure {
    /// The smart rows above 清单 — exactly TickTick's three, in order.
    static let smartRows: [SidebarSelection] = [.today, .upcoming, .inbox]

    /// The terminal rows pinned to the bottom, in order.
    static let terminalRows: [SidebarSelection] = [.completed, .wontDo]

    /// Capabilities TickTick does not surface as sidebar rows. They stay reachable
    /// (rail, ⌘-shortcuts, command palette) but must not add chrome to the tree.
    static let notInSidebar: [SidebarSelection] = [.all, .tomorrow, .summary]

    /// Rows the 清单 group owns below the folders and lists.
    static let listTreeTail: [SidebarSelection] = [.notes, .archivedProjects]
}
