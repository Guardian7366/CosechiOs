import Testing
import Foundation
@testable import CosechiOs

/// Pruebas de los arreglos menores. Tocan `UserDefaults.standard`, así que van en serie y lo restauran.
@Suite(.serialized)
struct MinorFixesTests {

    @Test func datesFollowTheAppLanguageNotTheSystem() {
        let key = "appLanguage"
        let saved = UserDefaults.standard.string(forKey: key)
        defer { UserDefaults.standard.set(saved, forKey: key) }

        var comps = DateComponents(); comps.year = 2026; comps.month = 3; comps.day = 15; comps.hour = 12
        let date = Calendar(identifier: .gregorian).date(from: comps)!

        UserDefaults.standard.set("es", forKey: key)
        #expect(date.appFormatted(date: .long, time: .omitted).lowercased().contains("marzo"))
        UserDefaults.standard.set("en", forKey: key)
        #expect(date.appFormatted(date: .long, time: .omitted).contains("March"))
    }

    @Test func recommendationLogsAreCapped() {
        let shownKey = "rec_analytics_shown_v1"
        let saved = UserDefaults.standard.object(forKey: shownKey)
        defer {
            if let saved = saved { UserDefaults.standard.set(saved, forKey: shownKey) }
            else { UserDefaults.standard.removeObject(forKey: shownKey) }
        }
        UserDefaults.standard.removeObject(forKey: shownKey)
        for _ in 0..<650 { RecommendationAnalytics.logShown(cropID: UUID()) }
        #expect(RecommendationAnalytics.getShownCount() == 500)
    }

    @Test func pastOneOffReminderIsNotScheduledButRecurringIs() {
        let past = Date().addingTimeInterval(-3600)
        #expect(!NotificationHelper.shouldSchedule(fireDate: past, recurrence: "none"))
        #expect(NotificationHelper.shouldSchedule(fireDate: past, recurrence: "weekly"))
    }
}
