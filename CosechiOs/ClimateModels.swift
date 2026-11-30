// ClimateModels.swift
// Lógica PURA (sin red, sin Core Data, sin CoreLocation) para recomendar cultivos según clima.
// Está aislada a propósito para poder probarla con pruebas unitarias en CI.

import Foundation

/// Resumen del clima de los próximos días en la ubicación del usuario.
public struct WeatherSnapshot: Codable, Equatable {
    /// Temperatura media (°C) de los próximos días.
    public let avgTemp: Double
    /// Mínima más baja del pronóstico (°C).
    public let minTemp: Double
    /// Máxima más alta del pronóstico (°C).
    public let maxTemp: Double

    public init(avgTemp: Double, minTemp: Double, maxTemp: Double) {
        self.avgTemp = avgTemp
        self.minTemp = minTemp
        self.maxTemp = maxTemp
    }
}

/// Datos de entorno que usa el recomendador. Todo es opcional: sin ubicación se usa solo la temporada.
public struct ClimateContext: Codable, Equatable {
    /// Latitud aproximada (se usa para saber el hemisferio y para pedir el clima).
    public let latitude: Double
    public let weather: WeatherSnapshot?
    /// Cuándo se obtuvo `weather`; permite caducar el pronóstico aunque la latitud se renueve.
    public let weatherFetchedAt: Date?

    public init(latitude: Double, weather: WeatherSnapshot?, weatherFetchedAt: Date? = nil) {
        self.latitude = latitude
        self.weather = weather
        self.weatherFetchedAt = weatherFetchedAt
    }
}

/// Resultado de comparar un cultivo con el clima actual.
public struct ClimateFit: Equatable {
    public enum Reason: Equatable {
        case tempInRange(avg: Int)
        case tempNearRange(avg: Int)
        case tempOutOfRange(avg: Int)
        case frostRisk
        case frostTolerant
        case heatRisk
    }
    public let scoreDelta: Double
    public let reasons: [Reason]
}

public enum ClimateScoring {
    /// Umbral (°C) por debajo del cual se considera riesgo de helada.
    public static let frostThreshold = 2.0
    /// Umbral (°C) por encima del cual se considera calor extremo.
    public static let extremeHeatThreshold = 33.0

    /// Convierte claves como "temp_18_28" en el rango 18...28. Devuelve nil si no tiene ese formato.
    public static func parseTempRange(_ key: String?) -> ClosedRange<Double>? {
        guard let key = key else { return nil }
        let parts = key.split(separator: "_")
        guard parts.count == 3, parts[0] == "temp",
              let lo = Double(parts[1]), let hi = Double(parts[2]), lo <= hi else { return nil }
        return lo...hi
    }

    /// Estación del año según el hemisferio: en el sur las estaciones están invertidas.
    public static func seasonKey(month: Int, latitude: Double?) -> String {
        let m: Int
        if let lat = latitude, lat < 0 {
            m = ((month - 1 + 6) % 12) + 1
        } else {
            m = month
        }
        switch m {
        case 3...5: return "spring"
        case 6...8: return "summer"
        case 9...11: return "autumn"
        default: return "winter"
        }
    }

    /// Puntúa un cultivo frente al clima. `climateKey` son las claves del seed (p. ej. "climate_cool_tolerates_frost").
    public static func evaluate(tempRange: ClosedRange<Double>?, climateKey: String?, weather: WeatherSnapshot) -> ClimateFit {
        var delta = 0.0
        var reasons: [ClimateFit.Reason] = []
        let avg = Int(weather.avgTemp.rounded())

        if let range = tempRange {
            let distance: Double
            if weather.avgTemp < range.lowerBound {
                distance = range.lowerBound - weather.avgTemp
            } else if weather.avgTemp > range.upperBound {
                distance = weather.avgTemp - range.upperBound
            } else {
                distance = 0
            }
            if distance == 0 {
                delta += 30
                reasons.append(.tempInRange(avg: avg))
            } else if distance <= 4 {
                delta += 8
                reasons.append(.tempNearRange(avg: avg))
            } else {
                delta -= min(25, distance * 3)
                reasons.append(.tempOutOfRange(avg: avg))
            }
        }

        let key = climateKey ?? ""
        let frostSensitive = key.contains("sensitive_frost") || key.contains("not_frost_tolerant") || key.contains("sensitive_cold")
        let frostTolerant = key.contains("tolerates_frost") || key.contains("tolerates_cold")
        let heatSensitive = key.contains("no_extreme_heat")

        if weather.minTemp <= frostThreshold {
            if frostSensitive {
                delta -= 25
                reasons.append(.frostRisk)
            } else if frostTolerant {
                delta += 10
                reasons.append(.frostTolerant)
            }
        }
        if weather.maxTemp >= extremeHeatThreshold && heatSensitive {
            delta -= 15
            reasons.append(.heatRisk)
        }
        return ClimateFit(scoreDelta: delta, reasons: reasons)
    }

    /// Interpreta la respuesta JSON de Open-Meteo (`daily.temperature_2m_max/min`). Tolera valores nulos.
    public static func parseOpenMeteo(_ data: Data) -> WeatherSnapshot? {
        struct Response: Decodable {
            struct Daily: Decodable {
                let temperature_2m_max: [Double?]
                let temperature_2m_min: [Double?]
            }
            let daily: Daily
        }
        guard let r = try? JSONDecoder().decode(Response.self, from: data) else { return nil }
        let maxs = r.daily.temperature_2m_max
        let mins = r.daily.temperature_2m_min
        var means: [Double] = []
        for i in 0..<min(maxs.count, mins.count) {
            if let hi = maxs[i], let lo = mins[i] { means.append((hi + lo) / 2) }
        }
        let validMax = maxs.compactMap { $0 }
        let validMin = mins.compactMap { $0 }
        guard !means.isEmpty, let maxT = validMax.max(), let minT = validMin.min() else { return nil }
        let avg = means.reduce(0, +) / Double(means.count)
        return WeatherSnapshot(avgTemp: avg, minTemp: minT, maxTemp: maxT)
    }
}
