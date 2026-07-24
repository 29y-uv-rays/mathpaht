import SwiftUI
import SwiftData

struct PathView: View {
    private let modelContext: ModelContext
    @StateObject private var viewModel: PathViewModel
    @State private var selectedSubtopic: Subtopic?
    
    init(context: ModelContext) {
        self.modelContext = context
        _viewModel = StateObject(wrappedValue: PathViewModel(context: context))
    }
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    header
                    topicsList
                }
                .padding()
            }
            .navigationTitle("MathPath")
            .onAppear {
                viewModel.loadData()
            }
            .fullScreenCover(item: $selectedSubtopic) { subtopic in
                LessonView(subtopic: subtopic, context: modelContext)
            }
        }
    }
    
    private var header: some View {
        HStack(spacing: 16) {
            StatBadge(icon: "flame.fill", value: "\(viewModel.currentStreak)", label: "Streak", color: .orange)
            StatBadge(icon: "star.fill", value: "\(viewModel.userXP)", label: "XP", color: .yellow)
        }
    }
    
    private var topicsList: some View {
        VStack(alignment: .leading, spacing: 24) {
            ForEach(viewModel.topics, id: \.id) { topic in
                topicSection(topic: topic)
            }
        }
    }
    
    private func topicSection(topic: Topic) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(topic.name)
                .font(.title2.bold())
                .foregroundStyle(.primary)
            
            let topicSubtopics = viewModel.subtopics.filter { $0.topicID == topic.id }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 80))], spacing: 16) {
                ForEach(topicSubtopics, id: \.id) { subtopic in
                    nodeButton(for: subtopic)
                }
            }
        }
    }
    
    private func nodeButton(for subtopic: Subtopic) -> some View {
        let unlocked = viewModel.isUnlocked(subtopic)
        let color = nodeColor(for: subtopic)
        let score = viewModel.masteryScore(for: subtopic)
        
        return Button {
            if unlocked {
                selectedSubtopic = subtopic
            }
        } label: {
            VStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill(color.opacity(0.2))
                        .frame(width: 72, height: 72)
                    Image(systemName: unlocked ? "checkmark.circle.fill" : "lock.fill")
                        .font(.system(size: 28))
                        .foregroundStyle(color)
                }
                Text(subtopic.name)
                    .font(.caption)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                if score > 0 {
                    Text("\(Int(score))%")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 100)
        }
        .buttonStyle(.plain)
        .disabled(!unlocked)
        .opacity(unlocked ? 1.0 : 0.6)
    }
    
    private func nodeColor(for subtopic: Subtopic) -> Color {
        switch viewModel.masteryColor(for: subtopic) {
        case "mastered": return .mathPathMastered
        case "completed": return .mathPathSuccess
        case "started": return .mathPathUnlocked
        case "locked": return .mathPathLocked
        default: return .mathPathUnlocked
        }
    }
}

struct StatBadge: View {
    let icon: String
    let value: String
    let label: String
    let color: Color
    
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .foregroundStyle(color)
            VStack(alignment: .leading, spacing: 2) {
                Text(value)
                    .font(.headline.bold())
                Text(label)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .cornerRadius(12)
    }
}
