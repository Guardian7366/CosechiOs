//
//  CosechiOsTests.swift
//  CosechiOsTests
//

import Testing
import Foundation
@testable import CosechiOs

struct NotificationSchedulingTests {

    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    @Test func reminderWithoutRelativeDaysUsesDueDate() {
        let due = date(2030, 5, 10, 18, 30)
        #expect(NotificationHelper.reminderDate(dueDate: due, relativeDays: 0, calendar: calendar) == due)
    }

    @Test func reminderRelativeDaysKeepsTimeOfDay() {
        let due = date(2030, 5, 10, 18, 30)
        let fire = NotificationHelper.reminderDate(dueDate: due, relativeDays: 2, calendar: calendar)
        #expect(fire == date(2030, 5, 8, 18, 30))
    }

    @Test func pastOneTimeReminderIsNotScheduled() {
        let now = date(2030, 5, 10, 12, 0)
        #expect(!NotificationHelper.shouldSchedule(fireDate: date(2030, 5, 9, 12, 0), recurrence: "none", now: now))
        #expect(NotificationHelper.shouldSchedule(fireDate: date(2030, 5, 11, 12, 0), recurrence: "none", now: now))
    }

    @Test func recurringReminderIsAlwaysScheduled() {
        let now = date(2030, 5, 10, 12, 0)
        for rule in ["daily", "weekly", "monthly"] {
            #expect(NotificationHelper.shouldSchedule(fireDate: date(2020, 1, 1, 8, 0), recurrence: rule, now: now))
        }
    }

    @Test func snoozeIdentifierIsDifferentFromTaskIdentifier() {
        let id = UUID()
        #expect(NotificationHelper.snoozeIdentifier(for: id) == id.uuidString + "_snooze")
    }
}
