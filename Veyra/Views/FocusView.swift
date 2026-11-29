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
    @Published var focusMinutes = 25 {
        didSet { UserDefaults.standard.set(focusMinutes, forKey: SettingsKeys.focusPomodoroMinutes) }
    }
    @Published var breakMinutes = 5 {
        didSet { UserDefaults.standard.set(breakMinutes, forKey: SettingsKeys.focusShortBreakMinutes) }
    }
    @Published var longBreakMinutes = 15 {
        didSet { UserDefaults.standard.set(longBreakMinutes, forKey: SettingsKeys.focusLongBreakMinutes) }
    }
    @Published var customMinutes = 25
    @Published var linkedTaskID: UUID?
    @Published var autoStartBreak = true {
        didSet { UserDefaults.standard.set(autoStartBreak, forKey: SettingsKeys.focusAutoStartBreak) }
    }
    @Published private(set) var note = ""
    @Published private(set) var now = Date.now
    @Published var menuBarEnabled: Bool {
        didSet {
            UserDefaults.standard.set(menuBarEnabled, forKey: SettingsKeys.focusMenuBar)
            refreshMenuBar()
        }
    }

    /// Every fourth completed focus block earns a long break.
    private var focusSessionsInCycle = 0
    private var breakIsLong = false

    /// The break length that applies to the current/next break.
    var currentBreakMinutes: Int { breakIsLong ? longBreakMinutes : breakMinutes }

    private weak var store: ModuleStore?
    private var startedAt: Date?
    private var sessionStartedAt: Date?
    private var accumulated: TimeInterval = 0
    private var pausedDuration: TimeInterval = 0
    private var pausedAt: Date?
    private var tickTask: Task<Void, Never>?

    private init() {
        focusMinutes = SettingsStore.focusMinutes
        breakMinutes = SettingsStore.shortBreakMinutes
        longBreakMinutes = SettingsStore.longBreakMinutes
        autoStartBreak = SettingsStore.autoStartBreak
        menuBarEnabled = SettingsStore.focusMenuBarEnabled
    }

    // MARK: - Derived state

    var plannedDuration: TimeInterval {
        switch mode {
        case .pomodoro:
            (isBreak ? Double(currentBreakMinutes) : Double(focusMinutes)) * 60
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
        breakIsLong = false
        linkedTaskID = nil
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
            focusSessionsInCycle += 1
            breakIsLong = focusSessionsInCycle >= 4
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
            if wasBreak && breakIsLong {
                focusSessionsInCycle = 0
            }
            breakIsLong = false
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
            type: isBreak ? (breakIsLong ? .longBreak : .shortBreak) : .focus,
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

    private var calendar: Calendar { Calendar.current }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 12) {
                header
                HStack {
                    Spacer(minLength: 0)
                    modePicker
                    Spacer(minLength: 0)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)
            .padding(.bottom, 12)

            // TickTick's focus screen is two columns: the timer lives on the left,
            // overview and records on the right, so records are visible on the
            // first screen without scrolling.
            HStack(alignment: .top, spacing: 16) {
                timerColumn
                    .frame(maxWidth: .infinity)
                overviewColumn
                    .frame(width: 430)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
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
                Text(String(localized: "action.cancel"))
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
                Text(String(localized: "action.delete"))
            }
            Button(role: .cancel) {
                pendingDelete = nil
            } label: {
                Text(String(localized: "action.cancel"))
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

    // MARK: - Left column

    private var timerColumn: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer(minLength: 0)
                taskPicker
                Spacer(minLength: 0)
            }

            Spacer(minLength: 12)

            ring

            Spacer(minLength: 12)

            controls

            if timer.mode != .stopwatch {
                HStack {
                    Spacer(minLength: 0)
                    presets
                    Spacer(minLength: 0)
                }
                .padding(.top, 14)
            }

            noteField
                .padding(.top, 14)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(
            RoundedRectangle(cornerRadius: VeyraRadius.card, style: .continuous)
                .fill(VeyraTheme.cardBackground)
                .shadow(color: VeyraTheme.shadow, radius: 12, y: 4)
        )
    }

    private var ring: some View {
        ZStack {
            Circle()
                .stroke(VeyraTheme.accentSoft, lineWidth: 12)

            Circle()
                .trim(from: 0, to: timer.progress)
                .stroke(
                    timer.isBreak ? Color.green : VeyraTheme.accent,
                    style: StrokeStyle(lineWidth: 12, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 0.25), value: timer.progress)

            VStack(spacing: 6) {
                Text(timer.timeText)
                    .font(.system(size: 58, weight: .semibold).monospacedDigit())
                    .foregroundStyle(.primary)
                    .contentTransition(.numericText())
                    .minimumScaleFactor(0.6)
                    .accessibilityLabel(Text(FocusL10n.timeAccessibility))

                Text(timer.statusText)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.secondary)

                if timer.mode == .pomodoro {
                    Text(timer.isBreak ? FocusL10n.phaseBreak : FocusL10n.phaseFocus)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(timer.isBreak ? .green : VeyraTheme.accent)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            Capsule().fill(
                                (timer.isBreak ? Color.green : VeyraTheme.accent).opacity(0.12)
                            )
                        )
                }
            }
        }
        .frame(width: 300, height: 300)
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
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: VeyraRadius.control, style: .continuous)
                    .fill(Color.primary.opacity(0.045))
            )
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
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
                        .frame(minWidth: 150)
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
                    .frame(minWidth: 150)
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

    // MARK: - Right column

    private var overviewColumn: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: String(localized: "summary.scope.today"))

                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), spacing: 10),
                        GridItem(.flexible(), spacing: 10)
                    ],
                    spacing: 10
                ) {
                    ModuleStatTile(
                        title: FocusL10n.statSessions,
                        value: String(
                            format: String(localized: "focus.sessions.format"),
                            store.sessionsToday
                        ),
                        caption: FocusL10n.statSessionsCaption,
                        systemImage: "checkmark.seal.fill",
                        tint: .green
                    )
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
                }

                SectionHeader(title: FocusL10n.historyTitle)
                    .padding(.top, 2)

                if store.sessions.isEmpty {
                    Text(FocusL10n.historyEmpty)
                        .font(.system(size: 12))
                        .foregroundStyle(.tertiary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 16)
                } else {
                    VStack(spacing: 0) {
                        ForEach(groupedSessions, id: \.day) { group in
                            historyDayHeader(group.day)
                            ForEach(group.sessions, id: \.id) { session in
                                historyRow(session)
                            }
                        }
                    }
                }

                chartCard
                    .padding(.top, 4)
            }
            .padding(16)
        }
        .background(
            RoundedRectangle(cornerRadius: VeyraRadius.card, style: .continuous)
                .fill(VeyraTheme.cardBackground)
                .shadow(color: VeyraTheme.shadow, radius: 12, y: 4)
        )
    }

    private var groupedSessions: [(day: Date, sessions: [FocusSessionItem])] {
        let grouped = Dictionary(grouping: store.sessions.prefix(120)) {
            calendar.startOfDay(for: $0.startedAt)
        }
        return grouped.keys.sorted(by: >).map { day in
            (day, (grouped[day] ?? []).sorted { $0.startedAt > $1.startedAt })
        }
    }

    private func historyDayHeader(_ day: Date) -> some View {
        let seconds = store.focusSeconds(on: day)
        return HStack {
            Text(
                calendar.isDateInToday(day)
                    ? String(localized: "calendar.today")
                    : day.formatted(date: .abbreviated, time: .omitted)
            )
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(.secondary)

            Spacer()

            if seconds > 0 {
                Text(FocusMath.duration(seconds))
                    .font(.system(size: 10, weight: .medium).monospacedDigit())
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.horizontal, 10)
        .padding(.top, 10)
        .padding(.bottom, 4)
    }

    private func historyRow(_ session: FocusSessionItem) -> some View {
        let isFocus = session.type == .focus
        let taskTitle = model.tasks.first { $0.id == session.taskID }?.title
        let end = session.endedAt ?? session.startedAt.addingTimeInterval(session.duration)

        return HStack(spacing: 10) {
            Circle()
                .fill(isFocus ? VeyraTheme.accent : Color.green)
                .frame(width: 6, height: 6)

            VStack(alignment: .leading, spacing: 2) {
                Text(taskTitle ?? (isFocus ? FocusL10n.sessionFocus : FocusL10n.sessionBreak))
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(1)

                Text(
                    "\(session.startedAt.formatted(date: .omitted, time: .shortened)) – \(end.formatted(date: .omitted, time: .shortened))"
                )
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
            .help(String(localized: "action.delete"))
            .accessibilityLabel(Text(FocusL10n.deleteSessionTitle))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: VeyraRadius.control, style: .continuous)
                .fill(Color.primary.opacity(0.03))
        )
    }

    private var chartCard: some View {
        let totals = store.lastSevenDayTotals()
        let maxValue = max(60, totals.map(\.seconds).max() ?? 60)

        return VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: FocusL10n.chartTitle)

            HStack(alignment: .bottom, spacing: 8) {
                ForEach(totals, id: \.day) { item in
                    let height = max(4, item.seconds / maxValue * 40)
                    VStack(spacing: 5) {
                        Text(item.seconds > 0 ? FocusMath.duration(item.seconds) : " ")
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
            .frame(height: 78)
        }
    }
}

// MARK: - Localization

enum FocusL10n {
    static var title: String { String(localized: "focus.title") }
    static var subtitle: String { String(localized: "focus.subtitle") }

    static var modePomodoro: String { String(localized: "focus.mode.pomodoro") }
    static var modeStopwatch: String { String(localized: "focus.mode.stopwatch") }
    static var modeCountdown: String { String(localized: "focus.mode.countdown") }

    static var statusReady: String { String(localized: "focus.status.ready") }
    static var statusFocusing: String { String(localized: "focus.status.focusing") }
    static var statusBreaking: String { String(localized: "focus.status.breaking") }
    static var statusBreakReady: String { String(localized: "focus.status.breakReady") }
    static var statusPaused: String { String(localized: "focus.status.paused") }
    static var statusFinished: String { String(localized: "focus.status.finished") }

    static var phaseFocus: String { String(localized: "focus.phase.focus") }
    static var phaseBreak: String { String(localized: "focus.phase.break") }

    static var start: String { String(localized: "focus.start") }
    static var pause: String { String(localized: "focus.pause") }
    static var resume: String { String(localized: "focus.resume") }
    static var abandon: String { String(localized: "focus.abandon") }
    static var abandonHelp: String { String(localized: "focus.abandon.help") }
    static var reset: String { String(localized: "focus.reset") }
    static var notePlaceholder: String { String(localized: "focus.note.placeholder") }
    static var linkTask: String { String(localized: "focus.linkTask") }
    static var noTask: String { String(localized: "focus.noTask") }

    static var menuBarHelp: String { String(localized: "focus.menuBar.help") }
    static var settings: String { String(localized: "focus.settings") }
    static var autoBreak: String { String(localized: "focus.autoBreak") }
    static var breakLength: String { String(localized: "focus.breakLength") }

    static var statToday: String { String(localized: "focus.stat.today") }
    static var statTodayCaption: String { String(localized: "focus.stat.today.caption") }
    static var statWeek: String { String(localized: "focus.stat.week") }
    static var statWeekCaption: String { String(localized: "focus.stat.week.caption") }
    static var statTotal: String { String(localized: "focus.stat.total") }
    static var statTotalCaption: String { String(localized: "focus.stat.total.caption") }
    static var statSessions: String { String(localized: "focus.stat.sessions") }
    static var statSessionsCaption: String { String(localized: "focus.stat.sessions.caption") }
    static var sessionsFormat: String { String(localized: "focus.sessions.format") }

    static var chartTitle: String { String(localized: "focus.chart.title") }
    static var historyTitle: String { String(localized: "focus.history.title") }
    static var historyEmpty: String { String(localized: "focus.history.empty") }
    static var sessionFocus: String { String(localized: "focus.session.focus") }
    static var sessionBreak: String { String(localized: "focus.session.break") }
    static var deleteSessionTitle: String { String(localized: "focus.history.delete.title") }
    static var deleteSessionMessage: String { String(localized: "focus.history.delete.message") }

    static var abandonTitle: String { String(localized: "focus.abandon.title") }
    static var abandonConfirm: String { String(localized: "focus.abandon.confirm") }
    static var abandonMessage: String { String(localized: "focus.abandon.message") }

    static var timeAccessibility: String { String(localized: "focus.time.accessibility") }

    static func minutes(_ value: Int) -> String {
        String(format: String(localized: "focus.minutes.format"), value)
    }

}
