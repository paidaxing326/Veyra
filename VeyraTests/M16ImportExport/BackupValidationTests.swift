import XCTest
@testable import Veyra

/// Broken, truncated, tampered and newer backups must be rejected with a clear
/// bilingual error and must never reach the store.
@MainActor
final class BackupValidationTests: XCTestCase {
    private var model: AppModel!
    private var validData: Data!

    override func setUp() async throws {
        model = try BackupTestSupport.makeRichModel()
        validData = try BackupService.makeBackup(from: model.container)
    }

    private func mutate(_ mutate: (inout [String: Any]) -> Void) throws -> Data {
        let object = try JSONSerialization.jsonObject(with: validData)
        var dictionary = try XCTUnwrap(object as? [String: Any])
        mutate(&dictionary)
        return try JSONSerialization.data(withJSONObject: dictionary)
    }

    private func assertRejects(
        _ data: Data,
        expected: BackupError,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let before = model.tasks.count
        XCTAssertThrowsError(try BackupService.decodeBackup(from: data), file: file, line: line) { error in
            XCTAssertEqual(error as? BackupError, expected, file: file, line: line)
        }
        XCTAssertEqual(model.tasks.count, before, "a rejected backup must not write anything", file: file, line: line)
    }

    func testBrokenJSONIsRejectedWithoutWriting() {
        assertRejects(Data("{ this is not json".utf8), expected: .invalidJSON)
    }

    func testEmptyFileIsRejected() {
        assertRejects(Data(), expected: .missingField("data"))
    }

    func testUnsupportedFormatIsRejected() throws {
        let data = try mutate { $0["format"] = "other.app.backup" }
        assertRejects(data, expected: .unsupportedFormat("other.app.backup"))
    }

    func testUnsupportedFormatVersionIsRejected() throws {
        let data = try mutate { $0["formatVersion"] = 99 }
        assertRejects(data, expected: .unsupportedFormatVersion(99))
    }

    func testUnsupportedSchemaVersionIsRejected() throws {
        let data = try mutate { $0["schemaVersion"] = 99 }
        assertRejects(data, expected: .unsupportedSchema(99))
    }

    func testMissingDataFieldIsRejected() throws {
        let data = try mutate { dictionary in
            var inner = dictionary["data"] as! [String: Any]
            inner.removeValue(forKey: "tasks")
            dictionary["data"] = inner
        }
        assertRejects(data, expected: .missingField("data.tasks"))
    }

    func testMissingTopLevelDataIsRejected() throws {
        let data = try mutate { $0.removeValue(forKey: "data") }
        assertRejects(data, expected: .missingField("data"))
    }

    func testMissingAppVersionIsRejected() throws {
        let data = try mutate { $0.removeValue(forKey: "appVersion") }
        assertRejects(data, expected: .missingField("appVersion"))
    }

    func testInvalidCreatedAtIsRejected() throws {
        let data = try mutate { $0["createdAt"] = "yesterday" }
        assertRejects(data, expected: .corruptField("createdAt"))
    }

    func testMalformedChecksumIsRejected() throws {
        let data = try mutate { $0["dataSHA256"] = "deadbeef" }
        assertRejects(data, expected: .corruptField("dataSHA256"))
    }

    func testTamperedPayloadIsRejectedByChecksum() throws {
        let data = try mutate { dictionary in
            var inner = dictionary["data"] as! [String: Any]
            var tasks = inner["tasks"] as! [[String: Any]]
            tasks[0]["title"] = "Tampered title"
            inner["tasks"] = tasks
            dictionary["data"] = inner
        }
        assertRejects(data, expected: .checksumMismatch)
    }

    func testMismatchedCountsAreRejected() throws {
        let data = try mutate { dictionary in
            var counts = dictionary["counts"] as! [String: Any]
            counts["tasks"] = (counts["tasks"] as! Int) + 1
            dictionary["counts"] = counts
        }
        assertRejects(data, expected: .countsMismatch)
    }

    func testDuplicateIDsAreRejected() throws {
        let task = BackupTask(
            id: UUID(),
            title: "Duplicate",
            notes: "",
            createdAt: BackupTestSupport.fixedDate,
            modifiedAt: BackupTestSupport.fixedDate,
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
        let data = try BackupService.encode(BackupData(tasks: [task, task]))

        XCTAssertThrowsError(try BackupService.decodeBackup(from: data)) { error in
            XCTAssertEqual(error as? BackupError, .duplicateID("tasks"))
        }
    }

    func testValidBackupStillDecodesAfterAllTheMutations() throws {
        let envelope = try BackupService.decodeBackup(from: validData)
        XCTAssertEqual(envelope.formatVersion, 1)
        XCTAssertEqual(envelope.schemaVersion, 3)
        XCTAssertEqual(envelope.counts.tasks, 4)
    }
}
