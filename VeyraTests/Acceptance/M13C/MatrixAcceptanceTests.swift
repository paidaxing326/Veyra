import XCTest
@testable import Veyra

/// M1.3-C acceptance — Eisenhower matrix.
///
/// Independent of `MatrixAssignmentTests` (which the coding role owns). These tests
/// re-derive the product behaviour from `SPRINT_M13C` + `UIUX_SIMILARITY_RUBRIC`:
/// the matrix is a *view* over existing tasks, explicit placement beats inference,
/// and the 2×2 reading order matches TickTick.
@MainActor
final class MatrixAcceptanceTests: XCTestCase {

    private var model: AppModel!
    private var calendar: Calendar { Calendar.current }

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

    private var startOfToday: Date { calendar.startOfDay(for: .now) }

    private func day(_ offset: Int) -> Date {
        calendar.date(byAdding: .day, value: offset, to: startOfToday)!
    }

    private func task(_ title: String) -> TaskItem? {
        model.tasks.first { $0.title == title }
    }

    // MARK: - Default profile

    func testFreshStoreGetsOneDefaultProfileWithFourQuadrants() {
        let profile = model.ensureDefaultMatrixProfile()

        XCTAssertTrue(profile.isDefault)
        XCTAssertEqual(model.matrixProfiles.count, 1)

        let quadrants = model.matrixQuadrants(for: profile)
        XCTAssertEqual(quadrants.count, 4)
        XCTAssertEqual(Set(quadrants.map(\.index)), Set([0, 1, 2, 3]))
        XCTAssertEqual(quadrants.map(\.name), ["", "", "", ""])
    }

    func testDefaultProfileIsIdempotent() {
        let first = model.ensureDefaultMatrixProfile()
        let second = model.ensureDefaultMatrixProfile()

        XCTAssertEqual(first.id, second.id)
        XCTAssertEqual(model.matrixProfiles.count, 1)
        XCTAssertEqual(model.matrixQuadrants(for: first).count, 4)
    }

    func testLayoutOrderIsTopLeftImportantNotUrgentThenUrgentImportant() {
        // TickTick reading order: II (top-left), I (top-right), IV, III.
        XCTAssertEqual(MatrixQuadrantIndex.layoutOrder, [1, 0, 3, 2])
        XCTAssertEqual(MatrixQuadrantIndex.romanNumeral(for: 0), "I")
        XCTAssertEqual(MatrixQuadrantIndex.romanNumeral(for: 1), "II")
        XCTAssertEqual(MatrixQuadrantIndex.romanNumeral(for: 2), "III")
        XCTAssertEqual(MatrixQuadrantIndex.romanNumeral(for: 3), "IV")
    }

    // MARK: - Auto classification

    func testAutoClassificationCoversAllFourQuadrants() throws {
        _ = model.ensureDefaultMatrixProfile()
        model.addTask(title: "q1", dueDate: day(-1), priority: 3)
        model.addTask(title: "q2", dueDate: day(5), priority: 3)
        model.addTask(title: "q3", dueDate: day(-1), priority: 0)
        model.addTask(title: "q4", dueDate: nil, priority: 0)

        XCTAssertEqual(model.matrixQuadrantIndex(for: task("q1")!), MatrixQuadrantIndex.urgentImportant)
        XCTAssertEqual(model.matrixQuadrantIndex(for: task("q2")!), MatrixQuadrantIndex.notUrgentImportant)
        XCTAssertEqual(model.matrixQuadrantIndex(for: task("q3")!), MatrixQuadrantIndex.urgentNotImportant)
        XCTAssertEqual(model.matrixQuadrantIndex(for: task("q4")!), MatrixQuadrantIndex.notUrgentNotImportant)
    }

    func testStartDateAlsoCountsAsUrgent() throws {
        _ = model.ensureDefaultMatrixProfile()
        model.addTask(title: "starts-today", startDate: day(0), priority: 3)

        XCTAssertEqual(
            model.matrixQuadrantIndex(for: task("starts-today")!),
            MatrixQuadrantIndex.urgentImportant
        )
    }

    func testDueTomorrowIsNotUrgent() throws {
        _ = model.ensureDefaultMatrixProfile()
        model.addTask(title: "tomorrow", dueDate: day(1), priority: 3)

        XCTAssertEqual(
            model.matrixQuadrantIndex(for: task("tomorrow")!),
            MatrixQuadrantIndex.notUrgentImportant
        )
    }

    // MARK: - Explicit placement (the drop half of drag & drop)

    func testExplicitPlacementOverridesInferenceAndMovesTheCounts() throws {
        _ = model.ensureDefaultMatrixProfile()
        model.addTask(title: "moved", dueDate: day(-1), priority: 0)
        let task = try XCTUnwrap(task("moved"))

        // Inferred: urgent + unimportant.
        XCTAssertEqual(model.matrixQuadrantIndex(for: task), MatrixQuadrantIndex.urgentNotImportant)

        model.setMatrixQuadrant(MatrixQuadrantIndex.notUrgentImportant, for: task)
        XCTAssertEqual(model.matrixQuadrantIndex(for: task), MatrixQuadrantIndex.notUrgentImportant)
        XCTAssertEqual(model.matrixQuadrantCounts(), [0, 1, 0, 0])
    }

    func testRemovingFromMatrixHidesTheTaskButKeepsItInItsList() throws {
        _ = model.ensureDefaultMatrixProfile()
        model.addTask(title: "hidden", dueDate: day(-1), priority: 3)
        let task = try XCTUnwrap(task("hidden"))

        model.removeTaskFromMatrix(task)

        XCTAssertTrue(model.matrixHiddenTasks().contains { $0.id == task.id })
        XCTAssertEqual(model.matrixQuadrantCounts(), [0, 0, 0, 0])
        XCTAssertEqual(model.activeTasks.count, 1, "the matrix is a view, not a container")
        XCTAssertEqual(model.tasks.first?.title, "hidden")
    }

    func testRestoreClearsTheHiddenSentinelAndReturnsToInference() throws {
        _ = model.ensureDefaultMatrixProfile()
        model.addTask(title: "restored", dueDate: day(-1), priority: 3)
        let task = try XCTUnwrap(task("restored"))

        model.removeTaskFromMatrix(task)
        model.showTaskInMatrix(task)

        XCTAssertFalse(model.matrixHiddenTasks().contains { $0.id == task.id })
        XCTAssertEqual(model.matrixQuadrantIndex(for: task), MatrixQuadrantIndex.urgentImportant)
    }

    func testInvalidQuadrantIndexIsIgnored() throws {
        _ = model.ensureDefaultMatrixProfile()
        model.addTask(title: "guard", dueDate: day(-1), priority: 3)
        let task = try XCTUnwrap(task("guard"))

        model.setMatrixQuadrant(99, for: task)

        XCTAssertEqual(model.matrixQuadrantIndex(for: task), MatrixQuadrantIndex.urgentImportant)
    }

    // MARK: - Counts

    func testQuadrantCountsAreReturnedInCanonicalOrder() {
        _ = model.ensureDefaultMatrixProfile()
        model.addTask(title: "a", dueDate: day(-1), priority: 3)
        model.addTask(title: "b", dueDate: day(5), priority: 3)
        model.addTask(title: "c", dueDate: day(-1), priority: 0)
        model.addTask(title: "d", dueDate: nil, priority: 0)

        XCTAssertEqual(model.matrixQuadrantCounts(), [1, 1, 1, 1])
    }

    func testCompletedCountsAreCountedSeparatelyFromOpenOnes() throws {
        _ = model.ensureDefaultMatrixProfile()
        model.addTask(title: "done", dueDate: day(-1), priority: 3)
        let task = try XCTUnwrap(task("done"))
        model.toggleCompletion(task)

        XCTAssertEqual(model.matrixQuadrantCounts(), [1, 0, 0, 0])
        XCTAssertEqual(model.matrixCompletedCounts(), [1, 0, 0, 0])
    }

    func testTrashAndWontDoAreExcludedFromEveryQuadrant() throws {
        _ = model.ensureDefaultMatrixProfile()
        model.addTask(title: "trashed", dueDate: day(-1), priority: 3)
        model.addTask(title: "abandoned", dueDate: day(-1), priority: 3)

        model.softDeleteTask(try XCTUnwrap(task("trashed")))
        model.setWontDo(true, for: try XCTUnwrap(task("abandoned")))

        XCTAssertEqual(model.matrixQuadrantCounts(), [0, 0, 0, 0])
        XCTAssertFalse(model.matrixHiddenTasks().contains { $0.title == "trashed" })
    }

    // MARK: - Sorting inside a quadrant

    func testSortPutsOpenBeforeCompletedThenDueDateAscending() {
        _ = model.ensureDefaultMatrixProfile()
        // All three fall inside today so they share the urgent+important quadrant.
        model.addTask(title: "finished", dueDate: day(0).addingTimeInterval(3600), priority: 3)
        model.addTask(title: "later", dueDate: day(0).addingTimeInterval(7200), priority: 3)
        model.addTask(title: "sooner", dueDate: day(0).addingTimeInterval(5400), priority: 3)
        model.toggleCompletion(task("finished")!)

        let titles = model.matrixTasks(in: MatrixQuadrantIndex.urgentImportant).map(\.title)
        XCTAssertEqual(titles, ["sooner", "later", "finished"])
    }

    func testSortPutsUndatedTasksAfterDatedOnes() {
        _ = model.ensureDefaultMatrixProfile()
        model.addTask(title: "no-date", dueDate: nil, priority: 3)
        model.addTask(title: "dated", dueDate: day(3), priority: 3)

        let titles = model.matrixTasks(in: MatrixQuadrantIndex.notUrgentImportant).map(\.title)
        XCTAssertEqual(titles, ["dated", "no-date"])
    }

    // MARK: - Profile CRUD

    func testAddingAProfileCreatesFourQuadrantsAndSelectsIt() {
        let first = model.ensureDefaultMatrixProfile()
        let second = model.addMatrixProfile(name: "  Deep Work  ")

        XCTAssertEqual(model.matrixProfiles.count, 2)
        XCTAssertEqual(second.name, "Deep Work")
        XCTAssertFalse(second.isDefault)
        XCTAssertEqual(model.selectedMatrixProfileID, second.id)
        XCTAssertEqual(model.matrixQuadrants(for: second).count, 4)
        XCTAssertNotEqual(first.id, second.id)
    }

    func testProfilesKeepIndependentAssignments() throws {
        let first = model.ensureDefaultMatrixProfile()
        let second = model.addMatrixProfile(name: "Weekend")
        model.addTask(title: "shared", dueDate: day(-1), priority: 3)
        let task = try XCTUnwrap(task("shared"))

        model.setMatrixQuadrant(MatrixQuadrantIndex.notUrgentImportant, for: task, profile: second)

        XCTAssertEqual(
            model.matrixQuadrantIndex(for: task, profile: second),
            MatrixQuadrantIndex.notUrgentImportant
        )
        XCTAssertEqual(
            model.matrixQuadrantIndex(for: task, profile: first),
            MatrixQuadrantIndex.urgentImportant,
            "the default profile must not see the other profile's placement"
        )
    }

    func testRenamingAProfileTrimsAndIgnoresEmptyNames() {
        let profile = model.addMatrixProfile(name: "Before")
        model.renameMatrixProfile(profile, to: "  After  ")
        XCTAssertEqual(profile.name, "After")

        model.renameMatrixProfile(profile, to: "   ")
        XCTAssertEqual(profile.name, "After")
    }

    func testDeletingAProfileClearsItsAssignmentsAndFallsBackSelection() throws {
        let first = model.ensureDefaultMatrixProfile()
        let second = model.addMatrixProfile(name: "Temp")
        model.addTask(title: "t", dueDate: day(-1), priority: 3)
        let task = try XCTUnwrap(task("t"))
        model.setMatrixQuadrant(MatrixQuadrantIndex.urgentImportant, for: task, profile: second)

        model.deleteMatrixProfile(second)

        XCTAssertFalse(model.matrixProfiles.contains { $0.id == second.id })
        XCTAssertEqual(model.selectedMatrixProfileID, first.id)
        XCTAssertTrue(model.matrixAssignmentStore.assignments(profileID: second.id).isEmpty)
        XCTAssertEqual(model.matrixQuadrants(for: second).count, 0)
    }

    // MARK: - Assignment store

    func testAssignmentStoreRoundTripsIndexesAndHiddenSentinel() {
        let suite = "matrix.acceptance.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let store = MatrixAssignmentStore(defaults: defaults)
        let profileID = UUID()
        let taskID = UUID()

        XCTAssertNil(store.rawIndex(for: taskID, profileID: profileID))

        store.setIndex(MatrixQuadrantIndex.urgentNotImportant, for: taskID, profileID: profileID)
        XCTAssertEqual(store.index(for: taskID, profileID: profileID), 2)
        XCTAssertFalse(store.isHidden(taskID: taskID, profileID: profileID))

        store.setIndex(MatrixAssignmentStore.hidden, for: taskID, profileID: profileID)
        XCTAssertTrue(store.isHidden(taskID: taskID, profileID: profileID))
        XCTAssertNil(store.index(for: taskID, profileID: profileID))

        store.setIndex(nil, for: taskID, profileID: profileID)
        XCTAssertNil(store.rawIndex(for: taskID, profileID: profileID))

        store.setIndex(1, for: taskID, profileID: profileID)
        store.clear(profileID: profileID)
        XCTAssertTrue(store.assignments(profileID: profileID).isEmpty)
    }
}
