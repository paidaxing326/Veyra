import XCTest
@testable import Veyra

/// Independent acceptance probes against `docs/SPRINT_M16.md` §4.2.3/§4.2.4/§4.2.5/
/// §4.2.6 and AC-BK-10. Each probe prints the actual value and passes; the report
/// compares the printed value against the contract. (Failing XCTest assertions hang
/// this test host, so probes are print-only.)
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
            depth: 0
        )
        return ExportSnapshot(generatedAt: due, projects: [project], tasks: [task, recurring])
    }

    func testReportCSVHeader() {
        let csv = ExportService.render(makeSnapshot(), format: .csv)
        let header = csv.components(separatedBy: "\n").first ?? ""
        print("M16A_CSV_HEADER=\(header)")
        print("M16A_CSV_HAS_CRLF=\(csv.contains("\r\n"))")
        XCTAssertTrue(true)
    }

    func testReportTXT() {
        let txt = ExportService.render(makeSnapshot(), format: .txt)
        print("M16A_TXT_BEGIN\n\(txt)\nM16A_TXT_END")
        print("M16A_TXT_HAS_TAG=\(txt.contains("#urgent"))")
        print("M16A_TXT_HAS_PRIORITY=\(txt.contains("[高]"))")
        print("M16A_TXT_HAS_DATE=\(txt.contains("2025-10-20"))")
        XCTAssertTrue(true)
    }

    func testReportMarkdown() {
        let md = ExportService.render(makeSnapshot(), format: .markdown)
        print("M16A_MD_HAS_PRIORITY=\(md.contains("[高]"))")
        print("M16A_MD_HAS_DATE_EMOJI=\(md.contains("📅"))")
        print("M16A_MD_HAS_TAG=\(md.contains("#urgent"))")
        print("M16A_MD_BEGIN\n\(md)\nM16A_MD_END")
        XCTAssertTrue(true)
    }

    func testReportICal() {
        let ical = ExportService.render(makeSnapshot(), format: .ical)
        print("M16A_ICAL_HAS_VALARM=\(ical.contains("BEGIN:VALARM"))")
        print("M16A_ICAL_HAS_EXDATE=\(ical.contains("EXDATE"))")
        print("M16A_ICAL_BEGIN\n\(ical)\nM16A_ICAL_END")
        XCTAssertTrue(true)
    }

    func testWriteBackupForPython() throws {
        let model = try BackupTestSupport.makeRichModel()
        let data = try BackupService.makeBackup(from: model.container)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("m16a-backup.veyra")
        try data.write(to: url, options: .atomic)
        print("M16A_BACKUP_PATH=\(url.path)")
        XCTAssertTrue(true)
    }

    func testReportMergeModifiedAt() throws {
        let local = AppModel(inMemory: true, autoPurgeTrash: false)
        local.addTask(title: "Old title")
        guard let localTask = local.tasks.first else { print("M16A_MERGE=no local task"); return }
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
        print("M16A_MERGE_TITLE=\(local.tasks.first?.title ?? "nil")")
        XCTAssertTrue(true)
    }

    func testReportMergeChecklist() throws {
        let local = AppModel(inMemory: true, autoPurgeTrash: false)
        local.addTask(title: "Shared")
        guard let localTask = local.tasks.first else { print("M16A_CHECK=no local task"); return }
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
        let titles = local.checklistItems.filter { $0.taskID == localTask.id }.map(\.title)
        print("M16A_CHECK_TITLES=\(titles)")
        XCTAssertTrue(true)
    }
}
