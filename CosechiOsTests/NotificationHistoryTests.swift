import Testing
import Foundation
import CoreData
@testable import CosechiOs

@MainActor
struct NotificationHistoryTests {

    private func makeContext() -> NSManagedObjectContext {
        let model = PersistenceController.shared.container.managedObjectModel
        return PersistenceController(inMemory: true, model: model).container.viewContext
    }

    private func makeUser(_ name: String, in context: NSManagedObjectContext) -> User {
        let user = User(context: context)
        user.userID = UUID()
        user.username = name
        user.email = "\(name.lowercased())@correo.com"
        return user
    }

    private func makeTask(for user: User, in context: NSManagedObjectContext) -> TaskEntity {
        let t = TaskEntity(context: context)
        t.taskID = UUID()
        t.title = "Regar"
        t.reminder = true
        t.status = "pending"
        t.createdAt = Date()
        t.updatedAt = Date()
        t.user = user
        return t
    }

    private func delivered(_ id: String, at date: Date = Date(timeIntervalSince1970: 1_800_000_000)) -> DeliveredNotification {
        DeliveredNotification(identifier: id, title: "🌱 Regar", body: "Recordatorio", category: "task_reminder", date: date)
    }

    @Test func idIsStableForTheSameNotificationAndDifferentOtherwise() {
        let d = Date(timeIntervalSince1970: 1_800_000_000)
        #expect(NotificationLogHelper.logID(identifier: "a", date: d) == NotificationLogHelper.logID(identifier: "a", date: d))
        #expect(NotificationLogHelper.logID(identifier: "a", date: d) != NotificationLogHelper.logID(identifier: "b", date: d))
        #expect(NotificationLogHelper.logID(identifier: "a", date: d) != NotificationLogHelper.logID(identifier: "a", date: d.addingTimeInterval(60)))
    }

    @Test func typesFollowTheNotificationCategory() {
        #expect(NotificationLogHelper.logType(forCategory: "task_reminder") == "task")
        #expect(NotificationLogHelper.logType(forCategory: "tips_category") == "tip")
        #expect(NotificationLogHelper.logType(forCategory: "crop_tip") == "crop")
        #expect(NotificationLogHelper.logType(forCategory: "") == "other")
    }

    @Test func deliveredNotificationIsLoggedOnceAndLinkedToTheTaskOwner() throws {
        let context = makeContext()
        let ana = makeUser("Ana", in: context)
        let task = makeTask(for: ana, in: context)
        try context.save()

        let item = delivered(task.taskID!.uuidString)
        #expect(NotificationLogHelper.recordDelivered([item], context: context) == 1)
        // Verlo otra vez (abrir la app y además tocar el aviso) no duplica.
        #expect(NotificationLogHelper.recordDelivered([item], context: context) == 0)

        let logs = try context.fetch(NotificationLog.fetchRequest())
        #expect(logs.count == 1)
        #expect(logs.first?.user == ana)
        #expect(logs.first?.type == "task")
        #expect(logs.first?.title == "🌱 Regar")
    }

    @Test func snoozedNotificationBelongsToTheSameTaskOwner() throws {
        let context = makeContext()
        let ana = makeUser("Ana", in: context)
        let task = makeTask(for: ana, in: context)
        try context.save()

        NotificationLogHelper.recordDelivered([delivered(task.taskID!.uuidString + "_snooze")], context: context)

        #expect(try context.fetch(NotificationLog.fetchRequest()).first?.user == ana)
    }

    @Test func notificationWithoutAKnownTaskHasNoOwner() throws {
        let context = makeContext()
        NotificationLogHelper.recordDelivered([delivered("season_tip_xyz")], context: context)
        let logs = try context.fetch(NotificationLog.fetchRequest())
        #expect(logs.count == 1)
        #expect(logs.first?.user == nil)
    }
}

@MainActor
struct UserDataExportTests {

    private func makeContext() -> NSManagedObjectContext {
        let model = PersistenceController.shared.container.managedObjectModel
        return PersistenceController(inMemory: true, model: model).container.viewContext
    }

    private func makeUser(_ name: String, in context: NSManagedObjectContext) -> User {
        let user = User(context: context)
        user.userID = UUID()
        user.username = name
        user.email = "\(name.lowercased())@correo.com"
        user.createdAt = Date()
        return user
    }

    private func addTask(_ title: String, for user: User, in context: NSManagedObjectContext) {
        let t = TaskEntity(context: context)
        t.taskID = UUID()
        t.title = title
        t.reminder = false
        t.status = "pending"
        t.createdAt = Date()
        t.updatedAt = Date()
        t.user = user
    }

    @Test func exportContainsOnlyTheAccountsOwnData() throws {
        let context = makeContext()
        let ana = makeUser("Ana", in: context)
        let bob = makeUser("Bob", in: context)
        addTask("Regar tomates", for: ana, in: context)
        addTask("Podar rosas", for: bob, in: context)
        try context.save()

        let data = try UserDataExport.json(for: ana, displayName: { $0 })
        let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])

        let account = try #require(object["account"] as? [String: Any])
        #expect(account["username"] as? String == "Ana")
        let tasks = try #require(object["tasks"] as? [[String: Any]])
        #expect(tasks.map { $0["title"] as? String } == ["Regar tomates"])
        let text = String(decoding: data, as: UTF8.self)
        #expect(!text.contains("Bob"))
        #expect(!text.contains("Podar rosas"))
    }

    @Test func exportOfAnEmptyAccountIsStillValidJSON() throws {
        let context = makeContext()
        let ana = makeUser("Ana", in: context)
        try context.save()
        let data = try UserDataExport.json(for: ana, displayName: { $0 })
        let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect((object["tasks"] as? [Any])?.isEmpty == true)
        #expect((object["progressLogs"] as? [Any])?.isEmpty == true)
        #expect((object["collection"] as? [Any])?.isEmpty == true)
    }
}
