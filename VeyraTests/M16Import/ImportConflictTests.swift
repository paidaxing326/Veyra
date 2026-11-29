import XCTest
import SwiftData
@testable import Veyra

/// SPRINT_M16 §4.3.4 / §4.3.5: natural keys, the three conflict strategies,
/// reference integrity, auto-created lists/tags, atomicity and rollback.
@MainActor
final class ImportConflictTests: XCTestCase {
    private var model: AppModel!
    private var tempDirectory: URL!
    private let dueText = "2026-11-29T10:00:00+08:00"
    private var due: Date { ImportService.parseDate(dueText)!.date }

    override func setUp() async throws {
        tempDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("veyra-import-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDirectory, withIntermediateDirectories: true)
        BackupService.backupDirectoryOverride = tempDirectory
        model = ImportTestSupport.makeModel()
    }

    override func tearDown() async throws {
        BackupService.backupDirectoryOverride = nil
        try? FileManager.default.removeItem(at: tempDirectory)
    }

    private func csv(_ rows: [[String]]) -> String {
        let header = "title,due_date,project,notes,priority"
        let body = rows.map { $0.joined(separator: ",") }.joined(separator: "\n")
        return header + "\n" + body + "\n"
    }

    private func seed(_ title: String, notes: String = "") {
        model.addTask(title: title, notes: notes, dueDate: due, priority: 0)
    }

    // MARK: Natural key

    func testNaturalKeyIgnoresTitleCaseAndWhitespace() {
        let key = ImportService.naturalKey(
            title: "  Buy   Milk ",
            dueDate: due,
            projectName: " Home "
        )
        XCTAssertEqual(key, ImportService.naturalKey(title: "buy milk", dueDate: due, projectName: "home"))
        XCTAssertNotEqual(
            key,
            ImportService.naturalKey(title: "buy milk", dueDate: due.addingTimeInterval(60), projectName: "home")
        )
    }

    func testNaturalKeyDistinguishesProjects() {
        XCTAssertNotEqual(
            ImportService.naturalKey(title: "Buy milk", dueDate: nil, projectName: "Home"),
            ImportService.naturalKey(title: "Buy milk", dueDate: nil, projectName: "Work")
        )
    }

    // MARK: Strategies

    func testSkipDuplicatesIsTheDefault() async throws {
        seed("Buy milk", notes: "original")

        let plan = try ImportTestSupport.plan(
            csv: csv([["Buy milk", dueText, "", "changed", "0"],
                      ["New task", "", "", "", ""]]),
            in: model
        )
        XCTAssertEqual(plan.conflictCount, 1)

        let report = try await ImportService.execute(plan, in: model.container)

        XCTAssertEqual(report.imported, 1)
        XCTAssertEqual(report.skipped, 1)
        XCTAssertEqual(report.created, 1)
        XCTAssertEqual(try ImportTestSupport.fetchTasks(model).count, 2)
    }

    func testOverwriteUpdatesExistingTask() async throws {
        seed("Buy milk", notes: "original")

        let plan = try ImportTestSupport.plan(
            csv: csv([["Buy milk", dueText, "", "updated", "3"]]),
            in: model
        )
        let report = try await ImportService.execute(
            plan,
            options: ImportOptions(strategy: .overwrite),
            in: model.container
        )

        XCTAssertEqual(report.updated, 1)
        XCTAssertEqual(report.created, 0)
        let tasks = try ImportTestSupport.fetchTasks(model)
        XCTAssertEqual(tasks.count, 1)
        XCTAssertEqual(tasks.first?.notes, "updated")
        XCTAssertEqual(tasks.first?.priority, 3)
    }

    func testCreateNewAlwaysInserts() async throws {
        seed("Buy milk")

        let plan = try ImportTestSupport.plan(
            csv: csv([["Buy milk", dueText, "", "second", "0"]]),
            in: model
        )
        let report = try await ImportService.execute(
            plan,
            options: ImportOptions(strategy: .createNew),
            in: model.container
        )

        XCTAssertEqual(report.created, 1)
        XCTAssertEqual(report.skipped, 0)
        XCTAssertEqual(try ImportTestSupport.fetchTasks(model).count, 2)
    }

    func testConflictByIDColumnBeatsTheNaturalKey() async throws {
        let existing = TaskItem(title: "Original title", notes: "", createdAt: due)
        let context = ModelContext(model.container)
        context.insert(existing)
        try context.save()
        model.refresh()

        let text = """
        id,title,notes
        \(existing.id.uuidString),Totally different title,updated by id
        """
        let plan = try ImportTestSupport.plan(csv: text, in: model)

        XCTAssertEqual(plan.conflictCount, 1)
        let report = try await ImportService.execute(
            plan,
            options: ImportOptions(strategy: .overwrite),
            in: model.container
        )
        XCTAssertEqual(report.updated, 1)
        XCTAssertEqual(try ImportTestSupport.fetchTasks(model).first?.title, "Totally different title")
    }

    func testDuplicateRowsInsideOneFileAreReported() async throws {
        let plan = try ImportTestSupport.plan(
            csv: csv([["Buy milk", dueText, "", "", ""],
                      ["Buy milk", dueText, "", "", ""]]),
            in: model
        )
        XCTAssertEqual(plan.conflictCount, 1)

        let report = try await ImportService.execute(plan, in: model.container)
        XCTAssertEqual(report.imported, 1)
        XCTAssertEqual(report.skipped, 1)
    }

    // MARK: Reference integrity

    func testSelfParentIsRejected() throws {
        let id = UUID()
        let text = """
        title,id,parent_id
        Self,\(id.uuidString),\(id.uuidString)
        """
        let plan = try ImportTestSupport.plan(csv: text, in: model)

        XCTAssertEqual(plan.errorCount, 1)
        let issue = try XCTUnwrap(plan.records.first?.issues.first)
        XCTAssertEqual(issue.code, .circularReference)
        XCTAssertEqual(plan.records.first?.parentID, id)
    }

    func testParentCycleIsRejected() throws {
        let first = UUID()
        let second = UUID()
        let text = """
        title,id,parent_id
        A,\(first.uuidString),\(second.uuidString)
        B,\(second.uuidString),\(first.uuidString)
        """
        let plan = try ImportTestSupport.plan(csv: text, in: model)

        XCTAssertEqual(plan.errorCount, 2)
        XCTAssertTrue(plan.records.allSatisfy { record in
            record.issues.contains { $0.code == .circularReference }
        })
    }

    func testMissingParentIsRejected() throws {
        let text = """
        title,id,parent_id
        Orphan,\(UUID().uuidString),\(UUID().uuidString)
        """
        let plan = try ImportTestSupport.plan(csv: text, in: model)

        XCTAssertEqual(plan.errorCount, 1)
        XCTAssertEqual(plan.records.first?.issues.first?.code, .missingParent)
    }

    func testParentThatExistsInTheLibraryIsAccepted() throws {
        let parent = TaskItem(title: "Parent", notes: "", createdAt: due)
        let context = ModelContext(model.container)
        context.insert(parent)
        try context.save()
        model.refresh()

        let text = """
        title,id,parent_id
        Child,\(UUID().uuidString),\(parent.id.uuidString)
        """
        let plan = try ImportTestSupport.plan(csv: text, in: model)
        XCTAssertEqual(plan.errorCount, 0)
    }

    // MARK: Auto-created lists, sections and tags

    func testUnknownListAndTagsAreCreatedAndLinked() async throws {
        let text = """
        title,project,section,tags
        Task one,Imported List,Backlog,alpha;beta
        Task two,Imported List,Backlog,alpha
        """
        let plan = try ImportTestSupport.plan(csv: text, in: model)
        let report = try await ImportService.execute(plan, in: model.container)

        XCTAssertEqual(report.created, 2)
        XCTAssertEqual(report.createdProjects, ["Imported List"])
        XCTAssertEqual(Set(report.createdTags), ["alpha", "beta"])

        let projects = try ImportTestSupport.fetchProjects(model)
        XCTAssertEqual(projects.map(\.name), ["Imported List"])
        let projectID = try XCTUnwrap(projects.first?.id)

        let sections = model.sections(for: projectID)
        XCTAssertEqual(sections.map(\.name), ["Backlog"])

        let tasks = try ImportTestSupport.fetchTasks(model)
        XCTAssertTrue(tasks.allSatisfy { $0.projectID == projectID })
        XCTAssertTrue(tasks.allSatisfy { $0.sectionID == sections.first?.id })

        let tags = try ImportTestSupport.fetchTags(model).map(\.name)
        XCTAssertEqual(Set(tags), ["alpha", "beta"])
    }

    func testUniqueNameAppendsCounter() {
        XCTAssertEqual(ImportService.uniqueName(base: "Work", existing: []), "Work")
        XCTAssertEqual(ImportService.uniqueName(base: "Work", existing: ["work"]), "Work (2)")
        XCTAssertEqual(
            ImportService.uniqueName(base: "Work", existing: ["work", "work (2)", "work (3)"]),
            "Work (4)"
        )
    }

    // MARK: Atomicity

    func testAtomicImportWritesNothingWhenErrorsPresent() async throws {
        let text = """
        title,due_date,project
        Good,2026-11-29,Imported List
        Bad,2026-13-45,Imported List
        """
        let plan = try ImportTestSupport.plan(csv: text, in: model)
        XCTAssertEqual(plan.errorCount, 1)

        do {
            _ = try await ImportService.execute(plan, in: model.container)
            XCTFail("expected validationBlocked")
        } catch {
            XCTAssertEqual(error as? ImportError, .validationBlocked(errorCount: 1))
        }

        XCTAssertEqual(try ImportTestSupport.fetchTasks(model).count, 0)
        XCTAssertEqual(try ImportTestSupport.fetchProjects(model).count, 0, "no list may be created by an aborted import")
    }

    func testSkipInvalidRowsImportsOnlyValidRows() async throws {
        let text = """
        title,due_date
        Good,2026-11-29
        Bad,2026-13-45
        Also good,2026-11-30
        """
        let plan = try ImportTestSupport.plan(csv: text, in: model)

        let report = try await ImportService.execute(
            plan,
            options: ImportOptions(skipInvalidRows: true),
            in: model.container
        )
        XCTAssertEqual(report.imported, 2)
        XCTAssertEqual(report.errors, 1)
        XCTAssertEqual(try ImportTestSupport.fetchTasks(model).count, 2)
    }

    func testImportCreatesAPreImportSnapshot() async throws {
        let text = "title,due_date\nSnapshot me,2026-11-29\n"
        let plan = try ImportTestSupport.plan(csv: text, in: model)

        let report = try await ImportService.execute(plan, in: model.container)

        let url = try XCTUnwrap(report.snapshotURL)
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
        XCTAssertTrue(url.lastPathComponent.hasPrefix("pre-restore-"))
        XCTAssertEqual(url.pathExtension, "veyra")
    }

    func testCancelledImportRollsBack() async throws {
        var rows: [String] = ["title,due_date"]
        for index in 0..<500 {
            rows.append("Task \(index),2026-11-29")
        }
        let plan = try ImportTestSupport.plan(csv: rows.joined(separator: "\n") + "\n", in: model)

        var worker: Task<Void, Error>?
        let started = Date.now
        worker = Task { @MainActor in
            _ = try await ImportService.execute(
                plan,
                options: ImportOptions(strategy: .createNew),
                in: model.container
            ) { _, _ in
                worker?.cancel()
            }
        }

        do {
            _ = try await worker!.value
            XCTFail("expected cancellation")
        } catch {
            XCTAssertEqual(error as? ImportError, .cancelled)
        }

        XCTAssertEqual(try ImportTestSupport.fetchTasks(model).count, 0, "a cancelled import must not leave rows behind")
        XCTAssertEqual(try ImportTestSupport.fetchProjects(model).count, 0)

        // The pre-import snapshot survives the rollback (§4.3.7).
        let snapshots = (try? FileManager.default.contentsOfDirectory(
            at: tempDirectory.appendingPathComponent("Backups"),
            includingPropertiesForKeys: nil
        )) ?? []
        XCTAssertTrue(snapshots.contains { $0.lastPathComponent.hasPrefix("pre-restore-") })
        XCTAssertLessThan(Date.now.timeIntervalSince(started), 20)
    }

    // MARK: Status round-trip

    func testStatusesMapOntoTaskColumns() async throws {
        let text = """
        title,status,completed_at
        Done,completed,2026-11-28T12:00:00+08:00
        Dropped,wont_do,
        Deleted,trashed,
        Open,normal,
        """
        let plan = try ImportTestSupport.plan(csv: text, in: model)
        let report = try await ImportService.execute(plan, in: model.container)
        XCTAssertEqual(report.created, 4)

        let tasks = try ImportTestSupport.fetchTasks(model)
        let done = try XCTUnwrap(tasks.first { $0.title == "Done" })
        let dropped = try XCTUnwrap(tasks.first { $0.title == "Dropped" })
        let deleted = try XCTUnwrap(tasks.first { $0.title == "Deleted" })
        let open = try XCTUnwrap(tasks.first { $0.title == "Open" })

        XCTAssertNotNil(done.completedAt)
        XCTAssertEqual(done.completedAt, try ImportTestSupport.date("2026-11-28T12:00:00+08:00"))
        XCTAssertNil(done.wontDoAt)
        XCTAssertNotNil(dropped.wontDoAt)
        XCTAssertNotNil(deleted.deletedAt)
        XCTAssertNil(open.completedAt)
        XCTAssertNil(open.wontDoAt)
        XCTAssertNil(open.deletedAt)
    }
}
