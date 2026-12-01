import Foundation
import UserNotifications
import CoreData

/// NotificationHelper avanzado:
/// - Recordatorios de tareas con recurrencia
/// - Recordatorios de cultivos (riego, fertilización, cosecha)
/// - Reprogramación masiva
/// - Mini API local para tips dinámicos
struct NotificationHelper {

    // MARK: - Tareas

    /// Identificador de la notificación "posponer" de una tarea (separada de la original).
    static func snoozeIdentifier(for taskID: UUID) -> String { taskID.uuidString + "_snooze" }

    static func cancelNotification(for task: TaskEntity) {
        guard let taskID = task.taskID else { return }
        cancelNotification(taskID: taskID)
    }

    static func cancelNotification(taskID: UUID) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(
            withIdentifiers: [taskID.uuidString, snoozeIdentifier(for: taskID)]
        )
    }

    /// Cancela todo lo pendiente y retira lo ya entregado (al cerrar sesión, para que los
    /// recordatorios de una cuenta no lleguen a quien use el dispositivo después).
    static func cancelAllNotifications() {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        center.removeAllDeliveredNotifications()
    }

    /// Fecha a la que debe sonar el recordatorio: `dueDate` menos `relativeDays` días,
    /// conservando la hora y los minutos elegidos (antes se perdían y sonaba a medianoche).
    static func reminderDate(dueDate: Date, relativeDays: Int, calendar: Calendar = .current) -> Date {
        guard relativeDays > 0,
              let shifted = calendar.date(byAdding: .day, value: -relativeDays, to: dueDate) else {
            return dueDate
        }
        return shifted
    }

    /// Un recordatorio de una sola vez en el pasado nunca sonaría: no se programa.
    static func shouldSchedule(fireDate: Date, recurrence: String, now: Date = Date()) -> Bool {
        if recurrence == "daily" || recurrence == "weekly" || recurrence == "monthly" { return true }
        return fireDate > now
    }

    /// Respeta los interruptores del perfil (notificaciones activadas y recordar tareas).
    static func tasksNotificationsAllowed(for task: TaskEntity) -> Bool {
        guard let cfg = task.user?.config else { return true }
        return cfg.notificationsEnabled && cfg.notifyTasks
    }

    private static func makeTaskContent(for task: TaskEntity) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = "🌱 \(task.title ?? "")"
        if let details = task.details, !details.isEmpty {
            content.body = details
        } else {
            content.body = LocalizationHelper.shared.localized("task_reminder_body")
        }
        content.sound = .default
        content.categoryIdentifier = "task_reminder" // importante para acciones rápidas
        return content
    }

    static func scheduleNotification(for task: TaskEntity) {
        guard let taskID = task.taskID,
              task.title != nil,
              let dueDate = task.dueDate else {
            return
        }
        let id = taskID.uuidString

        // Siempre se parte de limpio para no dejar recordatorios viejos.
        cancelNotification(for: task)

        guard task.reminder,
              task.status != "completed",
              tasksNotificationsAllowed(for: task) else { return }

        let rule = task.recurrenceRule ?? "none"
        let fireDate = reminderDate(dueDate: dueDate, relativeDays: Int(task.relativeDays))
        guard shouldSchedule(fireDate: fireDate, recurrence: rule) else { return }

        let content = makeTaskContent(for: task)
        let calendar = Calendar.current
        let comps: DateComponents
        let repeats: Bool

        switch rule {
        case "daily":
            comps = calendar.dateComponents([.hour, .minute], from: fireDate)
            repeats = true
        case "weekly":
            comps = calendar.dateComponents([.weekday, .hour, .minute], from: fireDate)
            repeats = true
        case "monthly":
            comps = calendar.dateComponents([.day, .hour, .minute], from: fireDate)
            repeats = true
        default:
            comps = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
            repeats = false
        }

        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: repeats)
        let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request) { error in
            if let error = error {
                print("❌ Error scheduling notification \(id): \(error.localizedDescription)")
            } else {
                print("✅ Task notification scheduled \(id) rule=\(rule) date=\(fireDate)")
            }
        }
    }

    static func reschedule(for task: TaskEntity) {
        cancelNotification(for: task)
        scheduleNotification(for: task)
    }

    /// Pospone el recordatorio sin tocar la fecha de vencimiento ni la recurrencia de la tarea.
    static func snooze(task: TaskEntity, minutes: Int = 15, completion: (() -> Void)? = nil) {
        guard let taskID = task.taskID else { completion?(); return }
        let content = makeTaskContent(for: task)
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: TimeInterval(minutes * 60), repeats: false)
        let request = UNNotificationRequest(identifier: snoozeIdentifier(for: taskID), content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request) { error in
            if let error = error {
                print("❌ Error snoozing task: \(error.localizedDescription)")
            }
            completion?()
        }
    }

    // MARK: - Cultivos

    static func scheduleCropNotification(crop: Crop, type: String, daysOffset: Int = 0) {
        guard let cid = crop.cropID else { return }

        var targetDate = Calendar.current.startOfDay(for: Date())
        if let date = Calendar.current.date(byAdding: .day, value: daysOffset, to: targetDate) {
            targetDate = date
        }

        let content = UNMutableNotificationContent()
        switch type {
        case "watering":
            content.title = "💧 \(crop.name ?? "Cultivo")"
            content.body = LocalizationHelper.shared.localized("crop_reminder_watering")
        case "fertilize":
            content.title = "🌿 \(crop.name ?? "Cultivo")"
            content.body = LocalizationHelper.shared.localized("crop_reminder_fertilize")
        case "harvest":
            content.title = "🍓 \(crop.name ?? "Cultivo")"
            content.body = LocalizationHelper.shared.localized("crop_reminder_harvest")
        default:
            content.title = "🌱 \(crop.name ?? "Cultivo")"
            content.body = LocalizationHelper.shared.localized("crop_reminder_generic")
        }

        content.sound = .default
        content.categoryIdentifier = "crop_tip"

        let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: targetDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)

        let request = UNNotificationRequest(identifier: cid.uuidString + "_" + type, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request) { error in
            if let error = error {
                print("❌ Error scheduling crop notification: \(error.localizedDescription)")
            } else {
                print("✅ Crop notification scheduled for \(crop.name ?? "") type=\(type)")
            }
        }
    }

    // MARK: - Reprogramación masiva

    /// Reprograma (o cancela, según el perfil y el estado de cada tarea) las notificaciones del usuario.
    static func rescheduleAll(forUser user: User, context: NSManagedObjectContext) {
        let fetch: NSFetchRequest<TaskEntity> = TaskEntity.fetchRequest()
        fetch.predicate = NSPredicate(format: "user == %@", user)
        if let tasks = try? context.fetch(fetch) {
            for task in tasks {
                scheduleNotification(for: task) // cancela primero y respeta reminder/estado/perfil
            }
        }
        print("🔄 Rescheduled all notifications for user \(user.username ?? "")")
    }

    // MARK: - Mini API Local

    static func scheduleSeasonalTip(for crop: Crop) {
        guard let name = crop.name else { return }

        let content = UNMutableNotificationContent()
        content.title = "🌞 Tip de temporada"
        content.body = String(format: LocalizationHelper.shared.localized("crop_season_tip"), name)
        content.sound = .default
        content.categoryIdentifier = "tips_category"

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 15, repeats: false)
        let request = UNNotificationRequest(identifier: "season_tip_" + (crop.cropID?.uuidString ?? ""), content: content, trigger: trigger)

        UNUserNotificationCenter.current().add(request) { error in
            if let error = error {
                print("❌ Error scheduling seasonal tip: \(error.localizedDescription)")
            } else {
                print("✅ Seasonal tip scheduled for \(name)")
            }
        }
    }
}
