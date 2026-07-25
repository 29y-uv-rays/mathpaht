import XCTest
import SwiftData
@testable import MathPath

@MainActor
final class MathPathTests: XCTestCase {
    private var container: ModelContainer!
    private var context: ModelContext!

    override func setUpWithError() throws {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        container = try ModelContainer(
            for: Mastery.self, CachedQuestion.self,
            configurations: config
        )
        context = container.mainContext
    }

    override func tearDownWithError() throws {
        container = nil
        context = nil
    }

    func testMasteryDecay() throws {
        let mastery = Mastery(
            subtopicID: "surds_test",
            score: 100,
            lastPracticedAt: Date().addingTimeInterval(-86400 * 10)
        )
        context.insert(mastery)
        XCTAssertLessThan(mastery.decayedScore, 100)
        XCTAssertGreaterThanOrEqual(mastery.decayedScore, 0)
    }

    func testDifficultyEnum() {
        let diff = Difficulty(rawValue: "advanced")
        XCTAssertEqual(diff, .advanced)
    }

    func testQuestionTypeValidation() throws {
        let question = CachedQuestion(
            id: "q1",
            subtopicID: "surds_test",
            questionType: .mcq,
            prompt: "What is sqrt(4)?",
            options: ["1", "2", "3"],
            correctAnswer: "2",
            solutionSteps: "sqrt(4) = 2"
        )
        context.insert(question)
        XCTAssertEqual(question.questionType, .mcq)
    }
}
