import Foundation
import CoreData
import SwiftUI

public struct CropRecommendation: Identifiable {
    public let id: UUID
    public let crop: Crop
    public let score: Double
    public let reasons: [String]
    public init(crop: Crop, score: Double, reasons: [String]) {
        self.crop = crop
        self.score = score
        self.reasons = reasons
        self.id = crop.cropID ?? UUID()
    }
}

public struct RecommendationHelper {
    /// Devuelve estación simple: "spring","summer","autumn","winter"
    /// Con `latitude` se respeta el hemisferio (en el sur las estaciones están invertidas).
    public static func currentSeasonKey(date: Date = Date(), latitude: Double? = nil) -> String {
        let month = Calendar.current.component(.month, from: date)
        return ClimateScoring.seasonKey(month: month, latitude: latitude)
    }

    private static let seasonMatchMap: [String: [String]] = [
        "spring": ["spring", "primavera"],
        "summer": ["summer", "verano"],
        "autumn": ["autumn", "otoño", "otono"],
        "winter": ["winter", "invierno"]
    ]

    private static func difficultyLevel(from raw: String?) -> Int {
        guard let r = raw?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(), !r.isEmpty else { return 2 }
        if ["muy fácil","muy facil","facil","fácil","easy"].contains(where: { r.contains($0) }) { return 1 }
        if ["media","intermedio","intermediate","medium"].contains(where: { r.contains($0) }) { return 2 }
        if ["difícil","dificil","dificultad alta","hard"].contains(where: { r.contains($0) }) { return 3 }
        return 2
    }

    private static func userLevel(from raw: String?) -> Int? {
        guard let r = raw?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(), !r.isEmpty else { return nil }
        if ["beginner","principiante","novato"].contains(where: { r.contains($0) }) { return 1 }
        if ["intermediate","intermedio"].contains(where: { r.contains($0) }) { return 2 }
        if ["advanced","avanzado","experto"].contains(where: { r.contains($0) }) { return 3 }
        return nil
    }

    /// Comprueba si un crop contiene la temporada indicada (soporta ES/EN)
    private static func matchesSeason(_ crop: Crop, seasonKey: String) -> Bool {
        guard let rawSeasons = crop.recommendedSeasons as? [String], !rawSeasons.isEmpty else { return false }
        let possible = seasonMatchMap[seasonKey] ?? [seasonKey]
        for s in rawSeasons {
            // normalizar
            let low = s.lowercased()
                .folding(options: .diacriticInsensitive, locale: .current) // quita tildes
            for candidate in possible {
                if low.contains(candidate) { return true }
            }
        }
        return false
    }

    /// Recomendaciones principales.
    /// Thread-safe: toda la lectura de Core Data se ejecuta en la cola propia del contexto.
    /// Los `Crop` devueltos pertenecen a `context`: úsalos solo en la cola de ese contexto
    /// (para `viewContext`, el hilo principal).
    public static func recommendCrops(context: NSManagedObjectContext, forUserID: UUID?, maxResults: Int = 8, climate: ClimateContext? = nil) -> [CropRecommendation] {
        var result: [CropRecommendation] = []
        context.performAndWait {
            result = computeRecommendations(context: context, forUserID: forUserID, maxResults: maxResults, climate: climate)
        }
        return result
    }

    private static func computeRecommendations(context: NSManagedObjectContext, forUserID: UUID?, maxResults: Int, climate: ClimateContext?) -> [CropRecommendation] {
        do {
            let cr: NSFetchRequest<Crop> = Crop.fetchRequest()
            cr.sortDescriptors = [NSSortDescriptor(keyPath: \Crop.name, ascending: true)]
            let crops = try context.fetch(cr)

            var cropIDsInCollection = Set<UUID>()
            if let uid = forUserID {
                let ucfr: NSFetchRequest<UserCollection> = UserCollection.fetchRequest()
                ucfr.predicate = NSPredicate(format: "user.userID == %@", uid as CVarArg)
                let userCollections = (try? context.fetch(ucfr)) ?? []
                cropIDsInCollection = Set(userCollections.compactMap { $0.crop?.cropID })
            }

            var userExpertiseLevel: Int? = nil
            if let uid = forUserID {
                let ufr: NSFetchRequest<User> = User.fetchRequest()
                ufr.predicate = NSPredicate(format: "userID == %@", uid as CVarArg)
                ufr.fetchLimit = 1
                if let user = try context.fetch(ufr).first {
                    userExpertiseLevel = userLevel(from: user.expertiseLevel)
                }
            }

            let seasonKey = currentSeasonKey(latitude: climate?.latitude)
            var recommendations: [CropRecommendation] = []

            for c in crops {
                var score: Double = 0
                var reasons: [String] = []

                if matchesSeason(c, seasonKey: seasonKey) {
                    score += 50
                    let seasonDisplay = seasonDisplayNameForKey(seasonKey)
                    reasons.append(String(format: LocalizationHelper.shared.localized("recommendations_reason_season"), seasonDisplay))
                }

                if forUserID != nil {
                    if let cid = c.cropID, !cropIDsInCollection.contains(cid) {
                        score += 25
                        reasons.append(LocalizationHelper.shared.localized("recommendations_reason_new"))
                    } else {
                        score -= 8
                    }
                }

                let cropLevel = difficultyLevel(from: c.difficulty)
                if let userLevel = userExpertiseLevel {
                    if cropLevel <= userLevel {
                        score += 20
                        reasons.append(String(format: LocalizationHelper.shared.localized("recommendations_reason_difficulty"), c.difficulty ?? LocalizationHelper.shared.localized("recommendations_reason_difficulty_default")))
                    } else {
                        score -= 6
                    }
                }

                if let desc = c.cropDescription, !desc.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    score += 2
                }

                // Clima real (solo si el usuario dio ubicación y hubo respuesta del servicio de clima).
                if let weather = climate?.weather {
                    let fit = ClimateScoring.evaluate(
                        tempRange: ClimateScoring.parseTempRange(c.info?.temperatureRange),
                        climateKey: c.info?.climate,
                        weather: weather
                    )
                    score += fit.scoreDelta
                    // Al principio: así advertencias de helada/calor no quedan fuera de las razones visibles.
                    reasons.insert(contentsOf: fit.reasons.map(climateReasonText), at: 0)
                }

                score += stableJitter(for: c.cropID)
                recommendations.append(CropRecommendation(crop: c, score: score, reasons: reasons))
            }

            let sorted = recommendations.sorted { $0.score > $1.score }
            return Array(sorted.prefix(maxResults))
        } catch {
            print("❌ RecommendationHelper.recommendCrops fetch error: \(error)")
            return []
        }
    }

    /// Añade crop a la colección del usuario (si no existe)
    @discardableResult
    public static func addCropToUserCollection(crop: Crop, userID: UUID, context: NSManagedObjectContext) throws -> Bool {
        guard let cropID = crop.cropID else {
            throw NSError(domain: "RecommendationHelper", code: 2, userInfo: [NSLocalizedDescriptionKey: "Crop has no cropID"])
        }

        let ucfr: NSFetchRequest<UserCollection> = UserCollection.fetchRequest()
        ucfr.predicate = NSPredicate(format: "user.userID == %@ AND crop.cropID == %@", userID as CVarArg, cropID as CVarArg)
        ucfr.fetchLimit = 1
        if let found = try? context.fetch(ucfr), found.first != nil { return false }

        let ufr: NSFetchRequest<User> = User.fetchRequest()
        ufr.predicate = NSPredicate(format: "userID == %@", userID as CVarArg)
        ufr.fetchLimit = 1
        guard let user = try context.fetch(ufr).first else {
            throw NSError(domain: "RecommendationHelper", code: 1, userInfo: [NSLocalizedDescriptionKey: "User not found"])
        }

        let uc = UserCollection(context: context)
        uc.collectionID = UUID()
        uc.addedAt = Date()
        uc.user = user
        uc.crop = crop

        try context.save()
        NotificationCenter.default.post(name: .userCollectionsChanged, object: nil)
        return true
    }

    private static func climateReasonText(_ reason: ClimateFit.Reason) -> String {
        func t(_ key: String) -> String { LocalizationHelper.shared.localized(key) }
        switch reason {
        case .tempInRange(let avg): return String(format: t("recommendations_reason_temp_ok"), avg)
        case .tempNearRange(let avg): return String(format: t("recommendations_reason_temp_near"), avg)
        case .tempOutOfRange(let avg): return String(format: t("recommendations_reason_temp_bad"), avg)
        case .frostRisk: return t("recommendations_reason_frost_risk")
        case .frostTolerant: return t("recommendations_reason_frost_ok")
        case .heatRisk: return t("recommendations_reason_heat_risk")
        }
    }

    /// Desempate pequeño (0..<4) estable: depende del cultivo y del día, no de cada recarga,
    /// para que la lista no se reordene sola cada vez que se abre el Dashboard.
    private static func stableJitter(for id: UUID?, date: Date = Date()) -> Double {
        guard let id = id else { return 0 }
        let day = Calendar.current.ordinality(of: .day, in: .era, for: date) ?? 0
        var h: UInt64 = 1469598103934665603
        for b in (id.uuidString + String(day)).utf8 { h = (h ^ UInt64(b)) &* 1099511628211 }
        return Double(h % 4000) / 1000.0
    }

    private static func seasonDisplayNameForKey(_ key: String) -> String {
        switch key {
        case "spring": return LocalizationHelper.shared.localized("season_spring")
        case "summer": return LocalizationHelper.shared.localized("season_summer")
        case "autumn": return LocalizationHelper.shared.localized("season_autumn")
        default: return LocalizationHelper.shared.localized("season_winter")
        }
    }
}
