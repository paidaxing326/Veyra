import XCTest
import AppKit
@testable import Veyra

/// IMP-11: the content half of sharing — text in both formats, and a rendered image
/// with a sane size.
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

    func testMarkdownContainsTitleNotesPriorityAndChecklist() throws {
        let text = TaskShareService.text(for: task, checklist: checklist, format: .markdown)

        XCTAssertTrue(text.contains("# Quarterly report"))
        XCTAssertTrue(text.contains("Summarise Q3 numbers."))
        XCTAssertTrue(text.contains("- [ ] Collect numbers"))
        XCTAssertTrue(text.contains(VeyraTheme.priorityTitle(task.priority)))
        XCTAssertTrue(text.contains("#work"))
    }

    func testPlainTextHasNoMarkdownSyntax() throws {
        let text = TaskShareService.text(for: task, checklist: checklist, format: .plainText)

        XCTAssertTrue(text.contains("Quarterly report"))
        XCTAssertTrue(text.contains("Collect numbers"))
        XCTAssertFalse(text.contains("**"), "plain text must not carry bold markers")
        XCTAssertFalse(
            text.contains("# Quarterly report"),
            "plain text must not carry the Markdown heading"
        )
    }

    func testCompletedSubtasksAreMarked() throws {
        if let item = checklist.first {
            item.isCompleted = true
        }

        XCTAssertTrue(
            TaskShareService.text(for: task, checklist: checklist, format: .markdown)
                .contains("- [x] Collect numbers")
        )
    }

    // MARK: Image

    func testImageIs1200PointsWideAndAtLeast630Tall() throws {
        let image = try XCTUnwrap(
            TaskShareService.image(for: task, checklist: checklist, scale: 1)
        )

        XCTAssertEqual(image.size.width, 1200, accuracy: 0.5)
        XCTAssertGreaterThanOrEqual(image.size.height, 630)
    }

    func testImageGrowsWithTheContent() throws {
        model.addTask(title: "Short")
        let shortTask = try XCTUnwrap(model.tasks.first { $0.title == "Short" })

        model.addTask(
            title: String(repeating: "A very long title ", count: 20),
            notes: String(repeating: "A line of notes. ", count: 60)
        )
        let longTask = try XCTUnwrap(model.tasks.first { $0.title.hasPrefix("A very long title") })
        for index in 0..<8 {
            model.addChecklistItem(to: longTask, title: "Step \(index)")
        }

        let short = try XCTUnwrap(
            TaskShareService.image(for: shortTask, checklist: [], width: 1200, scale: 1)
        )
        let tall = try XCTUnwrap(
            TaskShareService.image(
                for: longTask,
                checklist: model.subtasks(of: longTask),
                width: 1200,
                scale: 1
            )
        )

        XCTAssertEqual(short.size.height, 630, accuracy: 1, "an empty task stays a 630pt tile")
        XCTAssertGreaterThan(tall.size.height, short.size.height, "content adds height")
        XCTAssertEqual(tall.size.width, 1200, accuracy: 0.5)
    }

    func testPNGDataIsNotEmptyAndDecodesBackToAnImage() throws {
        let data = try XCTUnwrap(
            TaskShareService.pngData(for: task, checklist: checklist, scale: 1)
        )

        XCTAssertFalse(data.isEmpty)
        XCTAssertEqual(data.prefix(8), Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]))

        let image = try XCTUnwrap(NSImage(data: data))
        XCTAssertEqual(image.size.width, 1200, accuracy: 0.5)
    }

    func testDefaultScaleProducesARetinaImage() throws {
        let image = try XCTUnwrap(TaskShareService.image(for: task, checklist: checklist))
        let representation = try XCTUnwrap(image.representations.first)

        XCTAssertEqual(representation.pixelsWide, 2400, "2x pixels for a 1200pt card")
        XCTAssertEqual(image.size.width, 1200, accuracy: 0.5)
    }

    // MARK: File names

    func testTextFilenameCarriesTheFormatExtension() {
        XCTAssertEqual(
            TaskShareService.filename(for: task, format: .markdown),
            "Quarterly report.md"
        )
        XCTAssertEqual(
            TaskShareService.filename(for: task, format: .plainText),
            "Quarterly report.txt"
        )
    }

    func testImageFilenameIsPNG() {
        XCTAssertEqual(TaskShareService.imageFilename(for: task), "Quarterly report.png")
    }

    func testFilenamesDropPathSeparators() {
        task.title = "a/b:c"

        XCTAssertFalse(TaskShareService.imageFilename(for: task).contains("/"))
    }

    func testPayloadExposesItsFilename() {
        let text = TaskSharePayload.text("hello", filename: "hello.md")
        let image = TaskSharePayload.image(Data([1]), filename: "hello.png")

        XCTAssertEqual(text.filename, "hello.md")
        XCTAssertEqual(image.filename, "hello.png")
    }

    // MARK: AppModel entry point

    func testModelSubtasksAreSortedBySortOrder() throws {
        let items = model.subtasks(of: task)
        XCTAssertEqual(items.map(\.title), ["Collect numbers", "Write summary"])
    }

    func testModelSubtasksIgnoreOtherTasks() throws {
        model.addTask(title: "Other")
        let other = try XCTUnwrap(model.tasks.first { $0.title == "Other" })
        model.addChecklistItem(to: other, title: "Elsewhere")

        XCTAssertEqual(model.subtasks(of: task).count, 2)
        XCTAssertEqual(model.subtasks(of: other).map(\.title), ["Elsewhere"])
    }

    func testSharingWithoutASelectedTaskReportsFailure() {
        model.selectedTaskID = nil

        XCTAssertFalse(model.shareSelectedTask(as: .text))
    }
}
