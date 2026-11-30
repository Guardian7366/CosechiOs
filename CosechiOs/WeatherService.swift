// WeatherService.swift
// Consulta el pronóstico en Open-Meteo (gratuito, sin API key) y guarda el último resultado en caché.
// Privacidad: las coordenadas se redondean a 1 decimal (~11 km) antes de enviarse; no se envía nada más.

import Foundation
import CoreLocation

enum WeatherService {
    /// Redondea a 1 decimal (~11 km) para no revelar la ubicación exacta.
    static func coarse(_ value: Double) -> Double { (value * 10).rounded() / 10 }

    static func forecastURL(latitude: Double, longitude: Double) -> URL? {
        var c = URLComponents(string: "https://api.open-meteo.com/v1/forecast")
        c?.queryItems = [
            URLQueryItem(name: "latitude", value: String(coarse(latitude))),
            URLQueryItem(name: "longitude", value: String(coarse(longitude))),
            URLQueryItem(name: "daily", value: "temperature_2m_max,temperature_2m_min"),
            URLQueryItem(name: "forecast_days", value: "7"),
            URLQueryItem(name: "timezone", value: "auto")
        ]
        return c?.url
    }

    /// Devuelve nil ante cualquier fallo (sin internet, servidor caído, respuesta inesperada).
    static func fetch(latitude: Double, longitude: Double) async -> WeatherSnapshot? {
        guard let url = forecastURL(latitude: latitude, longitude: longitude) else { return nil }
        var request = URLRequest(url: url)
        request.timeoutInterval = 10
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return nil }
            return ClimateScoring.parseOpenMeteo(data)
        } catch {
            return nil
        }
    }
}

/// Último contexto de clima conocido, para que otras pantallas (p. ej. el Dashboard) lo reutilicen sin volver a pedir ubicación.
enum ClimateCache {
    private static let key = "climateContextCache"
    private static let maxAge: TimeInterval = 12 * 3600

    private struct Entry: Codable {
        let context: ClimateContext
        let savedAt: Date
    }

    static func save(_ context: ClimateContext) {
        if let data = try? JSONEncoder().encode(Entry(context: context, savedAt: Date())) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    static func load() -> ClimateContext? {
        // Sin permiso de ubicación vigente no se usa (ni se conserva) nada guardado.
        let status = CLLocationManager().authorizationStatus
        guard status == .authorizedWhenInUse || status == .authorizedAlways else { clear(); return nil }
        guard let data = UserDefaults.standard.data(forKey: key),
              let entry = try? JSONDecoder().decode(Entry.self, from: data),
              Date().timeIntervalSince(entry.savedAt) < maxAge else { return nil }
        // El pronóstico caduca por separado: renovar la latitud no lo "rejuvenece".
        let c = entry.context
        if let at = c.weatherFetchedAt, Date().timeIntervalSince(at) < maxAge {
            return c
        }
        return ClimateContext(latitude: c.latitude, weather: nil, weatherFetchedAt: nil)
    }

    static func clear() { UserDefaults.standard.removeObject(forKey: key) }
}
