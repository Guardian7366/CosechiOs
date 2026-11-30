import Foundation
import UserNotifications
import CoreData

class NotificationManager: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationManager()

    private override init() {
        super.init()
    }

    func configure() {
        let center = UNUserNotificationCenter.current()
        center.delegate = self

        // Acciones rápidas
        let completeAction = UNNotificationAction(
            identifier: "COMPLETE_TASK",
            title: NSLocalizedString("notif_action_complete", comment: "Complete"),
            options: [.authenticationRequired]
        )

        let snoozeAction = UNNotificationAction(
            identifier: "SNOOZE_TASK",
            title: NSLocalizedString("notif_action_snooze", comment: "Snooze"),
            options: []
        )

        let viewCropAction = UNNotificationAction(
            identifier: "VIEW_CROP",
            title: NSLocalizedString("notif_action_view_crop", comment: "View crop"),
            options: [.foreground]
        )

        let viewTipsAction = UNNotificationAction(
            identifier: "VIEW_TIPS",
            title: NSLocalizedString("notif_action_view_tips", comment: "View tips"),
            options: [.foreground]
        )

        // Categorías
        let taskCategory = UNNotificationCategory(
            identifier: "task_reminder",
            actions: [completeAction, snoozeAction],
            intentIdentifiers: [],
            options: []
        )

        let cropCategory = UNNotificationCategory(
            identifier: "crop_tip",
            actions: [viewCropAction],
            intentIdentifiers: [],
            options: []
        )

        let tipsCategory = UNNotificationCategory(
            identifier: "tips_category",
            actions: [viewTipsAction],
            intentIdentifiers: [],
            options: []
        )

        center.setNotificationCategories([taskCategory, cropCategory, tipsCategory])
    }

    // MARK: - Delegate
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {

        let id = response.notification.request.identifier

        switch response.actionIdentifier {
        case "COMPLETE_TASK":
            handleCompleteTask(id: id)

        case "SNOOZE_TASK":
            handleSnoozeTask(id: id)

        case "VIEW_CROP":
            print("🔎 Abrir detalle de cultivo \(id)")

        case "VIEW_TIPS":
            print("💡 Abrir sección de tips")

        default:
            break
        }

        completionHandler()
    }

    /// Con la app abierta iOS no muestra nada por defecto: se fuerza el banner y el sonido.
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list, .sound])
    }

    /// El id puede ser el de la tarea o el de su notificación pospuesta ("<uuid>_snooze").
    private func taskUUID(from identifier: String) -> UUID? {
        UUID(uuidString: identifier.replacingOccurrences(of: "_snooze", with: ""))
    }

    private func withTask(id: String, _ body: @escaping (TaskEntity, NSManagedObjectContext) -> Void) {
        guard let uuid = taskUUID(from: id) else { return }
        let context = PersistenceController.shared.container.viewContext
        // El delegado se llama fuera del hilo principal: todo acceso a Core Data va dentro de perform.
        context.perform {
            let fetch: NSFetchRequest<TaskEntity> = TaskEntity.fetchRequest()
            fetch.predicate = NSPredicate(format: "taskID == %@", uuid as CVarArg)
            fetch.fetchLimit = 1
            if let task = try? context.fetch(fetch).first {
                body(task, context)
            }
        }
    }

    private func handleCompleteTask(id: String) {
        withTask(id: id) { task, context in
            TaskHelper.completeTask(task, context: context)
            print("✅ Tarea completada desde notificación: \(task.title ?? "")")
        }
    }

    private func handleSnoozeTask(id: String) {
        withTask(id: id) { task, _ in
            NotificationHelper.snooze(task: task, minutes: 15)
            print("⏰ Tarea pospuesta 15 minutos: \(task.title ?? "")")
        }
    }
}
