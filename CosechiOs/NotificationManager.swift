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
            title: LocalizationHelper.shared.localized("notif_action_complete"),
            options: [.authenticationRequired]
        )

        let snoozeAction = UNNotificationAction(
            identifier: "SNOOZE_TASK",
            title: LocalizationHelper.shared.localized("notif_action_snooze"),
            options: []
        )

        let viewCropAction = UNNotificationAction(
            identifier: "VIEW_CROP",
            title: LocalizationHelper.shared.localized("notif_action_view_crop"),
            options: [.foreground]
        )

        let viewTipsAction = UNNotificationAction(
            identifier: "VIEW_TIPS",
            title: LocalizationHelper.shared.localized("notif_action_view_tips"),
            options: [.foreground]
        )

        // Categorías
        let taskCategory = UNNotificationCategory(
            identifier: "task_reminder",
            actions: [completeAction, snoozeAction],
            intentIdentifiers: [],
            options: [.customDismissAction] // para registrar en el historial lo que se descarta sin abrir la app
        )

        let cropCategory = UNNotificationCategory(
            identifier: "crop_tip",
            actions: [viewCropAction],
            intentIdentifiers: [],
            options: [.customDismissAction] // para registrar en el historial lo que se descarta sin abrir la app
        )

        let tipsCategory = UNNotificationCategory(
            identifier: "tips_category",
            actions: [viewTipsAction],
            intentIdentifiers: [],
            options: [.customDismissAction] // para registrar en el historial lo que se descarta sin abrir la app
        )

        center.setNotificationCategories([taskCategory, cropCategory, tipsCategory])
    }

    // MARK: - Delegate
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {

        let id = response.notification.request.identifier

        // iOS puede suspender la app en cuanto se llama a completionHandler: solo se llama
        // cuando la acción ya terminó de guardarse / programarse (y el historial, anotado).
        switch response.actionIdentifier {
        case "COMPLETE_TASK":
            recordInHistory(response.notification)
            handleCompleteTask(id: id, done: completionHandler)

        case "SNOOZE_TASK":
            recordInHistory(response.notification)
            handleSnoozeTask(id: id, done: completionHandler)

        case "VIEW_CROP":
            print("🔎 Abrir detalle de cultivo \(id)")
            recordInHistory(response.notification, then: completionHandler)

        case "VIEW_TIPS":
            print("💡 Abrir sección de tips")
            recordInHistory(response.notification, then: completionHandler)

        default:
            // Tocar el aviso (abre la pestaña de tareas) o descartarlo (UNNotificationDismissActionIdentifier).
            if response.actionIdentifier == UNNotificationDefaultActionIdentifier {
                DispatchQueue.main.async {
                    // Queda pendiente hasta que haya sesión (con la app cerrada la sesión tarda en restaurarse).
                    NotificationManager.pendingOpenTasks = true
                    NotificationCenter.default.post(name: .openTasksFromNotification, object: nil)
                }
            }
            recordInHistory(response.notification, then: completionHandler)
        }
    }

    /// Con la app abierta iOS no muestra nada por defecto: se fuerza el banner y el sonido.
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        recordInHistory(notification)
        completionHandler([.banner, .list, .sound])
    }

    /// Guarda la notificación en el historial (sin duplicar si ya estaba).
    private func recordInHistory(_ notification: UNNotification, then done: (() -> Void)? = nil) {
        let item = NotificationLogHelper.delivered(from: notification)
        let context = PersistenceController.shared.container.viewContext
        context.perform {
            NotificationLogHelper.recordDelivered([item], context: context)
            done?()
        }
    }

    /// El id puede ser el de la tarea o el de su notificación pospuesta ("<uuid>_snooze").
    private func taskUUID(from identifier: String) -> UUID? {
        UUID(uuidString: identifier.replacingOccurrences(of: "_snooze", with: ""))
    }

    private func withTask(id: String,
                          done: @escaping () -> Void,
                          _ body: @escaping (TaskEntity, NSManagedObjectContext, @escaping () -> Void) -> Void) {
        guard let uuid = taskUUID(from: id) else { done(); return }
        let context = PersistenceController.shared.container.viewContext
        // El delegado se llama fuera del hilo principal: todo acceso a Core Data va dentro de perform.
        context.perform {
            let fetch: NSFetchRequest<TaskEntity> = TaskEntity.fetchRequest()
            fetch.predicate = NSPredicate(format: "taskID == %@", uuid as CVarArg)
            fetch.fetchLimit = 1
            if let task = try? context.fetch(fetch).first {
                body(task, context, done)
            } else {
                done()
            }
        }
    }

    private func handleCompleteTask(id: String, done: @escaping () -> Void) {
        withTask(id: id, done: done) { task, context, finish in
            // La variante con objectID avisa cuando el guardado terminó.
            TaskHelper.completeTask(task.objectID, context: context, completion: finish)
        }
    }

    private func handleSnoozeTask(id: String, done: @escaping () -> Void) {
        withTask(id: id, done: done) { task, _, finish in
            NotificationHelper.snooze(task: task, minutes: 15, completion: finish)
        }
    }
}

extension NotificationManager {
    /// Solo se usa desde el hilo principal.
    static var pendingOpenTasks = false
}

extension Notification.Name {
    /// Se publica cuando el usuario toca un aviso de tarea; la app responde abriendo la pestaña de tareas.
    static let openTasksFromNotification = Notification.Name("openTasksFromNotification")
}
