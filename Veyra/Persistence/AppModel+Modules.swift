import Foundation
import SwiftData
import UserNotifications

// MARK: - Module store

/// Observable data layer for the Habit / Focus / Countdown modules.
///
/// `AppModel` keeps its `ModelContext` private, so an extension in another file
/// cannot reach it. Rather than widening that access, module data gets its own
/// long-lived context over the same container: every write saves immediately and
/// `reload()` republishes freshly fetched `@Model` objects. One store is shared
/// per container, which keeps the list and its detail sheet in sync.
@MainActor
final class ModuleStore: ObservableObject {
    @Published private(set) var habits: [HabitItem] = []
    @Published private(set) var checkins: [HabitCheckinItem] = []
    @Published private(set) var sessions: [FocusSessionItem] = []
    @Published private(set) var countdowns: [CountdownItem] = []
    /// Surfaced by the module screens as an alert. Cleared by the view.
    @Published var errorMessage: String?

    let container: ModelContainer
    /// Internal (not private) so the `AppModel` extension and preview code can
    /// mutate through the exact same context as the published arrays.
    let context: ModelContext

    init(container: ModelContainer) {
        self.container = container
        self.context = ModelContext(container)
        context.autosaveEnabled = false
        reload()
    }

    // MARK: - Loading

    func reload() {
        // Filtering and the Bool/archived ordering happen in memory: `SortDescriptor`
        // cannot order by a Bool on a plain SwiftData model, and the module data set is
        // small enough that the extra pass is free.
        let habitDescriptor = FetchDescriptor<HabitItem>(
            sortBy: [SortDescriptor(\.sortOrder), SortDescriptor(\.name)]
        )
        let checkinDescriptor = FetchDescriptor<HabitCheckinItem>(
            sortBy: [
                SortDescriptor(\.date, order: .reverse),
                SortDescriptor(\.createdAt, order: .reverse)
            ]
        )
        let sessionDescriptor = FetchDescriptor<FocusSessionItem>(
            sortBy: [SortDescriptor(\.startedAt, order: .reverse)]
        )
        let countdownDescriptor = FetchDescriptor<CountdownItem>(
            sortBy: [SortDescriptor(\.targetDate)]
        )

        habits = ((try? context.fetch(habitDescriptor)) ?? [])
            .filter { $0.deletedAt == nil }
            .sorted { lhs, rhs in
                if lhs.isArchived != rhs.isArchived { return !lhs.isArchived }
                if lhs.sortOrder != rhs.sortOrder { return lhs.sortOrder < rhs.sortOrder }
                return lhs.name < rhs.name
            }
        checkins = (try? context.fetch(checkinDescriptor)) ?? []
        sessions = ((try? context.fetch(sessionDescriptor)) ?? []).filter { $0.deletedAt == nil }
        countdowns = ((try? context.fetch(countdownDescriptor)) ?? [])
            .filter { $0.deletedAt == nil }
            .sorted { lhs, rhs in
                if lhs.isPinned != rhs.isPinned { return lhs.isPinned }
                if lhs.sortOrder != rhs.sortOrder { return lhs.sortOrder < rhs.sortOrder }
                return lhs.targetDate < rhs.targetDate
            }
    }

    func save() {
        do {
            try context.save()
        } catch {
            errorMessage = error.localizedDescription
        }
        reload()
    }

    // MARK: - Habit CRUD

    @discardableResult
    func addHabit(
        name: String,
        emoji: String = "✓",
        colorHex: String = "#5B5BD6",
        frequency: HabitFrequency = .daily,
        daysOfWeek: [Int] = [],
        interval: Int = 1,
        targetCount: Int = SettingsStore.habitDailyGoal,
        startDate: Date = .now,
        reminderMinutes: Int? = nil
    ) -> HabitItem {
        let habit = HabitItem(
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            emoji: emoji,
            colorHex: colorHex,
            frequency: frequency,
            daysOfWeek: daysOfWeek.sorted(),
            interval: interval,
            targetCount: targetCount,
            startDate: startDate,
            reminderMinutes: reminderMinutes,
            sortOrder: (habits.map(\.sortOrder).max() ?? -1) + 1
        )
        context.insert(habit)
        save()
        HabitReminderScheduler.sync(habit)
        return habit
    }

    func saveHabit(_ habit: HabitItem) {
        habit.modifiedAt = .now
        save()
        HabitReminderScheduler.sync(habit)
    }

    func setArchived(_ archived: Bool, for habit: HabitItem) {
        habit.isArchived = archived
        habit.modifiedAt = .now
        save()
        HabitReminderScheduler.sync(habit)
    }

    /// Soft delete: the row and its check-in history stay in the store so a future
    /// Trash surface can restore it, but it leaves every list immediately.
    func deleteHabit(_ habit: HabitItem) {
        habit.deletedAt = .now
        habit.isArchived = true
        habit.modifiedAt = .now
        save()
        HabitReminderScheduler.sync(habit)
    }

    // MARK: - Check-ins

    @discardableResult
    func checkIn(
        _ habit: HabitItem,
        on date: Date = .now,
        value: Double = 1,
        note: String = ""
    ) -> HabitCheckinItem {
        let item = HabitCheckinItem(
            habitID: habit.id,
            date: Calendar.current.startOfDay(for: date),
            value: max(0, value),
            note: note.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        context.insert(item)
        habit.modifiedAt = .now
        save()
        return item
    }

    func skip(_ habit: HabitItem, on date: Date = .now) {
        let item = HabitCheckinItem(
            habitID: habit.id,
            date: Calendar.current.startOfDay(for: date),
            value: 0
        )
        item.kind = .skip
        context.insert(item)
        habit.modifiedAt = .now
        save()
    }

    /// Removes the newest record for the day. Used by "undo check-in" on a card
    /// and by the delete button next to a history row.
    func undoCheckIn(for habit: HabitItem, on date: Date = .now) {
        let day = Calendar.current.startOfDay(for: date)
        let items = checkins.filter {
            $0.habitID == habit.id && Calendar.current.isDate($0.date, inSameDayAs: day)
        }
        guard let newest = items.max(by: { $0.createdAt < $1.createdAt }) else { return }
        context.delete(newest)
        habit.modifiedAt = .now
        save()
    }

    func deleteCheckIn(_ checkin: HabitCheckinItem) {
        context.delete(checkin)
        if let habit = habits.first(where: { $0.id == checkin.habitID }) {
            habit.modifiedAt = .now
        }
        save()
    }

    func checkins(for habit: HabitItem) -> [HabitCheckinItem] {
        checkins.filter { $0.habitID == habit.id }
    }

    // MARK: - Focus

    @discardableResult
    func recordSession(
        type: FocusSessionType,
        taskID: UUID?,
        startedAt: Date,
        endedAt: Date,
        duration: TimeInterval,
        pausedDuration: TimeInterval,
        note: String = ""
    ) -> FocusSessionItem {
        let session = FocusSessionItem(
            taskID: taskID,
            startedAt: startedAt,
            endedAt: endedAt,
            duration: max(0, duration),
            pausedDuration: max(0, pausedDuration),
            type: type,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        context.insert(session)
        save()
        return session
    }

    func deleteSession(_ session: FocusSessionItem) {
        session.deletedAt = .now
        save()
    }

    private var calendar: Calendar { Calendar.current }

    func focusSeconds(on date: Date) -> TimeInterval {
        sessions
            .filter { $0.type == .focus && calendar.isDate($0.startedAt, inSameDayAs: date) }
            .reduce(0) { $0 + $1.duration }
    }

    func focusSeconds(in interval: DateInterval) -> TimeInterval {
        sessions
            .filter {
                $0.type == .focus
                    && $0.startedAt >= interval.start
                    && $0.startedAt < interval.end
            }
            .reduce(0) { $0 + $1.duration }
    }

    var todayFocusSeconds: TimeInterval { focusSeconds(on: .now) }

    var weekFocusSeconds: TimeInterval {
        guard let interval = calendar.dateInterval(of: .weekOfYear, for: .now) else { return 0 }
        return focusSeconds(in: interval)
    }

    var totalFocusSeconds: TimeInterval {
        sessions.filter { $0.type == .focus }.reduce(0) { $0 + $1.duration }
    }

    var sessionsToday: Int {
        sessions.filter { $0.type == .focus && calendar.isDate($0.startedAt, inSameDayAs: .now) }.count
    }

    var pomodorosToday: Int { sessionsToday }

    /// Seven (day, seconds) pairs ending today, oldest first. Used by the bar chart.
    func lastSevenDayTotals() -> [(day: Date, seconds: TimeInterval)] {
        let today = calendar.startOfDay(for: .now)
        return (0..<7).reversed().map { offset in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today) else {
                return (today, 0)
            }
            return (day, focusSeconds(on: day))
        }
    }

    // MARK: - Countdown

    @discardableResult
    func addCountdown(
        name: String,
        targetDate: Date,
        repeatYearly: Bool = false,
        colorHex: String = "#0A84FF",
        icon: String = "hourglass",
        reminderOffsets: [Int] = []
    ) -> CountdownItem {
        let countdown = CountdownItem(
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            targetDate: targetDate,
            repeatYearly: repeatYearly,
            reminderOffsets: reminderOffsets,
            colorHex: colorHex,
            icon: icon,
            sortOrder: (countdowns.map(\.sortOrder).max() ?? -1) + 1
        )
        context.insert(countdown)
        save()
        return countdown
    }

    func saveCountdown(_ countdown: CountdownItem) {
        countdown.modifiedAt = .now
        save()
    }

    func setArchived(_ archived: Bool, for countdown: CountdownItem) {
        countdown.isArchived = archived
        countdown.modifiedAt = .now
        save()
    }

    func deleteCountdown(_ countdown: CountdownItem) {
        countdown.deletedAt = .now
        countdown.modifiedAt = .now
        save()
    }

    var activeHabits: [HabitItem] { habits.filter { !$0.isArchived } }
    var archivedHabits: [HabitItem] { habits.filter { $0.isArchived } }
    var activeCountdowns: [CountdownItem] { countdowns.filter { !$0.isArchived } }
    var archivedCountdowns: [CountdownItem] { countdowns.filter { $0.isArchived } }
}

// MARK: - Store registry

/// One `ModuleStore` per `ModelContainer`, keyed by object identity.
///
/// The store keeps a strong reference to its container, so the key cannot be
/// recycled while the entry is alive.
@MainActor
private enum ModuleStoreRegistry {
    private static var stores: [ObjectIdentifier: ModuleStore] = [:]

    static func store(for container: ModelContainer) -> ModuleStore {
        let key = ObjectIdentifier(container)
        if let existing = stores[key] { return existing }
        let store = ModuleStore(container: container)
        stores[key] = store
        return store
    }
}

// MARK: - AppModel bridge

extension AppModel {
    /// The shared Habit / Focus / Countdown data layer for this model's store.
    var moduleStore: ModuleStore {
        ModuleStoreRegistry.store(for: container)
    }
}

// MARK: - Habit reminders

/// Schedules (or clears) the local notification for a habit.
///
/// Kept next to the module store because the reminder is a property of the habit
/// record, not of the task pipeline `ReminderService` owns.
enum HabitReminderScheduler {
    private static var center: UNUserNotificationCenter { .current() }

    static func requestAuthorization() {
        center.requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    static func sync(_ habit: HabitItem) {
        let base = "habit.\(habit.id.uuidString)"
        var identifiers = [base]
        identifiers.append(contentsOf: (1...7).map { "\(base).\($0)" })
        center.removePendingNotificationRequests(withIdentifiers: identifiers)

        guard habit.isActive, let minutes = habit.reminderMinutes else { return }
        let hour = minutes / 60
        let minute = minutes % 60

        let content = UNMutableNotificationContent()
        content.title = habit.name
        content.body = VeyraL10n.text(
            "habit.reminder.body",
            en: "Time to check in.",
            zh: "该打卡了。"
        )
        content.sound = .default

        if habit.frequency == .weekly, !habit.daysOfWeek.isEmpty {
            for weekday in habit.daysOfWeek.sorted() {
                var components = DateComponents()
                components.hour = hour
                components.minute = minute
                components.weekday = weekday
                let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
                let request = UNNotificationRequest(
                    identifier: "\(base).\(weekday)",
                    content: content,
                    trigger: trigger
                )
                center.add(request)
            }
        } else {
            var components = DateComponents()
            components.hour = hour
            components.minute = minute
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
            let request = UNNotificationRequest(
                identifier: base,
                content: content,
                trigger: trigger
            )
            center.add(request)
        }
    }
}
