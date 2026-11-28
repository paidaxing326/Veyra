import XCTest
@testable import Veyra

/// IMP-01/02/03/04/10: Markdown, CSV, iCal and TXT rendering plus the 20-line preview.
@MainActor
final class ExportServiceTests: XCTestCase {
    private var model: AppModel!
    private var work: ProjectItem!
    private var personal: ProjectItem!
    private var doing: SectionItem!
    private var parent: TaskItem!
    private var child: TaskItem!

    override func setUp() async throws {
        model = AppModel(inMemory: true, autoPurgeTrash: false)
        model.addProject(name: "Work")
        model.addProject(name: "Personal")
        work = model.projects.first { $0.name == "Work" }
        personal = model.projects.first { $0.name == "Personal" }
        doing = model.addSection(name: "Doing", to: work.id)

        model.addTask(
            title: "Parent task",
            notes: "line one\nline two",
            dueDate: BackupTestSupport.fixedDate,
            priority: 3,
            projectID: work.id,
            tags: ["urgent", "work"],
            recurrence: RecurrenceRule(frequency: .weekly, interval: 2, weekdays: [2, 4], count: 5)
        )
        parent = model.tasks.first { $0.title == "Parent task" }
        model.setSection(doing.id, for: parent)
        model.addChecklistItem(to: parent, title: "Step 1")
        model.addChecklistItem(to: parent, title: "Step 2")

        model.addTask(title: "Child task", projectID: work.id, tags: ["work"])
        child = model.tasks.first { $0.title == "Child task" }
        child.parentID = parent.id
        model.save()
        model.refresh()

        model.addTask(title: "Completed task", projectID: personal.id)
        let completed = model.tasks.first { $0.title == "Completed task" }!
        completed.completedAt = BackupTestSupport.fixedDate.addingTimeInterval(3600)
        model.save()
        model.refresh()

        model.addTask(title: "Undated task", projectID: personal.id)
    }

    // MARK: CSV

    func testCSVHasHeaderBOMAndEscaping() throws {
        model.addTask(
            title: "He said \"hello\", world",
            notes: "comma, quote \" and\nnewline",
            projectID: work.id
        )
        let snapshot = ExportService.snapshot(from: model, scope: .all)
        let csv = ExportService.render(snapshot, format: .csv)

        let expectedHeader = "ID,Title,List,Section,Tags,Priority,Due Date,Start Date,Completed At,Recurrence,Notes,Is Completed,Parent ID,Kind,Created At,Modified At,Checklist"
        XCTAssertEqual(csv.components(separatedBy: "\r\n").first, expectedHeader)
        XCTAssertTrue(csv.contains("\"He said \"\"hello\"\", world\""))
        XCTAssertTrue(csv.contains("\"comma, quote \"\" and\nnewline\""))
        XCTAssertTrue(csv.contains("Parent task"))
        XCTAssertTrue(csv.contains("FREQ=WEEKLY;INTERVAL=2;BYDAY=MO,WE;COUNT=5"))

        let data = ExportService.data(snapshot, format: .csv)
        XCTAssertEqual(Array(data.prefix(3)), [0xEF, 0xBB, 0xBF], "CSV must carry a UTF-8 BOM")
        XCTAssertTrue(String(decoding: data.dropFirst(3), as: UTF8.self).hasPrefix("ID,Title"))
    }

    func testCSVEscapesChineseAndQuotes() throws {
        model.addTask(title: "中文, 标题", notes: "引号 \" 和换行\n第二行", projectID: work.id)
        let csv = ExportService.render(
            ExportService.snapshot(from: model, scope: .all),
            format: .csv
        )
        XCTAssertTrue(csv.contains("\"中文, 标题\""))
        XCTAssertTrue(csv.contains("\"引号 \"\" 和换行\n第二行\""))
    }

    // MARK: iCal

    func testICalContainsRequiredEventFieldsAndStableUID() throws {
        let snapshot = ExportService.snapshot(from: model, scope: .all)
        let first = ExportService.render(snapshot, format: .ical)
        let second = ExportService.render(snapshot, format: .ical)

        XCTAssertTrue(first.contains("BEGIN:VCALENDAR"))
        XCTAssertTrue(first.contains("VERSION:2.0"))
        XCTAssertTrue(first.contains("PRODID:-//Veyra//Veyra 1.0//EN"))
        XCTAssertTrue(first.contains("END:VCALENDAR"))

        let events = first
            .components(separatedBy: "BEGIN:VEVENT")
            .dropFirst()
            .map { $0.components(separatedBy: "END:VEVENT")[0] }
        XCTAssertFalse(events.isEmpty)
        for event in events {
            XCTAssertTrue(event.contains("UID:"), "VEVENT must have a UID")
            XCTAssertTrue(event.contains("DTSTAMP:"), "VEVENT must have DTSTAMP")
            XCTAssertTrue(event.contains("DTSTART:"), "VEVENT must have DTSTART")
            XCTAssertTrue(event.contains("DTEND:"), "VEVENT must have DTEND")
            XCTAssertTrue(event.contains("SUMMARY:"), "VEVENT must have SUMMARY")
        }

        let uid = try XCTUnwrap(first.components(separatedBy: .newlines).first { $0.hasPrefix("UID:") })
        XCTAssertTrue(uid.contains(parent.id.uuidString.lowercased()))
        XCTAssertEqual(
            first.components(separatedBy: .newlines).filter { $0.hasPrefix("UID:") },
            second.components(separatedBy: .newlines).filter { $0.hasPrefix("UID:") },
            "UIDs must be stable across exports"
        )
    }

    func testICalMapsRRULEAllDayAndCompletion() throws {
        model.addTask(title: "Temporary placeholder", projectID: personal.id)
        let placeholder = model.tasks.first { $0.title == "Temporary placeholder" }!
        placeholder.isAllDay = true
        placeholder.dueDate = BackupTestSupport.fixedDate
        placeholder.recurrenceRule = RecurrenceRule(frequency: .daily, interval: 3)
        model.save()
        model.refresh()

        let ical = ExportService.render(
            ExportService.snapshot(from: model, scope: .all),
            format: .ical
        )
        XCTAssertTrue(ical.contains("DTSTART;VALUE=DATE:"))
        XCTAssertTrue(ical.contains("DTEND;VALUE=DATE:"))
        XCTAssertTrue(ical.contains("RRULE:FREQ=WEEKLY;INTERVAL=2;BYDAY=MO,WE;COUNT=5"))
        XCTAssertTrue(ical.contains("RRULE:FREQ=DAILY;INTERVAL=3"))
        XCTAssertTrue(ical.contains("STATUS:COMPLETED"))
        XCTAssertTrue(ical.contains("COMPLETED:"))
        XCTAssertTrue(ical.contains("BEGIN:VTODO"))
        XCTAssertTrue(ical.contains("STATUS:NEEDS-ACTION"))
    }

    func testICalFoldsLongLinesAtSeventyFiveOctets() throws {
        let longTitle = String(repeating: "长标题", count: 20)
        model.addTask(title: longTitle, notes: String(repeating: "note", count: 40), projectID: work.id)

        let ical = ExportService.render(
            ExportService.snapshot(from: model, scope: .all),
            format: .ical
        )
        let lines = ical.components(separatedBy: "\r\n")
        let summaryIndex = try XCTUnwrap(lines.lastIndex { $0.hasPrefix("SUMMARY:") })

        var physicalLines: [String] = []
        var index = summaryIndex
        physicalLines.append(lines[index])
        index += 1
        while index < lines.count, lines[index].hasPrefix(" ") {
            physicalLines.append(lines[index])
            index += 1
        }

        for line in physicalLines {
            XCTAssertLessThanOrEqual(line.utf8.count, 75, "iCal content lines must be folded at 75 octets")
        }
        let unfolded = physicalLines
            .enumerated()
            .map { $0.offset == 0 ? $0.element : String($0.element.dropFirst()) }
            .joined()
        XCTAssertTrue(unfolded.contains(longTitle), "folding must not corrupt multibyte text")
    }

    func testICalMinimalParserReadsBackEvents() throws {
        let ical = ExportService.render(
            ExportService.snapshot(from: model, scope: .all),
            format: .ical
        )
        // Unfold continuation lines (CRLF + space) before parsing.
        let unfolded = ical
            .replacingOccurrences(of: "\r\n ", with: "")
            .components(separatedBy: "\r\n")

        var inEvent = false
        var properties: [String: String] = [:]
        var eventCount = 0
        for line in unfolded {
            if line == "BEGIN:VEVENT" {
                inEvent = true
                properties = [:]
                eventCount += 1
            } else if line == "END:VEVENT" {
                inEvent = false
                XCTAssertNotNil(properties["UID"])
                XCTAssertNotNil(properties["DTSTAMP"])
                XCTAssertNotNil(properties["DTSTART"])
                XCTAssertNotNil(properties["SUMMARY"])
            } else if inEvent, let colon = line.firstIndex(of: ":") {
                let key = String(line[..<colon]).components(separatedBy: ";")[0]
                properties[key] = String(line[line.index(after: colon)...])
            }
        }
        XCTAssertGreaterThanOrEqual(eventCount, 1)
    }

    // MARK: Markdown / TXT

    func testMarkdownPreservesHierarchyTagsDatesAndCompletion() throws {
        let markdown = ExportService.render(
            ExportService.snapshot(from: model, scope: .all),
            format: .markdown
        )
        XCTAssertTrue(markdown.contains("## Work"))
        XCTAssertTrue(markdown.contains("### Doing"))
        XCTAssertTrue(markdown.contains("- [ ] Parent task"))
        XCTAssertTrue(markdown.contains("  - [ ] Child task"), "subtasks must be nested")
        XCTAssertTrue(markdown.contains("- [x] Completed task"))
        XCTAssertTrue(markdown.contains("#urgent"))
        XCTAssertTrue(markdown.contains("#work"))
        XCTAssertTrue(markdown.contains(ExportService.isoDateString(BackupTestSupport.fixedDate)))
        XCTAssertTrue(markdown.contains("> line one"))
        XCTAssertTrue(markdown.contains("> line two"))
        XCTAssertTrue(markdown.contains("- [ ] Step 1"))
        XCTAssertTrue(markdown.contains("- [ ] Step 2"))
    }

    func testTXTGroupsByListAndMarksCompletion() throws {
        let text = ExportService.render(
            ExportService.snapshot(from: model, scope: .all),
            format: .txt
        )
        XCTAssertTrue(text.contains("Work"))
        XCTAssertTrue(text.contains("Personal"))
        XCTAssertTrue(text.contains("[ ] Parent task"))
        XCTAssertTrue(text.contains("    [ ] Child task"), "subtasks must be indented")
        XCTAssertTrue(text.contains("[x] Completed task"))
        XCTAssertFalse(text.contains("#urgent"), "TXT is a plain title list")
    }

    func testProjectScopeIncludesSubtasksButExcludesOtherLists() throws {
        let snapshot = ExportService.snapshot(from: model, scope: .project(work.id))
        let titles = Set(snapshot.tasks.map(\.title))

        XCTAssertTrue(titles.contains("Parent task"))
        XCTAssertTrue(titles.contains("Child task"))
        XCTAssertFalse(titles.contains("Completed task"))
        XCTAssertFalse(titles.contains("Undated task"))
        XCTAssertEqual(snapshot.projects.map(\.name), ["Work"])
    }

    // MARK: Preview

    func testPreviewReturnsOnlyTheFirstTwentyLines() throws {
        for index in 0..<30 {
            model.addTask(title: "Task \(index)", projectID: work.id)
        }
        let markdown = ExportService.render(
            ExportService.snapshot(from: model, scope: .all),
            format: .markdown
        )
        let preview = ExportService.preview(markdown, lineLimit: 20)

        XCTAssertEqual(preview.components(separatedBy: "\n").count, 20)
        XCTAssertEqual(
            preview,
            markdown.components(separatedBy: .newlines).prefix(20).joined(separator: "\n")
        )
    }

    func testPreviewHandlesCRLFAndShortText() {
        XCTAssertEqual(ExportService.preview("a\r\nb\r\nc", lineLimit: 2), "a\nb")
        XCTAssertEqual(ExportService.preview("only line", lineLimit: 20), "only line")
        XCTAssertEqual(ExportService.preview("", lineLimit: 20), "")
    }

    func testEmptyLibraryProducesAValidSkeleton() throws {
        let empty = AppModel(inMemory: true, autoPurgeTrash: false)
        let snapshot = ExportService.snapshot(from: empty, scope: .all)

        XCTAssertTrue(snapshot.tasks.isEmpty)
        let csv = ExportService.render(snapshot, format: .csv)
        XCTAssertEqual(csv.components(separatedBy: "\r\n").count, 2, "header + trailing CRLF")

        let ical = ExportService.render(snapshot, format: .ical)
        XCTAssertTrue(ical.hasPrefix("BEGIN:VCALENDAR\r\n"))
        XCTAssertTrue(ical.contains("END:VCALENDAR"))
        XCTAssertFalse(ical.contains("BEGIN:VEVENT"))
    }
}
