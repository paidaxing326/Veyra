import XCTest
@testable import Veyra

/// SPRINT_M16 §4.3.2 / §4.3.9: encoding, delimiter, RFC 4180 parsing, header aliases
/// and value parsing.
@MainActor
final class ImportCSVTests: XCTestCase {
    private var model: AppModel!

    override func setUp() async throws {
        model = ImportTestSupport.makeModel()
    }

    override func tearDown() async throws {
        ImportTestSupport.cleanup()
    }

    // MARK: Encoding detection

    func testDetectsUTF8BOMAndStripsIt() throws {
        let text = "标题,截止日期\n买牛奶,2026-11-29\n"
        let data = ExportService.utf8BOM + Data(text.utf8)

        XCTAssertEqual(ImportService.detectEncoding(data), .utf8BOM)

        let decoded = try ImportService.decode(data)
        XCTAssertEqual(decoded.encoding, .utf8BOM)
        XCTAssertFalse(decoded.text.hasPrefix("\u{FEFF}"), "the BOM must not leak into the first header")
        XCTAssertTrue(decoded.text.hasPrefix("标题"))
    }

    func testDetectsPlainUTF8() throws {
        let data = Data("title,due_date\nTask,2026-11-29\n".utf8)
        XCTAssertEqual(ImportService.detectEncoding(data), .utf8)

        let decoded = try ImportService.decode(data)
        XCTAssertEqual(decoded.encoding, .utf8)
    }

    func testDetectsGB18030() throws {
        let text = "标题,截止日期,优先级\n整理季度 OKR,2026-11-29,3\n"
        let encoding = try XCTUnwrap(ImportService.gb18030Encoding)
        let data = try XCTUnwrap(text.data(using: encoding))

        XCTAssertEqual(ImportService.detectEncoding(data), .gb18030)

        let decoded = try ImportService.decode(data)
        XCTAssertEqual(decoded.encoding, .gb18030)
        XCTAssertTrue(decoded.text.contains("整理季度 OKR"))
    }

    func testDetectsUTF16WithBOM() throws {
        let text = "title,due_date\nTask,2026-11-29\n"
        let data = try XCTUnwrap(text.data(using: .utf16))

        XCTAssertEqual(ImportService.detectEncoding(data), .utf16)
        XCTAssertTrue(try ImportService.decode(data).text.contains("Task"))
    }

    func testRejectsUndecodableBytes() {
        // A lone GB18030 lead byte is neither valid UTF-8 nor valid GB18030, and
        // there is no BOM to suggest another encoding.
        let data = Data([0x81])
        XCTAssertNil(ImportService.detectEncoding(data))
    }

    func testEmptyDataThrowsEmptyFile() {
        XCTAssertThrowsError(try ImportService.decode(Data())) { error in
            XCTAssertEqual(error as? ImportError, .emptyFile)
        }
    }

    // MARK: Delimiter detection

    func testDetectsCommaSemicolonAndTab() {
        XCTAssertEqual(ImportService.detectDelimiter(in: "a,b,c\n1,2,3\n"), ",")
        XCTAssertEqual(ImportService.detectDelimiter(in: "a;b;c\n1;2;3\n"), ";")
        XCTAssertEqual(ImportService.detectDelimiter(in: "a\tb\tc\n1\t2\t3\n"), "\t")
    }

    func testDelimiterDetectionIgnoresQuotedSeparators() {
        let text = "a;b\n\"x,y,z\";1\n"
        XCTAssertEqual(ImportService.detectDelimiter(in: text), ";")
    }

    func testDelimiterUnknownWhenThereIsOnlyOneColumn() {
        XCTAssertNil(ImportService.detectDelimiter(in: "title\nTask\n"))
        XCTAssertNil(ImportService.detectDelimiter(in: ""))
    }

    // MARK: RFC 4180 parsing

    func testParsesQuotedFieldsEscapedQuotesAndEmbeddedNewlines() {
        let text = "title,notes\n\"He said \"\"hello\"\", world\",\"comma, quote \"\" and\nnewline\"\n"
        let table = ImportService.parseCSV(text, delimiter: ",")

        XCTAssertEqual(table.headers, ["title", "notes"])
        XCTAssertEqual(table.rows.count, 1)
        XCTAssertEqual(table.rows[0].fields[0], "He said \"hello\", world")
        XCTAssertEqual(table.rows[0].fields[1], "comma, quote \" and\nnewline")
    }

    func testParsesCRLFAndTracksPhysicalLineNumbers() {
        let text = "title,notes\r\nOne,first\r\nTwo,\"multi\r\nline\"\r\nThree,third\r\n"
        let table = ImportService.parseCSV(text, delimiter: ",")

        XCTAssertEqual(table.rows.count, 3)
        XCTAssertEqual(table.rows[0].line, 2)
        XCTAssertEqual(table.rows[1].line, 3)
        // The quoted CRLF inside row two consumed one extra physical line.
        XCTAssertEqual(table.rows[2].line, 5)
        XCTAssertEqual(table.rows[1].fields[1], "multi\nline")
    }

    func testParsesSemicolonAndTabDelimited() {
        let semicolon = ImportService.parseCSV("a;b\n1;2\n", delimiter: ";")
        XCTAssertEqual(semicolon.rows[0].fields, ["1", "2"])

        let tab = ImportService.parseCSV("a\tb\n1\t2\n", delimiter: "\t")
        XCTAssertEqual(tab.rows[0].fields, ["1", "2"])
    }

    func testBlankLinesAreSkipped() {
        let text = "title,notes\n\nOne,first\n\n\nTwo,second\n"
        let table = ImportService.parseCSV(text, delimiter: ",")
        XCTAssertEqual(table.rows.map(\.fields[0]), ["One", "Two"])
    }

    // MARK: Header aliases

    func testAutoMapsEnglishAliases() {
        let headers = ["Subject", "Description", "Due Date", "Start", "Priority", "Project", "Section", "Tags", "Status", "Completed At", "Recurrence"]
        let mapping = ImportService.autoMapping(headers: headers)

        XCTAssertEqual(mapping[.title], 0)
        XCTAssertEqual(mapping[.notes], 1)
        XCTAssertEqual(mapping[.dueDate], 2)
        XCTAssertEqual(mapping[.startDate], 3)
        XCTAssertEqual(mapping[.priority], 4)
        XCTAssertEqual(mapping[.project], 5)
        XCTAssertEqual(mapping[.section], 6)
        XCTAssertEqual(mapping[.tags], 7)
        XCTAssertEqual(mapping[.status], 8)
        XCTAssertEqual(mapping[.completedAt], 9)
        XCTAssertEqual(mapping[.recurrence], 10)
    }

    func testAutoMapsChineseAliases() {
        let headers = ["标题", "备注", "截止日期", "开始日期", "优先级", "清单", "分组", "标签", "状态", "完成时间", "重复"]
        let mapping = ImportService.autoMapping(headers: headers)

        XCTAssertEqual(mapping[.title], 0)
        XCTAssertEqual(mapping[.notes], 1)
        XCTAssertEqual(mapping[.dueDate], 2)
        XCTAssertEqual(mapping[.startDate], 3)
        XCTAssertEqual(mapping[.priority], 4)
        XCTAssertEqual(mapping[.project], 5)
        XCTAssertEqual(mapping[.section], 6)
        XCTAssertEqual(mapping[.tags], 7)
        XCTAssertEqual(mapping[.status], 8)
        XCTAssertEqual(mapping[.completedAt], 9)
        XCTAssertEqual(mapping[.recurrence], 10)
    }

    func testCanonicalHeaderWinsOverAlias() {
        // "date" is an alias for due_date, but the canonical "due_date" column exists.
        let mapping = ImportService.autoMapping(headers: ["title", "date", "due_date"])
        XCTAssertEqual(mapping[.dueDate], 2)
    }

    func testNormalizeHeaderIsCaseAndSeparatorInsensitive() {
        XCTAssertEqual(ImportService.normalizeHeader(" Due Date "), "duedate")
        XCTAssertEqual(ImportService.normalizeHeader("due_date"), "duedate")
        XCTAssertEqual(ImportService.normalizeHeader("DUE-DATE"), "duedate")
        XCTAssertEqual(ImportService.normalizeHeader("截止日期"), "截止日期")
    }

    func testVeyraExportHeadersMapWithoutUserIntervention() {
        let mapping = ImportService.autoMapping(headers: ExportService.csvHeader)
        for field in ImportField.allCases where field != .parentID {
            XCTAssertNotNil(mapping[field], "\(field) should auto-map from a Veyra export")
        }
        // The CSV contract has no parent column; subtasks travel in `checklist`.
        XCTAssertNil(mapping[.parentID])
    }

    // MARK: Date parsing

    func testParsesDateOnlyAsAllDay() throws {
        let parsed = try XCTUnwrap(ImportService.parseDate("2026-11-29"))
        XCTAssertTrue(parsed.isAllDay)
        XCTAssertEqual(
            Calendar.current.dateComponents([.year, .month, .day], from: parsed.date),
            DateComponents(year: 2026, month: 11, day: 29)
        )
    }

    func testParsesISO8601WithOffset() throws {
        let parsed = try XCTUnwrap(ImportService.parseDate("2026-11-29T10:00:00+08:00"))
        XCTAssertFalse(parsed.isAllDay)

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: parsed.date)
        XCTAssertEqual(components.year, 2026)
        XCTAssertEqual(components.month, 11)
        XCTAssertEqual(components.day, 29)
        XCTAssertEqual(components.hour, 10)
        XCTAssertEqual(components.minute, 0)
    }

    func testParsesExcelSlashesWithMonthFirst() throws {
        let parsed = try XCTUnwrap(ImportService.parseDate("11/29/2026", order: .monthFirst))
        XCTAssertTrue(parsed.isAllDay)
        let components = Calendar.current.dateComponents([.year, .month, .day], from: parsed.date)
        XCTAssertEqual(components.month, 11)
        XCTAssertEqual(components.day, 29)
    }

    func testDayFirstOrderSwapsAmbiguousDates() throws {
        let monthFirst = try XCTUnwrap(ImportService.parseDate("05/06/2026", order: .monthFirst))
        let dayFirst = try XCTUnwrap(ImportService.parseDate("05/06/2026", order: .dayFirst))

        XCTAssertEqual(Calendar.current.component(.month, from: monthFirst.date), 5)
        XCTAssertEqual(Calendar.current.component(.day, from: monthFirst.date), 6)
        XCTAssertEqual(Calendar.current.component(.month, from: dayFirst.date), 6)
        XCTAssertEqual(Calendar.current.component(.day, from: dayFirst.date), 5)
    }

    func testParsesICalBasicDate() throws {
        let parsed = try XCTUnwrap(ImportService.parseDate("20261129"))
        XCTAssertTrue(parsed.isAllDay)
        XCTAssertEqual(Calendar.current.component(.day, from: parsed.date), 29)
    }

    func testRejectsInvalidDate() {
        XCTAssertNil(ImportService.parseDate("2026-13-01"))
        XCTAssertNil(ImportService.parseDate("not a date"))
        XCTAssertNil(ImportService.parseDate(""))
    }

    func testParsesSpaceSeparatedDateTime() throws {
        let parsed = try XCTUnwrap(ImportService.parseDate("2026-11-29 10:30"))
        XCTAssertFalse(parsed.isAllDay)
        XCTAssertEqual(Calendar.current.component(.hour, from: parsed.date), 10)
        XCTAssertEqual(Calendar.current.component(.minute, from: parsed.date), 30)
    }

    // MARK: Value parsing

    func testParsesPriorityLabels() {
        XCTAssertEqual(ImportService.parsePriority("0"), 0)
        XCTAssertEqual(ImportService.parsePriority("3"), 3)
        XCTAssertEqual(ImportService.parsePriority("high"), 3)
        XCTAssertEqual(ImportService.parsePriority("中"), 2)
        XCTAssertEqual(ImportService.parsePriority("低"), 1)
        XCTAssertNil(ImportService.parsePriority("9"))
        XCTAssertNil(ImportService.parsePriority("banana"))
    }

    func testParsesStatuses() {
        XCTAssertEqual(ImportService.parseStatus("normal"), .normal)
        XCTAssertEqual(ImportService.parseStatus("completed"), .completed)
        XCTAssertEqual(ImportService.parseStatus("wont_do"), .wontDo)
        XCTAssertEqual(ImportService.parseStatus("trashed"), .trashed)
        XCTAssertEqual(ImportService.parseStatus("已完成"), .completed)
        XCTAssertEqual(ImportService.parseStatus("已放弃"), .wontDo)
        XCTAssertNil(ImportService.parseStatus("someday"))
    }

    func testParsesTags() {
        XCTAssertEqual(ImportService.parseTags("work;urgent"), ["work", "urgent"])
        XCTAssertEqual(ImportService.parseTags("work, urgent | home"), ["work", "urgent", "home"])
        XCTAssertEqual(ImportService.parseTags(" work ; Work "), ["work"], "duplicate spellings collapse")
        XCTAssertEqual(ImportService.parseTags(""), [])
    }

    func testParsesChecklist() {
        let items = ImportService.parseChecklist("[ ] 收集数据;[x] 发送")
        XCTAssertEqual(items.count, 2)
        XCTAssertEqual(items[0].title, "收集数据")
        XCTAssertFalse(items[0].isCompleted)
        XCTAssertEqual(items[1].title, "发送")
        XCTAssertTrue(items[1].isCompleted)
    }

    // MARK: Record building

    func testBuildsRecordFromRow() throws {
        let text = """
        title,notes,due_date,priority,project,tags,status,all_day
        整理季度 OKR,对齐目标,2026-11-29T10:00:00+08:00,3,工作,work;OKR,normal,false
        """
        let plan = try ImportTestSupport.plan(csv: text, in: model)

        XCTAssertEqual(plan.totalRows, 1)
        XCTAssertEqual(plan.errorCount, 0)
        let record = try XCTUnwrap(plan.records.first)
        XCTAssertEqual(record.title, "整理季度 OKR")
        XCTAssertEqual(record.notes, "对齐目标")
        XCTAssertEqual(record.priority, 3)
        XCTAssertEqual(record.projectName, "工作")
        XCTAssertEqual(record.tags, ["work", "OKR"])
        XCTAssertEqual(record.status, .normal)
        XCTAssertFalse(record.isAllDay)
        XCTAssertNotNil(record.dueDate)
    }

    func testMissingTitleIsAnError() throws {
        let text = "title,notes\n,missing title\n"
        let plan = try ImportTestSupport.plan(csv: text, in: model)

        XCTAssertEqual(plan.errorCount, 1)
        XCTAssertEqual(plan.records.first?.issues.first?.code, .missingTitle)
        XCTAssertEqual(plan.records.first?.issues.first?.column, "title")
    }

    func testInvalidDateIsAnErrorAndNeverFallsBackToToday() throws {
        let text = "title,due_date\nBroken,2026-13-45\n"
        let plan = try ImportTestSupport.plan(csv: text, in: model)

        XCTAssertEqual(plan.errorCount, 1)
        let issue = try XCTUnwrap(plan.records.first?.issues.first)
        XCTAssertEqual(issue.code, .invalidDate)
        XCTAssertEqual(issue.rawValue, "2026-13-45")
        XCTAssertNil(plan.records.first?.dueDate, "a bad date must not silently become today")
    }

    func testMissingHeaderThrows() {
        // A file with no non-empty row has no header to map.
        XCTAssertThrowsError(try ImportTestSupport.plan(csv: "\n\n", in: model, delimiter: ",")) { error in
            XCTAssertEqual(error as? ImportError, .missingHeader)
        }
    }

    func testUnmappedTitleColumnThrowsMissingTitleColumn() throws {
        let text = "title,notes\nTask,note\n"
        let source = try ImportService.load(
            Data(text.utf8),
            fileName: "test.csv",
            kind: .csv
        )
        XCTAssertThrowsError(
            try ImportService.planCSV(source: source, mapping: ImportMapping(), in: model.container)
        ) { error in
            XCTAssertEqual(error as? ImportError, .missingTitleColumn)
        }
    }
}
