import XCTest
import SwiftData
@testable import Veyra

/// M1.3-C Workstream E — Eisenhower matrix.
///
/// Covers the default profile, the explicit-vs-inferred placement rule, counts,
/// profile CRUD and the "matrix is a view, tasks stay in their lists" contract.
@MainActor
final class MatrixAssignmentTests: XCTestCase {

    private var model: AppModel!

    override func setUp() async throws {
        model = AppModel(inMemory: true)
    }

    override func tearDown() async throws {
        let defaults = UserDefaults.standard
        for key in defaults.dictionaryRepresentation().keys
        where key.hasPrefix(MatrixAssignmentStore.keyPrefix) || key == "matrix.selectedProfile" {
            defaults.removeObject(forKey: key)
        }
        model = nil
    }

    private func task(_ title: String) -> TaskItem? {
        model.tasks.first { $0.title == title }
    }

    // MARK: - Default profile

    func testDefaultProfileIsCreatedWithFourQuadrants() throws {
        let profile = model.ensureDefaultMatrixProfile()

        XCTAssertTrue(profile.isDefault)
        XCTAssertEqual(profile.name, "")

        let quadrants = model.matrixQuadrants(for: profile)
        XCTAssertEqual(quadrants.count, 4)
        XCTAssertEqual(Set(quadrants.map(\.index)), Set(MatrixQuadrantIndex.all))
        XCTAssertTrue(quadrants.allSatisfy { $0.name.isEmpty })
    }

    func testDefaultProfileIsReusedInsteadOfDuplicated() {
        let first = model.ensureDefaultMatrixProfile()
        let second = model.ensureDefaultMatrixProfile()

        XCTAssertEqual(first.id, second.id)
        XCTAssertEqual(model.matrixProfiles.count, 1)
    }

    func testLayoutOrderMatchesTickTickReadingOrder() {
        // Top-left Q2, top-right Q1, bottom-left Q4, bottom-right Q3.
        XCTAssertEqual(
            MatrixQuadrantIndex.layoutOrder,
            [
                MatrixQuadrantIndex.notUrgentImportant,
                MatrixQuadrantIndex.urgentImportant,
                MatrixQuadrantIndex.notUrgentNotImportant,
                MatrixQuadrantIndex.urgentNotImportant
            ]
        )
    }

    // MARK: - Inference

    func testInferredQuadrantFollowsUrgencyAndImportance() throws {
        let calendar = Calendar.current
        let now = Date.now
        let yesterday = try XCTUnwrap(calendar.date(byAdding: .day, value: -1, to: now))
        let nextWeek = try XCTUnwrap(calendar.date(byAdding: .day, value: 8, to: now))

        model.addTask(title: "overdue-high", dueDate: yesterday, priority: 3)
        model.addTask(title: "today-low", dueDate: now, priority: 0)
        model.addTask(title: "nextweek-high", dueDate: nextWeek, priority: 3)
        model.addTask(title: "nodate-low", priority: 0)

        XCTAssertEqual(
            model.matrixQuadrantIndex(for: try XCTUnwrap(task("overdue-high"))),
            MatrixQuadrantIndex.urgentImportant
        )
        XCTAssertEqual(
            model.matrixQuadrantIndex(for: try XCTUnwrap(task("today-low"))),
            MatrixQuadrantIndex.urgentNotImportant
        )
        XCTAssertEqual(
            model.matrixQuadrantIndex(for: try XCTUnwrap(task("nextweek-high"))),
            MatrixQuadrantIndex.notUrgentImportant
        )
        XCTAssertEqual(
            model.matrixQuadrantIndex(for: try XCTUnwrap(task("nodate-low"))),
            MatrixQuadrantIndex.notUrgentNotImportant
        )
    }

    func testInferredQuadrantTreatsStartDateAsUrgent() throws {
        let now = Date.now
        model.addTask(title: "starts-now", startDate: now, priority: 0)

        XCTAssertEqual(
            model.matrixQuadrantIndex(for: try XCTUnwrap(task("starts-now"))),
            MatrixQuadrantIndex.urgentNotImportant
        )
    }

    // MARK: - Assignment

    func testManualAssignmentWinsOverInference() throws {
        _ = model.ensureDefaultMatrixProfile()
        model.addTask(title: "manual", dueDate: Date.now, priority: 3)
        let task = try XCTUnwrap(task("manual"))

        XCTAssertEqual(
            model.matrixQuadrantIndex(for: task),
            MatrixQuadrantIndex.urgentImportant
        )

        model.setMatrixQuadrant(MatrixQuadrantIndex.notUrgentNotImportant, for: task)

        XCTAssertEqual(
            model.matrixQuadrantIndex(for: task),
            MatrixQuadrantIndex.notUrgentNotImportant
        )
        XCTAssertEqual(model.matrixQuadrantCounts(), [0, 0, 0, 1])
    }

    func testRemovingFromMatrixHidesTheTask() throws {
        _ = model.ensureDefaultMatrixProfile()
        model.addTask(title: "revert", dueDate: Date.now, priority: 3)
        let task = try XCTUnwrap(task("revert"))

        model.setMatrixQuadrant(MatrixQuadrantIndex.notUrgentImportant, for: task)
        model.removeTaskFromMatrix(task)

        XCTAssertEqual(
            model.matrixQuadrantIndex(for: task),
            MatrixAssignmentStore.hidden
        )
        XCTAssertTrue(model.matrixTasks(in: MatrixQuadrantIndex.notUrgentImportant).isEmpty)
        XCTAssertEqual(model.matrixHiddenTasks().map(\.title), ["revert"])
    }

    func testShowingAHiddenTaskRestoresItsInferredQuadrant() throws {
        _ = model.ensureDefaultMatrixProfile()
        model.addTask(title: "revert", dueDate: Date.now, priority: 3)
        let task = try XCTUnwrap(task("revert"))

        model.removeTaskFromMatrix(task)
        model.showTaskInMatrix(task)

        XCTAssertEqual(
            model.matrixQuadrantIndex(for: task),
            MatrixQuadrantIndex.urgentImportant
        )
        XCTAssertTrue(model.matrixHiddenTasks().isEmpty)
    }

    func testMovingBetweenQuadrantsUpdatesCounts() throws {
        _ = model.ensureDefaultMatrixProfile()
        model.addTask(title: "mover", dueDate: Date.now, priority: 0)
        let task = try XCTUnwrap(task("mover"))

        model.setMatrixQuadrant(MatrixQuadrantIndex.urgentImportant, for: task)
        XCTAssertEqual(model.matrixQuadrantCounts(), [1, 0, 0, 0])

        model.setMatrixQuadrant(MatrixQuadrantIndex.notUrgentImportant, for: task)
        XCTAssertEqual(model.matrixQuadrantCounts(), [0, 1, 0, 0])
    }

    func testQuadrantCountsIncludeCompletedTasks() throws {
        _ = model.ensureDefaultMatrixProfile()
        model.addTask(title: "done", dueDate: Date.now, priority: 3)
        let task = try XCTUnwrap(task("done"))
        model.toggleCompletion(task)

        XCTAssertEqual(model.matrixQuadrantCounts(), [1, 0, 0, 0])
        XCTAssertEqual(model.matrixCompletedCounts(), [1, 0, 0, 0])
    }

    func testMatrixExcludesTrashedAndWontDoTasks() throws {
        _ = model.ensureDefaultMatrixProfile()
        model.addTask(title: "trashed", dueDate: Date.now, priority: 3)
        model.addTask(title: "abandoned", dueDate: Date.now, priority: 3)

        let trashed = try XCTUnwrap(task("trashed"))
        let abandoned = try XCTUnwrap(task("abandoned"))
        model.softDeleteTask(trashed)
        model.setWontDo(true, for: abandoned)

        XCTAssertEqual(model.matrixQuadrantCounts(), [0, 0, 0, 0])
    }

    func testSortingPutsOpenBeforeCompletedThenDueDate() throws {
        _ = model.ensureDefaultMatrixProfile()
        let now = Date.now
        model.addTask(title: "later", dueDate: now.addingTimeInterval(3600), priority: 3)
        model.addTask(title: "sooner", dueDate: now, priority: 3)
        model.addTask(title: "finished", dueDate: now, priority: 3)

        // Pin the quadrant explicitly: this test is about ordering, and a wall-clock
        // "one hour from now" can cross midnight and turn into "tomorrow".
        let later = try XCTUnwrap(task("later"))
        let sooner = try XCTUnwrap(task("sooner"))
        let finished = try XCTUnwrap(task("finished"))
        model.setMatrixQuadrant(MatrixQuadrantIndex.urgentImportant, for: later)
        model.setMatrixQuadrant(MatrixQuadrantIndex.urgentImportant, for: sooner)
        model.setMatrixQuadrant(MatrixQuadrantIndex.urgentImportant, for: finished)
        model.toggleCompletion(finished)

        let titles = model.matrixTasks(in: MatrixQuadrantIndex.urgentImportant).map(\.title)
        XCTAssertEqual(titles, ["sooner", "later", "finished"])
    }

    func testLaterTodayIsUrgentImportant() throws {
        let profile = model.ensureDefaultMatrixProfile()
        let now = fixedDate(2026, 1, 1, 10)
        model.addTask(title: "later-today", dueDate: fixedDate(2026, 1, 1, 23), priority: 3)
        let task = try XCTUnwrap(task("later-today"))

        XCTAssertEqual(
            model.matrixQuadrantIndex(for: task, profile: profile, now: now),
            MatrixQuadrantIndex.urgentImportant
        )
    }

    func testDueTomorrowIsNotUrgent() throws {
        let profile = model.ensureDefaultMatrixProfile()
        let now = fixedDate(2026, 1, 1, 10)
        model.addTask(title: "tomorrow", dueDate: fixedDate(2026, 1, 2, 0, minute: 30), priority: 3)
        let task = try XCTUnwrap(task("tomorrow"))

        XCTAssertEqual(
            model.matrixQuadrantIndex(for: task, profile: profile, now: now),
            MatrixQuadrantIndex.notUrgentImportant
        )
    }

    private func fixedDate(
        _ year: Int,
        _ month: Int,
        _ day: Int,
        _ hour: Int,
        minute: Int = 0
    ) -> Date {
        Calendar.current.date(
            from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)
        )!
    }

    // MARK: - Profiles

    func testAddingAProfileCreatesIndependentQuadrantsAndAssignments() throws {
        let first = model.ensureDefaultMatrixProfile()
        let second = model.addMatrixProfile(name: "Deep Work")

        XCTAssertEqual(model.matrixProfiles.count, 2)
        XCTAssertEqual(model.matrixQuadrants(for: second).count, 4)
        XCTAssertEqual(model.selectedMatrixProfileID, second.id)

        model.addTask(title: "scoped", dueDate: Date.now, priority: 0)
        let task = try XCTUnwrap(task("scoped"))

        model.setMatrixQuadrant(MatrixQuadrantIndex.urgentImportant, for: task, profile: first)
        model.setMatrixQuadrant(MatrixQuadrantIndex.notUrgentImportant, for: task, profile: second)

        XCTAssertEqual(
            model.matrixQuadrantIndex(for: task, profile: first),
            MatrixQuadrantIndex.urgentImportant
        )
        XCTAssertEqual(
            model.matrixQuadrantIndex(for: task, profile: second),
            MatrixQuadrantIndex.notUrgentImportant
        )
    }

    func testRenamingAProfilePersists() {
        let profile = model.addMatrixProfile(name: "Before")
        model.renameMatrixProfile(profile, to: "  After  ")

        XCTAssertEqual(profile.name, "After")
        XCTAssertEqual(model.matrixProfiles.first { $0.id == profile.id }?.name, "After")
    }

    func testDeletingAProfileClearsItsAssignments() throws {
        let profile = model.addMatrixProfile(name: "Temp")
        model.addTask(title: "temp-task", dueDate: Date.now, priority: 0)
        let task = try XCTUnwrap(task("temp-task"))
        model.setMatrixQuadrant(MatrixQuadrantIndex.notUrgentImportant, for: task, profile: profile)

        XCTAssertNotNil(
            model.matrixAssignmentStore.index(for: task.id, profileID: profile.id)
        )

        model.deleteMatrixProfile(profile)

        XCTAssertFalse(model.matrixProfiles.contains { $0.id == profile.id })
        XCTAssertNil(model.matrixAssignmentStore.index(for: task.id, profileID: profile.id))
    }

    // MARK: - Store

    func testAssignmentStoreRoundTripsAndClears() {
        let suite = "test.matrix.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let store = MatrixAssignmentStore(defaults: defaults)
        let profileID = UUID()
        let taskID = UUID()

        XCTAssertNil(store.index(for: taskID, profileID: profileID))

        store.setIndex(MatrixQuadrantIndex.urgentImportant, for: taskID, profileID: profileID)
        XCTAssertEqual(
            store.index(for: taskID, profileID: profileID),
            MatrixQuadrantIndex.urgentImportant
        )

        store.setIndex(nil, for: taskID, profileID: profileID)
        XCTAssertNil(store.index(for: taskID, profileID: profileID))
    }

    func testAssignmentStoreRoundTripsTheHiddenSentinel() {
        let suite = "test.matrix.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let store = MatrixAssignmentStore(defaults: defaults)
        let profileID = UUID()
        let taskID = UUID()

        store.setIndex(MatrixAssignmentStore.hidden, for: taskID, profileID: profileID)
        XCTAssertTrue(store.isHidden(taskID: taskID, profileID: profileID))
        XCTAssertNil(store.index(for: taskID, profileID: profileID))
    }

    func testAssignmentStoreIgnoresOutOfRangeIndices() {
        let suite = "test.matrix.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let store = MatrixAssignmentStore(defaults: defaults)
        let profileID = UUID()
        let taskID = UUID()

        store.setIndex(99, for: taskID, profileID: profileID)
        XCTAssertNil(store.index(for: taskID, profileID: profileID))
    }
}
