import XCTest
import SwiftData
@testable import Veyra

/// SPRINT_M16 §4.3.3: VEVENT/VTODO mapping, RRULE subset, EXDATE/VALARM and
/// UID/natural-key conflicts.
@MainActor
final class ImportICalTests: XCTestCase {
    private var model: AppModel!

    override func setUp() async throws {
        model = ImportTestSupport.makeModel()
    }

    override func tearDown() async throws {
        ImportTestSupport.cleanup()
    }

    private var shanghai: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return calendar
    }

    private func calendar(_ text: String) -> String {
        """
        BEGIN:VCALENDAR
        VERSION:2.0
        PRODID:-//Veyra//Test//EN
        \(text)
        END:VCALENDAR
        """
    }

    private func components(_ date: Date?) throws -> DateComponents {
        let value = try XCTUnwrap(date)
        return shanghai.dateComponents([.year, .month, .day, .hour, .minute], from: value)
    }

    // MARK: Components

    func testParsesVEVENTProperties() throws {
        let text = calendar("""
        BEGIN:VEVENT
        UID:abc@veyra.local
        DTSTART;TZID=Asia/Shanghai:20261129T100000
        DTEND;TZID=Asia/Shanghai:20261129T110000
        SUMMARY:整理季度 OKR
        DESCRIPTION:第一行\\n第二行
        STATUS:NEEDS-ACTION
        PRIORITY:1
        CATEGORIES:work,OKR
        END:VEVENT
        """)

        let events = ImportService.parseICal(text)
        XCTAssertEqual(events.count, 1)

        let event = try XCTUnwrap(events.first)
        XCTAssertEqual(event.component, "VEVENT")
        XCTAssertEqual(event.uid, "abc@veyra.local")
        XCTAssertEqual(event.summary, "整理季度 OKR")
        XCTAssertEqual(event.description, "第一行\n第二行")
        XCTAssertEqual(event.status, "NEEDS-ACTION")
        XCTAssertEqual(event.priority, 1)
        XCTAssertEqual(event.categories, ["work", "OKR"])
        XCTAssertEqual(event.dtstart?.tzid, "Asia/Shanghai")
        XCTAssertEqual(event.dtstart?.hadExplicitZone, true)

        let plan = try ImportTestSupport.plan(ical: text, in: model)
        let record = try XCTUnwrap(plan.records.first)
        XCTAssertEqual(record.title, "整理季度 OKR")
        XCTAssertEqual(record.notes, "第一行\n第二行")
        XCTAssertEqual(record.tags, ["work", "OKR"])
        XCTAssertEqual(record.priority, 3, "iCal 1 maps to Veyra high")
        XCTAssertEqual(record.status, .normal)

        let start = try components(record.startDate)
        let due = try components(record.dueDate)
        XCTAssertEqual(start.hour, 10)
        XCTAssertEqual(due.hour, 11)
        XCTAssertEqual(start.day, 29)
        XCTAssertEqual(due.day, 29)
    }

    func testUnfoldsLinesAndUnescapesText() throws {
        let text = calendar("""
        BEGIN:VEVENT
        SUMMARY:This is a very long summary that the exporter fold
         s across two lines
        DESCRIPTION:Comma\\, semicolon\\; backslash\\\\ and newline\\nhere
        END:VEVENT
        """)

        let event = try XCTUnwrap(ImportService.parseICal(text).first)
        XCTAssertEqual(event.summary, "This is a very long summary that the exporter folds across two lines")
        XCTAssertEqual(event.description, "Comma, semicolon; backslash\\ and newline\nhere")
    }

    func testCategoriesWithEscapedCommaStayOneTag() throws {
        let text = calendar("""
        BEGIN:VEVENT
        SUMMARY:Tagged
        CATEGORIES:work\\,OKR,urgent
        END:VEVENT
        """)

        let event = try XCTUnwrap(ImportService.parseICal(text).first)
        XCTAssertEqual(event.categories, ["work,OKR", "urgent"])
    }

    // MARK: Dates

    func testAllDayEventNormalizesOneDayDTend() throws {
        let text = calendar("""
        BEGIN:VEVENT
        SUMMARY:All day
        DTSTART;VALUE=DATE:20261129
        DTEND;VALUE=DATE:20261130
        END:VEVENT
        """)

        let record = try XCTUnwrap(try ImportTestSupport.plan(ical: text, in: model).records.first)
        XCTAssertTrue(record.isAllDay)
        XCTAssertNil(record.startDate, "a one-day all-day event is a single due date")
        XCTAssertEqual(try components(record.dueDate).day, 29)
        XCTAssertEqual(try components(record.dueDate).hour, 0)
    }

    func testDTendBecomesStartAndDue() throws {
        let text = calendar("""
        BEGIN:VEVENT
        SUMMARY:Range
        DTSTART;TZID=Asia/Shanghai:20261129T100000
        DTEND;TZID=Asia/Shanghai:20261130T100000
        END:VEVENT
        """)

        let record = try XCTUnwrap(try ImportTestSupport.plan(ical: text, in: model).records.first)
        XCTAssertFalse(record.isAllDay)
        XCTAssertEqual(try components(record.startDate).day, 29)
        XCTAssertEqual(try components(record.dueDate).day, 30)
    }

    func testDueOnlyVTODOBecomesDueDate() throws {
        let text = calendar("""
        BEGIN:VTODO
        SUMMARY:Todo
        DUE;TZID=Asia/Shanghai:20261129T170000
        END:VTODO
        """)

        let record = try XCTUnwrap(try ImportTestSupport.plan(ical: text, in: model).records.first)
        XCTAssertNil(record.startDate)
        XCTAssertEqual(try components(record.dueDate).hour, 17)
    }

    func testUTCTimestampIsHonoured() throws {
        let text = calendar("""
        BEGIN:VEVENT
        SUMMARY:UTC
        DTSTART:20261129T020000Z
        END:VEVENT
        """)

        let record = try XCTUnwrap(try ImportTestSupport.plan(ical: text, in: model).records.first)
        // 02:00Z is 10:00 in Asia/Shanghai.
        XCTAssertEqual(try components(record.dueDate).hour, 10)
    }

    func testMissingTimezoneWarns() throws {
        let text = calendar("""
        BEGIN:VEVENT
        SUMMARY:No zone
        DTSTART:20261129T100000
        END:VEVENT
        """)

        let record = try XCTUnwrap(try ImportTestSupport.plan(ical: text, in: model).records.first)
        XCTAssertTrue(record.issues.contains { $0.code == .missingTimezone })
    }

    // MARK: Status and priority

    func testStatusMapping() throws {
        let text = calendar("""
        BEGIN:VEVENT
        SUMMARY:Done
        STATUS:COMPLETED
        COMPLETED:20261128T120000Z
        END:VEVENT
        BEGIN:VEVENT
        SUMMARY:Dropped
        STATUS:CANCELLED
        END:VEVENT
        BEGIN:VEVENT
        SUMMARY:Open
        END:VEVENT
        """)

        let records = try ImportTestSupport.plan(ical: text, in: model).records
        XCTAssertEqual(records.count, 3)
        XCTAssertEqual(records[0].status, .completed)
        let iso8601 = ISO8601DateFormatter()
        XCTAssertEqual(records[0].completedAt, iso8601.date(from: "2026-11-28T12:00:00Z"))
        XCTAssertEqual(records[1].status, .wontDo)
        XCTAssertEqual(records[2].status, .normal)
        XCTAssertNil(records[2].completedAt)
    }

    func testPriorityMapping() throws {
        let text = calendar("""
        BEGIN:VEVENT
        SUMMARY:High
        PRIORITY:1
        END:VEVENT
        BEGIN:VEVENT
        SUMMARY:Medium
        PRIORITY:5
        END:VEVENT
        BEGIN:VEVENT
        SUMMARY:Low
        PRIORITY:9
        END:VEVENT
        BEGIN:VEVENT
        SUMMARY:None
        END:VEVENT
        """)

        let records = try ImportTestSupport.plan(ical: text, in: model).records
        XCTAssertEqual(records.map(\.priority), [3, 2, 1, 0])
    }

    // MARK: RRULE

    func testRRuleSubsetIsMapped() throws {
        let text = calendar("""
        BEGIN:VEVENT
        SUMMARY:Weekly
        DTSTART;TZID=Asia/Shanghai:20261129T100000
        RRULE:FREQ=WEEKLY;INTERVAL=2;BYDAY=MO,WE;COUNT=5
        END:VEVENT
        """)

        let record = try XCTUnwrap(try ImportTestSupport.plan(ical: text, in: model).records.first)
        let rule = try XCTUnwrap(record.recurrence)
        XCTAssertEqual(rule.frequency, .weekly)
        XCTAssertEqual(rule.interval, 2)
        XCTAssertEqual(rule.weekdays, [2, 4])
        XCTAssertEqual(rule.count, 5)
        XCTAssertEqual(record.issues.count, 0)
    }

    func testMonthlyNthWeekdayAndYearlyAreMapped() throws {
        let monthly = calendar("""
        BEGIN:VEVENT
        SUMMARY:Monthly
        DTSTART;TZID=Asia/Shanghai:20261110T100000
        RRULE:FREQ=MONTHLY;INTERVAL=1;BYDAY=2TU
        END:VEVENT
        """)
        let monthlyRecord = try XCTUnwrap(try ImportTestSupport.plan(ical: monthly, in: model).records.first)
        XCTAssertEqual(monthlyRecord.recurrence?.monthlyWeekday, 3)
        XCTAssertEqual(monthlyRecord.recurrence?.monthlyWeekdayOrdinal, 2)

        let yearly = calendar("""
        BEGIN:VEVENT
        SUMMARY:Yearly
        DTSTART;TZID=Asia/Shanghai:20261129T100000
        RRULE:FREQ=YEARLY;INTERVAL=1;BYMONTH=11;BYMONTHDAY=29
        END:VEVENT
        """)
        let yearlyRecord = try XCTUnwrap(try ImportTestSupport.plan(ical: yearly, in: model).records.first)
        XCTAssertEqual(yearlyRecord.recurrence?.frequency, .yearly)
        XCTAssertEqual(yearlyRecord.recurrence?.monthDays, [29])
    }

    func testUnsupportedRRuleDowngradesWithWarning() throws {
        let text = calendar("""
        BEGIN:VEVENT
        SUMMARY:Complex
        DTSTART;TZID=Asia/Shanghai:20261129T100000
        RRULE:FREQ=MONTHLY;BYDAY=MO,TU,WE,TH,FR;BYSETPOS=1
        END:VEVENT
        """)

        let plan = try ImportTestSupport.plan(ical: text, in: model)
        let record = try XCTUnwrap(plan.records.first)
        XCTAssertNil(record.recurrence, "an unsupported rule becomes a single event")
        XCTAssertTrue(record.issues.contains { $0.code == .unsupportedRecurrence && $0.severity == .warning })
        XCTAssertEqual(plan.downgradedCount, 1)
    }

    func testYearlyRuleOnAnotherDayDowngrades() throws {
        let text = calendar("""
        BEGIN:VEVENT
        SUMMARY:Yearly drift
        DTSTART;TZID=Asia/Shanghai:20261129T100000
        RRULE:FREQ=YEARLY;INTERVAL=1;BYMONTH=12;BYMONTHDAY=25
        END:VEVENT
        """)

        let record = try XCTUnwrap(try ImportTestSupport.plan(ical: text, in: model).records.first)
        XCTAssertNil(record.recurrence)
        XCTAssertTrue(record.issues.contains { $0.code == .unsupportedRecurrence })
    }

    // MARK: EXDATE / VALARM

    func testExdatesAndValarm() throws {
        let text = calendar("""
        BEGIN:VEVENT
        SUMMARY:Reminders
        DTSTART;TZID=Asia/Shanghai:20261129T100000
        RRULE:FREQ=DAILY;INTERVAL=1
        EXDATE;TZID=Asia/Shanghai:20261202T100000
        EXDATE;TZID=Asia/Shanghai:20261209T100000
        BEGIN:VALARM
        ACTION:DISPLAY
        DESCRIPTION:Reminders
        TRIGGER:-PT15M
        END:VALARM
        BEGIN:VALARM
        ACTION:DISPLAY
        DESCRIPTION:Reminders
        TRIGGER:-PT1H
        END:VALARM
        END:VEVENT
        """)

        let record = try XCTUnwrap(try ImportTestSupport.plan(ical: text, in: model).records.first)
        XCTAssertEqual(record.exdates.count, 2)
        XCTAssertEqual(record.reminderOffsets, [15, 60], "offsets are minutes before due, sorted")
    }

    func testPositiveTriggerMeansAfterTheStart() throws {
        XCTAssertEqual(ImportService.parseICalDuration("-PT15M"), -15)
        XCTAssertEqual(ImportService.parseICalDuration("PT15M"), 15)
        XCTAssertEqual(ImportService.parseICalDuration("P1D"), 1440)
        XCTAssertEqual(ImportService.parseICalDuration("-P1DT30M"), -(24 * 60 + 30))
        XCTAssertEqual(ImportService.parseICalDuration("P1W"), 7 * 24 * 60)
        XCTAssertNil(ImportService.parseICalDuration("not a duration"))
    }

    func testExdatesArePersistedAsRepeatExceptions() async throws {
        let text = calendar("""
        BEGIN:VEVENT
        SUMMARY:Skips
        DTSTART;TZID=Asia/Shanghai:20261129T100000
        RRULE:FREQ=DAILY;INTERVAL=1
        EXDATE;TZID=Asia/Shanghai:20261202T100000
        END:VEVENT
        """)

        let plan = try ImportTestSupport.plan(ical: text, in: model)
        let report = try await ImportService.execute(plan, in: model.container)
        XCTAssertEqual(report.created, 1)

        let exceptions = try ImportTestSupport.fetchExceptions(model)
        XCTAssertEqual(exceptions.count, 1)
        XCTAssertEqual(exceptions.first?.kind, .exdate)
        let tasks = try ImportTestSupport.fetchTasks(model)
        XCTAssertEqual(exceptions.first?.taskID, tasks.first?.id)
        XCTAssertEqual(exceptions.first?.seriesID, tasks.first?.id)
    }

    // MARK: Fallbacks

    func testMissingSummaryFallsBackToUntitled() throws {
        let text = calendar("""
        BEGIN:VEVENT
        DTSTART;TZID=Asia/Shanghai:20261129T100000
        END:VEVENT
        """)

        let plan = try ImportTestSupport.plan(ical: text, in: model)
        let record = try XCTUnwrap(plan.records.first)
        XCTAssertEqual(record.title, ImportService.localized("import.untitled"))
        XCTAssertTrue(record.issues.contains { $0.code == .missingSummary })
        XCTAssertEqual(plan.warningCount, 1)
    }

    func testNoEventsThrows() {
        let text = "BEGIN:VCALENDAR\r\nVERSION:2.0\r\nEND:VCALENDAR\r\n"
        XCTAssertThrowsError(try ImportTestSupport.plan(ical: text, in: model)) { error in
            XCTAssertEqual(error as? ImportError, .noEvents)
        }
    }

    // MARK: Conflicts

    func testUIDConflictIsDetected() async throws {
        let existing = TaskItem(title: "Existing", notes: "", createdAt: Date.now)
        let context = ModelContext(model.container)
        context.insert(existing)
        try context.save()
        model.refresh()

        let text = calendar("""
        BEGIN:VEVENT
        UID:\(existing.id.uuidString.lowercased())@veyra.local
        SUMMARY:Renamed
        DTSTART;TZID=Asia/Shanghai:20261129T100000
        END:VEVENT
        """)

        let plan = try ImportTestSupport.plan(ical: text, in: model)
        XCTAssertEqual(plan.conflictCount, 1)
        XCTAssertEqual(plan.conflicts.first?.existingID, existing.id)

        let report = try await ImportService.execute(
            plan,
            options: ImportOptions(strategy: .overwrite),
            in: model.container
        )
        XCTAssertEqual(report.updated, 1)
        XCTAssertEqual(try ImportTestSupport.fetchTasks(model).first?.title, "Renamed")
    }

    func testNaturalKeyConflictIsDetectedWithoutUID() throws {
        model.addTask(title: "Standup", dueDate: try ImportTestSupport.date("2026-11-29T10:00:00+08:00"))

        let text = calendar("""
        BEGIN:VEVENT
        SUMMARY:Standup
        DTSTART;TZID=Asia/Shanghai:20261129T100000
        END:VEVENT
        """)

        let plan = try ImportTestSupport.plan(ical: text, in: model)
        XCTAssertEqual(plan.conflictCount, 1)
    }

    func testTwoEventsWithTheSameSummaryAndStartConflict() throws {
        let text = calendar("""
        BEGIN:VEVENT
        SUMMARY:Duplicate
        DTSTART;TZID=Asia/Shanghai:20261129T100000
        END:VEVENT
        BEGIN:VEVENT
        SUMMARY:Duplicate
        DTSTART;TZID=Asia/Shanghai:20261129T100000
        END:VEVENT
        """)

        let plan = try ImportTestSupport.plan(ical: text, in: model)
        XCTAssertEqual(plan.conflictCount, 1)
    }
}
