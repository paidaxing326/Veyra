import XCTest
@testable import Veyra

/// The three conflict strategies must produce observably different libraries.
@MainActor
final class BackupRestoreStrategyTests: XCTestCase {
    private var tempDirectory: URL!

    override func setUp() async throws {
        tempDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("veyra-strategy-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDirectory, withIntermediateDirectories: true)
        BackupService.backupDirectoryOverride = tempDirectory
    }

    override func tearDown() async throws {
        BackupService.backupDirectoryOverride = nil
        try? FileManager.default.removeItem(at: tempDirectory)
    }

    private struct Fixture {
        let envelope: BackupEnvelope
        let sharedID: UUID
        let backupOnlyID: UUID
    }

    private func makeFixture() throws -> Fixture {
        let source = AppModel(inMemory: true, autoPurgeTrash: false)
        source.addTask(title: "Shared", tags: ["shared"])
        source.addTask(title: "Backup only", tags: ["backup"])
        let shared = source.tasks.first { $0.title == "Shared" }!
        let backupOnly = source.tasks.first { $0.title == "Backup only" }!
        let data = try BackupService.makeBackup(from: source.container)
        return Fixture(
            envelope: try BackupService.decodeBackup(from: data),
            sharedID: shared.id,
            backupOnlyID: backupOnly.id
        )
    }

    private func makeLocalModel(sharedID: UUID) throws -> AppModel {
        let local = AppModel(inMemory: true, autoPurgeTrash: false)
        local.addTask(title: "Local only")
        try BackupTestSupport.insertTask(
            TaskItem(id: sharedID, title: "Local shared", tags: ["local"]),
            into: local
        )
        return local
    }

    func testReplaceAllDeletesLocalRecordsAndImportsTheBackup() throws {
        let fixture = try makeFixture()
        let local = try makeLocalModel(sharedID: fixture.sharedID)
        let localOnlyID = local.tasks.first { $0.title == "Local only" }!.id

        let result = try local.restoreBackup(fixture.envelope, strategy: .replaceAll)
        local.refresh()

        XCTAssertFalse(local.tasks.contains { $0.id == localOnlyID })
        XCTAssertTrue(local.tasks.contains { $0.id == fixture.backupOnlyID })
        XCTAssertTrue(local.tasks.contains { $0.id == fixture.sharedID })
        XCTAssertEqual(local.tasks.first { $0.id == fixture.sharedID }?.title, "Shared")
        XCTAssertGreaterThan(result.deletedLocalRecords, 0)
        XCTAssertEqual(result.importedRecords, fixture.envelope.data.recordCount)
        XCTAssertEqual(result.skippedRecords, 0)
    }

    func testMergeKeepsLocalRecordsAndUnionsTagLists() throws {
        let fixture = try makeFixture()
        let local = try makeLocalModel(sharedID: fixture.sharedID)

        let result = try local.restoreBackup(fixture.envelope, strategy: .merge)
        local.refresh()

        let shared = local.tasks.first { $0.id == fixture.sharedID }
        XCTAssertEqual(shared?.title, "Local shared", "merge keeps the local record")
        XCTAssertEqual(Set(shared?.tags ?? []), ["local", "shared"], "merge unions tags")
        XCTAssertTrue(local.tasks.contains { $0.id == fixture.backupOnlyID })
        XCTAssertTrue(local.tasks.contains { $0.title == "Local only" })
        XCTAssertEqual(result.importedRecords, 1)
        XCTAssertEqual(result.skippedRecords, 1)
    }

    func testSkipDuplicatesLeavesExistingRecordsUntouched() throws {
        let fixture = try makeFixture()
        let local = try makeLocalModel(sharedID: fixture.sharedID)

        let result = try local.restoreBackup(fixture.envelope, strategy: .skipDuplicates)
        local.refresh()

        let shared = local.tasks.first { $0.id == fixture.sharedID }
        XCTAssertEqual(shared?.title, "Local shared")
        XCTAssertEqual(shared?.tags, ["local"], "skipDuplicates does not merge tags")
        XCTAssertTrue(local.tasks.contains { $0.id == fixture.backupOnlyID })
        XCTAssertTrue(local.tasks.contains { $0.title == "Local only" })
        XCTAssertEqual(result.importedRecords, 1)
        XCTAssertEqual(result.skippedRecords, 1)
    }

    func testDryRunReportsNewSkippedAndConflictCounts() throws {
        let fixture = try makeFixture()
        let local = try makeLocalModel(sharedID: fixture.sharedID)

        let mergeRun = try BackupService.dryRun(
            fixture.envelope,
            into: local.container,
            strategy: .merge
        )
        XCTAssertEqual(mergeRun.totalRecords, 2)
        XCTAssertEqual(mergeRun.newRecords, 1)
        XCTAssertEqual(mergeRun.skippedRecords, 1)
        XCTAssertEqual(mergeRun.conflictingRecords, 1)
        XCTAssertEqual(mergeRun.entityCounts.tasks, 2)

        let replaceRun = try BackupService.dryRun(
            fixture.envelope,
            into: local.container,
            strategy: .replaceAll
        )
        XCTAssertEqual(replaceRun.newRecords, 2)
        XCTAssertEqual(replaceRun.skippedRecords, 0)
        XCTAssertEqual(replaceRun.conflictingRecords, 1)
    }

    func testSnapshotFailureAbortsBeforeTouchingTheStore() throws {
        let fixture = try makeFixture()
        let local = try makeLocalModel(sharedID: fixture.sharedID)

        let blocker = tempDirectory.appendingPathComponent("blocker")
        try Data("not a directory".utf8).write(to: blocker)
        BackupService.backupDirectoryOverride = blocker.appendingPathComponent("Backups")

        XCTAssertThrowsError(try local.restoreBackup(fixture.envelope, strategy: .replaceAll)) { error in
            guard case BackupError.preRestoreSnapshotFailed = error else {
                return XCTFail("expected preRestoreSnapshotFailed, got \(error)")
            }
        }

        local.refresh()
        XCTAssertTrue(local.tasks.contains { $0.title == "Local only" })
        XCTAssertFalse(local.tasks.contains { $0.id == fixture.backupOnlyID })
    }

    func testFailedTransactionRollsBackEveryInsert() throws {
        let fixture = try makeFixture()
        let local = try makeLocalModel(sharedID: fixture.sharedID)
        let before = local.tasks.count

        XCTAssertThrowsError(
            try BackupService.restore(
                fixture.envelope,
                strategy: .replaceAll,
                into: local.container,
                beforeCommit: { throw BackupTestSupport.ForcedError() }
            )
        ) { error in
            guard case BackupError.restoreFailed = error else {
                return XCTFail("expected restoreFailed, got \(error)")
            }
        }

        local.refresh()
        XCTAssertEqual(local.tasks.count, before)
        XCTAssertTrue(local.tasks.contains { $0.title == "Local only" })
        XCTAssertFalse(local.tasks.contains { $0.id == fixture.backupOnlyID })
    }
}
