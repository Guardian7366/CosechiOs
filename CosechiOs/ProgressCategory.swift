// ProgressCategory.swift
// Categorías del diario de cultivo y utilidades de texto para el CSV de Estadísticas.

import Foundation

enum ProgressCategory {
    /// Claves de idioma de las categorías (las que guarda el diario y las que traduce `Localizable.strings`).
    static let keys = ["progress_general", "progress_irrigation", "progress_fertilization", "progress_pest", "progress_harvest"]
    static let defaultKey = "progress_general"

    /// Antes "Nueva entrada" guardaba el nombre en español ("Riego") y "Editar" guardaba la clave
    /// ("progress_irrigation"). Esto convierte cualquiera de las dos formas a la clave.
    static func normalizedKey(_ raw: String?) -> String {
        guard let raw = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else { return defaultKey }
        if keys.contains(raw) { return raw }
        let folded = raw.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .init(identifier: "en"))
        switch folded {
        case "general": return "progress_general"
        case "riego", "irrigation": return "progress_irrigation"
        case "fertilizacion", "fertilization": return "progress_fertilization"
        case "plaga", "plagas", "pest", "pests": return "progress_pest"
        case "cosecha", "harvest": return "progress_harvest"
        default: return raw
        }
    }
}

enum CSVFormat {
    /// Campo CSV entre comillas: las comillas dobles internas se duplican y los saltos de línea se
    /// sustituyen por espacios (antes una nota con comillas rompía las columnas).
    static func field(_ text: String) -> String {
        let flat = text.replacingOccurrences(of: "\r\n", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\r", with: " ")
        return "\"" + flat.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}
