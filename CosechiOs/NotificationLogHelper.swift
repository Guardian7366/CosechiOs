// NotificationLogHelper.swift
import Foundation
import CoreData
import CryptoKit
import UserNotifications

/// NotificationLog helper: ahora permite asociar el log a un usuario opcionalmente.
struct NotificationLogHelper {
    /// Registra una notificación en la BD. Si `userID` está presente, intentará vincular el log al User correspondiente.
    static func logNotification(title: String, body: String, type: String, userID: UUID? = nil, context: NSManagedObjectContext) {
        let log = NotificationLog(context: context)
        log.id = UUID()
        log.title = title
        log.body = body
        log.type = type
        log.date = Date()
        // Si añadiste createdAt a la entidad, asegurar su asignación
        if log.responds(to: Selector(("setCreatedAt:"))) {
            log.setValue(Date(), forKey: "createdAt")
        } else {
            log.createdAt = Date()
        }

        // Intentar asociar usuario si userID fue provisto
        if let uid = userID {
            let fr: NSFetchRequest<User> = User.fetchRequest()
            fr.predicate = NSPredicate(format: "userID == %@", uid as CVarArg)
            fr.fetchLimit = 1
            if let user = try? context.fetch(fr).first {
                log.user = user
            }
        }

        do {
            try context.save()
        } catch {
            print("❌ Error saving NotificationLog: \(error.localizedDescription)")
            context.rollback()
        }
    }
}

/// Datos de una notificación ya entregada que interesan para el historial.
struct DeliveredNotification: Equatable {
    let identifier: String
    let title: String
    let body: String
    let category: String
    let date: Date
}

extension NotificationLogHelper {

    /// Identificador estable de la entrada del historial: la misma notificación (mismo identificador y
    /// misma fecha de entrega) siempre da el mismo id, así que se puede registrar varias veces sin duplicar.
    static func logID(identifier: String, date: Date) -> UUID {
        let seed = "\(identifier)|\(Int64(date.timeIntervalSince1970))"
        let b = Array(SHA256.hash(data: Data(seed.utf8)).prefix(16))
        return UUID(uuid: (b[0], b[1], b[2], b[3], b[4], b[5], b[6], b[7],
                           b[8], b[9], b[10], b[11], b[12], b[13], b[14], b[15]))
    }

    /// Tipo que se guarda y se muestra en el historial según la categoría de la notificación.
    static func logType(forCategory category: String) -> String {
        switch category {
        case "task_reminder": return "task"
        case "tips_category": return "tip"
        case "crop_tip": return "crop"
        default: return "other"
        }
    }

    /// Registra en el historial las notificaciones entregadas que aún no están. El usuario se deduce de la
    /// tarea a la que pertenece la notificación (el identificador es el de la tarea, con o sin "_snooze").
    /// Debe llamarse desde la cola de `context`. Devuelve cuántas entradas nuevas creó.
    @discardableResult
    static func recordDelivered(_ items: [DeliveredNotification], context: NSManagedObjectContext) -> Int {
        guard !items.isEmpty else { return 0 }
        let ids = items.map { logID(identifier: $0.identifier, date: $0.date) }

        let existingFetch: NSFetchRequest<NotificationLog> = NotificationLog.fetchRequest()
        existingFetch.predicate = NSPredicate(format: "id IN %@", ids)
        let existing = Set(((try? context.fetch(existingFetch)) ?? []).compactMap { $0.id })

        var created = 0
        var seen = existing
        for (item, id) in zip(items, ids) where !seen.contains(id) {
            seen.insert(id)
            let log = NotificationLog(context: context)
            log.id = id
            log.title = item.title
            log.body = item.body
            log.type = logType(forCategory: item.category)
            log.date = item.date
            log.createdAt = Date()
            log.user = owner(ofNotification: item.identifier, in: context)
            created += 1
        }
        guard created > 0 else { return 0 }
        do {
            try context.save()
        } catch {
            print("❌ Error saving NotificationLog: \(error.localizedDescription)")
            context.rollback()
            return 0
        }
        return created
    }

    private static func owner(ofNotification identifier: String, in context: NSManagedObjectContext) -> User? {
        guard let taskID = UUID(uuidString: identifier.replacingOccurrences(of: "_snooze", with: "")) else { return nil }
        let fr: NSFetchRequest<TaskEntity> = TaskEntity.fetchRequest()
        fr.predicate = NSPredicate(format: "taskID == %@", taskID as CVarArg)
        fr.fetchLimit = 1
        return (try? context.fetch(fr).first)?.user
    }

    static func delivered(from notification: UNNotification) -> DeliveredNotification {
        let content = notification.request.content
        return DeliveredNotification(identifier: notification.request.identifier,
                                     title: content.title,
                                     body: content.body,
                                     category: content.categoryIdentifier,
                                     date: notification.date)
    }

    /// Al abrir la app, pasa al historial lo que ya llegó al centro de notificaciones mientras estaba cerrada.
    static func syncDelivered(context: NSManagedObjectContext) {
        UNUserNotificationCenter.current().getDeliveredNotifications { notifications in
            let items = notifications.map { delivered(from: $0) }
            context.perform { recordDelivered(items, context: context) }
        }
    }
}

