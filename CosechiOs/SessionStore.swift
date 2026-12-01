// SessionStore.swift
// Recuerda qué cuenta tenía la sesión abierta para no pedir el inicio de sesión en cada arranque.
// Solo guarda el identificador de la cuenta (no la contraseña); se borra al cerrar sesión.

import Foundation

enum SessionStore {
    static let key = "currentSessionUserID"

    static func save(_ userID: UUID, defaults: UserDefaults = .standard) {
        defaults.set(userID.uuidString, forKey: key)
    }

    static func load(defaults: UserDefaults = .standard) -> UUID? {
        guard let raw = defaults.string(forKey: key) else { return nil }
        return UUID(uuidString: raw)
    }

    static func clear(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: key)
    }
}
