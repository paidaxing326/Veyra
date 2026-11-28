import SwiftData
import XCTest
@testable import Veyra

/// Acceptance: `AppModel(inMemory: true)` can create a recurring task and read it back.
@MainActor
final class AppModelSmokeAcceptanceTests: XCTestCase {
    func testInMemoryModelCreatesAndFetchesRecurringTask() throws {
        let model = AppModel(inMemory: true)
        let rule = RecurrenceRule(
            frequency: .weekly,
            interval: 2,
            weekdays: [2, 4],
            monthDays: [],
            count: 6,
            until: nil,
            repeatFrom: .completionDate
        )
        let due = AcceptanceDates.date(2026, 1, 5)

        model.addTask(title: "Standup", notes: "team sync", dueDate: due, recurrence: rule)

        XCTAssertEqual(model.tasks.count, 1)
        let stored = try XCTUnwrap(model.tasks.first)
        XCTAssertEqual(stored.title, "Standup")
        XCTAssertEqual(stored.notes, "team sync")
        XCTAssertEqual(stored.dueDate, due)
        XCTAssertEqual(stored.recurrenceRule, rule, "the recurrence rule must round-trip")
        XCTAssertEqual(stored.repeatFrom, RepeatFrom.completionDate.rawValue)

        // Read back through a fresh context to prove the JSON blob is really stored.
        let context = ModelContext(model.container)
        let fetched = try context.fetch(FetchDescriptor<TaskItem>())
        XCTAssertEqual(fetched.count, 1)
        XCTAssertEqual(fetched.first?.recurrenceRule, rule)
        XCTAssertEqual(fetched.first?.title, "Standup")
    }

    func testRecurrenceRuleSurvivesEditing() throws {
        let model = AppModel(inMemory: true)
        model.addTask(
            title: "Pill",
            recurrence: RecurrenceRule(frequency: .daily, interval: 1)
        )

        let task = try XCTUnwrap(model.tasks.first)
        task.recurrenceRule = RecurrenceRule(frequency: .monthly, interval: 2, monthDays: [15])
        model.touch(task)

        XCTAssertEqual(
            task.recurrenceRule,
            RecurrenceRule(frequency: .monthly, interval: 2, monthDays: [15])
        )
        XCTAssertEqual(task.repeatFrom, RepeatFrom.originalDate.rawValue)
    }

    func testRemovingRecurrenceClearsTheRule() throws {
        let model = AppModel(inMemory: true)
        model.addTask(
            title: "Once",
            recurrence: RecurrenceRule(frequency: .daily, interval: 1, repeatFrom: .completionDate)
        )

        let task = try XCTUnwrap(model.tasks.first)
        XCTAssertEqual(task.repeatFrom, RepeatFrom.completionDate.rawValue)

        task.recurrenceRule = nil
        model.touch(task)

        XCTAssertNil(task.recurrenceRule)
        XCTAssertNil(task.recurrenceJSON)
        XCTAssertEqual(task.repeatFrom, 0, "denormalized repeatFrom must reset with the rule")
    }

    func testRecurrenceRuleJSONRoundTrip() throws {
        let rule = RecurrenceRule(
            frequency: .monthly,
            interval: 3,
            weekdays: [1, 7],
            monthDays: [-1, 15],
            count: 9,
            until: AcceptanceDates.date(2027, 6, 1),
            repeatFrom: .calendarDefault
        )

        let data = try JSONEncoder().encode(rule)
        let decoded = try JSONDecoder().decode(RecurrenceRule.self, from: data)

        XCTAssertEqual(decoded, rule)
    }

    func testEveryRepeatFromVariantRoundTrips() throws {
        for repeatFrom in RepeatFrom.allCases {
            let rule = RecurrenceRule(frequency: .daily, interval: 1, repeatFrom: repeatFrom)
            let data = try JSONEncoder().encode(rule)
            let decoded = try JSONDecoder().decode(RecurrenceRule.self, from: data)
            XCTAssertEqual(decoded.repeatFrom, repeatFrom)
        }
    }
}
