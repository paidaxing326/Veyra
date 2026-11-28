import XCTest
@testable import Veyra

/// SPRINT_M16 §4.2.3/§4.2.4/§4.2.5/§4.2.6 and §4.2.2 (scope/options).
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
            recurrence: RecurrenceRule(frequency: .weekly, interval: 2, weekdays: [2, 4], count: 5),
            reminderMinutesBefore: 15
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

    func testCSVHasExactSixteenColumnsLFAndBOM() throws {
        model.addTask(
            title: "He said \"hello\", world",
            notes: "comma, quote \" and\nnewline",
            projectID: work.id
        )
        let snapshot = ExportService.snapshot(from: model, scope: .all)
        let csv = ExportService.render(snapshot, format: .csv)

        let expectedHeader = "id,title,notes,status,priority,due_date,start_date,all_day,project,section,tags,checklist,recurrence,completed_at,created_at,modified_at"
        XCTAssertEqual(csv.components(separatedBy: "\n").first, expectedHeader)
        XCTAssertFalse(csv.contains("\r\n"), "CSV export must use LF")
        XCTAssertTrue(csv.contains("\"He said \"\"hello\"\", world\""))
        XCTAssertTrue(csv.contains("\"comma, quote \"\" and\nnewline\""))
        XCTAssertTrue(csv.contains("Parent task"))
        XCTAssertTrue(csv.contains("FREQ=WEEKLY;INTERVAL=2;BYDAY=MO,WE;COUNT=5"))
        XCTAssertTrue(csv.contains("normal"))
        XCTAssertTrue(csv.contains("false"))

        let data = ExportService.data(snapshot, format: .csv)
        XCTAssertEqual(Array(data.prefix(3)), [0xEF, 0xBB, 0xBF], "CSV must carry a UTF-8 BOM")
        XCTAssertTrue(String(decoding: data.dropFirst(3), as: UTF8.self).hasPrefix("id,title,notes,status"))
    }

    func testCSVStatusAndAllDayColumns() throws {
        let allDay = TaskItem(
            title: "All day task",
            dueDate: BackupTestSupport.fixedDate,
            isAllDay: true,
            projectID: work.id
        )
        model.addTask(title: "Temporary", projectID: work.id)
        let temporary = model.tasks.first { $0.title == "Temporary" }!
        temporary.isAllDay = true
        temporary.dueDate = BackupTestSupport.fixedDate
        temporary.completedAt = BackupTestSupport.fixedDate
        model.save()
        model.refresh()
        _ = allDay

        let csv = ExportService.render(
            ExportService.snapshot(
                from: model,
                scope: .all,
                options: ExportOptions(includeCompleted: true)
            ),
            format: .csv
        )
        let rows = ExportService.parseCSV(csv, limit: 100)
        let header = rows[0]
        let statusIndex = header.firstIndex(of: "status")!
        let allDayIndex = header.firstIndex(of: "all_day")!
        let dueIndex = header.firstIndex(of: "due_date")!
        let completedIndex = header.firstIndex(of: "completed_at")!

        let allDayRow = rows.first { $0[1] == "Temporary" }!
        XCTAssertEqual(allDayRow[statusIndex], "completed")
        XCTAssertEqual(allDayRow[allDayIndex], "true")
        XCTAssertEqual(allDayRow[dueIndex], ExportService.dateOnlyString(BackupTestSupport.fixedDate))
        XCTAssertEqual(allDayRow[completedIndex], ExportService.isoDateString(BackupTestSupport.fixedDate))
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

    func testCSVPreviewParserHandlesQuotedCommas() {
        let rows = ExportService.parseCSV("a,b\n\"x,y\",\"he said \"\"hi\"\"\"\n", limit: 10)
        XCTAssertEqual(rows.count, 2)
        XCTAssertEqual(rows[0], ["a", "b"])
        XCTAssertEqual(rows[1], ["x,y", "he said \"hi\""])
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
            XCTAssertTrue(event.contains("DTSTART"), "VEVENT must have DTSTART")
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

    func testICalDueOnlyOmitsDTENDAndUsesTZID() throws {
        let dueOnly = TaskItem(
            title: "Due only",
            dueDate: BackupTestSupport.fixedDate,
            projectID: work.id
        )
        _ = dueOnly
        model.addTask(title: "Due only", projectID: work.id)
        let task = model.tasks.first { $0.title == "Due only" }!
        task.dueDate = BackupTestSupport.fixedDate
        model.save()
        model.refresh()

        let ical = ExportService.render(
            ExportService.snapshot(from: model, scope: .all),
            format: .ical
        )
        let event = ical
            .components(separatedBy: "BEGIN:VEVENT")
            .first { $0.contains("SUMMARY:Due only") }!
        XCTAssertTrue(event.contains("DTSTART;TZID="))
        XCTAssertFalse(event.contains("DTEND"), "due-only task must not be extended by one hour")
        XCTAssertTrue(event.contains("STATUS:NEEDS-ACTION"))
    }

    func testICalWithStartAndDueHasDTEND() throws {
        model.addTask(title: "Timed", projectID: work.id)
        let task = model.tasks.first { $0.title == "Timed" }!
        task.startDate = BackupTestSupport.fixedDate
        task.dueDate = BackupTestSupport.fixedDate.addingTimeInterval(3600)
        model.save()
        model.refresh()

        let ical = ExportService.render(
            ExportService.snapshot(from: model, scope: .all),
            format: .ical
        )
        let event = ical
            .components(separatedBy: "BEGIN:VEVENT")
            .first { $0.contains("SUMMARY:Timed") }!
        XCTAssertTrue(event.contains("DTSTART;TZID="))
        XCTAssertTrue(event.contains("DTEND;TZID="))
    }

    func testICalRRULEExdateValarmAndStatus() throws {
        model.addRepeatException(
            seriesID: parent.seriesID!,
            taskID: parent.id,
            originalDate: BackupTestSupport.fixedDate,
            kind: .exdate
        )
        model.addTask(title: "Wont do", projectID: personal.id)
        let wontDo = model.tasks.first { $0.title == "Wont do" }!
        wontDo.wontDoAt = BackupTestSupport.fixedDate
        model.save()
        model.refresh()
        let ical = ExportService.render(
            ExportService.snapshot(
                from: model,
                scope: .all,
                options: ExportOptions(includeCompleted: true, includeWontDo: true)
            ),
            format: .ical
        )
        XCTAssertTrue(ical.contains("RRULE:FREQ=WEEKLY;INTERVAL=2;BYDAY=MO,WE;COUNT=5"))
        XCTAssertTrue(ical.contains("EXDATE;TZID="))
        XCTAssertTrue(ical.contains("BEGIN:VALARM"))
        XCTAssertTrue(ical.contains("ACTION:DISPLAY"))
        XCTAssertTrue(ical.contains("TRIGGER:-PT15M"))
        XCTAssertTrue(ical.contains("END:VALARM"))
        XCTAssertTrue(ical.contains("STATUS:COMPLETED"))
        XCTAssertTrue(ical.contains("COMPLETED:"))
        XCTAssertTrue(ical.contains("STATUS:CANCELLED"))
        XCTAssertTrue(ical.contains("STATUS:NEEDS-ACTION"))
    }

    func testICalAllDayUsesValueDateAndNextDayDTEND() throws {
        model.addTask(title: "All day", projectID: work.id)
        let task = model.tasks.first { $0.title == "All day" }!
        task.isAllDay = true
        task.dueDate = BackupTestSupport.fixedDate
        model.save()
        model.refresh()

        let ical = ExportService.render(
            ExportService.snapshot(from: model, scope: .all),
            format: .ical
        )
        let event = ical
            .components(separatedBy: "BEGIN:VEVENT")
            .first { $0.contains("SUMMARY:All day") }!
        XCTAssertTrue(event.contains("DTSTART;VALUE=DATE:\(ExportService.icalDate(BackupTestSupport.fixedDate))"))
        XCTAssertTrue(event.contains("DTEND;VALUE=DATE:\(ExportService.icalDate(ExportService.nextDay(BackupTestSupport.fixedDate)))"))
    }

    func testICalMonthlyAndYearlyRRULE() {
        let monthly = RecurrenceRule(frequency: .monthly, interval: 1, monthDays: [15])
        XCTAssertEqual(ExportService.rrule(monthly), "FREQ=MONTHLY;INTERVAL=1;BYMONTHDAY=15")

        let yearly = RecurrenceRule(frequency: .yearly, interval: 1)
        let anchor = BackupTestSupport.fixedDate
        let expectedMonth = Calendar.current.component(.month, from: anchor)
        let expectedDay = Calendar.current.component(.day, from: anchor)
        XCTAssertEqual(
            ExportService.rrule(yearly, anchor: anchor),
            "FREQ=YEARLY;INTERVAL=1;BYMONTH=\(expectedMonth);BYMONTHDAY=\(expectedDay)"
        )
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

    func testMarkdownContract() throws {
        let markdown = ExportService.render(
            ExportService.snapshot(
                from: model,
                scope: .all,
                options: ExportOptions(includeCompleted: true)
            ),
            format: .markdown
        )
        XCTAssertTrue(markdown.contains("# Work"))
        XCTAssertTrue(markdown.contains("## Doing"))
        XCTAssertTrue(markdown.contains("- [ ] [\(ExportService.priorityLabel(3))] Parent task"))
        XCTAssertTrue(markdown.contains("📅 \(ExportService.dateTimeString(BackupTestSupport.fixedDate))"))
        XCTAssertTrue(markdown.contains("#urgent"))
        XCTAssertTrue(markdown.contains("  line one"))
        XCTAssertTrue(markdown.contains("  line two"))
        XCTAssertTrue(markdown.contains("  - [ ] Step 1"))
        XCTAssertTrue(markdown.contains("  - [ ] Child task"))
        XCTAssertTrue(markdown.contains("- [x]"))
        XCTAssertTrue(markdown.contains("✅ \(ExportService.dateOnlyString(BackupTestSupport.fixedDate.addingTimeInterval(3600)))"))
        XCTAssertTrue(markdown.contains("## \(ExportService.completedName)"))
    }

    func testMarkdownKeepsEmptyGroups() {
        model.addProject(name: "Empty list")
        let markdown = ExportService.render(
            ExportService.snapshot(from: model, scope: .all),
            format: .markdown
        )
        XCTAssertTrue(markdown.contains("# Empty list"))
        XCTAssertTrue(markdown.contains("_（空）_"))
    }

    func testTXTContract() throws {
        let text = ExportService.render(
            ExportService.snapshot(
                from: model,
                scope: .all,
                options: ExportOptions(includeCompleted: true)
            ),
            format: .txt
        )
        XCTAssertTrue(text.contains("Work"))
        XCTAssertTrue(text.contains("  Doing"))
        XCTAssertTrue(text.contains("    [ ] [\(ExportService.priorityLabel(3))] Parent task"))
        XCTAssertTrue(text.contains("| \(ExportService.dateTimeString(BackupTestSupport.fixedDate)) |"))
        XCTAssertTrue(text.contains("#urgent"))
        XCTAssertTrue(text.contains("        line one"))
        XCTAssertTrue(text.contains("        [ ] Step 1"))
        XCTAssertTrue(text.contains("    [x]"))
    }

    // MARK: Scope / options

    func testProjectScopeIncludesSubtasksButExcludesOtherLists() throws {
        let snapshot = ExportService.snapshot(from: model, scope: .project(work.id))
        let titles = Set(snapshot.tasks.map(\.title))

        XCTAssertTrue(titles.contains("Parent task"))
        XCTAssertTrue(titles.contains("Child task"))
        XCTAssertFalse(titles.contains("Completed task"))
        XCTAssertFalse(titles.contains("Undated task"))
        XCTAssertEqual(snapshot.projects.map(\.name), ["Work"])
    }

    func testFilterScopeExportsOnlyMatchingTasks() throws {
        model.addTask(title: "High priority", priority: 3, projectID: work.id)
        let filter = model.addFilter(
            name: "High only",
            rule: .condition(.init(field: .priority, matcher: .equals(.number(3))))
        )!

        let snapshot = ExportService.snapshot(from: model, scope: .filter(filter.id))
        XCTAssertTrue(snapshot.tasks.contains { $0.title == "High priority" })
        XCTAssertTrue(snapshot.tasks.contains { $0.title == "Parent task" })
        XCTAssertTrue(snapshot.tasks.contains { $0.title == "Child task" }, "subtasks of a matching parent are included")
        XCTAssertFalse(snapshot.tasks.contains { $0.title == "Undated task" })
    }

    func testTaskScopeIncludesTaskAndSubtasksOnly() throws {
        let snapshot = ExportService.snapshot(from: model, scope: .task(parent.id))
        XCTAssertEqual(Set(snapshot.tasks.map(\.title)), ["Parent task", "Child task"])
    }

    func testOptionsControlCompletedWontDoNotesChecklistAndNoDate() throws {
        let defaultSnapshot = ExportService.snapshot(from: model, scope: .all)
        XCTAssertFalse(defaultSnapshot.tasks.contains { $0.title == "Completed task" })
        XCTAssertTrue(defaultSnapshot.tasks.contains { $0.title == "Undated task" })

        let includeCompleted = ExportService.snapshot(
            from: model,
            scope: .all,
            options: ExportOptions(includeCompleted: true)
        )
        XCTAssertTrue(includeCompleted.tasks.contains { $0.title == "Completed task" })

        let noNotes = ExportService.snapshot(
            from: model,
            scope: .all,
            options: ExportOptions(includeNotes: false)
        )
        XCTAssertTrue(ExportService.render(noNotes, format: .csv).contains("Parent task"))
        XCTAssertFalse(ExportService.render(noNotes, format: .markdown).contains("line one"))

        let noChecklist = ExportService.snapshot(
            from: model,
            scope: .all,
            options: ExportOptions(includeChecklist: false)
        )
        XCTAssertFalse(noChecklist.tasks.contains { $0.title == "Child task" })
        XCTAssertFalse(ExportService.render(noChecklist, format: .csv).contains("Step 1"))

        let noDate = ExportService.snapshot(
            from: model,
            scope: .all,
            options: ExportOptions(includeNoDate: false)
        )
        XCTAssertFalse(noDate.tasks.contains { $0.title == "Undated task" })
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
        XCTAssertEqual(csv.components(separatedBy: "\n").count, 2, "header + trailing LF")
        XCTAssertFalse(csv.contains("\r\n"))

        let ical = ExportService.render(snapshot, format: .ical)
        XCTAssertTrue(ical.hasPrefix("BEGIN:VCALENDAR\r\n"))
        XCTAssertTrue(ical.contains("END:VCALENDAR"))
        XCTAssertFalse(ical.contains("BEGIN:VEVENT"))
    }
}
