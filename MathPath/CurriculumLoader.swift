import Foundation
import SwiftData

enum CurriculumLoaderError: Error {
    case missingBundleFile
    case decodeFailed(Error)
}

struct CurriculumLoader {
    static func loadCurriculumIfNeeded(context: ModelContext) throws {
        let existing = try? context.fetch(FetchDescriptor<Topic>())
        guard existing?.isEmpty ?? true else { return }
        
        guard let url = Bundle.main.url(forResource: "curriculum", withExtension: "json") else {
            throw CurriculumLoaderError.missingBundleFile
        }
        
        let data = try Data(contentsOf: url)
        let container = try JSONDecoder().decode(CurriculumContainer.self, from: data)
        
        var topicOrder = 0
        var allSubtopics: [Subtopic] = []
        for topicData in container.major_topics {
            let topic = Topic(
                id: topicData.id,
                name: topicData.name,
                topicDescription: topicData.description,
                order: topicOrder,
                prerequisiteTopicIDs: topicData.prerequisites
            )
            context.insert(topic)
            
            for subtopicData in topicData.subtopics {
                let subtopic = Subtopic(
                    id: subtopicData.id,
                    topicID: topicData.id,
                    name: subtopicData.name,
                    concepts: subtopicData.concepts,
                    skills: subtopicData.skills,
                    formulasAndMethods: subtopicData.formulas_and_methods,
                    commonMistakes: subtopicData.common_mistakes,
                    difficulty: Difficulty(rawValue: subtopicData.difficulty) ?? .basic,
                    prerequisiteSubtopicIDs: []
                )
                context.insert(subtopic)
                allSubtopics.append(subtopic)
            }
            topicOrder += 1
        }
        
        buildPrerequisites(subtopics: allSubtopics, topics: container.major_topics)
        
        let profile = UserProfile()
        context.insert(profile)
        
        let streak = StreakState()
        context.insert(streak)
        
        let defaultBadges = [
            Badge(id: "first_lesson", name: "First Steps", description: "Complete your first lesson", iconName: "star.fill"),
            Badge(id: "three_day_streak", name: "On Fire", description: "Reach a 3-day streak", iconName: "flame.fill"),
            Badge(id: "week_streak", name: "Week Strong", description: "Reach a 7-day streak", iconName: "calendar.badge.clock"),
            Badge(id: "surds_master", name: "Surds Master", description: "Master a Surds subtopic", iconName: "square.root"),
            Badge(id: "trig_master", name: "Trig Master", description: "Master a Trigonometry subtopic", iconName: "function"),
            Badge(id: "hundred_xp", name: "Century", description: "Earn 100 XP", iconName: "100.circle.fill")
        ]
        for badge in defaultBadges {
            context.insert(badge)
        }
        
        try context.save()
    }
    
    private static func buildPrerequisites(subtopics: [Subtopic], topics: [CurriculumTopic]) {
        let topicOrder = topics.map { $0.id }
        let subtopicsByTopic = Dictionary(grouping: subtopics, by: { $0.topicID })
        
        for subtopic in subtopics {
            var prereqs: [String] = []
            
            // Within the same topic, the previous subtopic is a prerequisite
            if let topicSubtopics = subtopicsByTopic[subtopic.topicID] {
                let sorted = topicSubtopics.sorted { a, b in a.id < b.id }
                if let currentIndex = sorted.firstIndex(where: { $0.id == subtopic.id }), currentIndex > 0 {
                    prereqs.append(sorted[currentIndex - 1].id)
                }
            }
            
            // The last subtopic of each prerequisite topic is also a prerequisite
            if let topic = topics.first(where: { $0.id == subtopic.topicID }) {
                for prereqTopicID in topic.prerequisites {
                    if let prereqSubtopics = subtopicsByTopic[prereqTopicID] {
                        let sorted = prereqSubtopics.sorted { a, b in a.id < b.id }
                        if let last = sorted.last {
                            prereqs.append(last.id)
                        }
                    }
                }
            }
            
            subtopic.prerequisiteSubtopicIDs = prereqs
        }
    }
}
