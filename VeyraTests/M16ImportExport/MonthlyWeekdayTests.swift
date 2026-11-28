import XCTest
@testable import Veyra

/// P0-4: monthly "Nth weekday" recurrence, RRULE export, UI field and backup
/// compatibility with the round-1 19-entity format.
@MainActor
final class MonthlyWeekdayTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    private var engine: RecurrenceEngine {
        RecurrenceEngine(
            calendar: calendar,
            timeZone: TimeZone(secondsFromGMT: 0)!
        )
    }

    func testMonthlyWeekdayMapsToRRULE() {
        let rule = RecurrenceRule(
            frequency: .monthly,
            interval: 1,
            monthlyWeekday: 3,      // Tuesday
            monthlyWeekdayOrdinal: 2
        )
        XCTAssertEqual(ExportService.rrule(rule), "FREQ=MONTHLY;INTERVAL=1;BYDAY=2TU")
    }

    func testLastMonthlyWeekdayMapsToNegativeOrdinal() {
        let rule = RecurrenceRule(
            frequency: .monthly,
            interval: 1,
            monthlyWeekday: 3,
            monthlyWeekdayOrdinal: -1
        )
        XCTAssertEqual(ExportService.rrule(rule), "FREQ=MONTHLY;INTERVAL=1;BYDAY=-1TU")
    }

    func testMonthDaysWinWhenBothMonthlyModesAreStored() {
        let rule = RecurrenceRule(
            frequency: .monthly,
            interval: 1,
            monthDays: [15],
            monthlyWeekday: 3,
            monthlyWeekdayOrdinal: 2
        )
        let value = ExportService.rrule(rule)
        XCTAssertTrue(value.contains("BYMONTHDAY=15"))
        XCTAssertFalse(value.contains("BYDAY="), "monthDays takes precedence over Nth weekday")
    }

    func testMonthlyWeekdayEngineProducesSecondTuesday() throws {
        let rule = RecurrenceRule(
            frequency: .monthly,
            interval: 1,
            monthlyWeekday: 3,
            monthlyWeekdayOrdinal: 2
        )
        let start = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 1, day: 1)))

        let dates = engine.occurrences(start: start, rule: rule, limit: 3)
        XCTAssertEqual(dates.count, 3)
        let components = dates.map { calendar.dateComponents([.year, .month, .day], from: $0) }
        XCTAssertEqual(components[0].month, 1)
        XCTAssertEqual(components[0].day, 13)
        XCTAssertEqual(components[1].month, 2)
        XCTAssertEqual(components[1].day, 10)
        XCTAssertEqual(components[2].month, 3)
        XCTAssertEqual(components[2].day, 10)
    }

    func testMonthlyWeekdaySurvivesBackupRoundTrip() throws {
        let model = AppModel(inMemory: true, autoPurgeTrash: false)
        model.addTask(
            title: "Second Tuesday",
            recurrence: RecurrenceRule(
                frequency: .monthly,
                interval: 1,
                monthlyWeekday: 3,
                monthlyWeekdayOrdinal: 2
            )
        )

        let data = try BackupService.makeBackup(from: model.container)
        let envelope = try BackupService.decodeBackup(from: data)
        XCTAssertEqual(envelope.data.tasks[0].recurrence?.monthlyWeekday, 3)
        XCTAssertEqual(envelope.data.tasks[0].recurrence?.monthlyWeekdayOrdinal, 2)

        let restored = AppModel(inMemory: true, autoPurgeTrash: false)
        _ = try restored.restoreBackup(envelope, strategy: .replaceAll)
        restored.refresh()
        XCTAssertEqual(restored.tasks[0].recurrenceRule?.monthlyWeekday, 3)
        XCTAssertEqual(restored.tasks[0].recurrenceRule?.monthlyWeekdayOrdinal, 2)
    }

    func testRound1BackupWithLegacyKeysStillDecodes() throws {
        let model = try BackupTestSupport.makeRichModel()
        let data = try BackupService.makeBackup(from: model.container)

        let object = try JSONSerialization.jsonObject(with: data)
        var envelope = try XCTUnwrap(object as? [String: Any])
        var dataObject = try XCTUnwrap(envelope["data"] as? [String: Any])

        // Simulate the round-1 19-entity contract.
        dataObject["groups"] = dataObject.removeValue(forKey: "projectGroups")
        dataObject["activities"] = dataObject.removeValue(forKey: "activityItems")
        dataObject.removeValue(forKey: "taskTags")

        var attachments = try XCTUnwrap(dataObject["attachments"] as? [[String: Any]])
        for index in attachments.indices {
            attachments[index].removeValue(forKey: "mimeType")
        }
        dataObject["attachments"] = attachments

        var tasks = try XCTUnwrap(dataObject["tasks"] as? [[String: Any]])
        for index in tasks.indices {
            if var recurrence = tasks[index]["recurrence"] as? [String: Any] {
                recurrence.removeValue(forKey: "monthlyWeekday")
                recurrence.removeValue(forKey: "monthlyWeekdayOrdinal")
                tasks[index]["recurrence"] = recurrence
            }
        }
        dataObject["tasks"] = tasks
        envelope["data"] = dataObject

        var counts = try XCTUnwrap(envelope["counts"] as? [String: Any])
        counts["groups"] = counts.removeValue(forKey: "projectGroups")
        counts["activities"] = counts.removeValue(forKey: "activityItems")
        counts.removeValue(forKey: "taskTags")
        envelope["counts"] = counts
        envelope["dataSHA256"] = try BackupService.checksum(ofJSONObject: dataObject)

        let oldData = try JSONSerialization.data(withJSONObject: envelope)
        let decoded = try BackupService.decodeBackup(from: oldData)

        XCTAssertEqual(decoded.data.projectGroups.count, 1)
        XCTAssertEqual(decoded.data.activityItems.count, 1)
        XCTAssertTrue(decoded.data.taskTags.isEmpty)
        XCTAssertEqual(
            decoded.data.attachments.first?.mimeType,
            "application/octet-stream"
        )
        XCTAssertEqual(decoded.counts, BackupCounts(data: decoded.data))
        XCTAssertNil(decoded.data.tasks[0].recurrence?.monthlyWeekday)
    }
}
