import XCTest
@testable import Veyra

/// M1.4 Workstream J — attachment add / soft-delete / restore / purge lifecycle.
@MainActor
final class AttachmentLifecycleTests: XCTestCase {
    private var model: AppModel!
    private var task: TaskItem!
    private var tempRoot: URL!

    override func setUp() async throws {
        tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("veyra-attachment-life-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempRoot, withIntermediateDirectories: true)
        AttachmentStorage.overrideRoot = tempRoot

        model = AppModel(inMemory: true)
        model.addTask(title: "Quarterly report")
        task = try XCTUnwrap(model.tasks.first { $0.title == "Quarterly report" })
    }

    override func tearDown() async throws {
        AttachmentStorage.overrideRoot = nil
        try? FileManager.default.removeItem(at: tempRoot)
    }

    // MARK: - Add

    func testAddingAnAttachmentCopiesTheFileIntoTheContainer() throws {
        let source = try writeFile(named: "notes.txt", contents: "hello")

        let item = try model.addAttachment(to: task, fileURL: source)

        XCTAssertFalse(item.localPath.hasPrefix("/"), "stored path must be relative")
        XCTAssertFalse(item.localPath.contains(tempRoot.path), "no absolute user path in the store")
        XCTAssertEqual(item.filename, "notes.txt")
        XCTAssertEqual(item.fileSize, 5)
        XCTAssertEqual(item.kind, .text)
        XCTAssertEqual(model.attachments(for: task).count, 1)
        XCTAssertEqual(model.attachmentCount(for: task), 1)

        let stored = try XCTUnwrap(model.resolvedURL(for: item))
        XCTAssertEqual(try String(contentsOf: stored, encoding: .utf8), "hello")
    }

    func testImageKindIsDerivedFromTheUTI() throws {
        let source = try writeDataFile(named: "cover.png", data: Data([0x89, 0x50, 0x4E, 0x47]))

        let item = try model.addAttachment(to: task, fileURL: source)

        XCTAssertEqual(item.kind, .image)
    }

    func testSameFilenameIsRejectedUnlessExplicitlyAllowed() throws {
        let first = try writeFile(named: "a.txt", contents: "one")
        let second = try writeFile(named: "a.txt", contents: "two")

        try model.addAttachment(to: task, fileURL: first)
        XCTAssertThrowsError(try model.addAttachment(to: task, fileURL: second)) { error in
            guard case AttachmentError.duplicateName = error else {
                return XCTFail("expected duplicateName, got \(error)")
            }
        }

        try model.addAttachment(to: task, fileURL: second, allowDuplicate: true)
        XCTAssertEqual(model.attachments(for: task).count, 2)
    }

    func testAddingAMissingFileThrows() {
        let missing = tempRoot.appendingPathComponent("ghost.txt")
        XCTAssertThrowsError(try model.addAttachment(to: task, fileURL: missing)) { error in
            guard case AttachmentError.fileMissing = error else {
                return XCTFail("expected fileMissing, got \(error)")
            }
        }
        XCTAssertTrue(model.attachments(for: task).isEmpty)
    }

    // MARK: - Remove / restore

    func testRemovingSoftDeletesAndKeepsTheFileOnDisk() throws {
        let source = try writeFile(named: "keep.txt", contents: "payload")
        let item = try model.addAttachment(to: task, fileURL: source)
        let stored = try XCTUnwrap(model.resolvedURL(for: item))

        model.removeAttachment(item)

        XCTAssertTrue(model.attachments(for: task).isEmpty)
        XCTAssertEqual(model.deletedAttachments(for: task).count, 1)
        XCTAssertTrue(FileManager.default.fileExists(atPath: stored.path), "soft delete keeps the bytes")
        XCTAssertTrue(item.isTrashed)
    }

    func testUndoingARemovalRestoresTheAttachment() throws {
        let source = try writeFile(named: "undo.txt", contents: "payload")
        let item = try model.addAttachment(to: task, fileURL: source)

        model.removeAttachment(item)
        XCTAssertTrue(model.attachments(for: task).isEmpty)

        model.undo()
        XCTAssertEqual(model.attachments(for: task).count, 1)
        XCTAssertEqual(model.attachments(for: task).first?.id, item.id)

        model.redo()
        XCTAssertTrue(model.attachments(for: task).isEmpty)
    }

    func testUndoingAnAddHidesTheAttachment() throws {
        let source = try writeFile(named: "undo-add.txt", contents: "payload")
        _ = try model.addAttachment(to: task, fileURL: source)

        model.undo()
        XCTAssertTrue(model.attachments(for: task).isEmpty)
        XCTAssertEqual(model.deletedAttachments(for: task).count, 1)
    }

    func testPermanentlyDeletingReleasesTheFile() throws {
        let source = try writeFile(named: "gone.txt", contents: "payload")
        let item = try model.addAttachment(to: task, fileURL: source)
        let stored = try XCTUnwrap(model.resolvedURL(for: item))

        model.permanentlyDeleteAttachment(item)

        XCTAssertFalse(FileManager.default.fileExists(atPath: stored.path))
        XCTAssertTrue(model.attachments(for: task).isEmpty)
        XCTAssertTrue(model.deletedAttachments(for: task).isEmpty)
    }

    // MARK: - Missing files

    func testMissingFileIsReportedWithoutCrashing() throws {
        let source = try writeFile(named: "vanish.txt", contents: "payload")
        let item = try model.addAttachment(to: task, fileURL: source)
        let stored = try XCTUnwrap(model.resolvedURL(for: item))
        try FileManager.default.removeItem(at: stored)

        XCTAssertFalse(model.attachmentFileExists(item))
        XCTAssertFalse(model.openAttachment(item))
        XCTAssertFalse(model.revealAttachmentInFinder(item))
        XCTAssertNotNil(model.resolvedURL(for: item), "the row still resolves; only the bytes are gone")
    }

    func testRestoringAnAttachmentWhoseFileIsGoneFails() throws {
        let source = try writeFile(named: "restore-missing.txt", contents: "payload")
        let item = try model.addAttachment(to: task, fileURL: source)
        let stored = try XCTUnwrap(model.resolvedURL(for: item))
        try FileManager.default.removeItem(at: stored)

        model.removeAttachment(item)
        XCTAssertFalse(model.restoreAttachment(id: item.id, taskID: task.id))
    }

    // MARK: - Links

    func testLinkAttachmentStoresTheURLWithoutCopyingBytes() throws {
        let item = try model.addLinkAttachment(
            to: task,
            url: XCTUnwrap(URL(string: "https://example.com/spec")),
            title: "Spec"
        )

        XCTAssertTrue(item.isLink)
        XCTAssertEqual(item.kind, .link)
        XCTAssertEqual(item.filename, "Spec")
        XCTAssertEqual(item.localPath, "https://example.com/spec")
        XCTAssertEqual(item.fileSize, 0)
        XCTAssertTrue(model.attachmentFileExists(item), "links are never \"missing\"")
        XCTAssertEqual(model.attachments(for: task).count, 1)
    }

    func testLinkTitleFallsBackToTheHost() throws {
        let item = try model.addLinkAttachment(to: task, url: XCTUnwrap(URL(string: "https://example.com")))
        XCTAssertEqual(item.filename, "example.com")
        XCTAssertEqual(item.linkHost, "example.com")
    }

    func testNonHTTPSchemeIsRejected() {
        XCTAssertThrowsError(try model.addLinkAttachment(to: task, url: URL(fileURLWithPath: "/tmp/x"))) { error in
            guard case AttachmentError.invalidLink = error else {
                return XCTFail("expected invalidLink, got \(error)")
            }
        }
    }

    // MARK: - Housekeeping

    func testPurgeDropsAttachmentsOfHardDeletedTasks() throws {
        model.addTask(title: "Other")
        let other = try XCTUnwrap(model.tasks.first { $0.title == "Other" })

        let source = try writeFile(named: "purge.txt", contents: "payload")
        let doomed = try model.addAttachment(to: task, fileURL: source)
        let doomedURL = try XCTUnwrap(model.resolvedURL(for: doomed))

        let kept = try model.addAttachment(to: other, fileURL: source)
        let keptURL = try XCTUnwrap(model.resolvedURL(for: kept))

        model.deleteTask(task)
        XCTAssertEqual(model.purgeOrphanedAttachments(), 1)

        XCTAssertFalse(FileManager.default.fileExists(atPath: doomedURL.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: keptURL.path))
    }

    func testPurgeDropsExpiredSoftDeletedAttachments() throws {
        let source = try writeFile(named: "expired.txt", contents: "payload")
        let item = try model.addAttachment(to: task, fileURL: source)
        let stored = try XCTUnwrap(model.resolvedURL(for: item))

        model.removeAttachment(item)
        item.deletedAt = Date.now.addingTimeInterval(-40 * 24 * 60 * 60)
        model.save()

        XCTAssertEqual(model.purgeOrphanedAttachments(retention: 30 * 24 * 60 * 60), 1)
        XCTAssertFalse(FileManager.default.fileExists(atPath: stored.path))
    }

    // MARK: - Helpers

    private func writeFile(named name: String, contents: String) throws -> URL {
        try writeDataFile(named: name, data: Data(contents.utf8))
    }

    private func writeDataFile(named name: String, data: Data) throws -> URL {
        let directory = tempRoot.appendingPathComponent("source-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent(name)
        try data.write(to: url)
        return url
    }
}
