import XCTest
import SwiftData
@testable import Veyra

/// DAT-16 / DAT-17: a `.veyra` file is a versioned, checksummed JSON envelope that
/// round-trips every user entity without loss.
@MainActor
final class BackupRoundTripTests: XCTestCase {
    private var model: AppModel!
    private var tempDirectory: URL!

    override func setUp() async throws {
        tempDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("veyra-backup-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDirectory, withIntermediateDirectories: true)
        BackupService.backupDirectoryOverride = tempDirectory

        model = try BackupTestSupport.makeRichModel()
    }

    override func tearDown() async throws {
        BackupService.backupDirectoryOverride = nil
        try? FileManager.default.removeItem(at: tempDirectory)
    }

    func testEnvelopeCarriesTheVersionedContractAndChecksum() throws {
        let data = try BackupService.makeBackup(from: model.container, createdAt: BackupTestSupport.fixedDate)
        let envelope = try BackupService.decodeBackup(from: data)

        XCTAssertEqual(envelope.format, "veyra.backup")
        XCTAssertEqual(envelope.formatVersion, 1)
        XCTAssertEqual(envelope.schemaVersion, 3)
        XCTAssertFalse(envelope.appVersion.isEmpty)
        XCTAssertEqual(envelope.createdAt, BackupTestSupport.fixedDate)
        XCTAssertEqual(envelope.counts, BackupCounts(data: envelope.data))
        XCTAssertEqual(envelope.dataSHA256.count, 64)
        XCTAssertTrue(envelope.dataSHA256.allSatisfy(\.isHexDigit))
        XCTAssertEqual(envelope.data.recordCount, envelope.counts.total)
        XCTAssertEqual(envelope.counts.tasks, 4)
        XCTAssertEqual(envelope.counts.projects, 2)
        XCTAssertEqual(envelope.counts.projectGroups, 1)
        XCTAssertEqual(envelope.counts.sections, 2)
        XCTAssertEqual(envelope.counts.notes, 1)
        XCTAssertEqual(envelope.counts.templates, 1)
        XCTAssertEqual(envelope.counts.habits, 1)
        XCTAssertEqual(envelope.counts.habitCheckins, 1)
        XCTAssertEqual(envelope.counts.focusSessions, 1)
        XCTAssertEqual(envelope.counts.countdowns, 1)
        XCTAssertEqual(envelope.counts.attachments, 1)
        XCTAssertEqual(envelope.counts.repeatExceptions, 1)
        XCTAssertEqual(envelope.counts.filters, 1)
        XCTAssertEqual(envelope.counts.matrixProfiles, 1)
        XCTAssertEqual(envelope.counts.stickies, 1)
        XCTAssertEqual(envelope.counts.activityItems, 1)
        XCTAssertGreaterThan(envelope.counts.taskTags, 0)
        XCTAssertEqual(envelope.counts.taskTags, envelope.data.taskTags.count)

        let text = String(decoding: data, as: UTF8.self)
        XCTAssertTrue(text.contains("\"format\" : \"veyra.backup\""))
        XCTAssertTrue(text.contains("\"formatVersion\" : 1"))
        XCTAssertTrue(text.contains("\"schemaVersion\" : 3"))
        XCTAssertTrue(text.contains("\"dataSHA256\""))
    }

    func testRoundTripRestoresEveryUserEntity() throws {
        let data = try BackupService.makeBackup(from: model.container)
        let envelope = try BackupService.decodeBackup(from: data)

        let restored = AppModel(inMemory: true, autoPurgeTrash: false)
        let result = try restored.restoreBackup(envelope, strategy: .replaceAll)
        restored.refresh()
        restored.moduleStore.reload()
        restored.contentStore.reload()

        XCTAssertEqual(result.importedRecords, envelope.data.recordCount)
        XCTAssertEqual(restored.tasks.count, 4)
        XCTAssertEqual(restored.projects.map(\.name).sorted(), ["Personal", "Work"])
        XCTAssertEqual(restored.groups.map(\.name), ["Work"])
        XCTAssertEqual(restored.tags.map(\.name).sorted(), ["done", "notes", "review", "urgent", "work"])

        let work = try XCTUnwrap(restored.projects.first { $0.name == "Work" })
        let group = try XCTUnwrap(restored.groups.first)
        XCTAssertEqual(work.groupID, group.id)

        let sections = restored.sections(for: work.id)
        XCTAssertEqual(sections.map(\.name), ["Doing", "Done"])
        XCTAssertEqual(sections[1].kind, .kanbanColumn)

        let parent = try XCTUnwrap(restored.tasks.first { $0.title == "Parent task" })
        XCTAssertEqual(parent.notes, "line one\nline two")
        XCTAssertEqual(parent.priority, 3)
        XCTAssertEqual(parent.tags, ["urgent", "work"])
        XCTAssertEqual(parent.dueDate, BackupTestSupport.fixedDate)
        XCTAssertEqual(parent.reminderMinutesBefore, 30)
        XCTAssertEqual(parent.sectionID, sections[0].id)
        XCTAssertEqual(parent.recurrenceRule, RecurrenceRule(frequency: .weekly, interval: 2, weekdays: [2, 4]))
        XCTAssertEqual(parent.seriesID, parent.id)

        let child = try XCTUnwrap(restored.tasks.first { $0.title == "Child task" })
        XCTAssertEqual(child.parentID, parent.id)

        let completed = try XCTUnwrap(restored.tasks.first { $0.title == "Completed task" })
        XCTAssertEqual(completed.completedAt, BackupTestSupport.fixedDate.addingTimeInterval(3600))

        let trashed = try XCTUnwrap(restored.tasks.first { $0.title == "Trashed task" })
        XCTAssertEqual(trashed.deletedAt, BackupTestSupport.fixedDate)

        let checklist = restored.checklistItems.filter { $0.taskID == parent.id }
        XCTAssertEqual(checklist.map(\.title).sorted(), ["Step 1", "Step 2"])

        let note = try XCTUnwrap(restored.contentStore.notes.first)
        XCTAssertEqual(note.title, "Meeting notes")
        XCTAssertEqual(note.body, "# Heading\nBody")
        XCTAssertEqual(note.tags, ["work", "notes"])
        XCTAssertTrue(note.isPinned)

        let template = try XCTUnwrap(restored.contentStore.templates.first)
        XCTAssertEqual(template.name, "Weekly review")
        XCTAssertEqual(template.checklist, ["Collect wins", "Plan next week"])
        XCTAssertEqual(template.priority, 2)
        XCTAssertEqual(template.dueOffsetDays, 3)

        let habit = try XCTUnwrap(restored.moduleStore.habits.first)
        XCTAssertEqual(habit.name, "Read")
        XCTAssertEqual(habit.frequency, .weekly)
        XCTAssertEqual(habit.daysOfWeek, [2, 4])
        XCTAssertEqual(habit.reminderMinutes, 540)

        let checkin = try XCTUnwrap(restored.moduleStore.checkins.first)
        XCTAssertEqual(checkin.habitID, habit.id)
        XCTAssertEqual(checkin.value, 2)
        XCTAssertEqual(checkin.note, "two chapters")

        let session = try XCTUnwrap(restored.moduleStore.sessions.first)
        XCTAssertEqual(session.taskID, parent.id)
        XCTAssertEqual(session.duration, 1500)
        XCTAssertEqual(session.pausedDuration, 60)
        XCTAssertEqual(session.type, .focus)
        XCTAssertEqual(session.note, "deep work")

        let countdown = try XCTUnwrap(restored.moduleStore.countdowns.first)
        XCTAssertEqual(countdown.name, "Launch")
        XCTAssertTrue(countdown.repeatYearly)
        XCTAssertEqual(countdown.reminderOffsets, [60, 1440])

        let attachment = try XCTUnwrap(
            BackupTestSupport.fetch(AttachmentItem.self, from: restored).first
        )
        XCTAssertEqual(attachment.taskID, parent.id)
        XCTAssertEqual(attachment.filename, "Spec")
        XCTAssertEqual(attachment.localPath, "https://example.com/spec")
        XCTAssertEqual(attachment.fileType, "public.url")
        XCTAssertFalse(envelope.data.attachments.first?.mimeType.isEmpty ?? true)

        let filter = try XCTUnwrap(restored.filters.first)
        XCTAssertEqual(filter.name, "High priority")
        XCTAssertEqual(filter.colorHex, "#FF375F")

        let exception = try XCTUnwrap(restored.repeatExceptions.first)
        XCTAssertEqual(exception.kind, .exdate)
        XCTAssertEqual(exception.originalDate, BackupTestSupport.fixedDate)

        let matrixProfile = try XCTUnwrap(
            BackupTestSupport.fetch(MatrixProfile.self, from: restored).first
        )
        XCTAssertEqual(matrixProfile.name, "Planning")

        let sticky = try XCTUnwrap(BackupTestSupport.fetch(StickyItem.self, from: restored).first)
        XCTAssertEqual(sticky.title, "Sticky")
        XCTAssertEqual(sticky.body, "Don't forget")

        let activity = try XCTUnwrap(BackupTestSupport.fetch(ActivityItem.self, from: restored).first)
        XCTAssertEqual(activity.kind, .created)
        XCTAssertEqual(activity.newValue, "Parent task")

        let taskTagPairs = restored.taskTagPairs
        XCTAssertTrue(taskTagPairs.contains { $0.taskID == parent.id && $0.tagName == "urgent" })
        XCTAssertTrue(taskTagPairs.contains { $0.taskID == parent.id && $0.tagName == "work" })
    }

    func testBackupFileContractIsSingleFileVeyraJSON() {
        XCTAssertEqual(BackupService.format, "veyra.backup")
        XCTAssertEqual(BackupService.currentFormatVersion, 1)
        XCTAssertEqual(BackupService.currentSchemaVersion, 3)
        XCTAssertEqual(BackupService.backupUTType.preferredFilenameExtension, "veyra")
        XCTAssertTrue(BackupService.backupUTType.conforms(to: .json))
        XCTAssertTrue(BackupService.suggestedFileName().hasSuffix(".veyra"))
    }

    func testAllDayTaskUsesDateOnlyInBackupJSON() throws {
        let model = AppModel(inMemory: true, autoPurgeTrash: false)
        model.addTask(title: "All day", dueDate: BackupTestSupport.fixedDate, isAllDay: true)

        let data = try BackupService.makeBackup(from: model.container)
        let object = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        let dataObject = object["data"] as! [String: Any]
        let tasks = dataObject["tasks"] as! [[String: Any]]
        XCTAssertEqual(tasks[0]["dueDate"] as? String, ExportService.dateOnlyString(BackupTestSupport.fixedDate))

        let envelope = try BackupService.decodeBackup(from: data)
        XCTAssertEqual(
            envelope.data.tasks[0].dueDate,
            Calendar.current.startOfDay(for: BackupTestSupport.fixedDate)
        )
    }

    func testSnapshotRetentionKeepsThreeRecentSnapshots() throws {
        let fileManager = FileManager.default
        for index in 0..<5 {
            let url = tempDirectory.appendingPathComponent("pre-restore-2026-01-0\(index).veyra")
            try Data("snapshot".utf8).write(to: url)
            try fileManager.setAttributes(
                [.modificationDate: Date().addingTimeInterval(TimeInterval(index))],
                ofItemAtPath: url.path
            )
        }

        BackupService.pruneSnapshots(in: tempDirectory, keeping: 3, olderThan: 30 * 24 * 60 * 60)

        let remaining = try fileManager.contentsOfDirectory(atPath: tempDirectory.path)
            .filter { $0.hasPrefix("pre-restore-") }
        XCTAssertEqual(remaining.count, 3)
    }

    func testSnapshotRetentionDeletesSnapshotsOlderThanThirtyDays() throws {
        let fileManager = FileManager.default
        let old = tempDirectory.appendingPathComponent("pre-restore-2020-01-01.veyra")
        let recent = tempDirectory.appendingPathComponent("pre-restore-2026-01-01.veyra")
        try Data("old".utf8).write(to: old)
        try Data("recent".utf8).write(to: recent)
        try fileManager.setAttributes(
            [.modificationDate: Date().addingTimeInterval(-40 * 24 * 60 * 60)],
            ofItemAtPath: old.path
        )

        BackupService.pruneSnapshots(in: tempDirectory, keeping: 3, olderThan: 30 * 24 * 60 * 60)

        XCTAssertFalse(fileManager.fileExists(atPath: old.path))
        XCTAssertTrue(fileManager.fileExists(atPath: recent.path))
    }

    func testPreRestoreSnapshotIsWrittenBeforeTheTransaction() throws {
        let data = try BackupService.makeBackup(from: model.container)
        let envelope = try BackupService.decodeBackup(from: data)

        let restored = AppModel(inMemory: true, autoPurgeTrash: false)
        restored.addTask(title: "Local before restore")
        let localID = restored.tasks[0].id

        let result = try restored.restoreBackup(envelope, strategy: .replaceAll)

        let snapshotURL = try XCTUnwrap(result.preRestoreSnapshotURL)
        XCTAssertTrue(FileManager.default.fileExists(atPath: snapshotURL.path))
        XCTAssertTrue(snapshotURL.lastPathComponent.hasPrefix("pre-restore-"))
        XCTAssertTrue(snapshotURL.lastPathComponent.hasSuffix(".veyra"))

        let snapshotData = try Data(contentsOf: snapshotURL)
        let snapshot = try BackupService.decodeBackup(from: snapshotData)
        XCTAssertTrue(snapshot.data.tasks.contains { $0.id == localID })
        XCTAssertFalse(restored.tasks.contains { $0.id == localID }, "replaceAll removed the pre-restore library")
    }
}
