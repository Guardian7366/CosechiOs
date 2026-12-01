// StoreSafety.swift
// Piezas de Core Data que no dependen de pantallas: transformador de listas de texto y respaldo del
// archivo de base de datos antes de reiniciarlo.

import Foundation
import CoreData

/// Transformador de las listas de texto (`Crop.recommendedSeasons`, `User.preferredCategories`).
///
/// El modelo las declara con el nombre `NNSecureUnarchiveFromData` (con doble N: es un error de
/// escritura de `NSSecureUnarchiveFromData`) y nadie lo registraba. Cambiar el nombre en el modelo
/// obligaría a migrar la base de cada instalación, así que en su lugar se registra este transformador
/// con ese nombre: el modelo no cambia y el nombre pasa a existir.
@objc(StringListTransformer)
final class StringListTransformer: NSSecureUnarchiveFromDataTransformer {

    /// Nombre (con el error de escritura) que usa el modelo.
    static let modelName = NSValueTransformerName("NNSecureUnarchiveFromData")

    override class var allowedTopLevelClasses: [AnyClass] { [NSArray.self, NSString.self] }

    private static let registration: Void = {
        ValueTransformer.setValueTransformer(StringListTransformer(), forName: modelName)
    }()

    /// Debe llamarse antes de cargar el almacén. Es seguro llamarla varias veces.
    static func register() { _ = registration }
}

enum StoreBackup {

    /// Clave de `UserDefaults` que marca que el almacén se reinició y el usuario aún no lo ha visto.
    static let noticeKey = "storeResetNoticePending"

    static func folderName(for date: Date) -> String {
        "store-" + ISO8601DateFormatter().string(from: date).replacingOccurrences(of: ":", with: "-")
    }

    /// Mueve el archivo de la base (y sus `-wal` y `-shm`) a `<root>/store-<fecha>/` en vez de borrarlos,
    /// para que los datos del usuario se puedan recuperar. Devuelve la carpeta del respaldo.
    @discardableResult
    static func moveAside(storeURL: URL, into root: URL, now: Date = Date(), fileManager: FileManager = .default) throws -> URL {
        let folder = root.appendingPathComponent(folderName(for: now), isDirectory: true)
        let createdFolder = !fileManager.fileExists(atPath: folder.path)
        try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
        // Si un movimiento falla, se devuelven los ya hechos: un respaldo a medias (la base sin su -wal)
        // no sería recuperable, y la app no debe seguir adelante creando una base nueva encima.
        var moved: [(from: URL, to: URL)] = []
        do {
            for suffix in ["", "-wal", "-shm"] {
                let source = URL(fileURLWithPath: storeURL.path + suffix)
                guard fileManager.fileExists(atPath: source.path) else { continue }
                let destination = folder.appendingPathComponent(source.lastPathComponent)
                try fileManager.moveItem(at: source, to: destination)
                moved.append((source, destination))
            }
        } catch {
            for item in moved.reversed() { try? fileManager.moveItem(at: item.to, to: item.from) }
            if createdFolder { try? fileManager.removeItem(at: folder) }
            throw error
        }
        return folder
    }

    /// Carpeta de respaldos dentro de Application Support.
    static var defaultRoot: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("StoreBackups", isDirectory: true)
    }
}
