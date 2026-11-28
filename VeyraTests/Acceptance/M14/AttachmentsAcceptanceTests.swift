import XCTest
import UniformTypeIdentifiers
@testable import Veyra

/// M1.4 acceptance — Attachments (Workstream J).
///
/// Product contract under test:
///   * files are copied into the app container and only a *relative* path is stored;
///   * removal is soft (restorable) and permanent deletion frees the bytes;
///   * a missing file degrades to a warning instead of crashing;
///   * links are links: no bytes on disk, http(s) only.
@MainActor
final class AttachmentsAcceptanceTests: XCTestCase {
    private var model: AppModel!
    private var tempRoot: URL!
    private var sourceDirectory: URL!

    override func setUp() async throws {
        model = AppModel(inMemory: true)
        tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("veyra-m14-acceptance-\(UUID().uuidString)", isDirectory: true)
        sourceDirectory = tempRoot.appendingPathComponent("sources", isDirectory: true)
        try FileManager.default.createDirectory(at: sourceDirectory, withIntermediateDirectories: true)
        AttachmentStorage.overrideRoot = tempRoot.appendingPathComponent("container", isDirectory: true)
    }

    override func tearDown() async throws {
        AttachmentStorage.overrideRoot = nil
        try? FileManager.default.removeItem(at: tempRoot)
    }

    private func writeFile(_ name: String, contents: String) throws -> URL {
        let url = sourceDirectory.appendingPathComponent(name)
        try Data(contents.utf8).write(to: url)
        return url
    }

    private func addTask(_ title: String = "Task with files") throws -> TaskItem {
        model.addTask(title: title)
        return try XCTUnwrap(model.tasks.first { $0.title == title })
    }

    // MARK: - Add

    func testAddingAFileCopiesItIntoTheContainerAndStoresARelativePath() throws {
        let task = try addTask()
        let source = try writeFile("notes.txt", contents: "hello")

        let item = try model.addAttachment(to: task, fileURL: source)

        XCTAssertFalse(item.localPath.hasPrefix("/"), "the store must never contain an absolute user path")
        XCTAssertFalse(item.localPath.contains(tempRoot.path))
        let resolved = try XCTUnwrap(model.resolvedURL(for: item))
        XCTAssertEqual(try String(contentsOf: resolved, encoding: .utf8), "hello")
        XCTAssertTrue(resolved.path.hasPrefix(AttachmentStorage.rootDirectory.path))
        XCTAssertEqual(model.attachmentCount(for: task), 1)
    }

    func testAttachmentMetadataRecordsNameSizeAndType() throws {
        let task = try addTask()
        let source = try writeFile("brief.txt", contents: "12345")

        let item = try model.addAttachment(to: task, fileURL: source)

        XCTAssertEqual(item.filename, "brief.txt")
        XCTAssertEqual(item.fileSize, 5)
        XCTAssertEqual(item.fileType, UTType.plainText.identifier)
        XCTAssertEqual(item.kind, .text)
    }

    func testDuplicateFilenamesAreRejectedUnlessTheUserOptsIn() throws {
        let task = try addTask()
        let first = try writeFile("report.txt", contents: "one")
        let second = try writeFile("report.txt", contents: "two")

        _ = try model.addAttachment(to: task, fileURL: first)

        XCTAssertThrowsError(try model.addAttachment(to: task, fileURL: second)) { error in
            guard case AttachmentError.duplicateName = error else {
                return XCTFail("expected duplicateName, got \(error)")
            }
        }
        XCTAssertEqual(model.attachmentCount(for: task), 1)

        _ = try model.addAttachment(to: task, fileURL: second, allowDuplicate: true)
        XCTAssertEqual(model.attachmentCount(for: task), 2)
    }

    // MARK: - Remove / restore

    func testRemovingAnAttachmentSoftDeletesItAndKeepsTheFile() throws {
        let task = try addTask()
        let item = try model.addAttachment(to: task, fileURL: try writeFile("a.txt", contents: "a"))

        model.removeAttachment(item)

        XCTAssertTrue(item.isTrashed)
        XCTAssertEqual(model.attachments(for: task).count, 0)
        XCTAssertEqual(model.deletedAttachments(for: task).map(\.id), [item.id])
        XCTAssertTrue(model.attachmentFileExists(item), "soft delete must not free the bytes")
    }

    func testRestoringAnAttachmentReturnsItToTheTask() throws {
        let task = try addTask()
        let item = try model.addAttachment(to: task, fileURL: try writeFile("a.txt", contents: "a"))
        model.removeAttachment(item)

        XCTAssertTrue(model.restoreAttachment(id: item.id, taskID: task.id))

        XCTAssertFalse(item.isTrashed)
        XCTAssertEqual(model.attachments(for: task).map(\.id), [item.id])
    }

    func testUndoAfterRemovalRestoresTheAttachment() throws {
        let task = try addTask()
        let item = try model.addAttachment(to: task, fileURL: try writeFile("a.txt", contents: "a"))
        model.removeAttachment(item)

        model.undo()

        XCTAssertFalse(item.isTrashed)
        XCTAssertEqual(model.attachments(for: task).count, 1)
    }

    func testPermanentlyDeletingAnAttachmentRemovesTheFile() throws {
        let task = try addTask()
        let item = try model.addAttachment(to: task, fileURL: try writeFile("a.txt", contents: "a"))
        let resolved = try XCTUnwrap(model.resolvedURL(for: item))

        model.permanentlyDeleteAttachment(item)

        XCTAssertFalse(FileManager.default.fileExists(atPath: resolved.path))
        XCTAssertEqual(model.attachments(for: task).count, 0)
        XCTAssertEqual(model.deletedAttachments(for: task).count, 0)
    }

    func testAMissingFileIsReportedWithoutCrashing() throws {
        let task = try addTask()
        let item = try model.addAttachment(to: task, fileURL: try writeFile("a.txt", contents: "a"))
        let resolved = try XCTUnwrap(model.resolvedURL(for: item))
        try FileManager.default.removeItem(at: resolved)

        XCTAssertFalse(model.attachmentFileExists(item))
        XCTAssertFalse(model.openAttachment(item))
        XCTAssertFalse(model.revealAttachmentInFinder(item))

        model.removeAttachment(item)
        XCTAssertFalse(
            model.restoreAttachment(id: item.id, taskID: task.id),
            "a row whose bytes are gone must not be restored as if it were healthy"
        )
    }

    // MARK: - Links

    func testLinkAttachmentsStoreTheURLAndNeverTouchDisk() throws {
        let task = try addTask()
        let before = AttachmentStorage.rootDirectory

        let item = try model.addLinkAttachment(
            to: task,
            url: try XCTUnwrap(URL(string: "https://example.com/spec")),
            title: "Spec"
        )

        XCTAssertEqual(item.filename, "Spec")
        XCTAssertEqual(item.localPath, "https://example.com/spec")
        XCTAssertTrue(item.isLink)
        XCTAssertEqual(item.kind, .link)
        XCTAssertEqual(item.linkHost, "example.com")
        XCTAssertTrue(model.attachmentFileExists(item), "links are never 'missing'")
        XCTAssertEqual(before, AttachmentStorage.rootDirectory)
    }

    func testLinkAttachmentsRejectNonHTTPLinks() throws {
        let task = try addTask()

        XCTAssertThrowsError(
            try model.addLinkAttachment(
                to: task,
                url: try XCTUnwrap(URL(string: "file:///etc/passwd"))
            )
        ) { error in
            guard case AttachmentError.invalidLink = error else {
                return XCTFail("expected invalidLink, got \(error)")
            }
        }
        XCTAssertEqual(model.attachmentCount(for: task), 0)
    }

    // MARK: - Paths / safety

    func testStoredPathsCannotEscapeTheContainer() {
        XCTAssertNil(AttachmentStorage.normalize("../../etc/passwd"))
        XCTAssertNil(AttachmentStorage.url(forRelativePath: "../../etc/passwd"))
        XCTAssertNil(AttachmentStorage.normalize("a/../../b"))
        XCTAssertEqual(AttachmentStorage.normalize("/a/./b//c.txt"), "a/b/c.txt")
    }

    func testPreviewKindIsDerivedFromTheUTI() {
        func kind(_ type: UTType) -> AttachmentKind {
            AttachmentItem(taskID: UUID(), filename: "x", localPath: "x", fileType: type.identifier).kind
        }

        XCTAssertEqual(kind(.png), .image)
        XCTAssertEqual(kind(.pdf), .pdf)
        XCTAssertEqual(kind(.plainText), .text)
        XCTAssertEqual(kind(.url), .link)
    }

    func testMissingFilesRenderAWarningBadgeInsteadOfACrash() throws {
        let task = try addTask()
        let item = try model.addAttachment(to: task, fileURL: try writeFile("a.txt", contents: "a"))
        try FileManager.default.removeItem(at: try XCTUnwrap(model.resolvedURL(for: item)))

        XCTAssertTrue(model.attachmentFileExists(item) == false)
        XCTAssertFalse(item.displayName.isEmpty)
        XCTAssertFalse(item.formattedSize.isEmpty)
    }

    // MARK: - Maintenance

    func testOrphanedAttachmentRowsArePurgedWithTheirFiles() throws {
        let task = try addTask()
        let item = try model.addAttachment(to: task, fileURL: try writeFile("a.txt", contents: "a"))
        let resolved = try XCTUnwrap(model.resolvedURL(for: item))

        model.softDeleteTask(task)
        model.permanentlyDeleteTask(task)
        let removed = model.purgeOrphanedAttachments(retention: 0)

        XCTAssertEqual(removed, 1)
        XCTAssertFalse(FileManager.default.fileExists(atPath: resolved.path))
    }
}
