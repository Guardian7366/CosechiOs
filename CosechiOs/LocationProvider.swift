// LocationProvider.swift
// Envoltura de CLLocationManager: pide permiso "al usar la app" y una sola ubicación aproximada.

import Foundation
import CoreLocation

final class LocationProvider: NSObject, ObservableObject, CLLocationManagerDelegate {
    enum Access { case notDetermined, authorized, denied }

    @Published private(set) var access: Access = .notDetermined
    @Published private(set) var latitude: Double?
    @Published private(set) var longitude: Double?
    /// true si ya se intentó obtener la ubicación y falló (sin señal, etc.).
    @Published private(set) var lookupFailed = false

    private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer // basta con precisión aproximada
        access = Self.map(manager.authorizationStatus)
    }

    private static func map(_ status: CLAuthorizationStatus) -> Access {
        switch status {
        case .authorizedAlways, .authorizedWhenInUse: return .authorized
        case .denied, .restricted: return .denied
        default: return .notDetermined
        }
    }

    /// Pide permiso si aún no se ha decidido; si ya está concedido, solicita la ubicación.
    func start() {
        access = Self.map(manager.authorizationStatus)
        switch access {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .authorized: manager.requestLocation()
        case .denied: break
        }
    }

    // MARK: CLLocationManagerDelegate (se llaman en el hilo principal porque el manager se creó allí)

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        access = Self.map(manager.authorizationStatus)
        if access == .authorized { manager.requestLocation() }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.last else { return }
        lookupFailed = false
        latitude = loc.coordinate.latitude
        longitude = loc.coordinate.longitude
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        lookupFailed = true
    }
}
