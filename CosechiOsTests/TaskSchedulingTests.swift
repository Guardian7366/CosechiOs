import Testing
import Foundation
import CoreData
@testable import CosechiOs

struct TaskSectionTests {

    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
    }

    private func section(_ status: String, _ due: Date?, now: Date) -> TaskSection {
        TaskSection.of(status: status, dueDate: due, now: now, calendar: calendar)
    }

    @Test func taskDueLaterTodayIsOnlyInToday() {
        let now = date(2030, 5, 10, 9)
        #expect(section("pending", date(2030, 5, 10, 18), now: now) == .today)
        // Ya pasó la hora, pero sigue siendo de hoy.
        #expect(section("pending", date(2030, 5, 10, 7), now: now) == .today)
    }

    @Test func pendingTaskFromBeforeTodayIsOverdueNotLost() {
        let now = date(2030, 5, 10, 9)
        #expect(section("pending", date(2030, 5, 9, 23), now: now) == .overdue)
        #expect(section("pending", date(2029, 1, 1), now: now) == .overdue)
    }

    @Test func futureAndUndatedTasksHaveTheirOwnGroups() {
        let now = date(2030, 5, 10, 9)
        #expect(section("pending", date(2030, 5, 11, 0), now: now) == .upcoming)
        #expect(section("pending", nil, now: now) == .noDate)
    }

    @Test func completedTasksAlwaysGoToCompleted() {
        let now = date(2030, 5, 10, 9)
        #expect(section("completed", date(2030, 5, 10, 18), now: now) == .completed)
        #expect(section("completed", date(2020, 1, 1), now: now) == .completed)
        #expect(section("completed", nil, now: now) == .completed)
    }

    @Test func sectionsAreOrderedOverdueFirst() {
        #expect(TaskSection.allCases == [.overdue, .today, .upcoming, .noDate, .completed])
    }
}

struct TaskRecurrenceTests {

    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
    }

    @Test func nonRepeatingTasksHaveNoNextDate() {
        let due = date(2030, 5, 10, 9)
        #expect(TaskRecurrence.nextDueDate(after: due, rule: nil, now: due, calendar: calendar) == nil)
        #expect(TaskRecurrence.nextDueDate(after: due, rule: "none", now: due, calendar: calendar) == nil)
    }

    @Test func dailyWeeklyMonthlyAdvanceOneStep() {
        let due = date(2030, 5, 10, 9)
        #expect(TaskRecurrence.nextDueDate(after: due, rule: "daily", now: due, calendar: calendar) == date(2030, 5, 11, 9))
        #expect(TaskRecurrence.nextDueDate(after: due, rule: "weekly", now: due, calendar: calendar) == date(2030, 5, 17, 9))
        #expect(TaskRecurrence.nextDueDate(after: due, rule: "monthly", now: due, calendar: calendar) == date(2030, 6, 10, 9))
    }

    @Test func overdueTaskJumpsToTheFirstFutureOccurrence() {
        let due = date(2030, 5, 1, 9)
        let now = date(2030, 5, 10, 12)
        #expect(TaskRecurrence.nextDueDate(after: due, rule: "daily", now: now, calendar: calendar) == date(2030, 5, 11, 9))
        #expect(TaskRecurrence.nextDueDate(after: due, rule: "weekly", now: now, calendar: calendar) == date(2030, 5, 15, 9))
    }

    @Test func monthlyOnThe31stComesBackToThe31stWithinOneCall() {
        let due = date(2030, 1, 31, 9)
        let now = date(2030, 2, 15)
        // Febrero no tiene 31: Calendar lo lleva al 28, pero marzo vuelve al 31.
        #expect(TaskRecurrence.nextDueDate(after: due, rule: "monthly", now: now, calendar: calendar) == date(2030, 2, 28, 9))
        #expect(TaskRecurrence.nextDueDate(after: due, rule: "monthly", now: date(2030, 3, 1), calendar: calendar) == date(2030, 3, 31, 9))
    }
}

/// Completar una tarea repetitiva debe dejar la siguiente repetición pendiente.
@MainActor
struct TaskCompletionTests {

    private func makeContext() -> NSManagedObjectContext {
        let model = PersistenceController.shared.container.managedObjectModel
        return PersistenceController(inMemory: true, model: model).container.viewContext
    }

    private func makeUser(in context: NSManagedObjectContext) -> User {
        let user = User(context: context)
        user.userID = UUID()
        user.username = "Ana"
        user.email = "ana@correo.com"
        return user
    }

    private func makeTask(title: String, due: Date?, rule: String, user: User, in context: NSManagedObjectContext) -> TaskEntity {
        let t = TaskEntity(context: context)
        t.taskID = UUID()
        t.title = title
        t.dueDate = due
        t.recurrenceRule = rule
        t.reminder = false
        t.status = "pending"
        t.createdAt = Date()
        t.updatedAt = Date()
        t.user = user
        return t
    }

    private func allTasks(in context: NSManagedObjectContext) throws -> [TaskEntity] {
        try context.fetch(TaskEntity.fetchRequest())
    }

    @Test func completingADailyTaskCreatesTomorrowsOne() throws {
        let context = makeContext()
        let user = makeUser(in: context)
        let now = Date()
        let due = now.addingTimeInterval(-3600)
        let task = makeTask(title: "Regar", due: due, rule: "daily", user: user, in: context)

        let next = try TaskHelper.complete(task, in: context, now: now)

        #expect(task.status == "completed")
        let created = try #require(next)
        #expect(created.status == "pending")
        #expect(created.title == "Regar")
        #expect(created.recurrenceRule == "daily")
        #expect(created.user == user)
        #expect(created.taskID != task.taskID)
        #expect(try #require(created.dueDate) > now)
        #expect(try allTasks(in: context).count == 2)
    }

    @Test func completingANonRepeatingTaskCreatesNothing() throws {
        let context = makeContext()
        let user = makeUser(in: context)
        let task = makeTask(title: "Podar", due: Date(), rule: "none", user: user, in: context)

        let next = try TaskHelper.complete(task, in: context)

        #expect(next == nil)
        #expect(task.status == "completed")
        #expect(try allTasks(in: context).count == 1)
    }

    @Test func completingTwiceDoesNotDuplicateTheNextOccurrence() throws {
        let context = makeContext()
        let user = makeUser(in: context)
        let now = Date()
        let task = makeTask(title: "Regar", due: now.addingTimeInterval(-3600), rule: "weekly", user: user, in: context)

        try TaskHelper.complete(task, in: context, now: now)
        task.status = "pending" // el usuario la desmarca
        try TaskHelper.complete(task, in: context, now: now)

        #expect(try allTasks(in: context).count == 2)
    }

    @Test func unrelatedTaskWithSameTitleAndDateDoesNotBlockTheSuccessor() throws {
        let context = makeContext()
        let user = makeUser(in: context)
        let now = Date()
        let due = now.addingTimeInterval(-3600)
        let a = makeTask(title: "Regar", due: due, rule: "daily", user: user, in: context)
        let b = makeTask(title: "Regar", due: due, rule: "daily", user: user, in: context)

        let nextA = try TaskHelper.complete(a, in: context, now: now)
        let nextB = try TaskHelper.complete(b, in: context, now: now)

        #expect(nextA != nil)
        #expect(nextB != nil)
        #expect(try allTasks(in: context).count == 4)
    }
}
