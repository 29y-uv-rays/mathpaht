import Foundation
import SwiftData

@MainActor
class ProgressionManager: ObservableObject {
    private let modelContext: ModelContext
    
    init(context: ModelContext) {
        self.modelContext = context
    }
    
    func completeLesson(subtopic: Subtopic, correctAnswers: Int, totalQuestions: Int, accuracy: Double) {
        let xp = xpForLesson(accuracy: accuracy, difficulty: subtopic.difficulty)
        addXP(xp)
        updateMastery(subtopic: subtopic, accuracy: accuracy)
        updateStreak()
        checkBadges(subtopic: subtopic, accuracy: accuracy)
        updateProfileLastLesson()
        try? modelContext.save()
    }
    
    func xpForLesson(accuracy: Double, difficulty: Difficulty) -> Int {
        let base = 10
        let difficultyMultiplier: Double
        switch difficulty {
        case .foundation: difficultyMultiplier = 1.0
        case .basic: difficultyMultiplier = 1.2
        case .intermediate: difficultyMultiplier = 1.5
        case .advanced: difficultyMultiplier = 2.0
        }
        let accuracyBonus = Int(accuracy * 10)
        return Int(Double(base + accuracyBonus) * difficultyMultiplier)
    }
    
    func addXP(_ amount: Int) {
        guard let profile = try? fetchProfile() else { return }
        profile.totalXP += amount
        try? modelContext.save()
    }
    
    func updateMastery(subtopic: Subtopic, accuracy: Double) {
        guard let mastery = try? fetchMastery(subtopicID: subtopic.id) else { return }
        let decayed = mastery.decayedScore
        let newScore = min(100, (decayed * 0.7) + (accuracy * 100 * 0.3))
        mastery.score = newScore
        mastery.lastPracticedAt = Date()
        try? modelContext.save()
    }
    
    func updateStreak() {
        guard let streak = try? fetchStreak() else { return }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        
        guard let lastDate = streak.lastActiveDate else {
            streak.currentStreak = 1
            streak.lastActiveDate = today
            try? modelContext.save()
            return
        }
        
        let lastDay = calendar.startOfDay(for: lastDate)
        if calendar.isDateInToday(lastDay) {
            return
        } else if calendar.isDateInYesterday(lastDay) {
            streak.currentStreak += 1
        } else {
            if streak.freezeTokens > 0 {
                streak.freezeTokens -= 1
                streak.currentStreak += 1
            } else {
                streak.currentStreak = 1
            }
        }
        
        if streak.currentStreak > streak.longestStreak {
            streak.longestStreak = streak.currentStreak
        }
        
        if streak.currentStreak % 7 == 0 {
            streak.freezeTokens += 1
        }
        
        streak.lastActiveDate = today
        try? modelContext.save()
    }
    
    func checkBadges(subtopic: Subtopic, accuracy: Double) {
        let badges = (try? modelContext.fetch(FetchDescriptor<Badge>())) ?? []
        for badge in badges {
            if badge.earnedAt != nil { continue }
            var earned = false
            switch badge.id {
            case "first_lesson":
                earned = true
            case "three_day_streak":
                earned = (try? fetchStreak().currentStreak) ?? 0 >= 3
            case "week_streak":
                earned = (try? fetchStreak().currentStreak) ?? 0 >= 7
            case "surds_master":
                earned = subtopic.id.hasPrefix("surds") && accuracy >= 0.8
            case "trig_master":
                earned = subtopic.id.hasPrefix("trig_") && accuracy >= 0.8
            case "hundred_xp":
                earned = (try? fetchProfile().totalXP) ?? 0 >= 100
            default: break
            }
            if earned {
                badge.earnedAt = Date()
            }
        }
        try? modelContext.save()
    }
    
    func level(from xp: Int) -> Int {
        return 1 + Int(sqrt(Double(xp) / 100.0))
    }
    
    private func updateProfileLastLesson() {
        guard let profile = try? fetchProfile() else { return }
        profile.lastCompletedLessonAt = Date()
        try? modelContext.save()
    }
    
    private func fetchProfile() throws -> UserProfile {
        if let profile = try modelContext.fetch(FetchDescriptor<UserProfile>()).first {
            return profile
        }
        let profile = UserProfile()
        modelContext.insert(profile)
        return profile
    }
    
    private func fetchMastery(subtopicID: String) throws -> Mastery {
        let descriptor = FetchDescriptor<Mastery>(predicate: #Predicate { $0.subtopicID == subtopicID })
        if let first = try modelContext.fetch(descriptor).first {
            return first
        }
        let m = Mastery(subtopicID: subtopicID)
        modelContext.insert(m)
        return m
    }
    
    private func fetchStreak() throws -> StreakState {
        if let streak = try modelContext.fetch(FetchDescriptor<StreakState>()).first {
            return streak
        }
        let streak = StreakState()
        modelContext.insert(streak)
        return streak
    }
}
