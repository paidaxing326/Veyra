import XCTest
import SwiftData
@testable import Veyra

/// SPRINT_M16 §4.3.9: a Veyra export re-imported into an empty library keeps at least
/// 95% of the compared fields (title/date/list/tags/priority/status/recurrence).
@MainActor
final class ImportRoundTripTests: XCTestCase {
    private var model: AppModel!

    private let base = Date(timeIntervalSince1970: 1_761_000_000)

    override func setUp() async throws {
        model = ImportTestSupport.makeModel()
    }

    override func tearDown() async throws {
        ImportTestSupport.cleanup()
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 10, _ minute: Int = 0) -> Date {
        Calendar.current.date(
            from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)
        )!
    }

    /// A library that touches every field an export/import pair can carry.
    private func makeFixture() throws {
        model.addProject(name: "Work")
        model.addProject(name: "Personal")
        let work = try XCTUnwrap(model.projects.first { $0.name == "Work" })
        let personal = try XCTUnwrap(model.projects.first { $0.name == "Personal" })
        let doing = try XCTUnwrap(model.addSection(name: "Doing", to: work.id))
        for tag in ["urgent", "work", "home"] { model.addTag(name: tag) }

        // Weekly rule with exceptions and a reminder.
        model.addTask(
            title: "Weekly review",
            notes: "line one\nline two, with comma",
            dueDate: date(2026, 11, 29, 9),
            priority: 3,
            projectID: work.id,
            tags: ["urgent", "work"],
            recurrence: RecurrenceRule(frequency: .weekly, interval: 2, weekdays: [2, 4], count: 5),
            reminderMinutesBefore: 15
        )
        let weekly = try XCTUnwrap(model.tasks.first { $0.title == "Weekly review" })
        model.setSection(doing.id, for: weekly)
        model.addChecklistItem(to: weekly, title: "Collect wins")
        model.addChecklistItem(to: weekly, title: "Plan next week")
        _ = model.addRepeatException(
            seriesID: try XCTUnwrap(weekly.seriesID),
            taskID: weekly.id,
            originalDate: date(2026, 12, 1, 9),
            kind: .exdate
        )

        // Timed range.
        model.addTask(
            title: "Design review",
            notes: "Bring the spec",
            dueDate: date(2026, 11, 30, 14),
            startDate: date(2026, 11, 30, 13),
            priority: 2,
            projectID: work.id,
            tags: ["work"]
        )

        // All-day.
        model.addTask(
            title: "All day task",
            dueDate: date(2026, 12, 1, 0),
            isAllDay: true,
            priority: 1,
            projectID: personal.id,
            tags: ["home"]
        )

        // Monthly by month day.
        model.addTask(
            title: "Pay rent",
            dueDate: date(2026, 11, 15, 9),
            projectID: personal.id,
            recurrence: RecurrenceRule(frequency: .monthly, interval: 1, monthDays: [15])
        )

        // Yearly anchored on 11/29.
        model.addTask(
            title: "Annual checkup",
            dueDate: date(2026, 11, 29, 8),
            projectID: personal.id,
            tags: ["home"],
            recurrence: RecurrenceRule(frequency: .yearly, interval: 1, monthDays: [29])
        )

        // Completed and won't-do.
        model.addTask(title: "Completed task", dueDate: date(2026, 11, 20, 12), projectID: work.id)
        let completed = try XCTUnwrap(model.tasks.first { $0.title == "Completed task" })
        completed.completedAt = date(2026, 11, 21, 18)
        model.save()
        model.refresh()

        model.addTask(title: "Dropped task", dueDate: date(2026, 11, 22, 12), projectID: work.id)
        let dropped = try XCTUnwrap(model.tasks.first { $0.title == "Dropped task" })
        model.setWontDo(true, for: dropped)

        // Undated inbox task.
        model.addTask(title: "Someday", notes: "no date", priority: 0)
    }

    private func statusOf(_ task: ExportTask) -> TaskStatus {
        if task.isCompleted { return .completed }
        if task.wontDoAt != nil { return .wontDo }
        return .normal
    }

    // MARK: CSV

    func testCSVRoundTripKeepsAtLeast95PercentOfFields() async throws {
        try makeFixture()

        let snapshot = ExportService.snapshot(
            from: model,
            scope: .all,
            options: ExportOptions(includeCompleted: true, includeWontDo: true)
        )
        let data = ExportService.data(snapshot, format: .csv)
        let source = try ImportService.load(
            data,
            fileName: "Veyra-Export.csv",
            kind: .csv
        )
        XCTAssertEqual(source.encoding, .utf8BOM, "a Veyra CSV export carries a BOM")

        let target = ImportTestSupport.makeModel()
        let plan = try ImportService.planCSV(source: source, in: target.container)
        XCTAssertEqual(plan.errorCount, 0, "a Veyra export must re-import without errors")
        let report = try await ImportService.execute(plan, in: target.container)
        XCTAssertEqual(report.created, snapshot.tasks.count)

        let result = try compareCSV(
            originals: snapshot.tasks,
            snapshot: snapshot,
            target: target,
            includeChecklist: true
        )
        print("CSV round-trip field match: \(result.matched)/\(result.total) = \(result.ratio)")
        XCTAssertTrue(result.failures.isEmpty, "mismatched fields: \(result.failures)")
        XCTAssertGreaterThanOrEqual(result.ratio, 0.95)
    }

    private func compareCSV(
        originals: [ExportTask],
        snapshot: ExportSnapshot,
        target: AppModel,
        includeChecklist: Bool
    ) throws -> (matched: Int, total: Int, ratio: Double, failures: [String]) {
        let context = ModelContext(target.container)
        let tasks = try context.fetch(FetchDescriptor<TaskItem>())
        let projects = try context.fetch(FetchDescriptor<ProjectItem>())
        let sections = try context.fetch(FetchDescriptor<SectionItem>())
        let checklist = try context.fetch(FetchDescriptor<ChecklistItem>())

        let byID = Dictionary(uniqueKeysWithValues: tasks.map { ($0.id, $0) })
        let projectNames = Dictionary(projects.map { ($0.id, $0.name) }, uniquingKeysWith: { a, _ in a })
        let sectionNames = Dictionary(sections.map { ($0.id, $0.name) }, uniquingKeysWith: { a, _ in a })
        let checklistByTask = Dictionary(grouping: checklist, by: \.taskID)

        // Lists/sections are matched by *name*: the target gets fresh IDs.
        let sourceProjectNames = Dictionary(
            snapshot.projects.map { ($0.id, $0.name) },
            uniquingKeysWith: { first, _ in first }
        )
        let sourceSectionNames = Dictionary(
            snapshot.projects.flatMap(\.sections).map { ($0.id, $0.name) },
            uniquingKeysWith: { first, _ in first }
        )

        var matched = 0
        var total = 0
        var failures: [String] = []

        func check(_ name: String, _ equal: Bool) {
            total += 1
            if equal {
                matched += 1
            } else {
                failures.append(name)
            }
        }

        for original in originals {
            guard let imported = byID[original.id] else {
                check("missing task \(original.title)", false)
                continue
            }

            check("title", imported.title == original.title)
            check("notes", imported.notes == original.notes)
            check("dueDate", imported.dueDate == original.dueDate)
            check("startDate", imported.startDate == original.startDate)
            check("isAllDay", imported.isAllDay == original.isAllDay)
            check("priority", imported.priority == original.priority)
            check("status", imported.status == statusOf(original))
            check(
                "project",
                imported.projectID.flatMap { projectNames[$0] }
                    == original.projectID.flatMap { sourceProjectNames[$0] }
            )
            check(
                "section",
                imported.sectionID.flatMap { sectionNames[$0] }
                    == original.sectionID.flatMap { sourceSectionNames[$0] }
            )
            check("tags", Set(imported.tags) == Set(original.tags))
            check(
                "recurrence",
                imported.recurrenceRule == original.recurrence
            )
            // Reminders and EXDATEs are not part of the CSV contract, so they are not
            // compared here (they round-trip through iCal).
            if includeChecklist {
                let importedChecklist = (checklistByTask[imported.id] ?? [])
                    .sorted { $0.sortOrder < $1.sortOrder }
                    .map { "\($0.title)|\($0.isCompleted)" }
                let originalChecklist = original.checklist.map { "\($0.title)|\($0.isCompleted)" }
                check("checklist", importedChecklist == originalChecklist)
            }
        }

        let ratio = total == 0 ? 1 : Double(matched) / Double(total)
        return (matched, total, ratio, failures)
    }

    // MARK: iCal

    func testICalRoundTripKeepsAtLeast95PercentOfFields() async throws {
        try makeFixture()

        let snapshot = ExportService.snapshot(
            from: model,
            scope: .all,
            options: ExportOptions(
                includeCompleted: true,
                includeWontDo: true,
                includeNotes: true,
                includeChecklist: false
            )
        )
        let ical = ExportService.render(snapshot, format: .ical)
        let source = try ImportService.load(
            Data(ical.utf8),
            fileName: "Veyra-Export.ics",
            kind: .ical
        )

        let target = ImportTestSupport.makeModel()
        let plan = try ImportService.planICal(source: source, in: target.container)
        XCTAssertEqual(plan.errorCount, 0, "a Veyra iCal export must re-import without errors")
        XCTAssertEqual(plan.downgradedCount, 0, "no rule should be downgraded on a clean round-trip")
        let report = try await ImportService.execute(plan, in: target.container)
        XCTAssertEqual(report.created, snapshot.tasks.count)

        let context = ModelContext(target.container)
        let tasks = try context.fetch(FetchDescriptor<TaskItem>())
        let exceptions = try context.fetch(FetchDescriptor<RepeatException>())
        let byID = Dictionary(uniqueKeysWithValues: tasks.map { ($0.id, $0) })
        let exdatesByTask = Dictionary(grouping: exceptions, by: \.taskID)

        var matched = 0
        var total = 0
        var failures: [String] = []

        func check(_ name: String, _ equal: Bool) {
            total += 1
            if equal {
                matched += 1
            } else {
                failures.append(name)
            }
        }

        for original in snapshot.tasks {
            guard let imported = byID[original.id] else {
                check("missing task \(original.title)", false)
                continue
            }

            check("title", imported.title == original.title)
            check("notes", imported.notes == original.notes)
            check("dueDate", imported.dueDate == original.dueDate)
            check("startDate", imported.startDate == original.startDate)
            check("isAllDay", imported.isAllDay == original.isAllDay)
            check("priority", imported.priority == original.priority)
            check("status", imported.status == statusOf(original))
            check("tags", Set(imported.tags) == Set(original.tags))
            check("recurrence", imported.recurrenceRule == original.recurrence)
            check("reminderOffsets", imported.effectiveReminderOffsets == original.reminderOffsets)

            let importedExdates = Set((exdatesByTask[imported.id] ?? []).map(\.originalDate))
            check("exdates", importedExdates == Set(original.exdates))
        }

        let ratio = total == 0 ? 1 : Double(matched) / Double(total)
        print("iCal round-trip field match: \(matched)/\(total) = \(ratio)")
        XCTAssertTrue(failures.isEmpty, "mismatched fields: \(failures)")
        XCTAssertGreaterThanOrEqual(ratio, 0.95)
    }

    func testCSVExportWithoutCompletedStillRoundTrips() async throws {
        try makeFixture()

        let snapshot = ExportService.snapshot(from: model, scope: .all)
        let csv = ExportService.render(snapshot, format: .csv)
        let source = try ImportService.load(Data(csv.utf8), fileName: "export.csv", kind: .csv)

        let target = ImportTestSupport.makeModel()
        let plan = try ImportService.planCSV(source: source, in: target.container)
        XCTAssertEqual(plan.errorCount, 0)
        _ = try await ImportService.execute(plan, in: target.container)

        XCTAssertEqual(try ImportTestSupport.fetchTasks(target).count, snapshot.tasks.count)
    }
}
