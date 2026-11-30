import Testing
import Foundation
@testable import CosechiOs

struct ClimateScoringTests {

    @Test func parsesTempRange() {
        #expect(ClimateScoring.parseTempRange("temp_18_28") == 18...28)
        #expect(ClimateScoring.parseTempRange("temp_x_28") == nil)
        #expect(ClimateScoring.parseTempRange("temp_30_10") == nil)
        #expect(ClimateScoring.parseTempRange(nil) == nil)
    }

    @Test func southernHemisphereInvertsSeasons() {
        #expect(ClimateScoring.seasonKey(month: 7, latitude: 40) == "summer")
        #expect(ClimateScoring.seasonKey(month: 7, latitude: -33) == "winter")
        #expect(ClimateScoring.seasonKey(month: 7, latitude: nil) == "summer")
        #expect(ClimateScoring.seasonKey(month: 1, latitude: -33) == "summer")
    }

    @Test func warmCropLikesWarmWeather() {
        let w = WeatherSnapshot(avgTemp: 24, minTemp: 18, maxTemp: 30)
        let fit = ClimateScoring.evaluate(tempRange: 18...28, climateKey: "climate_temperate_sensitive_frost", weather: w)
        #expect(fit.scoreDelta == 30)
        #expect(fit.reasons == [.tempInRange(avg: 24)])
    }

    @Test func frostPenalizesSensitiveAndFavorsTolerant() {
        let w = WeatherSnapshot(avgTemp: 12, minTemp: -1, maxTemp: 16)
        let sensitive = ClimateScoring.evaluate(tempRange: 18...28, climateKey: "climate_warm_sensitive_cold", weather: w)
        #expect(sensitive.reasons.contains(.frostRisk))
        #expect(sensitive.scoreDelta < 0)
        let tolerant = ClimateScoring.evaluate(tempRange: 10...20, climateKey: "climate_cool_tolerates_frost", weather: w)
        #expect(tolerant.reasons.contains(.frostTolerant))
        #expect(tolerant.scoreDelta > 30)
    }

    @Test func extremeHeatPenalizesHeatSensitive() {
        let w = WeatherSnapshot(avgTemp: 30, minTemp: 22, maxTemp: 37)
        let fit = ClimateScoring.evaluate(tempRange: 15...25, climateKey: "climate_temperate_no_extreme_heat", weather: w)
        #expect(fit.reasons.contains(.heatRisk))
    }

    @Test func noRangeMeansNoTempScore() {
        let w = WeatherSnapshot(avgTemp: 20, minTemp: 15, maxTemp: 25)
        let fit = ClimateScoring.evaluate(tempRange: nil, climateKey: nil, weather: w)
        #expect(fit.scoreDelta == 0 && fit.reasons.isEmpty)
    }

    @Test func parsesOpenMeteoResponse() {
        let json = #"{"daily":{"time":["a","b","c"],"temperature_2m_max":[20.0,24.0,null],"temperature_2m_min":[10.0,14.0,8.0]}}"#
        let s = ClimateScoring.parseOpenMeteo(Data(json.utf8))
        #expect(s == WeatherSnapshot(avgTemp: 17, minTemp: 8, maxTemp: 24))
        #expect(ClimateScoring.parseOpenMeteo(Data("{}".utf8)) == nil)
    }

    @Test func forecastURLUsesRoundedCoordinates() {
        let url = WeatherService.forecastURL(latitude: 19.43267, longitude: -99.13321)?.absoluteString ?? ""
        #expect(url.contains("latitude=19.4"))
        #expect(url.contains("longitude=-99.1"))
        #expect(!url.contains("19.43"))
    }
}

struct ClimateCacheTests {
    @Test func contextRoundTripsWithFetchDate() throws {
        let ctx = ClimateContext(latitude: 19.4,
                                 weather: WeatherSnapshot(avgTemp: 20, minTemp: 10, maxTemp: 28),
                                 weatherFetchedAt: Date(timeIntervalSince1970: 1_000_000))
        let back = try JSONDecoder().decode(ClimateContext.self, from: JSONEncoder().encode(ctx))
        #expect(back == ctx)
    }
}
