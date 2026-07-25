import SwiftUI
import SwiftData

@main
struct MathPathApp: App {
    private let modelContainer: ModelContainer
    
    init() {
        do {
            let schema = Schema([UserProfile.self, Topic.self, Subtopic.self, Mastery.self, CachedQuestion.self, LessonAttempt.self, AnswerLog.self, StreakState.self, ChatMessage.self, Badge.self])
            let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
            modelContainer = try ModelContainer(for: schema, configurations: [config])
            seedCurriculum()
        } catch {
            fatalError("Could not initialize SwiftData container: \(error)")
        }
    }
    
    var body: some Scene {
        WindowGroup {
            MainTabView()
                .modelContainer(modelContainer)
                .preferredColorScheme(.dark)
                .task {
                    scheduleDefaultReminderIfPermitted()
                }
        }
    }

    private func scheduleDefaultReminderIfPermitted() {
        let env = ProcessInfo.processInfo.environment
        if env["MATHPATH_UI_TESTING"] == "1" || env["UITESTING"] == "1" {
            return
        }
        let args = ProcessInfo.processInfo.arguments
        if args.contains("--ui-testing") || args.contains("MATHPATH_UI_TESTING=1") {
            return
        }
        scheduleDefaultReminder()
    }
    
    private func seedCurriculum() {
        let context = ModelContext(modelContainer)
        do {
            try CurriculumLoader.loadCurriculumIfNeeded(context: context)
        } catch {
            print("Failed to seed curriculum: \(error)")
        }
    }
    
    private func scheduleDefaultReminder() {
        let context = ModelContext(modelContainer)
        guard let profile = try? context.fetch(FetchDescriptor<UserProfile>()).first else { return }
        NotificationManager.shared.scheduleStreakReminder(hour: profile.notificationHour, minute: profile.notificationMinute)
    }
}
