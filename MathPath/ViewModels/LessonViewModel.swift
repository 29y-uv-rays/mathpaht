import Foundation
import SwiftData

@MainActor
class LessonViewModel: ObservableObject {
    private let modelContext: ModelContext
    private let questionEngine: QuestionEngine
    private let progressionManager: ProgressionManager
    
    @Published var subtopic: Subtopic
    @Published var questions: [CachedQuestion] = []
    @Published var currentIndex: Int = 0
    @Published var answers: [String] = []
    @Published var feedback: [String?] = []
    @Published var correctness: [Bool?] = []
    @Published var isEvaluating: Bool = false
    @Published var isLoading: Bool = true
    @Published var errorMessage: String?
    @Published var hearts: Int = 5
    @Published var lessonFinished: Bool = false
    @Published var xpEarned: Int = 0
    @Published var accuracy: Double = 0
    @Published var startedAt: Date = Date()
    @Published var answerLog: [AnswerLog] = []
    @Published var heartsEnabled: Bool = true
    @Published var showAPIKeySheet: Bool = false
    
    init(context: ModelContext, subtopic: Subtopic) {
        self.modelContext = context
        self.subtopic = subtopic
        self.questionEngine = QuestionEngine(context: context)
        self.progressionManager = ProgressionManager(context: context)
    }
    
    func startLesson() async {
        isLoading = true
        do {
            questions = try await questionEngine.ensureQuestions(for: subtopic, minimum: 5)
            answers = Array(repeating: "", count: questions.count)
            feedback = Array(repeating: nil, count: questions.count)
            correctness = Array(repeating: nil, count: questions.count)
            startedAt = Date()
            
            let profile = try? modelContext.fetch(FetchDescriptor<UserProfile>()).first
            heartsEnabled = profile?.heartsEnabled ?? true
            hearts = heartsEnabled ? 5 : -1
        } catch {
            errorMessage = "Could not load questions. Check your network or API key."
        }
        isLoading = false
    }
    
    var currentQuestion: CachedQuestion? {
        guard currentIndex < questions.count else { return nil }
        return questions[currentIndex]
    }
    
    var isGameOver: Bool {
        heartsEnabled && hearts == 0
    }
    
    func submitAnswer(_ answer: String) async {
        guard let question = currentQuestion, !isEvaluating, !isGameOver else { return }
        isEvaluating = true
        answers[currentIndex] = answer
        
        do {
            let result = try await questionEngine.markAnswer(question: question, answer: answer, subtopic: subtopic)
            correctness[currentIndex] = result.correct
            feedback[currentIndex] = result.feedback
            
            if !result.correct && heartsEnabled && hearts > 0 {
                hearts -= 1
            }

            let log = AnswerLog(
                id: UUID().uuidString,
                attemptID: "",
                questionID: question.id,
                userAnswer: answer,
                isCorrect: result.correct,
                aiFeedback: result.feedback
            )
            answerLog.append(log)
            questionEngine.consumeQuestion(question)
        } catch let error as NIMError {
            handleAIError(error)
        } catch {
            feedback[currentIndex] = "Unable to mark answer right now. Please try again."
            correctness[currentIndex] = false
        }

        isEvaluating = false
    }

    /// Map an NIM-specific error to the appropriate UX state. Never echoes
    /// the secret; surfaces the configure-key CTA on `noAPIKey`.
    private func handleAIError(_ error: NIMError) {
        switch error {
        case .noAPIKey:
            feedback[currentIndex] = "Free-response marking needs your NVIDIA NIM API key. Tap “Open Settings” below to add one."
            correctness[currentIndex] = false
            errorMessage = "Add your NVIDIA NIM API key in Settings to enable AI marking."
            showAPIKeySheet = true
        case .malformedJSON, .decodingError, .apiError, .invalidResponse, .invalidURL, .networkError, .maxRetriesReached:
            feedback[currentIndex] = "Unable to mark answer right now. Please try again."
            correctness[currentIndex] = false
            errorMessage = "AI marking failed. Check your network or API key, then retry."
        }
    }
    
    func nextQuestion() {
        if isGameOver {
            finishLesson()
            return
        }
        if currentIndex < questions.count - 1 {
            currentIndex += 1
        } else {
            finishLesson()
        }
    }
    
    func finishLesson() {
        guard !lessonFinished else { return }
        lessonFinished = true
        let correctCount = correctness.compactMap { $0 }.filter { $0 }.count
        let total = questions.count
        accuracy = total > 0 ? Double(correctCount) / Double(total) : 0
        let xp = progressionManager.xpForLesson(accuracy: accuracy, difficulty: subtopic.difficulty)
        xpEarned = xp
        
        let attempt = LessonAttempt(
            id: UUID().uuidString,
            subtopicID: subtopic.id,
            startedAt: startedAt,
            totalQuestions: total
        )
        attempt.correctAnswers = correctCount
        attempt.accuracy = accuracy
        attempt.xpEarned = xp
        attempt.endedAt = Date()
        modelContext.insert(attempt)
        
        for var log in answerLog {
            log.attemptID = attempt.id
            modelContext.insert(log)
        }
        
        progressionManager.completeLesson(subtopic: subtopic, correctAnswers: correctCount, totalQuestions: total, accuracy: accuracy)
    }
}
