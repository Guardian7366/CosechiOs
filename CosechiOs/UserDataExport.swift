// UserDataExport.swift
// "Exportar datos" del Perfil: un archivo JSON con los datos de la cuenta con sesión abierta
// (nunca los de otras cuentas). No incluye contraseña ni fotos.

import SwiftUI
import CoreData
import UniformTypeIdentifiers

enum UserDataExport {

    /// `displayName` convierte las claves de idioma guardadas en la base (`crop_tomato_name`) en texto legible.
    static func json(for user: User,
                     displayName: (String) -> String = { LocalizationHelper.shared.localized($0) }) throws -> Data {
        let iso = ISO8601DateFormatter()
        func date(_ d: Date?) -> Any {
            guard let d = d else { return NSNull() }
            return iso.string(from: d)
        }
        func text(_ s: String?) -> Any {
            guard let s = s else { return NSNull() }
            return s
        }
        func name(_ crop: Crop?) -> Any {
            guard let key = crop?.name else { return NSNull() }
            return displayName(key)
        }

        let tasks = ((user.tasks as? Set<TaskEntity>) ?? []).sorted { ($0.dueDate ?? .distantPast) < ($1.dueDate ?? .distantPast) }
        let logs = ((user.progressLogs as? Set<ProgressLog>) ?? []).sorted { ($0.date ?? .distantPast) < ($1.date ?? .distantPast) }
        let collections = ((user.collections as? Set<UserCollection>) ?? []).sorted { ($0.addedAt ?? .distantPast) < ($1.addedAt ?? .distantPast) }

        let payload: [String: Any] = [
            "exportedAt": iso.string(from: Date()),
            "account": [
                "username": text(user.username),
                "email": text(user.email),
                "createdAt": date(user.createdAt)
            ],
            "tasks": tasks.map { t -> [String: Any] in
                ["title": text(t.title), "details": text(t.details), "dueDate": date(t.dueDate),
                 "status": text(t.status), "repeat": text(t.recurrenceRule), "reminder": t.reminder,
                 "crop": name(t.crop)]
            },
            "progressLogs": logs.map { l -> [String: Any] in
                ["date": date(l.date), "category": text(l.category.map { displayName(ProgressCategory.normalizedKey($0)) }), "note": text(l.note),
                 "crop": name(l.crop)]
            },
            "collection": collections.map { c -> [String: Any] in
                ["crop": name(c.crop), "addedAt": date(c.addedAt), "sowingDate": date(c.sowingDate), "notes": text(c.notes)]
            }
        ]
        return try JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys])
    }
}

/// Documento para el selector de "Guardar en Archivos".
struct JSONFileDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        guard let contents = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        data = contents
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
