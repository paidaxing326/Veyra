import XCTest
@testable import Veyra

/// SPRINT_M16 §4.3.9: 10k-row CSV import benchmark. The threshold is deliberately
/// generous so CI stays green; the measured value is printed for the report.
@MainActor
final class ImportPerformanceTests: XCTestCase {
    private let rowCount = 10_000
    /// ~5k rows/s on a 2020 Intel MacBook would be 2s; 20s leaves room for CI.
    private let threshold: TimeInterval = 20

    override func tearDown() async throws {
        ImportTestSupport.cleanup()
    }

    func testImportTenThousandRowsUnderThreshold() async throws {
        let model = ImportTestSupport.makeModel()

        var lines = ["title,due_date,project,tags,priority"]
        lines.reserveCapacity(rowCount + 1)
        for index in 0..<rowCount {
            let day = index % 28 + 1
            lines.append("Task \(index),2026-11-\(String(format: "%02d", day)),Imported List,tag\(index % 5),\(index % 4)")
        }
        let text = lines.joined(separator: "\n") + "\n"

        let started = Date.now
        let source = try ImportService.load(
            Data((ExportService.utf8BOM + Data(text.utf8))),
            fileName: "ten-thousand.csv",
            kind: .csv
        )
        let plan = try ImportService.planCSV(source: source, in: model.container)
        XCTAssertEqual(plan.errorCount, 0)
        XCTAssertEqual(plan.totalRows, rowCount)

        let report = try await ImportService.execute(plan, in: model.container)
        let elapsed = Date.now.timeIntervalSince(started)

        print(String(
            format: "10k CSV import: %.2fs (%.0f rows/s), created %d",
            elapsed,
            Double(rowCount) / max(elapsed, 0.001),
            report.created
        ))

        XCTAssertEqual(report.created, rowCount)
        XCTAssertEqual(try ImportTestSupport.fetchTasks(model).count, rowCount)
        XCTAssertLessThan(elapsed, threshold, "10k rows must import in under \(threshold)s")
    }

    func testParseTenThousandRowsIsFast() {
        var lines = ["title,due_date,project,tags,priority"]
        for index in 0..<rowCount {
            lines.append("Task \(index),2026-11-29,Imported List,tag\(index % 5),1")
        }
        let text = lines.joined(separator: "\n") + "\n"

        let started = Date.now
        let table = ImportService.parseCSV(text, delimiter: ",")
        let elapsed = Date.now.timeIntervalSince(started)

        XCTAssertEqual(table.rows.count, rowCount)
        print(String(format: "10k CSV parse: %.3fs", elapsed))
        XCTAssertLessThan(elapsed, 5)
    }
}
