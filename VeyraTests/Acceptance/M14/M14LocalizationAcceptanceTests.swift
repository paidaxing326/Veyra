import XCTest
@testable import Veyra

/// M1.4 acceptance — bilingual coverage for every surface added in this sprint.
///
/// `docs/engineering/TESTING.md` L-01 makes `en` + `zh-Hans` String Catalog coverage a P0 gate:
/// a key that only exists in a `VeyraL10n` fallback is still a leak the moment a
/// SwiftUI `Text("key")` renders it.
final class M14LocalizationAcceptanceTests: XCTestCase {

    private func table(_ localization: String) throws -> [String: String] {
        let path = try XCTUnwrap(
            Bundle.main.path(
                forResource: "Localizable",
                ofType: "strings",
                inDirectory: nil,
                forLocalization: localization
            ),
            "the app bundle must ship \(localization)/Localizable.strings"
        )
        return try XCTUnwrap(NSDictionary(contentsOfFile: path) as? [String: String])
    }

    private func assertKeys(_ keys: [String], file: StaticString = #filePath, line: UInt = #line) throws {
        let en = try table("en")
        let zh = try table("zh-Hans")
        for key in keys {
            XCTAssertNotNil(en[key], "missing en/\(key)", file: file, line: line)
            XCTAssertNotNil(zh[key], "missing zh-Hans/\(key)", file: file, line: line)
            XCTAssertFalse(en[key]?.isEmpty ?? true, "empty en/\(key)", file: file, line: line)
            XCTAssertFalse(zh[key]?.isEmpty ?? true, "empty zh-Hans/\(key)", file: file, line: line)
            XCTAssertNotEqual(en[key], key, "en/\(key) still shows the raw key", file: file, line: line)
            XCTAssertNotEqual(zh[key], key, "zh-Hans/\(key) still shows the raw key", file: file, line: line)
        }
    }

    private func assertDistinct(_ keys: [String], file: StaticString = #filePath, line: UInt = #line) throws {
        let en = try table("en")
        let zh = try table("zh-Hans")
        for key in keys {
            XCTAssertNotEqual(en[key], zh[key], "\(key) is identical in both languages", file: file, line: line)
        }
    }

    // MARK: - Notes

    func testNotesKeysExistInBothLanguages() throws {
        try assertKeys([
            "notes.title", "notes.new", "notes.search.placeholder", "notes.filter.all",
            "notes.filter.pinned", "notes.filter.trash", "notes.empty.title",
            "notes.empty.subtitle", "notes.trash.empty.title", "notes.select.title",
            "note.title.placeholder", "note.body.placeholder", "note.mode.edit",
            "note.mode.preview", "note.pin", "note.unpin", "note.delete",
            "note.restore", "note.deleteForever", "note.trashed.banner",
            "note.error.empty", "note.error.hasSubtasks", "note.convert.title"
        ])
        try assertDistinct(["notes.title", "notes.new", "note.mode.preview"])
    }

    // MARK: - Templates

    func testTemplateKeysExistInBothLanguages() throws {
        try assertKeys([
            "templates.title", "templates.new", "templates.empty.title",
            "templates.saveCurrentTask", "template.apply", "template.edit",
            "template.duplicate", "template.delete", "template.restore",
            "template.deleteForever", "template.editor.name", "template.editor.taskTitle",
            "template.editor.notes", "template.editor.checklist", "template.editor.tags",
            "template.editor.priority", "template.editor.project", "template.editor.due",
            "template.error.nameRequired", "template.error.titleRequired",
            "template.error.duplicateName", "template.error.emptyTask"
        ])
        try assertDistinct(["templates.title", "template.apply", "templates.new"])
    }

    // MARK: - Attachments

    func testAttachmentKeysExistInBothLanguages() throws {
        try assertKeys([
            "attachment.add", "attachment.addFile", "attachment.addLink", "attachment.preview",
            "attachment.revealInFinder", "attachment.openWithDefault", "attachment.missing",
            "attachment.drop.title", "attachment.drop.hint", "attachment.untitled",
            "attachment.kind.image", "attachment.kind.pdf", "attachment.kind.text",
            "attachment.kind.link", "attachment.delete.title", "attachment.delete.confirm",
            "attachment.error.missing", "attachment.error.duplicate", "attachment.error.invalidLink"
        ])
        try assertDistinct(["attachment.add", "attachment.preview", "attachment.revealInFinder"])
    }

    // MARK: - Folders

    func testFolderKeysExistInBothLanguages() throws {
        try assertKeys([
            "sidebar.createFolder", "sidebar.newFolder", "sidebar.renameFolder",
            "sidebar.renameFolder.title", "sidebar.dissolveFolder",
            "sidebar.dissolveFolder.confirm.title", "sidebar.dissolveFolder.confirm.message",
            "sidebar.moveToFolder", "sidebar.newListInFolder", "sidebar.collapseAllFolders",
            "sidebar.expandAllFolders", "sidebar.folder.empty", "sidebar.folder.none",
            "sidebar.addListOrFolder"
        ])
        try assertDistinct(["sidebar.createFolder", "sidebar.renameFolder", "sidebar.dissolveFolder"])
    }

    // MARK: - Board / sections

    func testBoardKeysExistInBothLanguages() throws {
        try assertKeys([
            "board.addColumn", "board.renameColumn", "board.deleteColumn",
            "board.deleteColumn.confirm.title", "board.deleteColumn.confirm.message",
            "board.noSection", "board.column.empty", "board.column.moveLeft",
            "board.column.moveRight", "board.newColumn.title", "board.newTask.title",
            "viewMode.board"
        ])
        try assertDistinct(["board.addColumn", "board.renameColumn", "board.deleteColumn"])
    }

    // MARK: - Navigation rail

    func testRailKeysExistInBothLanguages() throws {
        try assertKeys(["rail.notes", "rail.templates"])
        try assertDistinct(["rail.notes", "rail.templates"])
    }

    // MARK: - Detail sections

    func testDetailSectionKeysExistInBothLanguages() throws {
        try assertKeys(["detail.attachments", "detail.notes", "notes.count.format"])
        try assertDistinct(["detail.attachments"])
    }
}
