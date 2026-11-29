import XCTest
@testable import Veyra

/// REQ-SET-005 AC-3: the diagnostics export must not leak task content.
@MainActor
final class M17SettingsDiagnosticsTests: XCTestCase {
    func testReportOmitsTaskContent() {
        let model = AppModel(inMemory: true)
        model.addTask(
            title: "SECRET-TITLE-DO-NOT-EXPORT",
            notes: "SECRET-NOTE-DO-NOT-EXPORT",
            dueDate: .now
        )
        model.addProject(name: "SECRET-PROJECT-DO-NOT-EXPORT")
        model.addTask(title: "Another secret", projectID: model.projects.first?.id)

        let report = SettingsDiagnostics.report(model: model)

        XCTAssertFalse(report.contains("SECRET-TITLE-DO-NOT-EXPORT"))
        XCTAssertFalse(report.contains("SECRET-NOTE-DO-NOT-EXPORT"))
        XCTAssertFalse(report.contains("SECRET-PROJECT-DO-NOT-EXPORT"))
        XCTAssertFalse(report.contains("Another secret"))
        XCTAssertTrue(report.contains("noTaskContent: true"))
        XCTAssertTrue(report.contains("taskCount: 2"))
        XCTAssertTrue(report.contains("projectCount: 1"))
    }

    func testReportContainsEnvironmentMetadata() {
        let report = SettingsDiagnostics.report(.init(
            appVersion: "1.2.3",
            build: "42",
            systemVersion: "Test OS 1.0",
            localeIdentifier: "zh_CN",
            taskCount: 7,
            projectCount: 2,
            notificationStatus: "denied"
        ))

        XCTAssertTrue(report.contains("version: 1.2.3 (42)"))
        XCTAssertTrue(report.contains("system: Test OS 1.0"))
        XCTAssertTrue(report.contains("locale: zh_CN"))
        XCTAssertTrue(report.contains("notificationPermission: denied"))
        XCTAssertTrue(report.contains("taskCount: 7"))
        XCTAssertTrue(report.contains("projectCount: 2"))
    }

    func testCurrentInputUsesModelCounts() {
        let model = AppModel(inMemory: true)
        model.addTask(title: "t1")
        model.addTask(title: "t2")
        model.addProject(name: "p1")

        let input = SettingsDiagnostics.currentInput(model: model)
        XCTAssertEqual(input.taskCount, 2)
        XCTAssertEqual(input.projectCount, 1)
        XCTAssertFalse(input.appVersion.isEmpty)
        XCTAssertFalse(input.build.isEmpty)
    }
}
