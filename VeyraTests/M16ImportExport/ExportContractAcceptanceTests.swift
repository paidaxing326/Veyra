import XCTest
@testable import Veyra

/// Independent acceptance probes against `docs/sprints/SPRINT_M16.md` §4.2.3/§4.2.4/§4.2.5/
/// §4.2.6 and AC-BK-10. These are real assertions now; the report's print-only
/// probes have been promoted.
@MainActor
final class ExportContractAcceptanceTests: XCTestCase {
    private let due = Date(timeIntervalSince1970: 1_761_000_000)

    private func makeSnapshot() -> ExportSnapshot {
        let projectID = UUID()
        let sectionID = UUID()
        let taskID = UUID()
        let project = ExportProject(
            id: projectID,
            name: "Work",
            sortOrder: 0,
            isArchived: false,
            sections: [
                ExportSection(id: sectionID, name: "Doing", sortOrder: 0, kind: .listSection)
            ]
        )
        let task = ExportTask(
            id: taskID,
            title: "Contract task",
            notes: "notes line",
            projectID: projectID,
            sectionID: sectionID,
            tags: ["urgent", "work"],
            priority: 3,
            isCompleted: false,
            completedAt: nil,
            dueDate: due,
            startDate: nil,
            isAllDay: false,
            recurrence: nil,
            parentID: nil,
            kind: .text,
            checklist: [],
            createdAt: due,
            modifiedAt: due,
            wontDoAt: nil,
            reminderOffsets: [15],
            exdates: [due.addingTimeInterval(86_400)],
            depth: 0
        )
        let recurring = ExportTask(
            id: UUID(),
            title: "Recurring with reminder",
            notes: "",
            projectID: projectID,
            sectionID: nil,
            tags: [],
            priority: 0,
            isCompleted: false,
            completedAt: nil,
            dueDate: due,
            startDate: nil,
            isAllDay: false,
            recurrence: RecurrenceRule(frequency: .weekly, interval: 1, weekdays: [2]),
            parentID: nil,
            kind: .text,
            checklist: [],
            createdAt: due,
            modifiedAt: due,
            wontDoAt: nil,
            reminderOffsets: [30],
            exdates: [due.addingTimeInterval(172_800)],
            depth: 0
        )
        return ExportSnapshot(generatedAt: due, projects: [project], tasks: [task, recurring])
    }

    func testCSVContract() {
        let csv = ExportService.render(makeSnapshot(), format: .csv)
        let header = csv.components(separatedBy: "\n").first ?? ""
        XCTAssertEqual(
            header,
            "id,title,notes,status,priority,due_date,start_date,all_day,project,section,tags,checklist,recurrence,completed_at,created_at,modified_at"
        )
        XCTAssertFalse(csv.contains("\r\n"), "CSV must use LF")
        let data = ExportService.data(makeSnapshot(), format: .csv)
        XCTAssertEqual(Array(data.prefix(3)), [0xEF, 0xBB, 0xBF])
    }

    func testTXTContract() {
        let txt = ExportService.render(makeSnapshot(), format: .txt)
        XCTAssertTrue(txt.contains("#urgent"))
        XCTAssertTrue(txt.contains("[\(ExportService.priorityLabel(3))]"))
        XCTAssertTrue(txt.contains(ExportService.dateOnlyString(due)))
        XCTAssertTrue(txt.contains("| \(ExportService.dateTimeString(due)) |"))
    }

    func testMarkdownContract() {
        let md = ExportService.render(makeSnapshot(), format: .markdown)
        XCTAssertTrue(md.contains("[\(ExportService.priorityLabel(3))]"))
        XCTAssertTrue(md.contains("📅"))
        XCTAssertTrue(md.contains("#urgent"))
        XCTAssertTrue(md.contains("## Doing"))
        XCTAssertTrue(md.contains("  notes line"))
    }

    func testICalContract() {
        let ical = ExportService.render(makeSnapshot(), format: .ical)
        XCTAssertTrue(ical.contains("BEGIN:VALARM"))
        XCTAssertTrue(ical.contains("EXDATE"))
        XCTAssertTrue(ical.contains("STATUS:NEEDS-ACTION"))
        XCTAssertTrue(ical.contains("DTSTART;TZID="))
        // Contract task has dueDate only; DTEND must not be fabricated.
        let event = ical
            .components(separatedBy: "BEGIN:VEVENT")
            .first { $0.contains("SUMMARY:Contract task") }!
        XCTAssertFalse(event.contains("DTEND"))
    }

    func testWriteBackupForPython() throws {
        let model = try BackupTestSupport.makeRichModel()
        let data = try BackupService.makeBackup(from: model.container)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("m16a-backup.veyra")
        try data.write(to: url, options: .atomic)
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
        XCTAssertNoThrow(try BackupService.decodeBackup(from: data))
    }

    func testMergeUsesNewerModifiedAt() throws {
        let local = AppModel(inMemory: true, autoPurgeTrash: false)
        local.addTask(title: "Old title")
        guard let localTask = local.tasks.first else {
            return XCTFail("no local task")
        }
        localTask.modifiedAt = Date(timeIntervalSince1970: 1_000)
        local.save()
        local.refresh()

        let newer = BackupTask(
            id: localTask.id,
            title: "Newer backup title",
            notes: "",
            createdAt: localTask.createdAt,
            modifiedAt: Date(timeIntervalSince1970: 2_000_000_000),
            completedAt: nil,
            dueDate: nil,
            startDate: nil,
            isAllDay: false,
            priority: 0,
            sortOrder: 0,
            isPinned: false,
            projectID: nil,
            tags: [],
            recurrence: nil,
            reminderMinutesBefore: nil,
            seriesID: nil,
            occurrenceIndex: 0,
            parentID: nil,
            wontDoAt: nil,
            deletedAt: nil,
            endDate: nil,
            sectionID: nil,
            kind: .text,
            reminderOffsets: []
        )
        let envelope = try BackupService.makeEnvelope(BackupData(tasks: [newer]))
        _ = try local.restoreBackup(envelope, strategy: .merge)
        local.refresh()
        XCTAssertEqual(local.tasks.first?.title, "Newer backup title")
    }

    func testMergeUnionsChecklistItems() throws {
        let local = AppModel(inMemory: true, autoPurgeTrash: false)
        local.addTask(title: "Shared")
        guard let localTask = local.tasks.first else {
            return XCTFail("no local task")
        }
        local.addChecklistItem(to: localTask, title: "Local step")
        local.save()
        local.refresh()

        let backupTask = BackupTask(
            id: localTask.id,
            title: "Shared",
            notes: "",
            createdAt: localTask.createdAt,
            modifiedAt: localTask.modifiedAt,
            completedAt: nil,
            dueDate: nil,
            startDate: nil,
            isAllDay: false,
            priority: 0,
            sortOrder: 0,
            isPinned: false,
            projectID: nil,
            tags: [],
            recurrence: nil,
            reminderMinutesBefore: nil,
            seriesID: nil,
            occurrenceIndex: 0,
            parentID: nil,
            wontDoAt: nil,
            deletedAt: nil,
            endDate: nil,
            sectionID: nil,
            kind: .text,
            reminderOffsets: []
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
}
