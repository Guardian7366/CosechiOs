import Testing
import Foundation
import CoreData
@testable import CosechiOs

struct ProgressCategoryTests {

    @Test func keysStayAsTheyAre() {
        for key in ProgressCategory.keys {
            #expect(ProgressCategory.normalizedKey(key) == key)
        }
    }

    @Test func oldSpanishNamesBecomeKeys() {
        #expect(ProgressCategory.normalizedKey("General") == "progress_general")
        #expect(ProgressCategory.normalizedKey("Riego") == "progress_irrigation")
        #expect(ProgressCategory.normalizedKey("Fertilización") == "progress_fertilization")
        #expect(ProgressCategory.normalizedKey("Plaga") == "progress_pest")
        #expect(ProgressCategory.normalizedKey("cosecha") == "progress_harvest")
    }

    @Test func emptyOrMissingFallsBackToGeneral() {
        #expect(ProgressCategory.normalizedKey(nil) == "progress_general")
        #expect(ProgressCategory.normalizedKey("  ") == "progress_general")
    }

    @Test func unknownTextIsKeptInsteadOfLost() {
        #expect(ProgressCategory.normalizedKey("Poda") == "Poda")
    }
}

struct CSVFormatTests {

    @Test func fieldIsQuotedAndQuotesAreDoubled() {
        #expect(CSVFormat.field("Regué \"mucho\", y bien") == "\"Regué \"\"mucho\"\", y bien\"")
    }

    @Test func lineBreaksBecomeSpaces() {
        #expect(CSVFormat.field("uno\ndos\r\ntres") == "\"uno dos tres\"")
    }

    @Test func emptyFieldIsAPairOfQuotes() {
        #expect(CSVFormat.field("") == "\"\"")
    }
}

@MainActor
struct ProgressLogEditTests {

    private func makeContext() -> NSManagedObjectContext {
        let model = PersistenceController.shared.container.managedObjectModel
        return PersistenceController(inMemory: true, model: model).container.viewContext
    }

    @Test func editingAnEntryKeepsItsOriginalDate() throws {
        let context = makeContext()
        let log = ProgressLog(context: context)
        log.progressID = UUID()
        let original = Date(timeIntervalSince1970: 1_700_000_000)
        log.date = original
        log.note = "antes"
        log.category = "Riego"
        try context.save()

        ProgressLogHelper.editLog(log, note: "después", image: nil, category: "progress_irrigation", context: context)

        #expect(log.date == original)
        #expect(log.note == "después")
        #expect(log.category == "progress_irrigation")
    }
}
