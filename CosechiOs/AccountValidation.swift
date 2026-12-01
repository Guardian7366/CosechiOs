// AccountValidation.swift
// Reglas de cuentas que comparten el registro y el perfil (lógica sin pantallas, fácil de probar).

import Foundation
import CoreData

enum UsernameError: Error, Equatable {
    case empty
    case taken
}

enum AccountValidation {

    /// Comprobación sencilla de formato: algo@dominio.ext, sin espacios. No pretende cubrir todo el estándar.
    static func isValidEmail(_ raw: String) -> Bool {
        let email = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !email.isEmpty, !email.contains(" ") else { return false }
        let parts = email.split(separator: "@", omittingEmptySubsequences: false)
        guard parts.count == 2, !parts[0].isEmpty else { return false }
        let domain = parts[1].split(separator: ".", omittingEmptySubsequences: false)
        return domain.count >= 2 && domain.allSatisfy { !$0.isEmpty }
    }

    /// Valida un nombre de usuario. `userID` es la cuenta que lo quiere usar (se ignora a sí misma),
    /// para que guardar el perfil sin cambiar el nombre no cuente como "repetido".
    /// Sin esta comprobación, la restricción de unicidad del modelo junto con la política de fusión
    /// sobrescribía en silencio a la otra cuenta.
    /// Debe llamarse desde la cola de `context` (para `viewContext`, el hilo principal).
    static func validateUsername(_ raw: String, for userID: UUID?, context: NSManagedObjectContext) throws -> String {
        let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { throw UsernameError.empty }

        let fr: NSFetchRequest<User> = User.fetchRequest()
        if let userID = userID {
            fr.predicate = NSPredicate(format: "username ==[c] %@ AND userID != %@", name, userID as CVarArg)
        } else {
            fr.predicate = NSPredicate(format: "username ==[c] %@", name)
        }
        fr.fetchLimit = 1
        if try context.count(for: fr) > 0 { throw UsernameError.taken }
        return name
    }
}
