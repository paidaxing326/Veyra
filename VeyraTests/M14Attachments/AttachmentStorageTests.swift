import XCTest
import UniformTypeIdentifiers
@testable import Veyra

/// M1.4 Workstream J — path handling and container storage for attachments.
///
/// The invariant under test: `AttachmentItem.localPath` is always a relative path that
/// resolves *inside* the attachments root, so a library can be moved or restored
/// without leaking an absolute user path into the store.
@MainActor
final class AttachmentStorageTests: XCTestCase {
    private var tempRoot: URL!

    override func setUp() async throws {
        tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("veyra-attachment-storage-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempRoot, withIntermediateDirectories: true)
        AttachmentStorage.overrideRoot = tempRoot
    }

    override func tearDown() async throws {
        AttachmentStorage.overrideRoot = nil
        try? FileManager.default.removeItem(at: tempRoot)
    }

    // MARK: - Path normalization

    func testNormalizeDropsLeadingSlashAndCollapsesSeparators() {
        XCTAssertEqual(AttachmentStorage.normalize("/a/b/c.txt"), "a/b/c.txt")
        XCTAssertEqual(AttachmentStorage.normalize("//a///b"), "a/b")
        XCTAssertEqual(AttachmentStorage.normalize("a/./b"), "a/b")
    }

    func testNormalizeConvertsBackslashesToSlashes() {
        XCTAssertEqual(AttachmentStorage.normalize(#"a\b\c.txt"#), "a/b/c.txt")
    }

    func testNormalizeRejectsPathsThatEscapeTheContainer() {
        XCTAssertNil(AttachmentStorage.normalize("../etc/passwd"))
        XCTAssertNil(AttachmentStorage.normalize("a/../../b"))
    }

    func testNormalizeRejectsEmptyPaths() {
        XCTAssertNil(AttachmentStorage.normalize(""))
        XCTAssertNil(AttachmentStorage.normalize("   "))
        XCTAssertNil(AttachmentStorage.normalize("/"))
        XCTAssertNil(AttachmentStorage.normalize("."))
    }

    // MARK: - Resolution

    func testResolvedURLStaysInsideTheContainer() throws {
        let url = try XCTUnwrap(AttachmentStorage.url(forRelativePath: "task/file.txt"))
        XCTAssertEqual(
            url.standardizedFileURL.path,
            AttachmentStorage.rootDirectory.appendingPathComponent("task/file.txt").standardizedFileURL.path
        )
    }

    func testResolutionRefusesTraversal() {
        XCTAssertNil(AttachmentStorage.url(forRelativePath: "../../etc/passwd"))
        XCTAssertNil(AttachmentStorage.url(forRelativePath: "a/../../b"))
    }

    func testAbsoluteLookingPathsAreForcedInsideTheContainer() throws {
        // A leading slash is stripped rather than trusted: the resolved URL must stay
        // under the attachments root even if a legacy row stored "/etc/passwd".
        let url = try XCTUnwrap(AttachmentStorage.url(forRelativePath: "/etc/passwd"))
        XCTAssertTrue(url.path.hasPrefix(AttachmentStorage.rootDirectory.standardizedFileURL.path))
    }

    func testSanitizeFilenameRemovesPathSeparators() {
        XCTAssertEqual(AttachmentStorage.sanitizeFilename("a/b:c"), "a-b-c")
        XCTAssertEqual(AttachmentStorage.sanitizeFilename(#"a\b*c"#), "a-b-c")
        XCTAssertFalse(AttachmentStorage.sanitizeFilename("   ").isEmpty)
    }

    // MARK: - Copy

    func testCopyProducesARelativePathInsideTheContainer() throws {
        let source = try writeFile(named: "notes.txt", contents: "hello")

        let taskID = UUID()
        let attachmentID = UUID()
        let copied = try AttachmentStorage.copy(source, taskID: taskID, attachmentID: attachmentID)

        XCTAssertEqual(
            copied.relativePath,
            "\(taskID.uuidString)/\(attachmentID.uuidString)-notes.txt"
        )
        XCTAssertFalse(copied.relativePath.hasPrefix("/"), "stored path must be relative")
        XCTAssertFalse(copied.relativePath.contains(".."))
        XCTAssertEqual(copied.size, 5)
        XCTAssertEqual(copied.type.identifier, UTType.plainText.identifier)

        let stored = try XCTUnwrap(AttachmentStorage.url(forRelativePath: copied.relativePath))
        XCTAssertTrue(FileManager.default.fileExists(atPath: stored.path))
        XCTAssertEqual(try String(contentsOf: stored, encoding: .utf8), "hello")
    }

    func testCopyRejectsAMissingSource() {
        let missing = tempRoot.appendingPathComponent("does-not-exist.txt")
        XCTAssertThrowsError(try AttachmentStorage.copy(missing, taskID: UUID(), attachmentID: UUID())) { error in
            guard case AttachmentError.fileMissing = error else {
                return XCTFail("expected fileMissing, got \(error)")
            }
        }
    }

    func testCopyKeepsTwoAttachmentsWithTheSameNameSeparate() throws {
        let source = try writeFile(named: "report.pdf", contents: "%PDF-1.4")
        let taskID = UUID()

        let first = try AttachmentStorage.copy(source, taskID: taskID, attachmentID: UUID())
        let second = try AttachmentStorage.copy(source, taskID: taskID, attachmentID: UUID())

        XCTAssertNotEqual(first.relativePath, second.relativePath)
        let firstURL = try XCTUnwrap(AttachmentStorage.url(forRelativePath: first.relativePath))
        let secondURL = try XCTUnwrap(AttachmentStorage.url(forRelativePath: second.relativePath))
        XCTAssertTrue(FileManager.default.fileExists(atPath: firstURL.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: secondURL.path))
    }

    // MARK: - Helpers

    private func writeFile(named name: String, contents: String) throws -> URL {
        let directory = tempRoot.appendingPathComponent("source-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent(name)
        try contents.write(to: url, atomically: true, encoding: .utf8)
        return url
    }
}
