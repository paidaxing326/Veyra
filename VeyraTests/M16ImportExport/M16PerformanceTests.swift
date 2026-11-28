import XCTest
import SwiftData
@testable import Veyra

/// AC-PERF-01/02/03: 10k task backup ≤5s, restore ≤10s, CSV/MD/TXT export ≤3s.
/// Timings are printed so the acceptance report can quote them.
@MainActor
final class M16PerformanceTests: XCTestCase {
    private let count = 10_000
    private let base = Date(timeIntervalSince1970: 1_700_000_000)

    private func makeModelWith10kTasks() throws -> AppModel {
        let model = AppModel(inMemory: true, autoPurgeTrash: false)
        let context = ModelContext(model.container)
        context.autosaveEnabled = false
        for index in 0..<count {
            context.insert(
                TaskItem(
                    title: "Task \(index)",
                    notes: index % 10 == 0 ? "note \(index)" : "",
                    createdAt: base,
                    modifiedAt: base,
                    projectID: nil,
                    tags: index % 5 == 0 ? ["tag\(index % 5)"] : []
                )
            )
        }
        try context.save()
        model.refresh()
        return model
    }

    private func make10kBackupData() -> BackupData {
        var tasks: [BackupTask] = []
        tasks.reserveCapacity(count)
        for index in 0..<count {
            tasks.append(
                BackupTask(
                    id: UUID(),
                    title: "Task \(index)",
                    notes: index % 10 == 0 ? "note \(index)" : "",
                    createdAt: base,
                    modifiedAt: base,
                    completedAt: nil,
                    dueDate: index % 3 == 0 ? base : nil,
                    startDate: nil,
                    isAllDay: false,
                    priority: index % 4,
                    sortOrder: index,
                    isPinned: false,
                    projectID: nil,
                    tags: index % 5 == 0 ? ["tag\(index % 5)"] : [],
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
            )
        }
        return BackupData(tasks: tasks)
    }

    private func make10kExportSnapshot() -> ExportSnapshot {
        var tasks: [ExportTask] = []
        tasks.reserveCapacity(count)
        for index in 0..<count {
            tasks.append(
                ExportTask(
                    id: UUID(),
                    title: "Task \(index)",
                    notes: index % 10 == 0 ? "note \(index)" : "",
                    projectID: nil,
                    sectionID: nil,
                    tags: index % 5 == 0 ? ["tag\(index % 5)"] : [],
                    priority: index % 4,
                    isCompleted: false,
                    completedAt: nil,
                    dueDate: index % 3 == 0 ? base : nil,
                    startDate: nil,
                    isAllDay: false,
                    recurrence: nil,
                    parentID: nil,
                    kind: .text,
                    checklist: [],
                    createdAt: base,
                    modifiedAt: base,
                    wontDoAt: nil,
                    depth: 0
                )
            )
        }
        return ExportSnapshot(
            generatedAt: base,
            projects: [
                ExportProject(
                    id: nil,
                    name: "Inbox",
                    sortOrder: 0,
                    isArchived: false,
                    sections: []
                )
            ],
            tasks: tasks
        )
    }

    func testBackup10kTasksUnderFiveSeconds() throws {
        let model = try makeModelWith10kTasks()

        let start = Date()
        let data = try BackupService.makeBackup(from: model.container)
        let elapsed = Date().timeIntervalSince(start)
        print("M16A_PERF_BACKUP_10K=\(String(format: "%.3f", elapsed))s")

        XCTAssertLessThan(elapsed, 5.0, "AC-PERF-01: 10k backup must finish in 5s")
        XCTAssertFalse(data.isEmpty)
    }

    func testRestore10kTasksUnderTenSeconds() throws {
        let envelope = try BackupService.makeEnvelope(make10kBackupData())
        let restored = AppModel(inMemory: true, autoPurgeTrash: false)

        let start = Date()
        let result = try BackupService.restore(
            envelope,
            strategy: .replaceAll,
            into: restored.container
        )
        let elapsed = Date().timeIntervalSince(start)
        print("M16A_PERF_RESTORE_10K=\(String(format: "%.3f", elapsed))s")

        XCTAssertLessThan(elapsed, 10.0, "AC-PERF-02: 10k restore must finish in 10s")
        XCTAssertEqual(result.importedRecords, count)
    }

    func testExport10kTasksUnderThreeSeconds() {
        let snapshot = make10kExportSnapshot()

        for format in [ExportFormat.csv, .markdown, .txt] {
            let start = Date()
            let text = ExportService.render(snapshot, format: format)
            let elapsed = Date().timeIntervalSince(start)
            print("M16A_PERF_EXPORT_10K_\(format.rawValue.uppercased())=\(String(format: "%.3f", elapsed))s")

            XCTAssertLessThan(elapsed, 3.0, "AC-PERF-03: 10k \(format.rawValue) export must finish in 3s")
            XCTAssertFalse(text.isEmpty)
        }
    }
}
