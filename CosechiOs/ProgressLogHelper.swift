import Foundation
import CoreData
import UIKit

struct ProgressLogHelper {
    /// Crear una nueva entrada de progreso
    static func addLog(for crop: Crop, user: User, note: String?, image: UIImage?, category: String?, context: NSManagedObjectContext) {
        let log = ProgressLog(context: context)
        log.progressID = UUID()
        log.date = Date()
        log.note = note
        log.category = category
        if let img = image, let data = img.resizeTo(maxDimension: 1600).jpegData(compressionQuality: 0.8) {
            log.imageData = data
        }
        log.crop = crop
        log.user = user
        
        try? context.save()
    }
    
    /// Editar log existente
    static func editLog(_ log: ProgressLog, note: String?, image: UIImage?, category: String?, context: NSManagedObjectContext) {
        log.note = note
        log.category = category
        // La fecha de la entrada no cambia al editarla: es cuándo ocurrió, y las estadísticas por fecha la usan.
        if let img = image, let data = img.resizeTo(maxDimension: 1600).jpegData(compressionQuality: 0.8) {
            log.imageData = data
        } else {
            log.imageData = nil
        }
        try? context.save()
    }
    
    /// Obtener logs de un cultivo
    static func fetchLogs(for crop: Crop, userID: UUID, context: NSManagedObjectContext) -> [ProgressLog] {
            let fr: NSFetchRequest<ProgressLog> = ProgressLog.fetchRequest()
            fr.predicate = NSPredicate(format: "crop == %@ AND user.userID == %@", crop, userID as CVarArg)
            fr.sortDescriptors = [NSSortDescriptor(key: "date", ascending: false)]
            return (try? context.fetch(fr)) ?? []
        }
    
    /// Eliminar log (safe): primero nullifica relaciones para evitar cascadas accidentales
    static func deleteLog(_ log: ProgressLog, context: NSManagedObjectContext) {
        // Nullificar relaciones de forma explícita
        log.crop = nil
        log.user = nil
        
        context.delete(log)
        try? context.save()
    }
}

