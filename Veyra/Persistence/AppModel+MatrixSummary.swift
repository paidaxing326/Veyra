import Foundation
import SwiftData

// MARK: - Quadrant indices

/// Canonical Eisenhower quadrant indices.
///
/// These are the values persisted for a task, so they must never be renumbered.
/// `MatrixQuadrant.index` stores the same number.
enum MatrixQuadrantIndex {
    static let urgentImportant = 0
    static let notUrgentImportant = 1
    static let urgentNotImportant = 2
    static let notUrgentNotImportant = 3

    static let all = [urgentImportant, notUrgentImportant, urgentNotImportant, notUrgentNotImportant]

    /// Row-major order used by the 2×2 layout.
    ///
    /// TickTick puts "Not urgent & important" top-left, "Urgent & important" top-right,
    /// "Not urgent & not important" bottom-left and "Urgent & not important" bottom-right
    /// (the x axis is urgency, the y axis is importance). Keeping the same reading order
    /// is part of the UI/UX parity requirement.
    static let layoutOrder = [
        notUrgentImportant,
        urgentImportant,
        notUrgentNotImportant,
        urgentNotImportant
    ]

    static func romanNumeral(for index: Int) -> String {
        switch index {
        case urgentImportant: "I"
        case notUrgentImportant: "II"
        case urgentNotImportant: "III"
        case notUrgentNotImportant: "IV"
        default: ""
        }
    }

    /// Built-in quadrant titles are not stored in the model (they must follow the
    /// app language). Only user edits are stored in `MatrixQuadrant.name`.
    static func localizedTitle(for index: Int) -> String {
        switch index {
        case urgentImportant: String(localized: "matrix.quadrant.urgentImportant")
        case notUrgentImportant: String(localized: "matrix.quadrant.notUrgentImportant")
        case urgentNotImportant: String(localized: "matrix.quadrant.urgentNotImportant")
        case notUrgentNotImportant: String(localized: "matrix.quadrant.notUrgentNotImportant")
        default: ""
        }
    }

    /// Semantic colours taken from the design tokens: danger, warning, low, success.
    static func defaultColorHex(for index: Int) -> String {
        switch index {
        case urgentImportant: "#E5484D"
        case notUrgentImportant: "#C77A0A"
        case urgentNotImportant: "#2E7CD6"
        case notUrgentNotImportant: "#2F9E63"
        default: "#5B5BD6"
        }
    }
}

// MARK: - Assignment storage

/// Task → quadrant placement.
///
/// Matrix placement is *view metadata*: a task keeps living in its list and the matrix
/// only decides where it is displayed. Keeping it out of `TaskItem` avoids a schema
/// migration for a per-view preference and mirrors TickTick, where the matrix is a
/// view over existing tasks rather than a container.
///
/// The store is a thin `UserDefaults` dictionary keyed by profile, so it survives
/// relaunch, is local-only, and is trivially testable with an isolated suite.
struct MatrixAssignmentStore {
    static let keyPrefix = "matrix.assignments."
    /// Sentinel for a task the user removed from the matrix. It stays in its list but
    /// is not displayed in any quadrant until it is dragged back or restored.
    static let hidden = -1

    let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    private func key(_ profileID: UUID) -> String {
        Self.keyPrefix + profileID.uuidString
    }

    /// The raw stored value: a quadrant index, `hidden`, or `nil` (automatic).
    func rawIndex(for taskID: UUID, profileID: UUID) -> Int? {
        assignments(profileID: profileID)[taskID.uuidString]
    }

    /// The visible quadrant placement, or `nil` when the task is hidden/automatic.
    func index(for taskID: UUID, profileID: UUID) -> Int? {
        let raw = rawIndex(for: taskID, profileID: profileID)
        guard let raw, MatrixQuadrantIndex.all.contains(raw) else { return nil }
        return raw
    }

    func isHidden(taskID: UUID, profileID: UUID) -> Bool {
        rawIndex(for: taskID, profileID: profileID) == Self.hidden
    }

    func assignments(profileID: UUID) -> [String: Int] {
        guard let raw = defaults.dictionary(forKey: key(profileID)) as? [String: Int] else {
            return [:]
        }
        return raw
    }

    func setIndex(_ index: Int?, for taskID: UUID, profileID: UUID) {
        var current = assignments(profileID: profileID)
        if let index, index == Self.hidden || MatrixQuadrantIndex.all.contains(index) {
            current[taskID.uuidString] = index
        } else {
            current.removeValue(forKey: taskID.uuidString)
        }
        if current.isEmpty {
            defaults.removeObject(forKey: key(profileID))
        } else {
            defaults.set(current, forKey: key(profileID))
        }
    }

    func clear(profileID: UUID) {
        defaults.removeObject(forKey: key(profileID))
    }
}

// MARK: - Matrix model access

extension AppModel {
    private var matrixContext: ModelContext { container.mainContext }

    private static let selectedProfileKey = "matrix.selectedProfile"

    /// Every saved matrix view, default first, then manual order.
    var matrixProfiles: [MatrixProfile] {
        let descriptor = FetchDescriptor<MatrixProfile>(
            sortBy: [
                SortDescriptor(\.sortOrder),
                SortDescriptor(\.createdAt)
            ]
        )
        return (try? matrixContext.fetch(descriptor)) ?? []
    }

    var selectedMatrixProfileID: UUID? {
        get {
            guard let raw = UserDefaults.standard.string(forKey: Self.selectedProfileKey) else {
                return nil
            }
            return UUID(uuidString: raw)
        }
        set {
            if let newValue {
                UserDefaults.standard.set(newValue.uuidString, forKey: Self.selectedProfileKey)
            } else {
                UserDefaults.standard.removeObject(forKey: Self.selectedProfileKey)
            }
        }
    }

    var matrixAssignmentStore: MatrixAssignmentStore {
        MatrixAssignmentStore(defaults: .standard)
    }

    /// The profile the matrix is showing right now. Falls back to the default profile
    /// and creates one for a fresh store, so the matrix is never empty on first launch.
    var selectedMatrixProfile: MatrixProfile {
        let profiles = matrixProfiles
        if let id = selectedMatrixProfileID,
           let match = profiles.first(where: { $0.id == id }) {
            return match
        }
        if let fallback = profiles.first(where: { $0.isDefault }) ?? profiles.first {
            return fallback
        }
        return ensureDefaultMatrixProfile()
    }

    /// Creates the default profile (four quadrants) if the store has none.
    @discardableResult
    func ensureDefaultMatrixProfile() -> MatrixProfile {
        if let existing = matrixProfiles.first(where: { $0.isDefault }) {
            return existing
        }
        if let first = matrixProfiles.first {
            return first
        }

        let profile = MatrixProfile(name: "", isDefault: true, sortOrder: 0)
        matrixContext.insert(profile)
        for index in MatrixQuadrantIndex.all {
            matrixContext.insert(
                MatrixQuadrant(
                    profileID: profile.id,
                    index: index,
                    name: "",
                    colorHex: MatrixQuadrantIndex.defaultColorHex(for: index),
                    sortOrder: index
                )
            )
        }
        saveMatrixContext()
        objectWillChange.send()
        return profile
    }

    func matrixQuadrants(for profile: MatrixProfile? = nil) -> [MatrixQuadrant] {
        let profile = profile ?? selectedMatrixProfile
        let descriptor = FetchDescriptor<MatrixQuadrant>(sortBy: [SortDescriptor(\.sortOrder)])
        let all = (try? matrixContext.fetch(descriptor)) ?? []
        return all.filter { $0.profileID == profile.id }
    }

    func matrixQuadrant(_ index: Int, for profile: MatrixProfile? = nil) -> MatrixQuadrant? {
        matrixQuadrants(for: profile).first { $0.index == index }
    }

    /// Where a task belongs when the user has not placed it manually.
    ///
    /// Urgent = due (or starting) before the end of today. Important = priority high or
    /// medium. The rule is deliberately simple and deterministic so the matrix is useful
    /// the moment it is opened, before any dragging happens.
    static func inferredMatrixQuadrant(
        for task: TaskItem,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> Int {
        let startOfToday = calendar.startOfDay(for: now)
        let endOfToday = calendar.date(byAdding: .day, value: 1, to: startOfToday) ?? now

        var urgent = false
        if let due = task.dueDate { urgent = due < endOfToday }
        if let start = task.startDate { urgent = urgent || start < endOfToday }

        let important = task.priority >= 2

        switch (urgent, important) {
        case (true, true): return MatrixQuadrantIndex.urgentImportant
        case (false, true): return MatrixQuadrantIndex.notUrgentImportant
        case (true, false): return MatrixQuadrantIndex.urgentNotImportant
        case (false, false): return MatrixQuadrantIndex.notUrgentNotImportant
        }
    }

    /// A task's quadrant: explicit placement wins, `hidden` means removed from the
    /// matrix, otherwise the inferred default.
    /// - Parameter now: the reference "today" used for the urgency rule. Injectable so
    ///   tests can pin a calendar day instead of depending on the wall clock.
    func matrixQuadrantIndex(
        for task: TaskItem,
        profile: MatrixProfile? = nil,
        now: Date = .now
    ) -> Int {
        let profile = profile ?? selectedMatrixProfile
        return matrixIndex(
            for: task,
            assignments: matrixAssignmentStore.assignments(profileID: profile.id),
            now: now
        )
    }

    /// Same rule as `matrixQuadrantIndex`, but with the assignment dictionary supplied
    /// so bulk operations read `UserDefaults` once instead of once per task.
    private func matrixIndex(
        for task: TaskItem,
        assignments: [String: Int],
        now: Date = .now
    ) -> Int {
        if assignments[task.id.uuidString] == MatrixAssignmentStore.hidden {
            return MatrixAssignmentStore.hidden
        }
        if let stored = assignments[task.id.uuidString],
           MatrixQuadrantIndex.all.contains(stored) {
            return stored
        }
        return Self.inferredMatrixQuadrant(for: task, now: now)
    }

    func setMatrixQuadrant(_ index: Int?, for task: TaskItem, profile: MatrixProfile? = nil) {
        let profile = profile ?? selectedMatrixProfile
        if let index,
           index != MatrixAssignmentStore.hidden,
           !MatrixQuadrantIndex.all.contains(index) {
            return
        }
        matrixAssignmentStore.setIndex(index, for: task.id, profileID: profile.id)
        objectWillChange.send()
    }

    /// Hides the task from every quadrant. It stays in its list.
    func removeTaskFromMatrix(_ task: TaskItem, profile: MatrixProfile? = nil) {
        setMatrixQuadrant(MatrixAssignmentStore.hidden, for: task, profile: profile)
    }

    /// Clears a manual placement (including "removed from matrix") so the task returns
    /// to its inferred quadrant.
    func showTaskInMatrix(_ task: TaskItem, profile: MatrixProfile? = nil) {
        setMatrixQuadrant(nil, for: task, profile: profile)
    }

    /// Tasks explicitly removed from this matrix view.
    func matrixHiddenTasks(profile: MatrixProfile? = nil) -> [TaskItem] {
        let profile = profile ?? selectedMatrixProfile
        let assignments = matrixAssignmentStore.assignments(profileID: profile.id)
        return Self.sortMatrixTasks(
            activeTasks.filter {
                matrixIndex(for: $0, assignments: assignments) == MatrixAssignmentStore.hidden
            }
        )
    }

    /// One pass over the task store, grouped by quadrant. Used by the matrix view so a
    /// drag-hover re-render does not rescan every quadrant.
    func matrixTasksByQuadrant(profile: MatrixProfile? = nil) -> [Int: [TaskItem]] {
        let resolved = profile ?? selectedMatrixProfile
        let assignments = matrixAssignmentStore.assignments(profileID: resolved.id)
        var grouped: [Int: [TaskItem]] = [:]
        for task in activeTasks where task.status != .wontDo {
            let index = matrixIndex(for: task, assignments: assignments)
            guard index != MatrixAssignmentStore.hidden else { continue }
            grouped[index, default: []].append(task)
        }
        return grouped.mapValues(Self.sortMatrixTasks)
    }

    func matrixTasks(in index: Int, profile: MatrixProfile? = nil) -> [TaskItem] {
        let profile = profile ?? selectedMatrixProfile
        let assignments = matrixAssignmentStore.assignments(profileID: profile.id)
        return Self.sortMatrixTasks(
            activeTasks.filter {
                $0.status != .wontDo
                    && index != MatrixAssignmentStore.hidden
                    && matrixIndex(for: $0, assignments: assignments) == index
            }
        )
    }

    func matrixQuadrantCounts(profile: MatrixProfile? = nil) -> [Int] {
        let grouped = matrixTasksByQuadrant(profile: profile)
        return MatrixQuadrantIndex.all.map { grouped[$0]?.count ?? 0 }
    }

    func matrixCompletedCounts(profile: MatrixProfile? = nil) -> [Int] {
        let grouped = matrixTasksByQuadrant(profile: profile)
        return MatrixQuadrantIndex.all.map { index in
            grouped[index]?.filter(\.isCompleted).count ?? 0
        }
    }

    /// Stable ordering inside a quadrant: open before completed, then due date
    /// ascending (no date last), then priority, then newest first.
    static func sortMatrixTasks(_ tasks: [TaskItem]) -> [TaskItem] {
        tasks.sorted { lhs, rhs in
            if lhs.isCompleted != rhs.isCompleted { return !lhs.isCompleted }
            switch (lhs.dueDate, rhs.dueDate) {
            case let (left?, right?):
                if left != right { return left < right }
            case (nil, .some):
                return false
            case (.some, nil):
                return true
            case (nil, nil):
                break
            }
            if lhs.priority != rhs.priority { return lhs.priority > rhs.priority }
            if lhs.createdAt != rhs.createdAt { return lhs.createdAt > rhs.createdAt }
            return lhs.id.uuidString < rhs.id.uuidString
        }
    }

    // MARK: Profile CRUD

    @discardableResult
    func addMatrixProfile(name: String) -> MatrixProfile {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let order = (matrixProfiles.map(\.sortOrder).max() ?? -1) + 1
        let profile = MatrixProfile(name: trimmed, isDefault: false, sortOrder: order)
        matrixContext.insert(profile)
        for index in MatrixQuadrantIndex.all {
            matrixContext.insert(
                MatrixQuadrant(
                    profileID: profile.id,
                    index: index,
                    name: "",
                    colorHex: MatrixQuadrantIndex.defaultColorHex(for: index),
                    sortOrder: index
                )
            )
        }
        selectedMatrixProfileID = profile.id
        saveMatrixContext()
        objectWillChange.send()
        return profile
    }

    func renameMatrixProfile(_ profile: MatrixProfile, to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        profile.name = trimmed
        profile.modifiedAt = .now
        saveMatrixContext()
        objectWillChange.send()
    }

    func renameMatrixQuadrant(_ quadrant: MatrixQuadrant, to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        quadrant.name = trimmed
        quadrant.modifiedAt = .now
        saveMatrixContext()
        objectWillChange.send()
    }

    func deleteMatrixProfile(_ profile: MatrixProfile) {
        matrixAssignmentStore.clear(profileID: profile.id)
        for quadrant in matrixQuadrants(for: profile) {
            matrixContext.delete(quadrant)
        }
        matrixContext.delete(profile)
        saveMatrixContext()
        if selectedMatrixProfileID == profile.id {
            selectedMatrixProfileID = matrixProfiles.first?.id
        }
        objectWillChange.send()
    }

    private func saveMatrixContext() {
        do {
            try matrixContext.save()
        } catch {
            errorMessage = String(
                localized: "matrix.error.save"
            )
        }
    }
}

// MARK: - Summary statistics

struct SummaryStats: Equatable {
    let completedToday: Int
    let createdToday: Int
    let overdue: Int
    let open: Int
    let completedThisWeek: Int
    let createdThisWeek: Int
    let openDueToday: Int
    let openDueThisWeek: Int
    let completionRateToday: Double
    let completionRateWeek: Double
}

struct WeeklyReviewStats {
    let completed: Int
    let created: Int
    let overdue: Int
    let openDueThisWeek: Int
    let completionRate: Double
    let completedTasks: [TaskItem]
    let overdueTasks: [TaskItem]
    let upcomingTasks: [TaskItem]
    let suggestions: [TaskItem]
}

extension AppModel {
    private static func startOfWeek(_ date: Date, calendar: Calendar) -> Date {
        calendar.dateInterval(of: .weekOfYear, for: date)?.start
            ?? calendar.startOfDay(for: date)
    }

    /// All summary numbers in one pass, computed from the same `activeTasks` snapshot
    /// the lists use so the cards can never disagree with a filtered list.
    func summaryStats(
        now: Date = .now,
        calendar: Calendar = .current
    ) -> SummaryStats {
        let startOfToday = calendar.startOfDay(for: now)
        let endOfToday = calendar.date(byAdding: .day, value: 1, to: startOfToday) ?? now
        let weekStart = Self.startOfWeek(now, calendar: calendar)
        let nextWeek = calendar.date(byAdding: .day, value: 7, to: weekStart) ?? now

        var completedToday = 0
        var createdToday = 0
        var overdue = 0
        var open = 0
        var completedThisWeek = 0
        var createdThisWeek = 0
        var openDueToday = 0
        var openDueThisWeek = 0

        for task in activeTasks {
            // "Created" describes capture, not the current state, so completed and
            // abandoned tasks still count.
            if task.createdAt >= startOfToday && task.createdAt < endOfToday { createdToday += 1 }
            if task.createdAt >= weekStart && task.createdAt < nextWeek { createdThisWeek += 1 }

            if let completed = task.completedAt {
                if completed >= startOfToday && completed < endOfToday { completedToday += 1 }
                if completed >= weekStart && completed < nextWeek { completedThisWeek += 1 }
                continue
            }
            if task.status == .wontDo { continue }

            open += 1

            if let due = task.dueDate {
                if due < startOfToday { overdue += 1 }
                if due < endOfToday { openDueToday += 1 }
                if due >= weekStart && due < nextWeek { openDueThisWeek += 1 }
            }
        }

        func rate(_ completed: Int, _ outstanding: Int) -> Double {
            let total = completed + outstanding
            return total == 0 ? 0 : Double(completed) / Double(total)
        }

        return SummaryStats(
            completedToday: completedToday,
            createdToday: createdToday,
            overdue: overdue,
            open: open,
            completedThisWeek: completedThisWeek,
            createdThisWeek: createdThisWeek,
            openDueToday: openDueToday,
            openDueThisWeek: openDueThisWeek,
            completionRateToday: rate(completedToday, openDueToday),
            completionRateWeek: rate(completedThisWeek, openDueThisWeek)
        )
    }

    /// Completed tasks, newest completion first.
    func recentlyCompletedTasks(limit: Int = 8) -> [TaskItem] {
        Array(
            activeTasks
                .filter { $0.completedAt != nil }
                .sorted { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) }
                .prefix(limit)
        )
    }

    /// Open tasks due today (or already overdue), used by Plan My Day.
    func planMyDayTasks(now: Date = .now, calendar: Calendar = .current) -> [TaskItem] {
        let endOfToday = calendar.date(
            byAdding: .day, value: 1, to: calendar.startOfDay(for: now)
        ) ?? now
        return Self.sortMatrixTasks(
            activeTasks.filter { task in
                guard !task.isCompleted, task.status != .wontDo else { return false }
                guard let due = task.dueDate else { return false }
                return due < endOfToday
            }
        )
    }

    func weeklyReviewStats(
        weekStart: Date,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> WeeklyReviewStats {
        let weekEnd = calendar.date(byAdding: .day, value: 7, to: weekStart) ?? weekStart
        let startOfToday = calendar.startOfDay(for: now)

        var completed = 0
        var created = 0
        var overdue = 0
        var openDueThisWeek = 0
        var completedTasks: [TaskItem] = []
        var overdueTasks: [TaskItem] = []
        var upcomingTasks: [TaskItem] = []

        for task in activeTasks {
            if let completedAt = task.completedAt {
                if completedAt >= weekStart && completedAt < weekEnd {
                    completed += 1
                    completedTasks.append(task)
                }
                continue
            }
            if task.status == .wontDo { continue }

            if task.createdAt >= weekStart && task.createdAt < weekEnd { created += 1 }

            guard let due = task.dueDate else { continue }
            if due < startOfToday {
                overdue += 1
                overdueTasks.append(task)
            } else if due >= weekStart && due < weekEnd {
                openDueThisWeek += 1
                upcomingTasks.append(task)
            }
        }

        let total = completed + openDueThisWeek
        let completionRate = total == 0 ? 0 : Double(completed) / Double(total)

        var suggestions: [TaskItem] = []
        var seen = Set<UUID>()
        for task in overdueTasks + upcomingTasks {
            guard seen.insert(task.id).inserted else { continue }
            if task.priority >= 2 || overdueTasks.contains(where: { $0.id == task.id }) {
                suggestions.append(task)
            }
        }
        suggestions = Array(suggestions.prefix(6))

        return WeeklyReviewStats(
            completed: completed,
            created: created,
            overdue: overdue,
            openDueThisWeek: openDueThisWeek,
            completionRate: completionRate,
            completedTasks: completedTasks.sorted {
                ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast)
            },
            overdueTasks: Self.sortMatrixTasks(overdueTasks),
            upcomingTasks: Self.sortMatrixTasks(upcomingTasks),
            suggestions: Self.sortMatrixTasks(suggestions)
        )
    }
}

// MARK: - Weekly reflection

struct WeeklyReflection: Codable, Equatable {
    var fulfilling = ""
    var obstacles = ""
    var milestones = ""
    var takeaways = ""

    var isEmpty: Bool {
        fulfilling.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && obstacles.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && milestones.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && takeaways.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

extension AppModel {
    private static let reflectionKeyPrefix = "weeklyreview.reflection."

    private func reflectionKey(_ weekStart: Date) -> String {
        Self.reflectionKeyPrefix + String(Int(weekStart.timeIntervalSince1970))
    }

    func weeklyReflection(weekStart: Date) -> WeeklyReflection {
        guard let data = UserDefaults.standard.data(forKey: reflectionKey(weekStart)),
              let value = try? JSONDecoder().decode(WeeklyReflection.self, from: data) else {
            return WeeklyReflection()
        }
        return value
    }

    func setWeeklyReflection(_ reflection: WeeklyReflection, weekStart: Date) {
        guard let data = try? JSONEncoder().encode(reflection) else { return }
        if reflection.isEmpty {
            UserDefaults.standard.removeObject(forKey: reflectionKey(weekStart))
        } else {
            UserDefaults.standard.set(data, forKey: reflectionKey(weekStart))
        }
    }

    func clearWeeklyReflection(weekStart: Date) {
        UserDefaults.standard.removeObject(forKey: reflectionKey(weekStart))
        objectWillChange.send()
    }

    /// Persists the reflection as a note in the selected week's title, mirroring
    /// TickTick's "Save as note" action. Returns the new note's identifier.
    @discardableResult
    func saveWeeklyReflectionAsNote(weekStart: Date) -> UUID? {
        let reflection = weeklyReflection(weekStart: weekStart)
        guard !reflection.isEmpty else { return nil }

        let calendar = Calendar.current
        let end = calendar.date(byAdding: .day, value: 6, to: weekStart) ?? weekStart
        let title = String(localized: "weeklyReview.noteTitle")
            + " · "
            + weekStart.formatted(date: .abbreviated, time: .omitted)
            + " – "
            + end.formatted(date: .abbreviated, time: .omitted)

        var lines: [String] = []
        if !reflection.fulfilling.isEmpty {
            lines.append(String(localized: "weeklyReview.prompt.fulfilling") + "\n" + reflection.fulfilling)
        }
        if !reflection.obstacles.isEmpty {
            lines.append(String(localized: "weeklyReview.prompt.obstacles") + "\n" + reflection.obstacles)
        }
        if !reflection.milestones.isEmpty {
            lines.append(String(localized: "weeklyReview.prompt.milestones") + "\n" + reflection.milestones)
        }
        if !reflection.takeaways.isEmpty {
            lines.append(String(localized: "weeklyReview.prompt.takeaways") + "\n" + reflection.takeaways)
        }

        let note = NoteItem(
            title: title,
            body: lines.joined(separator: "\n\n"),
            projectID: nil,
            tags: ["Weekly Review"]
        )
        matrixContext.insert(note)
        saveMatrixContext()
        objectWillChange.send()
        return note.id
    }
}
