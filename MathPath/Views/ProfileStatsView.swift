import SwiftUI
import SwiftData

struct ProfileStatsView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var profile: UserProfile?
    @State private var streak: StreakState?
    @State private var badges: [Badge] = []
    @State private var masteries: [Mastery] = []
    @State private var subtopics: [Subtopic] = []
    @State private var level: Int = 1
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    profileHeader
                    statsGrid
                    badgesSection
                    masterySection
                }
                .padding()
            }
            .navigationTitle("Profile")
        }
        .onAppear {
            loadData()
        }
    }
    
    private func loadData() {
        profile = (try? modelContext.fetch(FetchDescriptor<UserProfile>()))?.first
        streak = (try? modelContext.fetch(FetchDescriptor<StreakState>()))?.first
        badges = (try? modelContext.fetch(FetchDescriptor<Badge>())) ?? []
        masteries = (try? modelContext.fetch(FetchDescriptor<Mastery>())) ?? []
        subtopics = (try? modelContext.fetch(FetchDescriptor<Subtopic>())) ?? []
        level = ProgressionManager(context: modelContext).level(from: profile?.totalXP ?? 0)
    }
    
    private var profileHeader: some View {
        VStack(spacing: 8) {
            Image(systemName: "person.circle.fill")
                .font(.system(size: 80))
                .foregroundStyle(Color.mathPathSecondary)
            Text(profile?.name ?? "Learner")
                .font(.title.bold())
            Text("Level \(level)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding()
    }
    
    private var statsGrid: some View {
        HStack(spacing: 16) {
            StatBox(value: "\(profile?.totalXP ?? 0)", label: "Total XP")
            StatBox(value: "\(streak?.currentStreak ?? 0)", label: "Streak")
            StatBox(value: "\(streak?.longestStreak ?? 0)", label: "Best")
        }
    }
    
    private var badgesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Badges")
                .font(.title3.bold())
            
            if badges.isEmpty {
                Text("No badges yet. Keep practicing!")
                    .foregroundStyle(.secondary)
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 80))], spacing: 16) {
                    ForEach(badges, id: \.id) { badge in
                        BadgeView(badge: badge)
                    }
                }
            }
        }
    }
    
    private var masterySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Mastery")
                .font(.title3.bold())
            
            ForEach(masteries, id: \.subtopicID) { mastery in
                if let subtopic = subtopics.first(where: { $0.id == mastery.subtopicID }) {
                    HStack {
                        Text(subtopic.name)
                            .font(.subheadline)
                        Spacer()
                        Text("\(Int(mastery.decayedScore))%")
                            .font(.caption.bold())
                    }
                    ProgressView(value: min(max(mastery.decayedScore, 0), 100), total: 100)
                        .tint(mastery.decayedScore >= 80 ? .green : mastery.decayedScore >= 60 ? .orange : .gray)
                }
            }
        }
    }
}

struct BadgeView: View {
    let badge: Badge
    
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: badge.earnedAt != nil ? badge.iconName : "questionmark.circle")
                .font(.system(size: 32))
                .foregroundStyle(badge.earnedAt != nil ? Color.mathPathPrimary : .gray)
            Text(badge.name)
                .font(.caption)
                .multilineTextAlignment(.center)
                .lineLimit(2)
        }
        .frame(width: 80)
        .opacity(badge.earnedAt != nil ? 1.0 : 0.5)
    }
}
