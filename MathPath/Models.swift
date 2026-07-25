import Foundation
import SwiftData

// MARK: - Curriculum JSON Models

struct CurriculumContainer: Codable {
    let subject: String
    let major_topics: [CurriculumTopic]
}

struct CurriculumTopic: Codable {
    let id: String
    let name: String
    let description: String?
    let prerequisites: [String]
    let subtopics: [CurriculumSubtopic]
}

struct CurriculumSubtopic: Codable {
    let id: String
    let name: String
    let concepts: [String]
    let skills: [String]
    let formulas_and_methods: [String]
    let common_mistakes: [String]
    let difficulty: String
}

// MARK: - Enums

enum QuestionType: String, Codable, CaseIterable {
    case mcq = "mcq"
    case numeric = "numeric"
    case freeResponse = "free_response"
}

enum Difficulty: String, Codable, CaseIterable {
    case foundation = "foundation"
    case basic = "basic"
    case intermediate = "intermediate"
    case advanced = "advanced"
}

enum ChatRole: String, Codable {
    case user = "user"
    case assistant = "assistant"
    case system = "system"
}

// MARK: - SwiftData Models

@Model
final class Topic {
    @Attribute(.unique) var id: String
    var name: String
    var topicDescription: String?
    var order: Int
    var prerequisiteTopicIDs: [String]
    
    init(id: String, name: String, topicDescription: String? = nil, order: Int, prerequisiteTopicIDs: [String] = []) {
        self.id = id
        self.name = name
        self.topicDescription = topicDescription
        self.order = order
        self.prerequisiteTopicIDs = prerequisiteTopicIDs
    }
}

@Model
final class Subtopic {
    @Attribute(.unique) var id: String
    var topicID: String
    var name: String
    var concepts: [String]
    var skills: [String]
    var formulasAndMethods: [String]
    var commonMistakes: [String]
    var difficulty: Difficulty
    var prerequisiteSubtopicIDs: [String]
    
    init(id: String, topicID: String, name: String, concepts: [String], skills: [String], formulasAndMethods: [String], commonMistakes: [String], difficulty: Difficulty, prerequisiteSubtopicIDs: [String] = []) {
        self.id = id
        self.topicID = topicID
        self.name = name
        self.concepts = concepts
        self.skills = skills
        self.formulasAndMethods = formulasAndMethods
        self.commonMistakes = commonMistakes
        self.difficulty = difficulty
        self.prerequisiteSubtopicIDs = prerequisiteSubtopicIDs
    }
}

@Model
final class Mastery {
    @Attribute(.unique) var subtopicID: String
    var score: Double
    var lastPracticedAt: Date
    var decayRate: Double
    
    init(subtopicID: String, score: Double = 0, lastPracticedAt: Date = Date.distantPast, decayRate: Double = 0.05) {
        self.subtopicID = subtopicID
        self.score = score
        self.lastPracticedAt = lastPracticedAt
        self.decayRate = decayRate
    }
}

@Model
final class CachedQuestion {
    @Attribute(.unique) var id: String
    var subtopicID: String
    var questionType: QuestionType
    var prompt: String
    var options: [String]
    var correctAnswer: String
    var solutionSteps: String
    var used: Bool
    var cachedAt: Date
    
    init(id: String, subtopicID: String, questionType: QuestionType, prompt: String, options: [String], correctAnswer: String, solutionSteps: String, used: Bool = false) {
        self.id = id
        self.subtopicID = subtopicID
        self.questionType = questionType
        self.prompt = prompt
        self.options = options
        self.correctAnswer = correctAnswer
        self.solutionSteps = solutionSteps
        self.used = used
        self.cachedAt = Date()
    }
}

@Model
final class LessonAttempt {
    @Attribute(.unique) var id: String
    var subtopicID: String
    var startedAt: Date
    var endedAt: Date?
    var accuracy: Double
    var xpEarned: Int
    var totalQuestions: Int
    var correctAnswers: Int
    
    init(id: String, subtopicID: String, startedAt: Date, totalQuestions: Int) {
        self.id = id
        self.subtopicID = subtopicID
        self.startedAt = startedAt
        self.totalQuestions = totalQuestions
        self.accuracy = 0
        self.xpEarned = 0
        self.correctAnswers = 0
    }
}

@Model
final class AnswerLog {
    @Attribute(.unique) var id: String
    var attemptID: String
    var questionID: String
    var userAnswer: String
    var isCorrect: Bool
    var aiFeedback: String?
    var submittedAt: Date
    
    init(id: String, attemptID: String, questionID: String, userAnswer: String, isCorrect: Bool, aiFeedback: String? = nil) {
        self.id = id
        self.attemptID = attemptID
        self.questionID = questionID
        self.userAnswer = userAnswer
        self.isCorrect = isCorrect
        self.aiFeedback = aiFeedback
        self.submittedAt = Date()
    }
}

@Model
final class StreakState {
    @Attribute(.unique) var id: String
    var currentStreak: Int
    var longestStreak: Int
    var freezeTokens: Int
    var lastActiveDate: Date?
    
    init() {
        self.id = "main"
        self.currentStreak = 0
        self.longestStreak = 0
        self.freezeTokens = 0
        self.lastActiveDate = nil
    }
}

@Model
final class ChatMessage {
    @Attribute(.unique) var id: String
    var role: String
    var content: String
    var timestamp: Date
    var relatedSubtopicID: String?
    
    init(id: String, role: String, content: String, relatedSubtopicID: String? = nil) {
        self.id = id
        self.role = role
        self.content = content
        self.timestamp = Date()
        self.relatedSubtopicID = relatedSubtopicID
    }
}

@Model
final class UserProfile {
    @Attribute(.unique) var id: String
    var name: String
    var heartsEnabled: Bool
    var difficulty: String
    var totalXP: Int
    var notificationHour: Int
    var notificationMinute: Int
    var createdAt: Date
    var lastCompletedLessonAt: Date?
    
    init() {
        self.id = "main"
        self.name = "Learner"
        self.heartsEnabled = true
        self.difficulty = "normal"
        self.totalXP = 0
        self.notificationHour = 19
        self.notificationMinute = 0
        self.createdAt = Date()
    }
}

@Model
final class Badge {
    @Attribute(.unique) var id: String
    var name: String
    var details: String
    var earnedAt: Date?
    var iconName: String

    init(id: String, name: String, details: String, iconName: String) {
        self.id = id
        self.name = name
        self.details = details
        self.earnedAt = nil
        self.iconName = iconName
    }
}
