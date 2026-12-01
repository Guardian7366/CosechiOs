import Testing
import Foundation
import CoreData
@testable import CosechiOs

struct StoreBackupTests {

    private func makeTempDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("StoreBackupTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    @Test func moveAsideKeepsTheStoreAndItsJournalFiles() throws {
        let dir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = dir.appendingPathComponent("CosechiOsModel.sqlite")
        try Data("db".utf8).write(to: store)
        try Data("wal".utf8).write(to: URL(fileURLWithPath: store.path + "-wal"))
        try Data("shm".utf8).write(to: URL(fileURLWithPath: store.path + "-shm"))

        let backup = try StoreBackup.moveAside(storeURL: store, into: dir.appendingPathComponent("backups"))

        // El original ya no está (la app puede crear una base nueva) y la copia conserva el contenido.
        #expect(!FileManager.default.fileExists(atPath: store.path))
        #expect(try Data(contentsOf: backup.appendingPathComponent("CosechiOsModel.sqlite")) == Data("db".utf8))
        #expect(try Data(contentsOf: backup.appendingPathComponent("CosechiOsModel.sqlite-wal")) == Data("wal".utf8))
        #expect(try Data(contentsOf: backup.appendingPathComponent("CosechiOsModel.sqlite-shm")) == Data("shm".utf8))
    }

    @Test func moveAsideToleratesMissingJournalFiles() throws {
        let dir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = dir.appendingPathComponent("CosechiOsModel.sqlite")
        try Data("db".utf8).write(to: store)

        let backup = try StoreBackup.moveAside(storeURL: store, into: dir.appendingPathComponent("backups"))

        #expect(try FileManager.default.contentsOfDirectory(atPath: backup.path) == ["CosechiOsModel.sqlite"])
    }

    @Test func failedBackupPutsEveryFileBack() throws {
        let dir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = dir.appendingPathComponent("CosechiOsModel.sqlite")
        try Data("db".utf8).write(to: store)
        try Data("wal".utf8).write(to: URL(fileURLWithPath: store.path + "-wal"))

        // La carpeta destino ya trae un "-wal": la base se mueve bien pero mover el -wal falla.
        let now = Date(timeIntervalSince1970: 5_000)
        let root = dir.appendingPathComponent("backups")
        let folder = root.appendingPathComponent(StoreBackup.folderName(for: now))
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("otro".utf8).write(to: folder.appendingPathComponent("CosechiOsModel.sqlite-wal"))

        #expect(throws: (any Error).self) {
            try StoreBackup.moveAside(storeURL: store, into: root, now: now)
        }
        // Nada se perdió: la base volvió a su sitio junto a su -wal, y lo que ya había en la carpeta sigue ahí.
        #expect(try Data(contentsOf: store) == Data("db".utf8))
        #expect(try Data(contentsOf: URL(fileURLWithPath: store.path + "-wal")) == Data("wal".utf8))
        #expect(try Data(contentsOf: folder.appendingPathComponent("CosechiOsModel.sqlite-wal")) == Data("otro".utf8))
        #expect(!FileManager.default.fileExists(atPath: folder.appendingPathComponent("CosechiOsModel.sqlite").path))
    }

    @Test func twoBackupsAtDifferentTimesDoNotCollide() throws {
        let dir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = dir.appendingPathComponent("CosechiOsModel.sqlite")
        let root = dir.appendingPathComponent("backups")

        try Data("1".utf8).write(to: store)
        let first = try StoreBackup.moveAside(storeURL: store, into: root, now: Date(timeIntervalSince1970: 1_000))
        try Data("2".utf8).write(to: store)
        let second = try StoreBackup.moveAside(storeURL: store, into: root, now: Date(timeIntervalSince1970: 2_000))

        #expect(first != second)
        #expect(try Data(contentsOf: first.appendingPathComponent("CosechiOsModel.sqlite")) == Data("1".utf8))
        #expect(try Data(contentsOf: second.appendingPathComponent("CosechiOsModel.sqlite")) == Data("2".utf8))
    }
}

/// El modelo usa el nombre de transformador `NNSecureUnarchiveFromData`: debe existir y las listas
/// de texto deben guardarse y leerse bien (también las guardadas con el archivador antiguo).
@MainActor
struct StringListTransformerTests {

    @Test func modelTransformerNameIsRegistered() {
        StringListTransformer.register()
        #expect(ValueTransformer(forName: StringListTransformer.modelName) != nil)
    }

    @Test func transformerRoundTripsStringLists() throws {
        StringListTransformer.register()
        let transformer = try #require(ValueTransformer(forName: StringListTransformer.modelName))
        let data = try #require(transformer.reverseTransformedValue(["spring", "summer"] as NSArray) as? Data)
        #expect(transformer.transformedValue(data) as? [String] == ["spring", "summer"])
    }

    @Test func transformerReadsListsArchivedWithoutSecureCoding() throws {
        StringListTransformer.register()
        let transformer = try #require(ValueTransformer(forName: StringListTransformer.modelName))
        let legacy = try NSKeyedArchiver.archivedData(withRootObject: ["fall", "winter"] as NSArray, requiringSecureCoding: false)
        #expect(transformer.transformedValue(legacy) as? [String] == ["fall", "winter"])
    }

    @Test func listsSurviveASaveAndReloadInTheStore() throws {
        let model = PersistenceController.shared.container.managedObjectModel
        let context = PersistenceController(inMemory: true, model: model).container.viewContext

        let user = User(context: context)
        user.userID = UUID()
        user.username = "Ana"
        user.email = "ana@correo.com"
        user.preferredCategories = ["category_fruit", "category_herb"] as NSArray
        try context.save()

        context.refresh(user, mergeChanges: false) // fuerza a leerlo de nuevo desde el almacén
        #expect(user.preferredCategories as? [String] == ["category_fruit", "category_herb"])
    }
}
