// AccountDeletion.swift
// Borrado de cuenta: la App Store exige poder eliminar la cuenta y sus datos desde la app.

import Foundation
import CoreData

enum AccountDeletion {

    /// Borra la cuenta y todo lo suyo: tareas, diario, colección, progreso de pasos, logros, estadísticas,
    /// configuración e historial de notificaciones, y la contraseña guardada en el llavero.
    /// No toca nada compartido (cultivos, pasos) ni los datos de otras cuentas.
    ///
    /// Se borra todo de forma explícita en vez de confiar en las reglas de borrado del modelo: varias están
    /// al revés (p. ej. borrar un `StepProgress` borra también su `Step`, que es contenido compartido).
    /// Debe llamarse desde la cola de `context`.
    static func delete(_ user: User, context: NSManagedObjectContext) throws {
        let email = user.email

        // Soltar el paso antes de borrar el progreso: la regla "Cascade" de StepProgress.step borraría el paso.
        for progress in (user.stepProgresses as? Set<StepProgress>) ?? [] {
            progress.step = nil
            context.delete(progress)
        }
        // Los recordatorios se cancelan solo después de guardar: si el guardado falla la cuenta sigue
        // existiendo y sus tareas deben seguir avisando.
        var taskIDs: [UUID] = []
        for task in (user.tasks as? Set<TaskEntity>) ?? [] {
            if let id = task.taskID { taskIDs.append(id) }
            context.delete(task)
        }
        for log in (user.progressLogs as? Set<ProgressLog>) ?? [] { context.delete(log) }
        for item in (user.collections as? Set<UserCollection>) ?? [] { context.delete(item) }
        for item in (user.achievements as? Set<UserAchievement>) ?? [] { context.delete(item) }
        for item in (user.notificationLogs as? Set<NotificationLog>) ?? [] { context.delete(item) }
        if let config = user.config { context.delete(config) }
        if let stats = user.stats { context.delete(stats) }
        context.delete(user)

        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }

        // Después de guardar: si el guardado falla, la cuenta sigue existiendo y conserva su contraseña
        // y sus recordatorios.
        taskIDs.forEach { NotificationHelper.cancelNotification(taskID: $0) }
        if let email = email {
            try? KeychainHelper.deletePasswordPayload(email: email)
        }
    }
}
