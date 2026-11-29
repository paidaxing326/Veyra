import SwiftUI
import AppKit

// MARK: - Model

/// A detached snapshot of one task shown in the Mini window.
///
/// The mini window intentionally does not hold SwiftData models: the host maps
/// `TaskItem` into this value type, so the view can be previewed and unit-tested
/// without a model container.
struct MiniWindowTask: Identifiable, Equatable, Sendable {
    var id: UUID
    var title: String
    var isCompleted: Bool
    var completedAt: Date?
    var dueDate: Date?
    var isAllDay: Bool
    var listName: String?
    var priority: Int
    var sortOrder: Int

    init(
        id: UUID = UUID(),
        title: String,
        isCompleted: Bool = false,
        completedAt: Date? = nil,
        dueDate: Date? = nil,
        isAllDay: Bool = false,
        listName: String? = nil,
        priority: Int = 0,
        sortOrder: Int = 0
    ) {
        self.id = id
        self.title = title
        self.isCompleted = isCompleted
        self.completedAt = completedAt
        self.dueDate = dueDate
        self.isAllDay = isAllDay
        self.listName = listName
        self.priority = priority
        self.sortOrder = sortOrder
    }

    /// Maps a persisted task into the mini-window snapshot.
    @MainActor
    init(task: TaskItem, listName: String? = nil) {
        self.init(
            id: task.id,
            title: task.title,
            isCompleted: task.isCompleted,
            completedAt: task.completedAt,
            dueDate: task.dueDate,
            isAllDay: task.isAllDay,
            listName: listName,
            priority: task.priority,
            sortOrder: task.sortOrder
        )
    }
}

extension MiniWindowTask {
    /// Maps the active task list into mini-window snapshots.
    ///
    /// Trashed tasks are excluded here so the host does not have to remember the
    /// rule. The list name is resolved through `AppModel.listName(of:)` so the row
    /// can show "Inbox" / "Work" without another lookup at render time.
    @MainActor
    static func snapshots(from model: AppModel) -> [MiniWindowTask] {
        model.tasks
            .filter { !$0.isTrashed }
            .map { MiniWindowTask(task: $0, listName: model.listName(of: $0)) }
    }
}

// MARK: - Grouping

/// A section of the mini-window list.
struct MiniWindowSection: Identifiable, Equatable {
    enum Kind: String, CaseIterable, Sendable {
        case overdue
        case allDay
        case timed
    }

    let kind: Kind
    let tasks: [MiniWindowTask]

    var id: String { kind.rawValue }

    var titleKey: String { "mini.section.\(kind.rawValue)" }
}

/// The "today" filter required by SPRINT_M16D §3.4.3.
///
/// Active tasks due before the end of today, split into Overdue / All Day /
/// Timed. Completed tasks are excluded, so checking a row removes it from the
/// list (after the 120ms animation in the view).
enum MiniWindowTodayFilter {
    static func sections(
        for tasks: [MiniWindowTask],
        now: Date = .now,
        calendar: Calendar = .current
    ) -> [MiniWindowSection] {
        let start = calendar.startOfDay(for: now)
        let end = calendar.date(byAdding: .day, value: 1, to: start)
            ?? start.addingTimeInterval(24 * 60 * 60)

        var overdue: [MiniWindowTask] = []
        var allDay: [MiniWindowTask] = []
        var timed: [MiniWindowTask] = []

        for task in tasks where !task.isCompleted {
            guard let due = task.dueDate else { continue }

            if due < start {
                overdue.append(task)
            } else if due < end {
                if task.isAllDay {
                    allDay.append(task)
                } else {
                    timed.append(task)
                }
            }
        }

        overdue.sort(by: dueThenPriority)
        allDay.sort(by: dueThenPriority)
        timed.sort(by: dueThenPriority)

        return [
            MiniWindowSection(kind: .overdue, tasks: overdue),
            MiniWindowSection(kind: .allDay, tasks: allDay),
            MiniWindowSection(kind: .timed, tasks: timed)
        ].filter { !$0.tasks.isEmpty }
    }

    private static func dueThenPriority(
        _ lhs: MiniWindowTask,
        _ rhs: MiniWindowTask
    ) -> Bool {
        let lhsDue = lhs.dueDate ?? .distantPast
        let rhsDue = rhs.dueDate ?? .distantPast
        if lhsDue != rhsDue { return lhsDue < rhsDue }
        if lhs.priority != rhs.priority { return lhs.priority > rhs.priority }
        if lhs.sortOrder != rhs.sortOrder { return lhs.sortOrder < rhs.sortOrder }
        return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
    }
}

/// Older name kept for callers that used the pre-sprint spelling.
typealias MiniWindowGrouper = MiniWindowTodayFilter

// MARK: - State

/// Pure state for the mini window: task list, pin flag and the quick-add draft.
struct MiniWindowState: Equatable {
    var tasks: [MiniWindowTask]
    var isPinned: Bool
    var quickAddText: String

    init(
        tasks: [MiniWindowTask] = [],
        isPinned: Bool = true,
        quickAddText: String = ""
    ) {
        self.tasks = tasks
        self.isPinned = isPinned
        self.quickAddText = quickAddText
    }

    var sections: [MiniWindowSection] {
        MiniWindowTodayFilter.sections(for: tasks)
    }

    /// Flips completion for the matching task and returns its id, or `nil` when
    /// the task is no longer in the list.
    @discardableResult
    mutating func toggleCompletion(for id: UUID) -> UUID? {
        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return nil }
        tasks[index].isCompleted.toggle()
        tasks[index].completedAt = tasks[index].isCompleted ? .now : nil
        return id
    }

    @discardableResult
    mutating func togglePinned() -> Bool {
        isPinned.toggle()
        return isPinned
    }

    /// Validates and clears the quick-add draft, returning the title to create.
    mutating func submitQuickAdd() -> String? {
        let trimmed = quickAddText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        quickAddText = ""
        return trimmed
    }
}

// MARK: - Pin policy

/// Kept separate from the view so the window-level decision is testable.
enum MiniWindowPinPolicy {
    static func windowLevel(isPinned: Bool) -> NSWindow.Level {
        isPinned ? .floating : .normal
    }

    static func symbol(isPinned: Bool) -> String {
        isPinned ? "pin.fill" : "pin"
    }

    static func titleKey(isPinned: Bool) -> String {
        isPinned ? "mini.unpin" : "mini.pin"
    }
}

// MARK: - Placement

/// Frame memory and screen clamping for the mini window.
enum MiniWindowPlacement {
    static let frameKey = "veyra.miniWindow.frame"
    static let size = NSSize(width: 280, height: 420)
    static let defaultMargin: CGFloat = 16

    static func defaultFrame(on screen: NSScreen) -> NSRect {
        let visible = screen.visibleFrame
        return NSRect(
            x: visible.maxX - size.width - defaultMargin,
            y: visible.maxY - size.height - defaultMargin,
            width: size.width,
            height: size.height
        )
    }

    static func resolvedFrame(
        defaults: UserDefaults = .standard,
        screens: [NSScreen]
    ) -> NSRect {
        if let raw = defaults.string(forKey: frameKey) {
            var frame = NSRectFromString(raw)
            frame.size = size
            if frame.width > 0, frame.height > 0,
               screens.contains(where: { $0.frame.intersects(frame) }) {
                return clamp(frame, to: screens)
            }
        }

        // §3.4.2: the default is the main screen's top-right corner. A remembered
        // frame takes precedence (and is clamped) above.
        let screen = NSScreen.main ?? screens.first
        guard let screen else {
            return NSRect(origin: .zero, size: size)
        }
        return defaultFrame(on: screen)
    }

    static func clamp(_ frame: NSRect, to screens: [NSScreen]) -> NSRect {
        guard let screen = screens.first(where: { $0.frame.intersects(frame) })
            ?? screens.first
            ?? NSScreen.main else {
            return frame
        }

        let visible = screen.visibleFrame
        let x = min(max(frame.minX, visible.minX), max(visible.minX, visible.maxX - frame.width))
        let y = min(max(frame.minY, visible.minY), max(visible.minY, visible.maxY - frame.height))
        return NSRect(x: x, y: y, width: frame.width, height: frame.height)
    }

    static func save(_ frame: NSRect, defaults: UserDefaults = .standard) {
        defaults.set(NSStringFromRect(frame), forKey: frameKey)
    }
}

// MARK: - Window level accessor

/// Applies the pin state to the hosting `NSWindow`.
private struct MiniWindowLevelAccessor: NSViewRepresentable {
    let isPinned: Bool

    func makeNSView(context: Context) -> MiniWindowLevelView {
        let view = MiniWindowLevelView()
        view.isPinned = isPinned
        return view
    }

    func updateNSView(_ nsView: MiniWindowLevelView, context: Context) {
        nsView.isPinned = isPinned
    }
}

private final class MiniWindowLevelView: NSView {
    var isPinned = true {
        didSet { apply() }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        apply()
    }

    private func apply() {
        window?.level = MiniWindowPinPolicy.windowLevel(isPinned: isPinned)
    }
}

// MARK: - View

/// The 280×420 floating "today" window.
///
/// The scene itself is owned by the app shell: either a `Window("Veyra Mini",
/// id: "veyra.mini")` scene with `MiniWindowHost`, or `MiniWindowController.shared`
/// for the exact `NSPanel` behavior in §3.4.2.
struct MiniWindowView: View {
    let tasks: [MiniWindowTask]
    let onToggleComplete: (UUID) -> Void
    let onOpenTask: (UUID) -> Void
    let onQuickAdd: (String) -> Void
    let onClose: () -> Void
    let onOpenMainWindow: () -> Void

    @State private var state: MiniWindowState
    @State private var removingIDs: Set<UUID> = []
    @FocusState private var quickAddFocused: Bool
    @AppStorage("veyra.miniWindow.alwaysOnTop") private var alwaysOnTop = true

    init(
        tasks: [MiniWindowTask] = [],
        onToggleComplete: @escaping (UUID) -> Void = { _ in },
        onOpenTask: @escaping (UUID) -> Void = { _ in },
        onQuickAdd: @escaping (String) -> Void = { _ in },
        onClose: @escaping () -> Void = {},
        onOpenMainWindow: @escaping () -> Void = {}
    ) {
        self.tasks = tasks
        self.onToggleComplete = onToggleComplete
        self.onOpenTask = onOpenTask
        self.onQuickAdd = onQuickAdd
        self.onClose = onClose
        self.onOpenMainWindow = onOpenMainWindow
        _state = State(initialValue: MiniWindowState(tasks: tasks, isPinned: true))
    }

    private var remainingCount: Int {
        state.sections.reduce(0) { $0 + $1.tasks.count }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            taskList
            Divider()
            footer
        }
        .frame(width: MiniWindowPlacement.size.width, height: MiniWindowPlacement.size.height)
        .background(VeyraTheme.windowBackground)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .background(MiniWindowLevelAccessor(isPinned: state.isPinned))
        .onAppear {
            state.isPinned = alwaysOnTop
            state.tasks = tasks
            DispatchQueue.main.async { quickAddFocused = true }
        }
        .onChange(of: tasks) { _, newValue in
            state.tasks = newValue.filter { !removingIDs.contains($0.id) }
        }
        .onChange(of: alwaysOnTop) { _, newValue in
            state.isPinned = newValue
        }
    }

    // MARK: Header (44pt)

    private var header: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text("mini.title")
                    .font(VeyraFont.scaled(13, weight: .semibold))
                Text(String.localizedStringWithFormat(
                    VeyraPanelLocale.string("mini.header.remaining", fallback: "%lld left"),
                    remainingCount
                ))
                .font(VeyraFont.scaled(11))
                .foregroundStyle(.secondary)
            }

            Spacer()

            Button {
                _ = state.togglePinned()
                alwaysOnTop = state.isPinned
            } label: {
                Image(systemName: MiniWindowPinPolicy.symbol(isPinned: state.isPinned))
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(state.isPinned ? VeyraTheme.accent : .secondary)
                    .frame(width: 18, height: 18)
            }
            .buttonStyle(.plain)
            .help(Text(LocalizedStringKey(MiniWindowPinPolicy.titleKey(isPinned: state.isPinned))))
            .accessibilityLabel(Text(LocalizedStringKey(MiniWindowPinPolicy.titleKey(isPinned: state.isPinned))))

            Button {
                onClose()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 18, height: 18)
            }
            .buttonStyle(.plain)
            .help(Text("mini.close"))
            .accessibilityLabel(Text("mini.close"))
        }
        .padding(.horizontal, 12)
        .frame(height: 44)
        .background(.ultraThinMaterial)
    }

    // MARK: List (max 300pt)

    private var taskList: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if state.sections.isEmpty {
                    emptyState
                } else {
                    ForEach(state.sections) { section in
                        sectionHeader(section)
                        ForEach(section.tasks) { task in
                            taskRow(task)
                        }
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
        }
        .frame(maxHeight: 300)
        .scrollIndicators(.hidden)
    }

    private func sectionHeader(_ section: MiniWindowSection) -> some View {
        HStack(spacing: 6) {
            Text(LocalizedStringKey(section.titleKey))
                .font(VeyraFont.scaled(10, weight: .semibold))
                .foregroundStyle(.secondary)
            Text("\(section.tasks.count)")
                .font(VeyraFont.scaled(9, design: .monospaced))
                .foregroundStyle(.tertiary)
            Spacer()
        }
        .padding(.horizontal, 2)
        .frame(height: 24, alignment: .leading)
    }

    private func taskRow(_ task: MiniWindowTask) -> some View {
        let isOverdue = task.dueDate.map {
            $0 < Calendar.current.startOfDay(for: .now)
        } ?? false

        return HStack(alignment: .center, spacing: 8) {
            Button {
                toggleCompletion(task)
            } label: {
                Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 16, weight: .regular))
                    .foregroundStyle(task.isCompleted ? VeyraTheme.accent : .secondary)
                    .frame(width: 16, height: 16)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(LocalizedStringKey(task.isCompleted ? "mini.task.uncomplete" : "mini.task.complete")))

            VStack(alignment: .leading, spacing: 1) {
                Text(task.title)
                    .font(VeyraFont.scaled(13, weight: .medium))
                    .foregroundStyle(task.isCompleted ? .secondary : .primary)
                    .strikethrough(task.isCompleted)
                    .lineLimit(1)

                HStack(spacing: 4) {
                    if let due = task.dueDate, !task.isAllDay {
                        Text(due, style: .time)
                            .foregroundStyle(isOverdue ? VeyraTheme.priorityHigh : .secondary)
                    } else if task.isAllDay {
                        Text("mini.section.allDay")
                            .foregroundStyle(.secondary)
                    }

                    Circle()
                        .fill(VeyraTheme.priorityColor(task.priority))
                        .frame(width: 5, height: 5)
                }
                .font(VeyraFont.scaled(11))
            }

            Spacer(minLength: 0)

            Image(systemName: "chevron.right")
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 4)
        .frame(height: 40)
        .contentShape(Rectangle())
        .opacity(removingIDs.contains(task.id) ? 0 : 1)
        .onTapGesture { onOpenTask(task.id) }
        .focusable()
        .focusEffectDisabled()
        .onKeyPress(.space) {
            toggleCompletion(task)
            return .handled
        }
        .onKeyPress(.return) {
            onOpenTask(task.id)
            return .handled
        }
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "sun.max")
                .font(.system(size: 32, weight: .light))
                .foregroundStyle(.tertiary)
            Text("mini.empty.title")
                .font(VeyraFont.scaled(13, weight: .medium))
            Text("mini.empty.hint")
                .font(VeyraFont.scaled(11))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 64)
    }

    // MARK: Footer (48pt + open-main-window)

    private var footer: some View {
        VStack(spacing: 4) {
            HStack(spacing: 8) {
                Image(systemName: "plus")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)

                TextField("mini.quickAdd.placeholder", text: $state.quickAddText)
                    .textFieldStyle(.plain)
                    .font(VeyraFont.scaled(13))
                    .focused($quickAddFocused)
                    .onSubmit(submitQuickAdd)
                    .onKeyPress(.escape) {
                        if state.quickAddText.isEmpty {
                            onClose()
                        } else {
                            state.quickAddText = ""
                        }
                        return .handled
                    }

                Button(action: submitQuickAdd) {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(
                            state.quickAddText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                ? Color.secondary.opacity(0.5)
                                : VeyraTheme.accent
                        )
                }
                .buttonStyle(.plain)
                .disabled(state.quickAddText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityLabel(Text("mini.quickAdd.submit"))
            }
            .padding(.horizontal, 8)
            .frame(height: 48)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.primary.opacity(0.05))
            )
            .padding(.horizontal, 10)

            Button(action: onOpenMainWindow) {
                Text("mini.openMainWindow")
                    .font(VeyraFont.scaled(11))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.plain)
            .padding(.bottom, 4)
        }
        .background(.ultraThinMaterial)
    }

    private func toggleCompletion(_ task: MiniWindowTask) {
        guard !removingIDs.contains(task.id) else { return }
        removingIDs.insert(task.id)
        onToggleComplete(task.id)

        // §3.4.3: the row disappears after 120ms, not on the same frame.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            _ = state.toggleCompletion(for: task.id)
            removingIDs.remove(task.id)
        }
    }

    private func submitQuickAdd() {
        guard let title = state.submitQuickAdd() else { return }
        onQuickAdd(title)
        // §3.4.3: keep focus after Enter so the next capture is immediate.
        DispatchQueue.main.async { quickAddFocused = true }
    }
}

// MARK: - Host

/// Observes the model and feeds the detached view.
struct MiniWindowHost: View {
    @ObservedObject var model: AppModel
    let onOpenMainWindow: () -> Void
    let onClose: () -> Void

    init(
        model: AppModel,
        onOpenMainWindow: @escaping () -> Void,
        onClose: @escaping () -> Void = { MiniWindowController.shared.hide() }
    ) {
        self.model = model
        self.onOpenMainWindow = onOpenMainWindow
        self.onClose = onClose
    }

    var body: some View {
        MiniWindowView(
            tasks: MiniWindowTask.snapshots(from: model),
            onToggleComplete: { id in
                guard let task = model.tasks.first(where: { $0.id == id }) else { return }
                model.toggleCompletion(task)
            },
            onOpenTask: { id in
                // §3.4.4: land in the task's own list (or Inbox), then show the
                // detail. `openTask` is the fallback for a task that is no longer
                // in the visible list.
                if let task = model.tasks.first(where: { $0.id == id }) {
                    model.showingCalendar = false
                    model.selection = task.projectID.map { .project($0) } ?? .inbox
                    model.selectedTaskID = id
                    if task.isCompleted { model.showCompleted = true }
                } else {
                    model.openTask(id: id)
                }
                onOpenMainWindow()
            },
            onQuickAdd: { title in
                let due = Calendar.current.startOfDay(for: .now)
                model.addTask(
                    title: title,
                    dueDate: due,
                    isAllDay: true,
                    projectID: SettingsStore.defaultListProjectID
                )
            },
            onClose: onClose,
            onOpenMainWindow: onOpenMainWindow
        )
        .environment(\.locale, VeyraPanelLocale.current)
    }
}

// MARK: - Panel controller

/// Single-instance floating mini window with frame memory and screen clamping.
@MainActor
final class MiniWindowController: NSObject, ObservableObject, NSWindowDelegate {
    static let shared = MiniWindowController()

    private var panel: MiniWindowPanel?
    private var hostingView: NSHostingView<MiniWindowHost>?
    private var onOpenMainWindow: (() -> Void)?

    var isVisible: Bool { panel?.isVisible == true }

    func show(
        model: AppModel,
        onOpenMainWindow: @escaping () -> Void
    ) {
        self.onOpenMainWindow = onOpenMainWindow
        let host = MiniWindowHost(
            model: model,
            onOpenMainWindow: { [weak self] in self?.onOpenMainWindow?() },
            onClose: { [weak self] in self?.hide() }
        )
        show(host: host)
    }

    func show(host: MiniWindowHost) {
        if let panel, isVisible {
            hostingView?.rootView = host
            NSApp.activate(ignoringOtherApps: true)
            panel.makeKeyAndOrderFront(nil)
            return
        }

        let panel = makePanel()
        let hostingView = NSHostingView(rootView: host)
        hostingView.frame = NSRect(origin: .zero, size: MiniWindowPlacement.size)
        panel.contentView = hostingView

        self.panel = panel
        self.hostingView = hostingView

        panel.alphaValue = 0
        panel.orderFrontRegardless()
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
        guard let panel else { return }
        MiniWindowPlacement.save(panel.frame)
        panel.orderOut(nil)
        self.panel = nil
        hostingView = nil
    }

    // MARK: - Private

    private func makePanel() -> MiniWindowPanel {
        let frame = MiniWindowPlacement.resolvedFrame(screens: NSScreen.screens)
        let panel = MiniWindowPanel(
            contentRect: frame,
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
        panel.isMovableByWindowBackground = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.becomesKeyOnlyIfNeeded = false
        panel.titleVisibility = .hidden
        panel.isMovable = true
        return panel
    }

    func windowDidMove(_ notification: Notification) {
        if let panel {
            MiniWindowPlacement.save(panel.frame)
        }
    }

    func windowDidResize(_ notification: Notification) {
        if let panel {
            MiniWindowPlacement.save(panel.frame)
        }
    }
}

private final class MiniWindowPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}
