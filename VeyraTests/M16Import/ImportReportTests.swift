import XCTest
@testable import Veyra

/// SPRINT_M16 §4.3.5: the error report shape, the 50-row cap and the report counters.
@MainActor
final class ImportReportTests: XCTestCase {
    private var model: AppModel!

    override func setUp() async throws {
        model = ImportTestSupport.makeModel()
    }

    override func tearDown() async throws {
        ImportTestSupport.cleanup()
    }

    func testErrorReportHasRowColumnReasonAndRawValue() {
        let issues = [
            ImportIssue(row: 3, column: "due_date", code: .invalidDate, reason: "Unrecognized date.", rawValue: "2026-13-45"),
            ImportIssue(row: 5, column: "title", code: .missingTitle, reason: "Title is required.", rawValue: ""),
        ]

        let csv = ImportService.errorReportCSV(issues)
        let lines = csv.split(separator: "\n").map(String.init)
        XCTAssertEqual(lines.count, 3)

        let header = lines[0]
        XCTAssertTrue(header.contains(ImportService.localized("import.report.column.row")))
        XCTAssertTrue(header.contains(ImportService.localized("import.report.column.reason")))

        XCTAssertTrue(lines[1].contains("3"))
        XCTAssertTrue(lines[1].contains("due_date"))
        XCTAssertTrue(lines[1].contains("2026-13-45"))
        XCTAssertTrue(lines[2].contains("title"))
    }

    func testErrorReportEscapesCommasAndQuotes() {
        let issues = [
            ImportIssue(
                row: 2,
                column: "notes",
                code: .invalidDate,
                reason: "broken, really",
                rawValue: "he said \"hi\""
            ),
        ]
        let csv = ImportService.errorReportCSV(issues)
        XCTAssertTrue(csv.contains("\"broken, really\""))
        XCTAssertTrue(csv.contains("\"he said \"\"hi\"\"\""))
    }

    func testErrorReportDataCarriesABOM() {
        let data = ImportService.errorReportData([])
        XCTAssertEqual(Array(data.prefix(3)), [0xEF, 0xBB, 0xBF])
    }

    func testDisplayIssuesAreCappedAtFifty() throws {
        var rows: [String] = ["title,due_date"]
        for index in 0..<80 {
            rows.append("Task \(index),2026-13-\(index % 20 + 1)")
        }
        let plan = try ImportTestSupport.plan(csv: rows.joined(separator: "\n") + "\n", in: model)

        XCTAssertEqual(plan.errorCount, 80)
        XCTAssertEqual(plan.displayIssues.count, 50)
        XCTAssertEqual(plan.issues.count, 80, "the full list is still available for export")
    }

    func testIssueDisplayTextIncludesTheRow() {
        let issue = ImportIssue(row: 7, column: "due_date", code: .invalidDate, reason: "bad date")
        let expected = String(
            format: ImportService.localized("import.error.row"),
            7,
            "bad date"
        )
        XCTAssertEqual(issue.displayText, expected)

        let circular = ImportIssue(
            row: 4,
            column: "parent_id",
            code: .circularReference,
            reason: ImportService.localized("import.error.circular")
        )
        XCTAssertEqual(
            circular.displayText,
            String(format: ImportService.localized("import.error.circular"), 4)
        )
    }

    func testReportCountsCreatedUpdatedAndSkipped() async throws {
        model.addTask(title: "Existing", notes: "old")
        let text = """
        title,notes
        Existing,new
        Fresh,brand new
        """
        let plan = try ImportTestSupport.plan(csv: text, in: model)
        let report = try await ImportService.execute(
            plan,
            options: ImportOptions(strategy: .overwrite),
            in: model.container
        )

        XCTAssertEqual(report.created, 1)
        XCTAssertEqual(report.updated, 1)
        XCTAssertEqual(report.imported, 2)
        XCTAssertEqual(report.skipped, 0)
        XCTAssertEqual(report.snapshotURL, report.snapshotURL)
        XCTAssertNotNil(report.snapshotURL)
    }

    func testWarningsAreCountedSeparatelyFromErrors() async throws {
        let text = """
        title,due_date,recurrence
        Task,2026-11-29,FREQ=MONTHLY;BYSETPOS=1
        """
        let plan = try ImportTestSupport.plan(csv: text, in: model)
        XCTAssertEqual(plan.errorCount, 0)
        XCTAssertEqual(plan.warningCount, 1)

        let report = try await ImportService.execute(plan, in: model.container)
        XCTAssertEqual(report.created, 1)
        XCTAssertEqual(report.errors, 0)
        XCTAssertEqual(report.warnings, 1)
        XCTAssertEqual(report.downgraded, 0)
    }
}
