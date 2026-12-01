import Testing
import Foundation
import CoreData
import UIKit
@testable import CosechiOs

struct PasswordHasherTests {

    /// Vectores de prueba conocidos de PBKDF2-HMAC-SHA256 (RFC 7914, sección 11).
    @Test func pbkdf2MatchesKnownVectors() {
        let salt = Data("salt".utf8)
        #expect(PasswordHasher.pbkdf2(password: "password", salt: salt, iterations: 1)
                == "120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b")
        #expect(PasswordHasher.pbkdf2(password: "password", salt: salt, iterations: 2)
                == "ae4d0c95af6b46d32d0adff928f06dd02a303f8ef3c251dfd6e2d85a95474c43")
    }

    @Test func newHashVerifiesOnlyTheRightPassword() {
        let salt = randomSalt()
        let stored = PasswordHasher.hash(password: "huerto123", salt: salt, iterations: 1_000)
        #expect(!PasswordHasher.isLegacy(stored))
        #expect(PasswordHasher.verify(password: "huerto123", salt: salt, stored: stored))
        #expect(!PasswordHasher.verify(password: "huerto124", salt: salt, stored: stored))
    }

    @Test func oldSha256HashesStillWork() {
        let salt = randomSalt()
        let legacy = sha256Hex(password: "huerto123", salt: salt)
        #expect(PasswordHasher.isLegacy(legacy))
        #expect(PasswordHasher.verify(password: "huerto123", salt: salt, stored: legacy))
        #expect(!PasswordHasher.verify(password: "otra", salt: salt, stored: legacy))
    }
}

@MainActor
struct StepProgressReadTests {

    @Test func checkingAStepDoesNotWriteToTheStore() throws {
        let model = PersistenceController.shared.container.managedObjectModel
        let context = PersistenceController(inMemory: true, model: model).container.viewContext
        let user = User(context: context)
        user.userID = UUID(); user.username = "Ana"; user.email = "ana@correo.com"
        let step = Step(context: context)
        step.stepID = UUID(); step.title = "step_germination"
        try context.save()

        #expect(!StepProgressHelper.isCompleted(step, userID: user.userID!, context: context))
        #expect(!context.hasChanges)
        #expect(try context.count(for: StepProgress.fetchRequest()) == 0)

        StepProgressHelper.toggleStep(step, userID: user.userID!, context: context)
        #expect(StepProgressHelper.isCompleted(step, userID: user.userID!, context: context))
    }
}

struct ImageResizeTests {

    private func image(width: CGFloat, height: CGFloat, scale: CGFloat) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        return UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format).image { ctx in
            UIColor.green.setFill(); ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }
    }

    @Test func largeImageIsReducedToTheLimitInRealPixels() {
        let resized = image(width: 1000, height: 500, scale: 3).resizeTo(maxDimension: 1024)
        #expect(resized.size.width * resized.scale == 1024)
        #expect(resized.size.height * resized.scale == 512)
    }

    @Test func smallImageIsNotEnlarged() {
        let small = image(width: 200, height: 100, scale: 1)
        let resized = small.resizeTo(maxDimension: 1024)
        #expect(resized.size.width * resized.scale == 200)
    }
}
