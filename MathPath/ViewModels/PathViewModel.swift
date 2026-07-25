import Foundation
import SwiftData

@MainActor
class PathViewModel: ObservableObject {
    private let modelContext: ModelContext
    @Published var topics: [Topic] = []
    @Published var subtopics: [Subtopic] = []
    @Published var masteries: [String: Mastery] = [:]
    @Published var userXP: Int = 0
    @Published var currentStreak: Int = 0
    @Published var selectedSubtopic: Subtopic?
    @Published var errorMessage: String?
    
    init(context: ModelContext) {
        self.modelContext = context
        loadData()
    }
    
    func loadData() {
        do {
            let topicDescriptor = FetchDescriptor<Topic>(sortBy: [SortDescriptor(\.order)])
            topics = try modelContext.fetch(topicDescriptor)
            
            let subtopicDescriptor = FetchDescriptor<Subtopic>(sortBy: [SortDescriptor(\.id)])
            subtopics = try modelContext.fetch(subtopicDescriptor)
            
            let masteryDescriptor = FetchDescriptor<Mastery>()
            let allMasteries = try modelContext.fetch(masteryDescriptor)
            masteries = Dictionary(uniqueKeysWithValues: allMasteries.map { ($0.subtopicID, $0) })
            
            let profile = try? modelContext.fetch(FetchDescriptor<UserProfile>()).first
            userXP = profile?.totalXP ?? 0
            
            let streak = try? modelContext.fetch(FetchDescriptor<StreakState>()).first
            currentStreak = streak?.currentStreak ?? 0
        } catch {
            errorMessage = "Failed to load curriculum."
        }
    }
    
    func isUnlocked(_ subtopic: Subtopic) -> Bool {
        guard !subtopic.prerequisiteSubtopicIDs.isEmpty else { return true }
        return subtopic.prerequisiteSubtopicIDs.allSatisfy { id in
            guard let mastery = masteries[id] else { return false }
            return mastery.decayedScore >= 60
        }
    }
    
    func masteryColor(for subtopic: Subtopic) -> String {
        guard let mastery = masteries[subtopic.id] else { return "locked" }
        let score = mastery.decayedScore
        if score >= 80 { return "mastered" }
        if score >= 60 { return "completed" }
        if score > 0 { return "started" }
        return "unlocked"
    }
    
    func masteryScore(for subtopic: Subtopic) -> Double {
        guard let mastery = masteries[subtopic.id] else { return 0 }
        return mastery.decayedScore
    }
}
