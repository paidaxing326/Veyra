import XCTest
import AppKit
@testable import Veyra

/// IMP-11 (§4.3A): the content half of sharing — the fixed text format, the local link,
/// the 540×675 card in both appearances, and the temporary file lifecycle.
@MainActor
final class ShareServiceTests: XCTestCase {
    private var model: AppModel!
    private var task: TaskItem!

    override func setUp() async throws {
        model = AppModel(inMemory: true)
        model.addTask(
            title: "Quarterly report",
            notes: "Summarise Q3 numbers.",
            dueDate: Date(timeIntervalSince1970: 1_794_700_000),
            priority: 2,
            tags: ["work"]
        )
        task = model.tasks.first { $0.title == "Quarterly report" }
        model.addChecklistItem(to: task!, title: "Collect numbers")
        model.addChecklistItem(to: task!, title: "Write summary")
    }

    private var checklist: [ChecklistItem] {
        model.subtasks(of: task)
    }

    // MARK: Text

    func testMarkdownListsListDuePriorityAndTagsInThatOrder() throws {
        let text = TaskShareService.text(
            for: task,
            checklist: checklist,
            format: .markdown,
            listName: "Work"
        )

        // Match on the values, not the labels: the labels are localized and the test
        // host may run in either language.
        let listRange = try XCTUnwrap(text.range(of: "Work"))
        let dueRange = try XCTUnwrap(
            text.range(of: task.dueDate!.formatted(date: .abbreviated, time: .shortened))
        )
        let priorityRange = try XCTUnwrap(text.range(of: VeyraTheme.priorityTitle(2)))
        let tagsRange = try XCTUnwrap(text.range(of: "#work"))

        XCTAssertLessThan(listRange.lowerBound, dueRange.lowerBound)
        XCTAssertLessThan(dueRange.lowerBound, priorityRange.lowerBound)
        XCTAssertLessThan(priorityRange.lowerBound, tagsRange.lowerBound)
    }

    func testPlainTextHasNoMarkdownSyntax() throws {
        let listLabel = VeyraL10n.text("export.list", en: "List", zh: "清单")
        let text = TaskShareService.text(
            for: task,
            checklist: checklist,
            format: .plainText,
            listName: "Work"
        )

        XCTAssertTrue(text.hasPrefix("Quarterly report\n"))
        XCTAssertTrue(text.contains("\(listLabel): Work"))
        XCTAssertTrue(text.contains("Collect numbers"))
        XCTAssertFalse(text.contains("**"), "plain text must not carry bold markers")
        XCTAssertFalse(text.contains("# Quarterly report"))
    }

    func testEmptyFieldsAreOmittedRatherThanPrintedAsNone() throws {
        let bare = TaskItem(title: "Bare task")

        let text = TaskShareService.text(
            for: bare,
            checklist: [],
            format: .plainText,
            listName: nil
        )

        XCTAssertFalse(text.contains("List:"), "no list name means no list row")
        XCTAssertFalse(text.contains("Due:"), "no due date means no due row")
        XCTAssertFalse(text.contains("Tags:"), "no tags means no tags row")
        XCTAssertFalse(text.lowercased().contains("none"), "empty fields are omitted, never printed as 无")
    }

    func testAllDayDueDateOmitsTheTime() throws {
        task.isAllDay = true

        let text = TaskShareService.text(for: task, checklist: [], format: .plainText)
        let dueLine = try XCTUnwrap(text.split(separator: "\n").first { $0.contains(task.dueDate!.formatted(date: .abbreviated, time: .omitted)) })
        XCTAssertNil(
            dueLine.range(of: #"\d{1,2}:\d{2}"#, options: .regularExpression),
            "an all-day due date prints no time: \(dueLine)"
        )
    }

    func testLocalLinkIsAppendedOnlyWhenAsked() throws {
        let plain = TaskShareService.text(for: task, checklist: [], format: .plainText)
        let linked = TaskShareService.text(
            for: task,
            checklist: [],
            format: .plainText,
            includeLink: true
        )

        XCTAssertFalse(plain.contains("veyra://"), "off by default")
        XCTAssertTrue(linked.contains("veyra://task/\(task.id.uuidString)"))
        XCTAssertTrue(linked.hasSuffix("veyra://task/\(task.id.uuidString)\n"))
    }

    func testLocalLinkIsSkippedForAnUnsavedTask() {
        let draft = TaskItem(title: "Draft")

        let linked = TaskShareService.text(
            for: draft,
            checklist: [],
            format: .plainText,
            includeLink: true
        )

        XCTAssertFalse(linked.contains("veyra://"))
    }

    func testCompletedSubtasksAreMarked() throws {
        checklist[0].isCompleted = true

        XCTAssertTrue(
            TaskShareService.text(for: task, checklist: checklist, format: .markdown)
                .contains("- [x] Collect numbers")
        )
    }

    // MARK: Image

    func testCardIsAlways540x675() throws {
        model.addTask(title: "Short")
        let shortTask = try XCTUnwrap(model.tasks.first { $0.title == "Short" })

        for candidate in [shortTask, task!] {
            let image = try XCTUnwrap(
                TaskShareService.image(for: candidate, checklist: checklist, scale: 1)
            )
            XCTAssertEqual(image.size.width, 540, accuracy: 0.5)
            XCTAssertEqual(image.size.height, 675, accuracy: 0.5)
        }
    }

    func testLongContentIsTruncatedNotGrown() throws {
        let longTask = TaskItem(
            title: String(repeating: "A very long title ", count: 40),
            notes: String(repeating: "A line of notes. ", count: 200),
            tags: (0..<12).map { "tag\($0)" }
        )
        let items = (0..<30).map { ChecklistItem(title: "Step \($0)", taskID: longTask.id) }

        let image = try XCTUnwrap(
            TaskShareService.image(for: longTask, checklist: items, scale: 1)
        )

        XCTAssertEqual(image.size.height, 675, accuracy: 0.5)
    }

    func testPNGIs1080x1350At2x() throws {
        let data = try XCTUnwrap(TaskShareService.pngData(for: task, checklist: checklist))
        let image = try XCTUnwrap(NSImage(data: data))
        let representation = try XCTUnwrap(image.representations.first)

        XCTAssertEqual(representation.pixelsWide, 1080)
        XCTAssertEqual(representation.pixelsHigh, 1350)
    }

    func testDarkCardUsesTheDarkPalette() throws {
        let light = try XCTUnwrap(
            TaskShareService.pngData(for: task, checklist: checklist, colorScheme: .light, scale: 1)
        )
        let dark = try XCTUnwrap(
            TaskShareService.pngData(for: task, checklist: checklist, colorScheme: .dark, scale: 1)
        )

        XCTAssertNotEqual(light, dark, "the card must follow the appearance")

        let lightPixel = try pixel(of: light, x: 270, y: 200)
        let darkPixel = try pixel(of: dark, x: 270, y: 200)
        XCTAssertGreaterThan(lightPixel, 0.9, "light paper is near white")
        XCTAssertLessThan(darkPixel, 0.2, "dark paper is near black")
    }

    func testCornersAreTransparent() throws {
        let data = try XCTUnwrap(
            TaskShareService.pngData(for: task, checklist: checklist, scale: 1)
        )
        let image = try XCTUnwrap(NSImage(data: data))
        let representation = try XCTUnwrap(image.representations.first as? NSBitmapImageRep)

        let corner = try XCTUnwrap(representation.colorAt(x: 0, y: 0))
        XCTAssertEqual(corner.alphaComponent, 0, "the area outside the 24pt radius is transparent")
    }

    // MARK: File names

    func testTextFilenameCarriesTheFormatExtension() {
        XCTAssertEqual(TaskShareService.filename(for: task, format: .markdown), "Quarterly report.md")
        XCTAssertEqual(TaskShareService.filename(for: task, format: .plainText), "Quarterly report.txt")
    }

    func testImageFilenameIsVeyraTaskPrefix() {
        XCTAssertEqual(TaskShareService.imageFilename(for: task), "Veyra-Task-Quarterly report.png")
    }

    func testPayloadExposesItsFilename() {
        XCTAssertEqual(TaskSharePayload.text("hello", filename: "hello.md").filename, "hello.md")
        XCTAssertEqual(TaskSharePayload.image(Data([1]), filename: "hello.png").filename, "hello.png")
    }

    // MARK: Temporary files

    func testTemporaryFileLivesUnderVeyraShareAndCanBePurged() throws {
        let url = try XCTUnwrap(
            TaskShareService.temporaryFile(data: Data([1, 2, 3]), filename: "Veyra-Task-x.png")
        )

        XCTAssertTrue(url.path.contains("Veyra-Share"))
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))

        TaskShareService.purgeTemporaryFiles()

        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
    }

    func testTwoSharesOfTheSameTaskDoNotCollide() throws {
        let first = try XCTUnwrap(TaskShareService.temporaryFile(data: Data([1]), filename: "a.png"))
        let second = try XCTUnwrap(TaskShareService.temporaryFile(data: Data([2]), filename: "a.png"))

        XCTAssertNotEqual(first, second)
        TaskShareService.purgeTemporaryFiles()
    }

    // MARK: AppModel entry point

    func testModelSubtasksAreSortedBySortOrder() {
        XCTAssertEqual(model.subtasks(of: task).map(\.title), ["Collect numbers", "Write summary"])
    }

    func testModelListNameResolvesTheProjectAndFallsBackToInbox() throws {
        XCTAssertEqual(model.listName(of: task), String(localized: "sidebar.inbox"))

        model.addProject(name: "Work")
        let project = try XCTUnwrap(model.projects.first { $0.name == "Work" })
        task.projectID = project.id
        XCTAssertEqual(model.listName(of: task), "Work")
    }

    func testSharingWithoutASelectedTaskReportsFailure() {
        model.selectedTaskID = nil
        XCTAssertFalse(model.shareSelectedTask(as: .text))
    }

    // MARK: Detail menu entry

    func testDetailMenuSharesAPersistedTask() {
        let entry = TaskDetailMenuModel.entries(for: task, model: model).first { $0.kind == .share }
        XCTAssertEqual(entry?.isEnabled, true)
    }

    func testDetailMenuShareIsDisabledBeforeTheTaskIsSaved() {
        let entry = TaskDetailMenuModel.entries(for: TaskItem(title: "Draft"), model: model)
            .first { $0.kind == .share }
        XCTAssertEqual(entry?.isEnabled, false)
    }

    func testDetailMenuShareIsDisabledForATrashedTask() {
        model.softDeleteTask(task)
        let entry = TaskDetailMenuModel.entries(for: task, model: model).first { $0.kind == .share }
        XCTAssertEqual(entry?.isEnabled, false)
    }

    // MARK: Helpers

    private func pixel(of data: Data, x: Int, y: Int) throws -> CGFloat {
        let image = try XCTUnwrap(NSImage(data: data))
        let representation = try XCTUnwrap(image.representations.first as? NSBitmapImageRep)
        let color = try XCTUnwrap(representation.colorAt(x: x, y: y))
        return color.redComponent
    }
}
