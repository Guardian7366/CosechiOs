import Testing
import Foundation
import CoreData
@testable import CosechiOs

/// Reglas de cuentas y sesión. Usan un almacén Core Data en memoria que reutiliza el modelo de la app.
@MainActor
struct AccountTests {

    private func makeContext() -> NSManagedObjectContext {
        let model = PersistenceController.shared.container.managedObjectModel
        return PersistenceController(inMemory: true, model: model).container.viewContext
    }

    @discardableResult
    private func addUser(_ name: String, email: String, in context: NSManagedObjectContext) throws -> UUID {
        let user = User(context: context)
        let id = UUID()
        user.userID = id
        user.username = name
        user.email = email
        try context.save()
        return id
    }

    // MARK: - Correo

    @Test func emailFormatAcceptsNormalAddresses() {
        #expect(AccountValidation.isValidEmail("ana@correo.com"))
        #expect(AccountValidation.isValidEmail("  ana.lopez@mail.example.mx "))
    }

    @Test func emailFormatRejectsMalformedAddresses() {
        for bad in ["", "ana", "ana@", "@correo.com", "ana@correo", "ana@correo.", "ana@@correo.com", "a na@correo.com"] {
            #expect(!AccountValidation.isValidEmail(bad), "debería rechazar \(bad)")
        }
    }

    // MARK: - Nombre de usuario

    @Test func usernameRejectsEmpty() throws {
        let context = makeContext()
        #expect(throws: UsernameError.empty) {
            try AccountValidation.validateUsername("   ", for: nil, context: context)
        }
    }

    @Test func usernameRejectsNameUsedByAnotherAccountIgnoringCase() throws {
        let context = makeContext()
        try addUser("Ana", email: "ana@correo.com", in: context)
        let bobID = try addUser("Bob", email: "bob@correo.com", in: context)
        #expect(throws: UsernameError.taken) {
            try AccountValidation.validateUsername("  ana ", for: bobID, context: context)
        }
    }

    @Test func usernameAllowsKeepingOwnNameAndFreeNames() throws {
        let context = makeContext()
        let anaID = try addUser("Ana", email: "ana@correo.com", in: context)
        #expect(try AccountValidation.validateUsername("Ana", for: anaID, context: context) == "Ana")
        #expect(try AccountValidation.validateUsername(" Anita ", for: anaID, context: context) == "Anita")
    }

    // MARK: - Sesión

    @Test func sessionStoreRoundTrip() {
        let defaults = UserDefaults(suiteName: "AccountTests.\(UUID().uuidString)")!
        #expect(SessionStore.load(defaults: defaults) == nil)
        let id = UUID()
        SessionStore.save(id, defaults: defaults)
        #expect(SessionStore.load(defaults: defaults) == id)
        SessionStore.clear(defaults: defaults)
        #expect(SessionStore.load(defaults: defaults) == nil)
    }

    @Test func sessionStoreIgnoresGarbage() {
        let defaults = UserDefaults(suiteName: "AccountTests.\(UUID().uuidString)")!
        defaults.set("no-es-un-uuid", forKey: SessionStore.key)
        #expect(SessionStore.load(defaults: defaults) == nil)
    }

    @Test func restoreSessionOpensRememberedAccountOnlyIfItStillExists() throws {
        let context = makeContext()
        SessionStore.clear()
        defer { SessionStore.clear() }

        // Sin sesión guardada: no restaura nada.
        let state = AppState()
        #expect(!state.restoreSession(context: context))
        #expect(!state.isAuthenticated)

        // Sesión de una cuenta que ya no existe: se descarta.
        SessionStore.save(UUID())
        #expect(!state.restoreSession(context: context))
        #expect(SessionStore.load() == nil)

        // Sesión de una cuenta existente: se restaura.
        let id = try addUser("Ana", email: "ana@correo.com", in: context)
        SessionStore.save(id)
        #expect(state.restoreSession(context: context))
        #expect(state.isAuthenticated)
        #expect(state.currentUserID == id)
    }
}
