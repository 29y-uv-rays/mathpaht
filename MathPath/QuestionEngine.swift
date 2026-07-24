import Foundation
import SwiftData

enum QuestionEngineError: Error {
    case offlineNoCache
    case invalidQuestionType
}

@MainActor
class QuestionEngine: ObservableObject {
    private let modelContext: ModelContext
    private let nimClient: NIMClient
    
    init(context: ModelContext, client: NIMClient = .shared) {
        self.modelContext = context
        self.nimClient = client
    }
    
    func ensureQuestions(for subtopic: Subtopic, minimum: Int = 5) async throws -> [CachedQuestion] {
        let cached = try fetchAvailableQuestions(for: subtopic)
        if cached.count >= minimum {
            return Array(cached.prefix(minimum))
        }
        
        let needed = max(minimum - cached.count, 3)
        let mastery = (try? fetchMastery(for: subtopic))?.score ?? 0
        
        do {
            let generated = try await nimClient.generateQuestions(for: subtopic, count: needed, recentMastery: mastery)
            for gq in generated {
                guard let questionType = mapQuestionType(gq.type) else { continue }
                let question = CachedQuestion(
                    id: gq.id,
                    subtopicID: subtopic.id,
                    questionType: questionType,
                    prompt: gq.prompt,
                    options: gq.options ?? [],
                    correctAnswer: gq.correctAnswer,
                    solutionSteps: gq.solutionSteps
                )
                modelContext.insert(question)
            }
            try modelContext.save()
        } catch {
            if cached.isEmpty {
                throw QuestionEngineError.offlineNoCache
            }
        }
        
        return Array(try fetchAvailableQuestions(for: subtopic).prefix(minimum))
    }
    
    func markAnswer(question: CachedQuestion, answer: String, subtopic: Subtopic?) async throws -> (correct: Bool, feedback: String) {
        let normalizedAnswer = answer.trimmingCharacters(in: .whitespacesAndNewlines)
        switch question.questionType {
        case .mcq:
            let isCorrect = normalizedAnswer.caseInsensitiveCompare(question.correctAnswer) == .orderedSame
            return (isCorrect, isCorrect ? "Correct!" : "That's not quite right. The correct answer is \(question.correctAnswer).")
        case .numeric:
            let isCorrect = normalizeNumeric(normalizedAnswer) == normalizeNumeric(question.correctAnswer)
            return (isCorrect, isCorrect ? "Correct!" : "That's not quite right. The correct answer is \(question.correctAnswer).")
        case .freeResponse:
            let result = try await nimClient.markFreeResponse(question: question, answer: normalizedAnswer)
            return (result.correct, result.shortExplanation)
        }
    }
    
    func consumeQuestion(_ question: CachedQuestion) {
        question.used = true
        try? modelContext.save()
    }
    
    private func fetchAvailableQuestions(for subtopic: Subtopic) throws -> [CachedQuestion] {
        let subtopicID = subtopic.id
        let descriptor = FetchDescriptor<CachedQuestion>(predicate: #Predicate { $0.subtopicID == subtopicID && $0.used == false })
        return try modelContext.fetch(descriptor)
    }
    
    private func fetchMastery(for subtopic: Subtopic) throws -> Mastery {
        let subtopicID = subtopic.id
        let descriptor = FetchDescriptor<Mastery>(predicate: #Predicate { $0.subtopicID == subtopicID })
        if let first = try modelContext.fetch(descriptor).first {
            return first
        }
        let m = Mastery(subtopicID: subtopic.id)
        modelContext.insert(m)
        return m
    }
    
    private func normalizeNumeric(_ value: String) -> String {
        let cleaned = value
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: ",", with: "")
            .lowercased()
        if cleaned.hasPrefix("$") && cleaned.hasSuffix("$") {
            return String(cleaned.dropFirst().dropLast())
        }
        return cleaned
    }
    
    private func mapQuestionType(_ value: String) -> QuestionType? {
        if value == "mcq" { return .mcq }
        if value == "numeric" { return .numeric }
        if value == "free_response" || value == "free response" { return .freeResponse }
        return nil
    }
}
