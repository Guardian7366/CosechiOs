import Foundation
import CoreData

@MainActor
final class AuthViewModel: ObservableObject {
    @Published var isAuthenticated = false
    @Published var currentUserID: UUID?

    private let viewContext: NSManagedObjectContext

    init(context: NSManagedObjectContext = PersistenceController.shared.container.viewContext) {
        self.viewContext = context
    }

    enum AuthError: LocalizedError {
        case emailTaken
        case usernameTaken
        case emptyField
        case invalidCredentials
        case invalidEmail
        case passwordTooShort
        case unknown(Error)
        var errorDescription: String? {
            switch self {
            case .emailTaken: return LocalizationHelper.shared.localized("error_email_taken")
            case .usernameTaken: return LocalizationHelper.shared.localized("error_username_taken")
            case .emptyField: return LocalizationHelper.shared.localized("error_empty_field")
            case .invalidCredentials: return LocalizationHelper.shared.localized("error_invalid_credentials")
            case .invalidEmail: return LocalizationHelper.shared.localized("error_invalid_email")
            case .passwordTooShort: return LocalizationHelper.shared.localized("error_password_short")
            case .unknown(let e): return e.localizedDescription
            }
        }
    }

    func register(username rawUsername: String, email rawEmail: String, password: String) async throws {
        let username = rawUsername.trimmingCharacters(in: .whitespacesAndNewlines)
        let email = rawEmail.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !username.isEmpty, !email.isEmpty else { throw AuthError.emptyField }
        guard AccountValidation.isValidEmail(email) else { throw AuthError.invalidEmail }
        guard password.count >= 8 else { throw AuthError.passwordTooShort }

        let fr: NSFetchRequest<NSManagedObject> = NSFetchRequest(entityName: "User")
        fr.predicate = NSPredicate(format: "email ==[c] %@", email.lowercased())
        let found = try viewContext.fetch(fr)
        guard found.isEmpty else { throw AuthError.emailTaken }

        // Rechazar nombre de usuario duplicado (sin distinguir mayúsculas).
        // Sin esta validación, la restricción de unicidad del modelo combinada con
        // la política de fusión sobrescribía silenciosamente la cuenta existente.
        let ufr: NSFetchRequest<NSManagedObject> = NSFetchRequest(entityName: "User")
        ufr.predicate = NSPredicate(format: "username ==[c] %@", username)
        ufr.fetchLimit = 1
        guard try viewContext.fetch(ufr).isEmpty else { throw AuthError.usernameTaken }

        // Crear User
        let userEntity = NSEntityDescription.entity(forEntityName: "User", in: viewContext)!
        let user = NSManagedObject(entity: userEntity, insertInto: viewContext)
        let userID = UUID()
        user.setValue(userID, forKey: "userID")
        user.setValue(username, forKey: "username")
        user.setValue(email.lowercased(), forKey: "email")
        user.setValue(Date(), forKey: "createdAt")
        user.setValue(Date(), forKey: "updatedAt")

        do {
            try viewContext.save()

            // Guardar hash+salt en Keychain (no sincronizable)
            let salt = randomSalt()
            let hash = PasswordHasher.hash(password: password, salt: salt)
            try KeychainHelper.savePasswordPayload(email: email.lowercased(), passwordHash: hash, salt: salt, synchronizable: false)
        } catch {
            // No dejar una cuenta a medias si algo falla
            viewContext.delete(user)
            try? viewContext.save()
            throw error
        }

        self.currentUserID = userID
        self.isAuthenticated = true
    }

    func login(email rawEmail: String, password: String) async throws {
        let email = rawEmail.trimmingCharacters(in: .whitespacesAndNewlines)
        // Buscar user
        let fr: NSFetchRequest<NSManagedObject> = NSFetchRequest(entityName: "User")
        fr.predicate = NSPredicate(format: "email ==[c] %@", email.lowercased())
        let users = try viewContext.fetch(fr)
        guard let user = users.first else { throw AuthError.invalidCredentials }

        // Leer keychain
        // El llavero guarda la cuenta con el correo en minúsculas: antes se buscaba tal como se escribió,
        // así que "Ana@Correo.com" no podía entrar.
        let account = email.lowercased()
        do {
            let payload = try KeychainHelper.readPasswordPayload(email: account, synchronizable: false)
            guard PasswordHasher.verify(password: password, salt: payload.salt, stored: payload.hash) else {
                throw AuthError.invalidCredentials
            }
            // Actualiza hashes antiguos (SHA-256 simple) a PBKDF2 sin pedir nada al usuario.
            if PasswordHasher.isLegacy(payload.hash) {
                let salt = randomSalt()
                try? KeychainHelper.savePasswordPayload(email: account,
                                                         passwordHash: PasswordHasher.hash(password: password, salt: salt),
                                                         salt: salt, synchronizable: false)
            }

            self.currentUserID = user.value(forKey: "userID") as? UUID
            self.isAuthenticated = true
        } catch {
            throw AuthError.invalidCredentials
        }
    }

    func logout() {
        self.currentUserID = nil
        self.isAuthenticated = false
    }
}

