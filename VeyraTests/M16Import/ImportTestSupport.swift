import XCTest
import SwiftData
@testable import Veyra

/// Shared helpers for the M1.6-B import tests.
@MainActor
enum ImportTestSupport {
    private static var tempDirectories: [URL] = []

    /// Every import writes a pre-import snapshot, so tests must never touch the
    /// user's real `Application Support` directory.
    static func makeModel() -> AppModel {
        if BackupService.backupDirectoryOverride == nil {
            let directory = FileManager.default.temporaryDirectory
                .appendingPathComponent("veyra-import-\(UUID().uuidString)", isDirectory: true)
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            tempDirectories.append(directory)
            BackupService.backupDirectoryOverride = directory
        }
        return AppModel(inMemory: true, autoPurgeTrash: false)
    }

    static func cleanup() {
        BackupService.backupDirectoryOverride = nil
        for directory in tempDirectories {
            try? FileManager.default.removeItem(at: directory)
        }
        tempDirectories = []
    }

    static func plan(
        csv text: String,
        in model: AppModel,
        delimiter: Character? = nil,
        mapping: ImportMapping? = nil,
        dateOrder: ImportDateOrder = .monthFirst
    ) throws -> ImportPlan {
        let data = Data(text.utf8)
        let source = try ImportService.load(
            data,
            fileName: "test.csv",
            kind: .csv,
            delimiter: delimiter
        )
        return try ImportService.planCSV(
            source: source,
            mapping: mapping,
            dateOrder: dateOrder,
            in: model.container
        )
    }

    static func plan(ical text: String, in model: AppModel) throws -> ImportPlan {
        let data = Data(text.utf8)
        let source = try ImportService.load(data, fileName: "test.ics", kind: .ical)
        return try ImportService.planICal(source: source, in: model.container)
    }

    static func date(_ text: String, order: ImportDateOrder = .monthFirst) throws -> Date {
        let parsed = try XCTUnwrap(ImportService.parseDate(text, order: order))
        return parsed.date
    }

    /// Every task currently in the store, read through a fresh context.
    static func fetchTasks(_ model: AppModel) throws -> [TaskItem] {
        let context = ModelContext(model.container)
        return try context.fetch(FetchDescriptor<TaskItem>())
    }

    static func fetchProjects(_ model: AppModel) throws -> [ProjectItem] {
        let context = ModelContext(model.container)
        return try context.fetch(FetchDescriptor<ProjectItem>())
    }

    static func fetchTags(_ model: AppModel) throws -> [TagItem] {
        let context = ModelContext(model.container)
        return try context.fetch(FetchDescriptor<TagItem>())
    }

    static func fetchChecklist(_ model: AppModel) throws -> [ChecklistItem] {
        let context = ModelContext(model.container)
        return try context.fetch(FetchDescriptor<ChecklistItem>())
    }

    static func fetchExceptions(_ model: AppModel) throws -> [RepeatException] {
        let context = ModelContext(model.container)
        return try context.fetch(FetchDescriptor<RepeatException>())
    }
}
