import SwiftUI
import AppKit
import Combine

// MARK: - Timer center

enum FocusMode: String, CaseIterable, Identifiable, Sendable {
    case pomodoro
    case stopwatch
    case countdown

    var id: String { rawValue }
}

enum FocusPhase: Equatable, Sendable {
    case idle
    case running
    case paused
    case finished
}

/// The one live focus timer for the app.
///
/// It lives outside the view hierarchy on purpose: starting a pomodoro and then
/// switching to the task list must not lose the session. The center keeps
/// ticking, records the session when it ends, and drives the menu-bar readout.
@MainActor
final class FocusTimerCenter: ObservableObject {
    static let shared = FocusTimerCenter()

    @Published var mode: FocusMode = .pomodoro
    @Published private(set) var phase: FocusPhase = .idle
    @Published private(set) var isBreak = false
    @Published var focusMinutes = 25
    @Published var breakMinutes = 5
    @Published var customMinutes = 25
    @Published var linkedTaskID: UUID?
    @Published var autoStartBreak = true
    @Published private(set) var note = ""
    @Published private(set) var now = Date.now
    @Published var menuBarEnabled: Bool {
        didSet { refreshMenuBar() }
    }

    private weak var store: ModuleStore?
    private var startedAt: Date?
    private var sessionStartedAt: Date?
    private var accumulated: TimeInterval = 0
    private var pausedDuration: TimeInterval = 0
    private var pausedAt: Date?
    private var tickTask: Task<Void, Never>?

    private init() {
        menuBarEnabled = UserDefaults.standard.bool(forKey: "veyra.focus.menuBar")
    }

    // MARK: - Derived state

    var plannedDuration: TimeInterval {
        switch mode {
        case .pomodoro:
            (isBreak ? Double(breakMinutes) : Double(focusMinutes)) * 60
        case .countdown:
            Double(customMinutes) * 60
        case .stopwatch:
            0
        }
    }

    var elapsed: TimeInterval {
        accumulated + (phase == .running ? now.timeIntervalSince(startedAt ?? now) : 0)
    }

    var remaining: TimeInterval {
        guard mode != .stopwatch else { return 0 }
        return max(0, plannedDuration - elapsed)
    }

    var progress: Double {
        guard mode != .stopwatch, plannedDuration > 0 else { return 0 }
        return min(1, elapsed / plannedDuration)
    }

    /// What the big readout shows: remaining for countdowns, elapsed for stopwatch.
    var displaySeconds: TimeInterval {
        mode == .stopwatch ? elapsed : remaining
    }

    var timeText: String { FocusMath.clock(displaySeconds) }

    var statusText: String {
        switch phase {
        case .idle:
            isBreak ? FocusL10n.statusBreakReady : FocusL10n.statusReady
        case .running:
            isBreak ? FocusL10n.statusBreaking : FocusL10n.statusFocusing
        case .paused:
            FocusL10n.statusPaused
        case .finished:
            FocusL10n.statusFinished
        }
    }

    var isActive: Bool { phase == .running || phase == .paused }

    // MARK: - Lifecycle

    func attach(_ store: ModuleStore) {
        guard self.store !== store else { return }
        self.store = store
    }

    func start() {
        if phase == .finished { reset() }
        now = .now
        sessionStartedAt = now
        startedAt = now
        accumulated = 0
        pausedDuration = 0
        pausedAt = nil
        phase = .running
        startTicking()
        refreshMenuBar()
    }

    func pause() {
        guard phase == .running else { return }
        now = .now
        accumulated += now.timeIntervalSince(startedAt ?? now)
        pausedAt = now
        phase = .paused
        stopTicking()
        refreshMenuBar()
    }

    func resume() {
        guard phase == .paused else { return }
        now = .now
        if let pausedAt {
            pausedDuration += now.timeIntervalSince(pausedAt)
        }
        pausedAt = nil
        startedAt = now
        phase = .running
        startTicking()
        refreshMenuBar()
    }

    /// Ends the session. `completed == false` is "give up": nothing is recorded.
    func stop(completed: Bool) {
        now = .now
        if completed {
            recordCurrentSession()
        }
        reset()
    }

    func reset() {
        stopTicking()
        phase = .idle
        isBreak = false
        startedAt = nil
        sessionStartedAt = nil
        accumulated = 0
        pausedDuration = 0
        pausedAt = nil
        note = ""
        now = .now
        refreshMenuBar()
    }

    func switchMode(_ newMode: FocusMode) {
        guard phase == .idle else { return }
        mode = newMode
        isBreak = false
    }

    func setPreset(minutes: Int) {
        if isBreak {
            breakMinutes = minutes
        } else {
            focusMinutes = minutes
            customMinutes = minutes
        }
    }

    func setNote(_ value: String) {
        note = value
    }

    // MARK: - Ticking

    private func startTicking() {
        guard tickTask == nil else { return }
        tickTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(250))
                guard let self else { return }
                self.now = .now
                self.tick()
            }
        }
    }

    private func stopTicking() {
        tickTask?.cancel()
        tickTask = nil
    }

    private func tick() {
        guard phase == .running else { return }
        if mode != .stopwatch, remaining <= 0 {
            completeSession()
        }
    }

    private func completeSession() {
        recordCurrentSession()
        let wasBreak = isBreak

        if mode == .pomodoro, !wasBreak, autoStartBreak {
            isBreak = true
            now = .now
            startedAt = now
            sessionStartedAt = now
            accumulated = 0
            pausedDuration = 0
            pausedAt = nil
            note = ""
            phase = .running
        } else {
            reset()
        }
        refreshMenuBar()
    }

    private func recordCurrentSession() {
        now = .now
        guard let store, let start = sessionStartedAt else { return }
        let duration = elapsed
        guard duration >= 1 else { return }
        store.recordSession(
            type: isBreak ? .shortBreak : .focus,
            taskID: linkedTaskID,
            startedAt: start,
            endedAt: now,
            duration: duration,
            pausedDuration: pausedDuration,
            note: note
        )
    }

    // MARK: - Menu bar

    private func refreshMenuBar() {
        guard menuBarEnabled, isActive else {
            MenuBarTimer.shared.hide()
            return
        }
        let prefix = isBreak ? "☕ " : ""
        MenuBarTimer.shared.show(text: prefix + FocusMath.clock(displaySeconds))
    }
}

// MARK: - Menu bar readout

@MainActor
final class MenuBarTimer {
    static let shared = MenuBarTimer()

    private var statusItem: NSStatusItem?

    private init() {}

    func show(text: String) {
        let item: NSStatusItem
        if let existing = statusItem {
            item = existing
        } else {
            item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
            item.button?.font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
            statusItem = item
        }
        item.button?.title = text
    }

    func hide() {
        guard let item = statusItem else { return }
        NSStatusBar.system.removeStatusItem(item)
        statusItem = nil
    }
}

// MARK: - Formatting

enum FocusMath {
    /// `mm:ss` below an hour, `h:mm:ss` above.
    static func clock(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded(.down))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        }
        return String(format: "%02d:%02d", minutes, secs)
    }

    /// Compact "1h 20m" / "25m" used by the stat tiles.
    static func duration(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded())
        guard total >= 60 else { return FocusL10n.minutes(0) }
        return Duration.seconds(total)
            .formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))
    }
}

// MARK: - Screen

struct FocusView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        FocusContentView(store: model.moduleStore, model: model, timer: .shared)
    }
}

private struct FocusContentView: View {
    @ObservedObject var store: ModuleStore
    @ObservedObject var model: AppModel
    @ObservedObject var timer: FocusTimerCenter

    @State private var pendingDelete: FocusSessionItem?
    @State private var pendingAbandon = false
    @State private var noteDraft = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                modePicker
                timerCard
                statsRow
                chartCard
                historyCard
            }
            .padding(20)
        }
        .background(VeyraTheme.windowBackground)
        .navigationTitle(Text(FocusL10n.title))
        .onAppear {
            timer.attach(store)
            noteDraft = timer.note
        }
        .confirmationDialog(
            FocusL10n.abandonTitle,
            isPresented: $pendingAbandon,
            titleVisibility: .visible
        ) {
            Button(role: .destructive) {
                timer.stop(completed: false)
            } label: {
                Text(FocusL10n.abandonConfirm)
            }
            Button(role: .cancel) {
                pendingAbandon = false
            } label: {
                Text(VeyraL10n.text("action.cancel", en: "Cancel", zh: "取消"))
            }
        } message: {
            Text(FocusL10n.abandonMessage)
        }
        .confirmationDialog(
            FocusL10n.deleteSessionTitle,
            isPresented: Binding(
                get: { pendingDelete != nil },
                set: { if !$0 { pendingDelete = nil } }
            ),
            titleVisibility: .visible,
            presenting: pendingDelete
        ) { session in
            Button(role: .destructive) {
                store.deleteSession(session)
            } label: {
                Text(VeyraL10n.text("action.delete", en: "Delete", zh: "删除"))
            }
            Button(role: .cancel) {
                pendingDelete = nil
            } label: {
                Text(VeyraL10n.text("action.cancel", en: "Cancel", zh: "取消"))
            }
        } message: { _ in
            Text(FocusL10n.deleteSessionMessage)
        }
    }

    // MARK: - Header

    private var header: some View {
        ModulePageHeader(title: FocusL10n.title, subtitle: FocusL10n.subtitle) {
            Toggle(isOn: $timer.menuBarEnabled) {
                Image(systemName: "menubar.rectangle")
            }
            .toggleStyle(.button)
            .help(FocusL10n.menuBarHelp)
            .accessibilityLabel(Text(FocusL10n.menuBarHelp))

            Menu {
                Button {
                    timer.autoStartBreak.toggle()
                } label: {
                    if timer.autoStartBreak {
                        Label(FocusL10n.autoBreak, systemImage: "checkmark")
                    } else {
                        Text(FocusL10n.autoBreak)
                    }
                }

                Picker(FocusL10n.breakLength, selection: $timer.breakMinutes) {
                    ForEach([5, 10, 15, 20, 25], id: \.self) { minutes in
                        Text(FocusL10n.minutes(minutes)).tag(minutes)
                    }
                }
            } label: {
                Image(systemName: "gearshape")
                    .foregroundStyle(.secondary)
            }
            .menuStyle(.borderlessButton)
            .frame(width: 26)
            .accessibilityLabel(Text(FocusL10n.settings))
        }
    }

    private var modePicker: some View {
        PillPicker(
            options: FocusMode.allCases,
            labels: [
                .pomodoro: FocusL10n.modePomodoro,
                .stopwatch: FocusL10n.modeStopwatch,
                .countdown: FocusL10n.modeCountdown
            ],
            selection: Binding(
                get: { timer.mode },
                set: { timer.switchMode($0) }
            )
        )
        .disabled(timer.phase != .idle)
    }

    // MARK: - Timer

    private var timerCard: some View {
        HStack(alignment: .center, spacing: 28) {
            ring

            VStack(alignment: .leading, spacing: 16) {
                taskPicker
                if timer.mode != .stopwatch {
                    presets
                }
                controls
                noteField
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .veyraCard(padding: 24)
    }

    private var ring: some View {
        ZStack {
            Circle()
                .stroke(VeyraTheme.accentSoft, lineWidth: 10)

            Circle()
                .trim(from: 0, to: timer.progress)
                .stroke(
                    timer.isBreak ? Color.green : VeyraTheme.accent,
                    style: StrokeStyle(lineWidth: 10, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 0.25), value: timer.progress)

            VStack(spacing: 4) {
                Text(timer.timeText)
                    .font(.system(size: 44, weight: .semibold).monospacedDigit())
                    .foregroundStyle(.primary)
                    .contentTransition(.numericText())
                    .accessibilityLabel(Text(FocusL10n.timeAccessibility))

                Text(timer.statusText)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)

                if timer.mode == .pomodoro {
                    Text(timer.isBreak ? FocusL10n.phaseBreak : FocusL10n.phaseFocus)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(timer.isBreak ? .green : VeyraTheme.accent)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill((timer.isBreak ? Color.green : VeyraTheme.accent).opacity(0.12)))
                }
            }
        }
        .frame(width: 224, height: 224)
    }

    private var linkedTask: TaskItem? {
        guard let id = timer.linkedTaskID else { return nil }
        return model.tasks.first { $0.id == id }
    }

    private var taskPicker: some View {
        Menu {
            Button {
                timer.linkedTaskID = nil
            } label: {
                if timer.linkedTaskID == nil {
                    Label(FocusL10n.noTask, systemImage: "checkmark")
                } else {
                    Text(FocusL10n.noTask)
                }
            }

            Divider()

            ForEach(model.activeTasks.filter { !$0.isCompleted }) { task in
                Button {
                    timer.linkedTaskID = task.id
                } label: {
                    if task.id == timer.linkedTaskID {
                        Label(task.title, systemImage: "checkmark")
                    } else {
                        Text(task.title)
                    }
                }
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "link")
                    .font(.system(size: 11))
                Text(linkedTask?.title ?? FocusL10n.linkTask)
                    .lineLimit(1)
                Image(systemName: "chevron.down")
                    .font(.system(size: 9, weight: .semibold))
            }
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: VeyraRadius.control, style: .continuous)
                    .fill(Color.primary.opacity(0.045))
            )
        }
        .menuStyle(.borderlessButton)
        .accessibilityLabel(Text(FocusL10n.linkTask))
    }

    private var presets: some View {
        let options = timer.isBreak ? [5, 10, 15, 20] : [15, 25, 45, 60]
        let selected = timer.isBreak ? timer.breakMinutes : (
            timer.mode == .countdown ? timer.customMinutes : timer.focusMinutes
        )

        return HStack(spacing: 6) {
            ForEach(options, id: \.self) { minutes in
                Button {
                    timer.setPreset(minutes: minutes)
                } label: {
                    Text(FocusL10n.minutes(minutes))
                        .font(.system(size: 11, weight: .medium))
                        .lineLimit(1)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(
                            Capsule().fill(
                                minutes == selected
                                    ? VeyraTheme.accent
                                    : VeyraTheme.accentSoft.opacity(0.6)
                            )
                        )
                        .foregroundStyle(minutes == selected ? .white : .secondary)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(minutes == selected ? [.isSelected] : [])
            }

            Spacer(minLength: 4)

            Stepper(
                value: Binding(
                    get: { selected },
                    set: { timer.setPreset(minutes: $0) }
                ),
                in: 1...180
            ) {
                Text(FocusL10n.minutes(selected))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            .fixedSize()
        }
    }

    private var controls: some View {
        HStack(spacing: 10) {
            if timer.phase == .running {
                Button {
                    timer.pause()
                } label: {
                    Label(FocusL10n.pause, systemImage: "pause.fill")
                        .frame(minWidth: 110)
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(" ", modifiers: [])
            } else {
                Button {
                    if timer.phase == .paused {
                        timer.resume()
                    } else {
                        timer.start()
                    }
                } label: {
                    Label(
                        timer.phase == .paused ? FocusL10n.resume : FocusL10n.start,
                        systemImage: "play.fill"
                    )
                    .frame(minWidth: 110)
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }

            if timer.isActive {
                Button {
                    if timer.elapsed > 60 {
                        pendingAbandon = true
                    } else {
                        timer.stop(completed: false)
                    }
                } label: {
                    Label(FocusL10n.abandon, systemImage: "stop.fill")
                }
                .help(FocusL10n.abandonHelp)
            }

            if timer.phase != .idle {
                Button {
                    timer.reset()
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                }
                .help(FocusL10n.reset)
                .accessibilityLabel(Text(FocusL10n.reset))
            }
        }
    }

    private var noteField: some View {
        HStack(spacing: 8) {
            Image(systemName: "note.text")
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)
            TextField(FocusL10n.notePlaceholder, text: $noteDraft, axis: .vertical)
                .textFieldStyle(.plain)
                .font(.system(size: 12))
                .lineLimit(1...2)
                .onChange(of: noteDraft) { _, value in
                    timer.setNote(value)
                }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: VeyraRadius.control, style: .continuous)
                .fill(Color.primary.opacity(0.035))
        )
    }

    // MARK: - Stats

    private var statsRow: some View {
        HStack(spacing: 12) {
            ModuleStatTile(
                title: FocusL10n.statToday,
                value: FocusMath.duration(store.todayFocusSeconds),
                caption: FocusL10n.statTodayCaption,
                systemImage: "clock.fill",
                tint: VeyraTheme.accent
            )
            ModuleStatTile(
                title: FocusL10n.statWeek,
                value: FocusMath.duration(store.weekFocusSeconds),
                caption: FocusL10n.statWeekCaption,
                systemImage: "calendar",
                tint: .teal
            )
            ModuleStatTile(
                title: FocusL10n.statTotal,
                value: FocusMath.duration(store.totalFocusSeconds),
                caption: FocusL10n.statTotalCaption,
                systemImage: "hourglass",
                tint: VeyraTheme.priorityMedium
            )
            ModuleStatTile(
                title: FocusL10n.statSessions,
                value: String(format: FocusL10n.sessionsFormat, store.sessionsToday),
                caption: FocusL10n.statSessionsCaption,
                systemImage: "checkmark.seal.fill",
                tint: .green
            )
        }
    }

    // MARK: - Chart

    private var chartCard: some View {
        let totals = store.lastSevenDayTotals()
        let maxValue = max(60, totals.map(\.seconds).max() ?? 60)

        return VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: FocusL10n.chartTitle)

            HStack(alignment: .bottom, spacing: 10) {
                ForEach(totals, id: \.day) { item in
                    let height = max(4, item.seconds / maxValue * 54)
                    VStack(spacing: 6) {
                        Text(FocusMath.duration(item.seconds))
                            .font(.system(size: 9, weight: .medium).monospacedDigit())
                            .foregroundStyle(.tertiary)
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(
                                calendar.isDateInToday(item.day)
                                    ? VeyraTheme.accent
                                    : VeyraTheme.accentSoft
                            )
                            .frame(height: height)
                        Text(item.day.formatted(.dateTime.weekday(.narrow)))
                            .font(.system(size: 9))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(
                        "\(item.day.formatted(date: .abbreviated, time: .omitted)): \(FocusMath.duration(item.seconds))"
                    )
                }
            }
            .frame(height: 100)
        }
        .veyraCard()
    }

    // MARK: - History

    private var historyCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: FocusL10n.historyTitle)

            if store.sessions.isEmpty {
                Text(FocusL10n.historyEmpty)
                    .font(.system(size: 12))
                    .foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 12)
            } else {
                VStack(spacing: 2) {
                    ForEach(store.sessions.prefix(50), id: \.id) { session in
                        historyRow(session)
                    }
                }
            }
        }
        .veyraCard()
    }

    private func historyRow(_ session: FocusSessionItem) -> some View {
        let isFocus = session.type == .focus
        let taskTitle = model.tasks.first { $0.id == session.taskID }?.title

        return HStack(spacing: 10) {
            Image(systemName: isFocus ? "timer" : "cup.and.saucer")
                .font(.system(size: 12))
                .foregroundStyle(isFocus ? VeyraTheme.accent : .green)
                .frame(width: 14)

            VStack(alignment: .leading, spacing: 2) {
                Text(taskTitle ?? (isFocus ? FocusL10n.sessionFocus : FocusL10n.sessionBreak))
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(1)
                Text(session.startedAt.formatted(date: .abbreviated, time: .shortened))
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
            }

            Spacer(minLength: 8)

            Text(FocusMath.duration(session.duration))
                .font(.system(size: 11, weight: .medium).monospacedDigit())
                .foregroundStyle(.secondary)

            Button {
                pendingDelete = session
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
            }
            .buttonStyle(.plain)
            .help(VeyraL10n.text("action.delete", en: "Delete", zh: "删除"))
            .accessibilityLabel(Text(FocusL10n.deleteSessionTitle))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: VeyraRadius.control, style: .continuous)
                .fill(Color.primary.opacity(0.03))
        )
    }

    private var calendar: Calendar { Calendar.current }
}

// MARK: - Localization

enum FocusL10n {
    static var title: String { t("focus.title", "Focus", "专注") }
    static var subtitle: String { t("focus.subtitle", "Pomodoro, stopwatch and countdown timers.", "番茄、正计时与倒计时。") }

    static var modePomodoro: String { t("focus.mode.pomodoro", "Pomodoro", "番茄") }
    static var modeStopwatch: String { t("focus.mode.stopwatch", "Stopwatch", "正计时") }
    static var modeCountdown: String { t("focus.mode.countdown", "Countdown", "倒计时") }

    static var statusReady: String { t("focus.status.ready", "Ready to focus", "准备开始") }
    static var statusFocusing: String { t("focus.status.focusing", "Focusing", "专注中") }
    static var statusBreaking: String { t("focus.status.breaking", "On a break", "休息中") }
    static var statusBreakReady: String { t("focus.status.breakReady", "Ready for a break", "准备休息") }
    static var statusPaused: String { t("focus.status.paused", "Paused", "已暂停") }
    static var statusFinished: String { t("focus.status.finished", "Finished", "已完成") }

    static var phaseFocus: String { t("focus.phase.focus", "FOCUS", "专注") }
    static var phaseBreak: String { t("focus.phase.break", "BREAK", "休息") }

    static var start: String { t("focus.start", "Start", "开始") }
    static var pause: String { t("focus.pause", "Pause", "暂停") }
    static var resume: String { t("focus.resume", "Resume", "继续") }
    static var abandon: String { t("focus.abandon", "Give up", "放弃") }
    static var abandonHelp: String { t("focus.abandon.help", "Discard this session without recording it", "放弃本次专注，不记录") }
    static var reset: String { t("focus.reset", "Reset", "重置") }
    static var notePlaceholder: String { t("focus.note.placeholder", "Add a note", "添加专注笔记") }
    static var linkTask: String { t("focus.linkTask", "Link a task", "关联任务") }
    static var noTask: String { t("focus.noTask", "No task", "不关联任务") }

    static var menuBarHelp: String { t("focus.menuBar.help", "Show the timer in the menu bar", "在菜单栏显示计时") }
    static var settings: String { t("focus.settings", "Focus settings", "专注设置") }
    static var autoBreak: String { t("focus.autoBreak", "Start the break automatically", "自动开始休息") }
    static var breakLength: String { t("focus.breakLength", "Break length", "休息时长") }

    static var statToday: String { t("focus.stat.today", "Today", "今日专注") }
    static var statTodayCaption: String { t("focus.stat.today.caption", "Focused time", "专注时长") }
    static var statWeek: String { t("focus.stat.week", "This week", "本周") }
    static var statWeekCaption: String { t("focus.stat.week.caption", "Focused time", "专注时长") }
    static var statTotal: String { t("focus.stat.total", "All time", "累计") }
    static var statTotalCaption: String { t("focus.stat.total.caption", "Focused time", "专注时长") }
    static var statSessions: String { t("focus.stat.sessions", "Sessions today", "今日次数") }
    static var statSessionsCaption: String { t("focus.stat.sessions.caption", "Completed focus blocks", "完成的专注段") }
    static var sessionsFormat: String { t("focus.sessions.format", "%d", "%d") }

    static var chartTitle: String { t("focus.chart.title", "Last 7 days", "最近 7 天") }
    static var historyTitle: String { t("focus.history.title", "Session history", "专注记录") }
    static var historyEmpty: String { t("focus.history.empty", "No focus sessions yet.", "还没有专注记录。") }
    static var sessionFocus: String { t("focus.session.focus", "Focus", "专注") }
    static var sessionBreak: String { t("focus.session.break", "Break", "休息") }
    static var deleteSessionTitle: String { t("focus.history.delete.title", "Delete this session?", "删除这条专注记录？") }
    static var deleteSessionMessage: String { t("focus.history.delete.message", "It will be removed from your statistics.", "这条记录将从统计中移除。") }

    static var abandonTitle: String { t("focus.abandon.title", "Give up this session?", "放弃本次专注？") }
    static var abandonConfirm: String { t("focus.abandon.confirm", "Give up", "放弃") }
    static var abandonMessage: String { t("focus.abandon.message", "The time spent will not be recorded.", "已进行的时间不会被记录。") }

    static var timeAccessibility: String { t("focus.time.accessibility", "Timer", "计时") }

    static func minutes(_ value: Int) -> String {
        String(format: t("focus.minutes.format", "%d min", "%d 分钟"), value)
    }

    private static func t(_ key: String, _ en: String, _ zh: String) -> String {
        VeyraL10n.text(key, en: en, zh: zh)
    }
}
