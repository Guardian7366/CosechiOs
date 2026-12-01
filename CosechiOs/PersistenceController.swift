import Foundation
import CoreData
import UIKit

final class PersistenceController {
    static let shared = PersistenceController()

    let container: NSPersistentContainer

    /// - Parameter model: modelo ya cargado. Las pruebas reutilizan el de `shared` para no
    ///   registrar dos veces las mismas clases de Core Data.
    init(inMemory: Bool = false, model: NSManagedObjectModel? = nil) {
        StringListTransformer.register() // antes de cargar el almacén
        if let model = model {
            container = NSPersistentContainer(name: "CosechiOsModel", managedObjectModel: model)
        } else {
            container = NSPersistentContainer(name: "CosechiOsModel")
        }

        // Si pedimos inMemory (para tests) sustituimos la descripción por una en memoria
        if inMemory {
            let desc = NSPersistentStoreDescription()
            desc.type = NSInMemoryStoreType
            container.persistentStoreDescriptions = [desc]
        }

        // Opciones de migración ligera + history tracking
        container.persistentStoreDescriptions.forEach { desc in
            // Migración automática (lightweight)
            desc.setOption(true as NSNumber, forKey: NSMigratePersistentStoresAutomaticallyOption)
            desc.setOption(true as NSNumber, forKey: NSInferMappingModelAutomaticallyOption)

            // History tracking
            desc.setOption(true as NSNumber, forKey: NSPersistentHistoryTrackingKey)

            // WAL journal mode -> tiene que ser diccionario
            desc.setOption(["journal_mode": "WAL"] as NSDictionary, forKey: NSSQLitePragmasOption)
        }

        // Cargar stores
        container.loadPersistentStores { [container] storeDescription, error in
            if let error = error as NSError? {
                print("❌ Error cargando persistent store: \(error), \(error.userInfo)")
                // Si la base no se puede abrir (p. ej. esquema incompatible) NO se borra: se aparta el
                // archivo en una carpeta de respaldo y se crea una base nueva, y la app avisa al usuario.
                guard let url = storeDescription.url, storeDescription.type != NSInMemoryStoreType else {
                    fatalError("❌ Error cargando persistent store: \(error)")
                }
                do {
                    let backup = try StoreBackup.moveAside(storeURL: url, into: StoreBackup.defaultRoot)
                    print("🗄️ Base de datos respaldada en \(backup.path)")
                    UserDefaults.standard.set(true, forKey: StoreBackup.noticeKey)
                    container.loadPersistentStores { _, retryError in
                        if let retryError = retryError {
                            fatalError("❌ No se pudo recrear el persistent store: \(retryError)")
                        }
                        print("♻️ Persistent store recreado tras un error de carga")
                    }
                } catch {
                    fatalError("❌ No se pudo respaldar el persistent store: \(error)")
                }
            } else {
                print("✅ Loaded persistent store: \(storeDescription.url?.lastPathComponent ?? storeDescription.type)")
            }
        }

        // Merge automático y políticas para evitar conflictos
        container.viewContext.automaticallyMergesChangesFromParent = true
        container.viewContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
        container.viewContext.shouldDeleteInaccessibleFaults = true

        // Observador opcional
        NotificationCenter.default.addObserver(self,
                                               selector: #selector(contextDidSavePrivateContext(_:)),
                                               name: .NSManagedObjectContextDidSave,
                                               object: nil)
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    // MARK: - Background context factory
    func newBackgroundContext() -> NSManagedObjectContext {
        let ctx = container.newBackgroundContext()
        ctx.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
        ctx.automaticallyMergesChangesFromParent = true
        return ctx
    }

    func performBackgroundTask(_ block: @escaping (NSManagedObjectContext) -> Void) {
        container.performBackgroundTask { ctx in
            ctx.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
            block(ctx)
            if ctx.hasChanges {
                do {
                    try ctx.save()
                } catch {
                    print("⚠️ Error saving background context: \(error.localizedDescription)")
                    ctx.rollback()
                }
            }
        }
    }

    // MARK: - Save helper
    func saveContext(_ context: NSManagedObjectContext) throws {
        if context.hasChanges {
            try context.save()
        }
    }

    // Listener opcional
    @objc private func contextDidSavePrivateContext(_ note: Notification) {
        guard let ctx = note.object as? NSManagedObjectContext else { return }
        if ctx !== container.viewContext {
            // Debug: podrías mergear si lo deseas
        }
    }
}
