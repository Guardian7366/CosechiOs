import Foundation

struct RecommendationAnalytics {
    private static let shownKey = "rec_analytics_shown_v1"
    private static let acceptedKey = "rec_analytics_accepted_v1"

    /// Tope de registros guardados (los más recientes): antes la lista crecía sin límite.
    private static let maxEntries = 500

    static func logShown(cropID: UUID) {
        var arr = (UserDefaults.standard.array(forKey: shownKey) as? [String]) ?? []
        arr.append(cropID.uuidString)
        UserDefaults.standard.set(Array(arr.suffix(maxEntries)), forKey: shownKey)
    }

    static func logAccepted(cropID: UUID) {
        var arr = (UserDefaults.standard.array(forKey: acceptedKey) as? [String]) ?? []
        arr.append(cropID.uuidString)
        UserDefaults.standard.set(Array(arr.suffix(maxEntries)), forKey: acceptedKey)
    }

    static func getShownCount() -> Int {
        (UserDefaults.standard.array(forKey: shownKey) as? [String])?.count ?? 0
    }

    static func getAcceptedCount() -> Int {
        (UserDefaults.standard.array(forKey: acceptedKey) as? [String])?.count ?? 0
    }

    static func reset() {
        UserDefaults.standard.removeObject(forKey: shownKey)
        UserDefaults.standard.removeObject(forKey: acceptedKey)
    }
}

