import XCTest
@testable import Veyra

/// M1.6-C: import (with rollback), rename, Quick Look and "Save a Copy" for the
/// attachment context menu.
@MainActor
final class AttachmentActionTests: XCTestCase {
    private var model: AppModel!
    private var task: TaskItem!
    private var tempRoot: URL!

    override func setUp() async throws {
        tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("veyra-m16-attachments-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempRoot, withIntermediateDirectories: true)
        AttachmentStorage.overrideRoot = tempRoot

        model = AppModel(inMemory: true)
        model.addTask(title: "Report")
        task = model.tasks.first { $0.title == "Report" }
    }

    override func tearDown() async throws {
        AttachmentStorage.overrideRoot = nil
        try? FileManager.default.removeItem(at: tempRoot)
    }

    private func writeFile(named name: String, contents: String) throws -> URL {
        let url = tempRoot.appendingPathComponent(name)
        try contents.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    // MARK: - Import

    func testImportCopiesTheFileAndCreatesMetadata() throws {
        let task = try XCTUnwrap(task)
        let source = try writeFile(named: "notes.txt", contents: "hello")

        let item = try model.importAttachment(to: task, fileURL: source)

        XCTAssertEqual(item.filename, "notes.txt")
        XCTAssertEqual(item.fileSize, 5)
        XCTAssertEqual(item.kind, .text)
        XCTAssertFalse(item.localPath.hasPrefix("/"), "stored paths are container-relative")
        XCTAssertEqual(model.attachments(for: task).count, 1)

        let stored = try XCTUnwrap(model.resolvedURL(for: item))
        XCTAssertEqual(try String(contentsOf: stored, encoding: .utf8), "hello")
    }

    func testDuplicateImportIsRejectedWithoutTouchingTheStore() throws {
        let task = try XCTUnwrap(task)
        let first = try writeFile(named: "a.txt", contents: "one")
        let second = try writeFile(named: "a.txt", contents: "two")

        try model.importAttachment(to: task, fileURL: first)
        XCTAssertThrowsError(try model.importAttachment(to: task, fileURL: second)) { error in
            guard case AttachmentError.duplicateName = error else {
                return XCTFail("expected duplicateName, got \(error)")
            }
        }

        XCTAssertEqual(model.attachments(for: task).count, 1)
        let dir = AttachmentStorage.directory(for: task.id)
        XCTAssertEqual(
            try FileManager.default.contentsOfDirectory(atPath: dir.path).count,
            1,
            "the rejected file must not be copied"
        )
    }

    func testImportAllowsDuplicatesWhenAsked() throws {
        let task = try XCTUnwrap(task)
        let first = try writeFile(named: "a.txt", contents: "one")
        let second = try writeFile(named: "a.txt", contents: "two")

        try model.importAttachment(to: task, fileURL: first)
        try model.importAttachment(to: task, fileURL: second, allowDuplicate: true)

        XCTAssertEqual(model.attachments(for: task).count, 2)
    }

    func testImportOfAMissingFileThrowsAndLeavesNoRow() throws {
        let task = try XCTUnwrap(task)
        let missing = tempRoot.appendingPathComponent("ghost.txt")

        XCTAssertThrowsError(try model.importAttachment(to: task, fileURL: missing))
        XCTAssertTrue(model.attachments(for: task).isEmpty)
        XCTAssertFalse(
            FileManager.default.fileExists(atPath: AttachmentStorage.directory(for: task.id).path),
            "no directory is created for a file that could not be read"
        )
    }

    func testFailedMetadataWriteRollsBackTheRowAndTheCopiedFile() throws {
        let task = try XCTUnwrap(task)
        let source = try writeFile(named: "rollback.txt", contents: "payload")

        XCTAssertThrowsError(
            try model.importAttachment(
                to: task,
                fileURL: source,
                persist: { _ in throw NSError(domain: "test", code: 1) }
            )
        ) { error in
            guard case TaskDetailActionError.copyFailed = error else {
                return XCTFail("expected copyFailed, got \(error)")
            }
        }

        XCTAssertTrue(model.attachments(for: task).isEmpty, "the row is rolled back")
        XCTAssertFalse(
            FileManager.default.fileExists(atPath: AttachmentStorage.directory(for: task.id).path),
            "the copied bytes are rolled back too"
        )
    }

    func testImportBatchReturnsDuplicatesAndImportsTheRest() throws {
        let task = try XCTUnwrap(task)
        let first = try writeFile(named: "a.txt", contents: "one")
        let other = try writeFile(named: "b.txt", contents: "two")
        let duplicate = try writeFile(named: "a.txt", contents: "three")

        try model.importAttachment(to: task, fileURL: first)
        let result = try model.importAttachments(to: task, fileURLs: [other, duplicate])

        XCTAssertEqual(result.imported.map(\.filename), ["b.txt"])
        XCTAssertEqual(result.duplicates, [duplicate])
        XCTAssertEqual(model.attachments(for: task).count, 2)
    }

    // MARK: - Rename

    func testRenameChangesTheDisplayNameButKeepsTheFileOnDisk() throws {
        let task = try XCTUnwrap(task)
        let item = try model.importAttachment(
            to: task,
            fileURL: try writeFile(named: "scan.pdf", contents: "pdf")
        )
        let originalPath = item.localPath

        try model.renameAttachment(item, to: "  Receipt  ")

        XCTAssertEqual(item.filename, "Receipt")
        XCTAssertEqual(item.localPath, originalPath, "renaming never moves the bytes")
        XCTAssertTrue(model.attachmentFileExists(item))
    }

    func testRenameRejectsBlankNames() throws {
        let task = try XCTUnwrap(task)
        let item = try model.importAttachment(
            to: task,
            fileURL: try writeFile(named: "a.txt", contents: "a")
        )

        XCTAssertThrowsError(try model.renameAttachment(item, to: "   ")) { error in
            guard case TaskDetailActionError.emptyAttachmentName = error else {
                return XCTFail("expected emptyAttachmentName, got \(error)")
            }
        }
        XCTAssertEqual(item.filename, "a.txt")
    }

    func testRenameRejectsADuplicateDisplayName() throws {
        let task = try XCTUnwrap(task)
        let first = try model.importAttachment(
            to: task,
            fileURL: try writeFile(named: "a.txt", contents: "a")
        )
        let second = try model.importAttachment(
            to: task,
            fileURL: try writeFile(named: "b.txt", contents: "b")
        )

        XCTAssertThrowsError(try model.renameAttachment(second, to: "A.TXT")) { error in
            guard case TaskDetailActionError.duplicateAttachmentName = error else {
                return XCTFail("expected duplicateAttachmentName, got \(error)")
            }
        }

        XCTAssertEqual(first.filename, "a.txt")
        XCTAssertEqual(second.filename, "b.txt")
    }

    // MARK: - Quick Look

    func testQuickLookURLResolvesExistingFilesAndRejectsMissingOnes() throws {
        let task = try XCTUnwrap(task)
        let item = try model.importAttachment(
            to: task,
            fileURL: try writeFile(named: "a.txt", contents: "a")
        )

        let url = try XCTUnwrap(model.quickLookURL(for: item))
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))

        try FileManager.default.removeItem(at: url)
        XCTAssertNil(model.quickLookURL(for: item), "a missing file has nothing to preview")
    }

    func testQuickLookURLIsNilForLinks() throws {
        let task = try XCTUnwrap(task)
        let link = try model.addLinkAttachment(to: task, url: URL(string: "https://example.com")!)

        XCTAssertNil(model.quickLookURL(for: link))
    }

    func testRevealInFinderRefusesMissingFilesAndLinks() throws {
        let task = try XCTUnwrap(task)
        let item = try model.importAttachment(
            to: task,
            fileURL: try writeFile(named: "a.txt", contents: "a")
        )
        let url = try XCTUnwrap(model.resolvedURL(for: item))
        try FileManager.default.removeItem(at: url)

        XCTAssertFalse(model.revealAttachmentInFinder(item), "nothing to reveal")

        let link = try model.addLinkAttachment(to: task, url: URL(string: "https://example.com")!)
        XCTAssertFalse(model.revealAttachmentInFinder(link), "links have no Finder row")
    }

    // MARK: - Save a copy

    func testCopyAttachmentWritesTheBytesToTheChosenLocation() throws {
        let task = try XCTUnwrap(task)
        let item = try model.importAttachment(
            to: task,
            fileURL: try writeFile(named: "a.txt", contents: "payload")
        )
        let destination = tempRoot.appendingPathComponent("copy.txt")

        try model.copyAttachment(item, to: destination)

        XCTAssertEqual(try String(contentsOf: destination, encoding: .utf8), "payload")
    }

    func testCopyAttachmentReplacesAnExistingDestination() throws {
        let task = try XCTUnwrap(task)
        let item = try model.importAttachment(
            to: task,
            fileURL: try writeFile(named: "a.txt", contents: "new")
        )
        let destination = try writeFile(named: "copy.txt", contents: "old")

        try model.copyAttachment(item, to: destination)

        XCTAssertEqual(try String(contentsOf: destination, encoding: .utf8), "new")
    }

    func testCopyAttachmentThrowsWhenTheSourceIsMissing() throws {
        let task = try XCTUnwrap(task)
        let item = try model.importAttachment(
            to: task,
            fileURL: try writeFile(named: "a.txt", contents: "a")
        )
        let url = try XCTUnwrap(model.resolvedURL(for: item))
        try FileManager.default.removeItem(at: url)
        let destination = tempRoot.appendingPathComponent("copy.txt")

        XCTAssertThrowsError(try model.copyAttachment(item, to: destination))
        XCTAssertFalse(FileManager.default.fileExists(atPath: destination.path))
    }
}
