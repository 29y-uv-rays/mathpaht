import XCTest
import SwiftData
@testable import MathPath

final class MathPathTests: XCTestCase {
    func testMasteryDecay() {
        let mastery = Mastery(subtopicID: "surds_test")
        mastery.score = 100
        mastery.lastPracticedAt = Date().addingTimeInterval(-86400 * 10)
        XCTAssertLessThan(mastery.decayedScore, 100)
        XCTAssertGreaterThanOrEqual(mastery.decayedScore, 0)
    }
    
    func testDifficultyEnum() {
        let diff = Difficulty(rawValue: "advanced")
        XCTAssertEqual(diff, .advanced)
    }
    
    func testQuestionTypeValidation() {
        let question = CachedQuestion(
            id: "q1",
            subtopicID: "surds_test",
            questionType: .mcq,
            prompt: "What is sqrt(4)?",
            options: ["1", "2", "3"],
            correctAnswer: "2",
            solutionSteps: "sqrt(4) = 2"
        )
        XCTAssertEqual(question.questionType, .mcq)
    }
}
