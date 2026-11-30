// SowingPlanner.swift
// Lógica PURA (sin Core Data, sin red) del calendario de siembra:
// a partir de las etapas de un cultivo y la fecha de siembra calcula las fechas de cada tarea
// y comprueba si la fecha cae en una temporada recomendada. Aislada a propósito para probarla en CI.

import Foundation

/// Etapa de un cultivo (equivale a un `Step` de Core Data).
struct SowingStage: Equatable {
    /// Clave localizable del título (p. ej. "step_transplant").
    let titleKey: String
    /// Clave localizable de la descripción (opcional).
    let descriptionKey: String?
    /// Duración estimada de la etapa en días.
    let durationDays: Int
}

/// Tarea calculada por el planificador (todavía no existe en Core Data).
struct PlannedTask: Equatable {
    let stageIndex: Int
    let titleKey: String
    let descriptionKey: String?
    /// Días transcurridos desde la siembra hasta el inicio de la etapa.
    let dayOffset: Int
    /// Fecha y hora de la tarea (a las `SowingPlanner.reminderHour` h del día correspondiente).
    let dueDate: Date
    let isHarvest: Bool
}

enum SeasonFit: Equatable {
    case inSeason
    case outOfSeason
    /// El cultivo no tiene temporadas recomendadas reconocibles.
    case unknown
}

enum SowingPlanner {
    /// Hora local a la que se programan las tareas automáticas.
    static let reminderHour = 9

    // MARK: - Plan de tareas

    /// Una tarea por etapa, al comienzo de cada una. Duraciones negativas cuentan como 0.
    static func plan(stages: [SowingStage], sowingDate: Date, calendar: Calendar = .current) -> [PlannedTask] {
        let startDay = calendar.startOfDay(for: sowingDate)
        var offset = 0
        var result: [PlannedTask] = []
        for (index, stage) in stages.enumerated() {
            let day = calendar.date(byAdding: .day, value: offset, to: startDay) ?? startDay
            let due = calendar.date(bySettingHour: reminderHour, minute: 0, second: 0, of: day) ?? day
            result.append(PlannedTask(
                stageIndex: index,
                titleKey: stage.titleKey,
                descriptionKey: stage.descriptionKey,
                dayOffset: offset,
                dueDate: due,
                isHarvest: stage.titleKey.contains("harvest")
            ))
            offset += max(0, stage.durationDays)
        }
        return result
    }

    /// Días totales del ciclo (suma de todas las etapas).
    static func totalDays(stages: [SowingStage]) -> Int {
        stages.reduce(0) { $0 + max(0, $1.durationDays) }
    }

    /// Día en que empieza la cosecha; si el cultivo no tiene etapa de cosecha, el final del ciclo.
    static func expectedHarvestDate(stages: [SowingStage], sowingDate: Date, calendar: Calendar = .current) -> Date? {
        guard !stages.isEmpty else { return nil }
        let startDay = calendar.startOfDay(for: sowingDate)
        let offset = plan(stages: stages, sowingDate: sowingDate, calendar: calendar)
            .first(where: { $0.isHarvest })?.dayOffset ?? totalDays(stages: stages)
        return calendar.date(byAdding: .day, value: offset, to: startDay)
    }

    // MARK: - Temporadas

    /// Convierte las temporadas guardadas ("season_spring", "primavera"…) en claves "spring", "summer", "autumn", "winter".
    static func normalizedSeasonKeys(_ stored: [String]) -> Set<String> {
        let map: [(needle: String, key: String)] = [
            ("spring", "spring"), ("primavera", "spring"),
            ("summer", "summer"), ("verano", "summer"),
            ("autumn", "autumn"), ("fall", "autumn"), ("otono", "autumn"),
            ("winter", "winter"), ("invierno", "winter")
        ]
        var keys = Set<String>()
        for raw in stored {
            let low = raw.lowercased().folding(options: .diacriticInsensitive, locale: Locale(identifier: "en"))
            for entry in map where low.contains(entry.needle) { keys.insert(entry.key) }
        }
        return keys
    }

    /// ¿La fecha cae en una temporada recomendada? Respeta el hemisferio con `latitude` (reutiliza `ClimateScoring`).
    static func seasonFit(on date: Date, recommendedSeasons: [String], latitude: Double?, calendar: Calendar = .current) -> SeasonFit {
        let wanted = normalizedSeasonKeys(recommendedSeasons)
        guard !wanted.isEmpty else { return .unknown }
        let month = calendar.component(.month, from: date)
        return wanted.contains(ClimateScoring.seasonKey(month: month, latitude: latitude)) ? .inSeason : .outOfSeason
    }

    /// Primer día (desde `date`, inclusive) que cae en temporada recomendada, buscando hasta un año.
    static func nextSuitableDate(from date: Date, recommendedSeasons: [String], latitude: Double?, calendar: Calendar = .current) -> Date? {
        guard !normalizedSeasonKeys(recommendedSeasons).isEmpty else { return nil }
        let start = calendar.startOfDay(for: date)
        for day in 0...366 {
            guard let candidate = calendar.date(byAdding: .day, value: day, to: start) else { continue }
            if seasonFit(on: candidate, recommendedSeasons: recommendedSeasons, latitude: latitude, calendar: calendar) == .inSeason {
                return candidate
            }
        }
        return nil
    }
}
