import Testing
import Foundation
import CoreData
@testable import CosechiOs

struct SowingPlannerTests {

    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
    }

    /// Etapas del tomate del seed: 7 + 14 + 60 + 14 días.
    private let tomato = [
        SowingStage(titleKey: "step_germination", descriptionKey: "step_germination_desc", durationDays: 7),
        SowingStage(titleKey: "step_transplant", descriptionKey: nil, durationDays: 14),
        SowingStage(titleKey: "step_growth", descriptionKey: nil, durationDays: 60),
        SowingStage(titleKey: "step_harvest", descriptionKey: nil, durationDays: 14)
    ]

    @Test func planPlacesEachStageAtTheEndOfThePreviousOne() {
        let plan = SowingPlanner.plan(stages: tomato, sowingDate: date(2030, 3, 1, 17), calendar: calendar)
        #expect(plan.map(\.dayOffset) == [0, 7, 21, 81])
        #expect(plan[0].dueDate == date(2030, 3, 1, 9))
        #expect(plan[1].dueDate == date(2030, 3, 8, 9))
        #expect(plan[2].dueDate == date(2030, 3, 22, 9))
        #expect(plan[3].dueDate == date(2030, 5, 21, 9))
        #expect(plan.map(\.isHarvest) == [false, false, false, true])
    }

    @Test func planCrossesMonthYearAndLeapDay() {
        let stages = [
            SowingStage(titleKey: "step_sowing", descriptionKey: nil, durationDays: 60),
            SowingStage(titleKey: "step_harvest", descriptionKey: nil, durationDays: 10)
        ]
        // 2031-12-31 + 60 días = 2032-02-29 (2032 es bisiesto)
        let plan = SowingPlanner.plan(stages: stages, sowingDate: date(2031, 12, 31), calendar: calendar)
        #expect(plan[1].dueDate == date(2032, 2, 29, 9))
    }

    @Test func negativeDurationsCountAsZeroAndEmptyPlanIsEmpty() {
        let stages = [
            SowingStage(titleKey: "step_sowing", descriptionKey: nil, durationDays: -5),
            SowingStage(titleKey: "step_harvest", descriptionKey: nil, durationDays: 3)
        ]
        let plan = SowingPlanner.plan(stages: stages, sowingDate: date(2030, 1, 10), calendar: calendar)
        #expect(plan.map(\.dayOffset) == [0, 0])
        #expect(SowingPlanner.plan(stages: [], sowingDate: date(2030, 1, 10), calendar: calendar).isEmpty)
        #expect(SowingPlanner.totalDays(stages: stages) == 3)
    }

    @Test func expectedHarvestIsTheStartOfTheHarvestStage() {
        #expect(SowingPlanner.totalDays(stages: tomato) == 95)
        #expect(SowingPlanner.expectedHarvestDate(stages: tomato, sowingDate: date(2030, 3, 1, 17), calendar: calendar) == date(2030, 5, 21))
        #expect(SowingPlanner.expectedHarvestDate(stages: [], sowingDate: date(2030, 3, 1), calendar: calendar) == nil)
    }

    @Test func withoutHarvestStageTheCycleEndIsUsed() {
        let stages = [SowingStage(titleKey: "step_sowing", descriptionKey: nil, durationDays: 10)]
        #expect(SowingPlanner.expectedHarvestDate(stages: stages, sowingDate: date(2030, 3, 1), calendar: calendar) == date(2030, 3, 11))
    }

    @Test func normalizesSeasonKeysInSpanishAndEnglish() {
        let keys = SowingPlanner.normalizedSeasonKeys(["season_spring", "Otoño", "invierno", "season_fall", "xyz"])
        #expect(keys == ["spring", "autumn", "winter"])
        #expect(SowingPlanner.normalizedSeasonKeys([]).isEmpty)
    }

    @Test func seasonFitFollowsTheHemisphere() {
        let seasons = ["season_spring", "season_summer"]
        // Julio: verano en el norte (dentro), invierno en el sur (fuera).
        #expect(SowingPlanner.seasonFit(on: date(2030, 7, 10), recommendedSeasons: seasons, latitude: 40, calendar: calendar) == .inSeason)
        #expect(SowingPlanner.seasonFit(on: date(2030, 7, 10), recommendedSeasons: seasons, latitude: -33, calendar: calendar) == .outOfSeason)
        #expect(SowingPlanner.seasonFit(on: date(2030, 7, 10), recommendedSeasons: seasons, latitude: nil, calendar: calendar) == .inSeason)
        #expect(SowingPlanner.seasonFit(on: date(2030, 1, 10), recommendedSeasons: seasons, latitude: 40, calendar: calendar) == .outOfSeason)
        #expect(SowingPlanner.seasonFit(on: date(2030, 1, 10), recommendedSeasons: [], latitude: 40, calendar: calendar) == .unknown)
    }

    @Test func nextSuitableDateIsTodayWhenAlreadyInSeason() {
        let d = SowingPlanner.nextSuitableDate(from: date(2030, 4, 15, 18), recommendedSeasons: ["season_spring"], latitude: 40, calendar: calendar)
        #expect(d == date(2030, 4, 15))
    }

    @Test func nextSuitableDateWaitsForTheNextSeasonAcrossYears() {
        // Primavera en el norte empieza el 1 de marzo; desde el 20 de diciembre toca esperar al año siguiente.
        let north = SowingPlanner.nextSuitableDate(from: date(2030, 12, 20), recommendedSeasons: ["season_spring"], latitude: 40, calendar: calendar)
        #expect(north == date(2031, 3, 1))
        // En el sur la primavera "de calendario" empieza en septiembre.
        let south = SowingPlanner.nextSuitableDate(from: date(2030, 7, 10), recommendedSeasons: ["season_spring"], latitude: -33, calendar: calendar)
        #expect(south == date(2030, 9, 1))
    }

    @Test func nextSuitableDateIsNilWithoutKnownSeasons() {
        #expect(SowingPlanner.nextSuitableDate(from: date(2030, 4, 15), recommendedSeasons: [], latitude: 40, calendar: calendar) == nil)
    }
}

@MainActor
struct SowingTaskLocalizationTests {
    @Test func generatedTaskChangesLanguageWithoutChangingStoredText() {
        let model = PersistenceController.shared.container.managedObjectModel
        let persistence = PersistenceController(inMemory: true, model: model)
        let context = persistence.container.viewContext
        let crop = Crop(context: context)
        crop.name = "crop_corn_name"
        let step = Step(context: context)
        step.crop = crop
        step.title = "step_sowing_direct"
        step.stepDescription = "step_sowing_direct_desc"

        let task = TaskEntity(context: context)
        task.isAutoGenerated = true
        task.crop = crop
        let english = LocalizationHelper(language: "en")
        let spanish = LocalizationHelper(language: "es")
        let storedTitle = english.format("sowing_task_title", english.localized("crop_corn_name"), english.localized("step_sowing_direct"))
        let storedDetails = english.localized("step_sowing_direct_desc")
        task.title = storedTitle
        task.details = storedDetails

        let translated = SowingCalendarHelper.localizedText(for: task, using: spanish)
        #expect(translated.title == spanish.format("sowing_task_title", spanish.localized("crop_corn_name"), spanish.localized("step_sowing_direct")))
        #expect(translated.details == spanish.localized("step_sowing_direct_desc"))
        #expect(translated.title != storedTitle)
        #expect(SowingCalendarHelper.localizedText(for: task, using: english).title == storedTitle)
        #expect(task.title == storedTitle)
        #expect(task.details == storedDetails)

        task.details = "Regar por la tarde"
        #expect(SowingCalendarHelper.localizedText(for: task, using: english).details == "Regar por la tarde")
        task.isAutoGenerated = false
        #expect(SowingCalendarHelper.localizedText(for: task, using: spanish).title == storedTitle)
    }

    @Test func countersUseTheSingularOnlyForOne() {
        let english = LocalizationHelper(language: "en")
        let spanish = LocalizationHelper(language: "es")
        #expect(english.count("dashboard_overdue_count", 0) == "0 overdue tasks")
        #expect(english.count("dashboard_overdue_count", 1) == "1 overdue task")
        #expect(english.count("dashboard_progress_log_count", 1) == "1 progress log")
        #expect(spanish.count("achievements_badges_count", 1) == "1 insignia obtenida")
        #expect(spanish.count("achievements_badges_count", 2) == "2 insignias obtenidas")
    }
}
