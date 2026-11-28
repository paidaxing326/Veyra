import XCTest
@testable import Veyra

/// SPRINT_M16 §4.1.4: replace / merge (modifiedAt newer wins, tombstones) / skip.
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

    private func backupTask(
        id: UUID,
        title: String,
        modifiedAt: Date,
        tags: [String] = [],
        deletedAt: Date? = nil
    ) -> BackupTask {
        BackupTask(
            id: id,
            title: title,
            notes: "",
            createdAt: modifiedAt,
            modifiedAt: modifiedAt,
            completedAt: nil,
            dueDate: nil,
            startDate: nil,
            isAllDay: false,
            priority: 0,
            sortOrder: 0,
            isPinned: false,
            projectID: nil,
            tags: tags,
            recurrence: nil,
            reminderMinutesBefore: nil,
            seriesID: nil,
            occurrenceIndex: 0,
            parentID: nil,
            wontDoAt: nil,
            deletedAt: deletedAt,
            endDate: nil,
            sectionID: nil,
            kind: .text,
            reminderOffsets: []
        )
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
        XCTAssertGreaterThanOrEqual(result.deletedLocalRecords, 2)
        XCTAssertEqual(result.importedRecords, fixture.envelope.data.recordCount)
        XCTAssertEqual(result.updatedRecords, 0)
        XCTAssertEqual(result.skippedRecords, 0)
    }

    func testMergeKeepsLocalWhenLocalIsNewerAndUnionsChecklists() throws {
        let fixture = try makeFixture()
        let local = try makeLocalModel(sharedID: fixture.sharedID)
        let localShared = local.tasks.first { $0.id == fixture.sharedID }!
        local.addChecklistItem(to: localShared, title: "Local step")

        let result = try local.restoreBackup(fixture.envelope, strategy: .merge)
        local.refresh()

        let shared = local.tasks.first { $0.id == fixture.sharedID }
        XCTAssertEqual(shared?.title, "Local shared", "merge keeps the newer local record")
        XCTAssertEqual(shared?.tags, ["local"], "when local wins, its tags are kept")
        XCTAssertTrue(local.tasks.contains { $0.id == fixture.backupOnlyID })
        XCTAssertTrue(local.tasks.contains { $0.title == "Local only" })
        XCTAssertEqual(local.checklistItems.filter { $0.taskID == fixture.sharedID }.count, 1)

        // 1 backup-only task + 2 backup task-tag rows.
        XCTAssertEqual(result.importedRecords, 3)
        XCTAssertEqual(result.updatedRecords, 0)
        XCTAssertEqual(result.skippedRecords, 1)
    }

    func testMergeAppliesBackupWhenBackupIsNewer() throws {
        let local = AppModel(inMemory: true, autoPurgeTrash: false)
        local.addTask(title: "Old title")
        let localTask = local.tasks.first!
        localTask.modifiedAt = Date(timeIntervalSince1970: 1_000)
        local.save()
        local.refresh()

        let newer = backupTask(
            id: localTask.id,
            title: "Newer backup title",
            modifiedAt: Date(timeIntervalSince1970: 2_000_000_000),
            tags: ["shared"]
        )
        let envelope = try BackupService.makeEnvelope(BackupData(tasks: [newer]))

        let result = try local.restoreBackup(envelope, strategy: .merge)
        local.refresh()

        XCTAssertEqual(local.tasks.first?.title, "Newer backup title")
        XCTAssertEqual(local.tasks.first?.tags, ["shared"])
        XCTAssertEqual(result.updatedRecords, 1)
        XCTAssertEqual(result.importedRecords, 0)
        XCTAssertEqual(result.skippedRecords, 0)
    }

    func testMergeAppliesTombstoneWhenBackupTombstoneIsNewer() throws {
        let local = AppModel(inMemory: true, autoPurgeTrash: false)
        local.addTask(title: "Live task")
        let localTask = local.tasks.first!
        localTask.modifiedAt = Date(timeIntervalSince1970: 1_000)
        local.save()
        local.refresh()

        let tombstone = backupTask(
            id: localTask.id,
            title: "Live task",
            modifiedAt: Date(timeIntervalSince1970: 2_000_000_000),
            deletedAt: Date(timeIntervalSince1970: 1_900_000_000)
        )
        let envelope = try BackupService.makeEnvelope(BackupData(tasks: [tombstone]))

        _ = try local.restoreBackup(envelope, strategy: .merge)
        local.refresh()

        XCTAssertNotNil(local.tasks.first?.deletedAt, "newer tombstone must win")
    }

    func testMergeKeepsLocalTombstoneWhenLocalIsNewer() throws {
        let local = AppModel(inMemory: true, autoPurgeTrash: false)
        local.addTask(title: "Deleted locally")
        let localTask = local.tasks.first!
        localTask.deletedAt = Date(timeIntervalSince1970: 1_500)
        localTask.modifiedAt = Date(timeIntervalSince1970: 2_000)
        local.save()
        local.refresh()

        let live = backupTask(
            id: localTask.id,
            title: "Deleted locally",
            modifiedAt: Date(timeIntervalSince1970: 1_000)
        )
        let envelope = try BackupService.makeEnvelope(BackupData(tasks: [live]))

        _ = try local.restoreBackup(envelope, strategy: .merge)
        local.refresh()

        XCTAssertNotNil(local.tasks.first?.deletedAt, "older live record must not resurrect a newer tombstone")
    }

    func testMergeUnionsChecklistItems() throws {
        let local = AppModel(inMemory: true, autoPurgeTrash: false)
        local.addTask(title: "Shared")
        let localTask = local.tasks.first!
        local.addChecklistItem(to: localTask, title: "Local step")

        let backupTask = backupTask(
            id: localTask.id,
            title: "Shared",
            modifiedAt: localTask.modifiedAt
        )
        let backupChecklist = BackupChecklistItem(
            id: UUID(),
            title: "Backup step",
            isCompleted: false,
            sortOrder: 1,
            taskID: localTask.id,
            createdAt: localTask.createdAt
        )
        let envelope = try BackupService.makeEnvelope(
            BackupData(tasks: [backupTask], checklistItems: [backupChecklist])
        )

        _ = try local.restoreBackup(envelope, strategy: .merge)
        local.refresh()

        let titles = Set(local.checklistItems.filter { $0.taskID == localTask.id }.map(\.title))
        XCTAssertEqual(titles, ["Local step", "Backup step"])
    }

    func testSkipDuplicatesLeavesExistingRecordsUntouched() throws {
        let fixture = try makeFixture()
        let local = try makeLocalModel(sharedID: fixture.sharedID)

        let result = try local.restoreBackup(fixture.envelope, strategy: .skipDuplicates)
        local.refresh()

        let shared = local.tasks.first { $0.id == fixture.sharedID }
        XCTAssertEqual(shared?.title, "Local shared")
        XCTAssertEqual(shared?.tags, ["local"])
        XCTAssertTrue(local.tasks.contains { $0.id == fixture.backupOnlyID })
        XCTAssertTrue(local.tasks.contains { $0.title == "Local only" })
        // 1 backup-only task + 2 backup task-tag rows.
        XCTAssertEqual(result.importedRecords, 3)
        XCTAssertEqual(result.skippedRecords, 1)
        XCTAssertEqual(result.updatedRecords, 0)
    }

    func testDryRunReportsNewUpdatedSkippedAndDeletedCounts() throws {
        let fixture = try makeFixture()
        let local = try makeLocalModel(sharedID: fixture.sharedID)

        let mergeRun = try BackupService.dryRun(
            fixture.envelope,
            into: local.container,
            strategy: .merge
        )
        XCTAssertEqual(mergeRun.totalRecords, 4)
        XCTAssertEqual(mergeRun.newRecords, 3)
        XCTAssertEqual(mergeRun.updatedRecords, 0)
        XCTAssertEqual(mergeRun.skippedRecords, 1)
        XCTAssertEqual(mergeRun.deletedRecords, 0)
        XCTAssertEqual(mergeRun.conflictingRecords, 1)
        XCTAssertEqual(mergeRun.entityCounts.tasks, 2)
        XCTAssertEqual(mergeRun.entityCounts.taskTags, 2)

        let replaceRun = try BackupService.dryRun(
            fixture.envelope,
            into: local.container,
            strategy: .replaceAll
        )
        XCTAssertEqual(replaceRun.totalRecords, 4)
        XCTAssertEqual(replaceRun.newRecords, 4)
        XCTAssertEqual(replaceRun.updatedRecords, 0)
        XCTAssertEqual(replaceRun.skippedRecords, 0)
        XCTAssertEqual(replaceRun.deletedRecords, 1)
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

    func testRestoreClearsUnresolvableReferences() throws {
        let local = AppModel(inMemory: true, autoPurgeTrash: false)
        let task = backupTask(
            id: UUID(),
            title: "Orphan",
            modifiedAt: Date(timeIntervalSince1970: 1_000)
        )
        var data = BackupData(tasks: [task])
        data.tasks[0].projectID = UUID()
        data.tasks[0].sectionID = UUID()
        data.tasks[0].parentID = UUID()
        let envelope = try BackupService.makeEnvelope(data)

        let result = try local.restoreBackup(envelope, strategy: .replaceAll)
        local.refresh()

        XCTAssertNil(local.tasks.first?.projectID)
        XCTAssertNil(local.tasks.first?.sectionID)
        XCTAssertNil(local.tasks.first?.parentID)
        XCTAssertGreaterThan(result.referenceWarnings, 0)
    }

    func testMergeKeepsLocalAttachmentPath() throws {
        let local = AppModel(inMemory: true, autoPurgeTrash: false)
        local.addTask(title: "With attachment")
        let task = local.tasks.first!
        let attachment = try local.addLinkAttachment(
            to: task,
            url: XCTUnwrap(URL(string: "https://example.com/local")),
            title: "Local"
        )

        let newer = BackupAttachment(
            id: attachment.id,
            taskID: task.id,
            filename: "Backup",
            localPath: "https://example.com/backup",
            fileSize: 0,
            fileType: "public.url",
            mimeType: "text/uri-list",
            createdAt: attachment.createdAt,
            modifiedAt: Date(timeIntervalSince1970: 2_000_000_000),
            deletedAt: nil
        )
        let envelope = try BackupService.makeEnvelope(BackupData(attachments: [newer]))

        _ = try local.restoreBackup(envelope, strategy: .merge)
        local.refresh()

        let restored = try XCTUnwrap(local.attachments(for: task).first)
        XCTAssertEqual(restored.localPath, "https://example.com/local")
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
