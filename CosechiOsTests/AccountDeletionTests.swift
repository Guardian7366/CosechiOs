import Testing
import Foundation
import CoreData
@testable import CosechiOs

@MainActor
struct AccountDeletionTests {

    private func makeContext() -> NSManagedObjectContext {
        let model = PersistenceController.shared.container.managedObjectModel
        return PersistenceController(inMemory: true, model: model).container.viewContext
    }

    private func count<T: NSManagedObject>(_ type: T.Type, in context: NSManagedObjectContext) throws -> Int {
        try context.count(for: NSFetchRequest<T>(entityName: String(describing: type)))
    }

    private func makeUser(_ name: String, in context: NSManagedObjectContext) -> User {
        let user = User(context: context)
        user.userID = UUID()
        user.username = name
        user.email = "\(name.lowercased())@correo.com"
        return user
    }

    /// Cuenta con datos de todos los tipos que la app guarda; `step` es contenido compartido de un cultivo.
    private func fill(_ user: User, crop: Crop, step: Step, in context: NSManagedObjectContext) {
        let task = TaskEntity(context: context)
        task.taskID = UUID(); task.title = "Regar"; task.reminder = false; task.status = "pending"
        task.createdAt = Date(); task.updatedAt = Date(); task.user = user; task.crop = crop

        let log = ProgressLog(context: context)
        log.progressID = UUID(); log.note = "nota"; log.user = user; log.crop = crop

        let item = UserCollection(context: context)
        item.collectionID = UUID(); item.addedAt = Date(); item.user = user; item.crop = crop

        let progress = StepProgress(context: context)
        progress.progressID = UUID(); progress.isCompleted = true; progress.user = user; progress.step = step

        let config = Config(context: context)
        config.configID = UUID(); config.language = "es"; config.theme = "System"
        config.notificationsEnabled = true; config.user = user

        let stats = UserStats(context: context)
        stats.statsID = UUID(); stats.user = user

        let achievement = UserAchievement(context: context)
        achievement.achievementID = UUID(); achievement.type = "first_task"; achievement.user = user

        let notif = NotificationLog(context: context)
        notif.id = UUID(); notif.title = "aviso"; notif.user = user
    }

    private func makeCrop(in context: NSManagedObjectContext) -> (Crop, Step) {
        let crop = Crop(context: context)
        crop.cropID = UUID(); crop.name = "crop_tomato_name"; crop.difficulty = "difficulty_easy"; crop.createdAt = Date()
        let step = Step(context: context)
        step.stepID = UUID(); step.title = "step_germination"; step.crop = crop
        return (crop, step)
    }

    @Test func deletingAnAccountRemovesItsDataAndKeepsEverythingElse() throws {
        let context = makeContext()
        let (crop, step) = makeCrop(in: context)
        let ana = makeUser("Ana", in: context)
        let bob = makeUser("Bob", in: context)
        fill(ana, crop: crop, step: step, in: context)
        fill(bob, crop: crop, step: step, in: context)
        try context.save()

        try AccountDeletion.delete(ana, context: context)

        // Bob conserva todo lo suyo.
        #expect(try count(User.self, in: context) == 1)
        #expect(try count(TaskEntity.self, in: context) == 1)
        #expect(try count(ProgressLog.self, in: context) == 1)
        #expect(try count(UserCollection.self, in: context) == 1)
        #expect(try count(StepProgress.self, in: context) == 1)
        #expect(try count(Config.self, in: context) == 1)
        #expect(try count(UserStats.self, in: context) == 1)
        #expect(try count(UserAchievement.self, in: context) == 1)
        #expect(try count(NotificationLog.self, in: context) == 1)
        #expect(bob.username == "Bob")
        // El contenido compartido sigue ahí (borrar el progreso de Ana no debe borrar el paso del cultivo).
        #expect(try count(Crop.self, in: context) == 1)
        #expect(try count(Step.self, in: context) == 1)
    }

    @Test func deletingTheLastAccountLeavesNoUserDataButKeepsCrops() throws {
        let context = makeContext()
        let (crop, step) = makeCrop(in: context)
        let ana = makeUser("Ana", in: context)
        fill(ana, crop: crop, step: step, in: context)
        try context.save()

        try AccountDeletion.delete(ana, context: context)

        #expect(try count(User.self, in: context) == 0)
        #expect(try count(TaskEntity.self, in: context) == 0)
        #expect(try count(ProgressLog.self, in: context) == 0)
        #expect(try count(UserCollection.self, in: context) == 0)
        #expect(try count(StepProgress.self, in: context) == 0)
        #expect(try count(Config.self, in: context) == 0)
        #expect(try count(UserStats.self, in: context) == 0)
        #expect(try count(UserAchievement.self, in: context) == 0)
        #expect(try count(NotificationLog.self, in: context) == 0)
        #expect(try count(Crop.self, in: context) == 1)
        #expect(try count(Step.self, in: context) == 1)
    }
}
