import SwiftUI
import SwiftData

struct LessonSummaryView: View {
    @Environment(\.dismiss) private var dismiss
    let subtopic: Subtopic
    let accuracy: Double
    let xp: Int
    let answers: [AnswerLog]
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Spacer()
                summaryHeader
                statsGrid
                mistakesList
                Spacer()
                continueButton
            }
            .padding()
            .navigationTitle("Lesson Complete")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
    
    private var summaryHeader: some View {
        VStack(spacing: 12) {
            Image(systemName: accuracy >= 0.8 ? "star.fill" : "checkmark.circle.fill")
                .font(.system(size: 80))
                .foregroundStyle(accuracy >= 0.8 ? .yellow : .green)
            
            Text("\(Int(accuracy * 100))% Accuracy")
                .font(.largeTitle.bold())
            
            Text("+\(xp) XP")
                .font(.title2)
                .foregroundStyle(.orange)
        }
    }
    
    private var statsGrid: some View {
        HStack(spacing: 16) {
            StatBox(value: "\(answers.count)", label: "Questions")
            StatBox(value: "\(answers.filter { $0.isCorrect }.count)", label: "Correct")
            StatBox(value: "\(answers.filter { !$0.isCorrect }.count)", label: "To Review")
        }
    }
    
    private var mistakesList: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Review")
                    .font(.headline)
                
                if answers.allSatisfy({ $0.isCorrect }) {
                    HStack {
                        Image(systemName: "party.popper.fill")
                            .foregroundStyle(.orange)
                        Text("Perfect lesson! No mistakes to review.")
                            .foregroundStyle(.secondary)
                        Spacer()
                    }
                    .padding()
                    .background(Color(.secondarySystemBackground))
                    .cornerRadius(12)
                } else {
                    ForEach(answers.filter { !$0.isCorrect }, id: \.id) { log in
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Your answer: \(log.userAnswer)")
                                .font(.subheadline)
                            if let feedback = log.aiFeedback {
                                Text(feedback)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding()
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.red.opacity(0.1))
                        .cornerRadius(12)
                    }
                }
            }
        }
    }
    
    private var continueButton: some View {
        Button {
            dismiss()
        } label: {
            Text("Continue")
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.mathPathPrimary)
                .foregroundStyle(.white)
                .cornerRadius(16)
        }
        .buttonStyle(.plain)
    }
}

struct StatBox: View {
    let value: String
    let label: String
    
    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.title2.bold())
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(Color(.secondarySystemBackground))
        .cornerRadius(12)
    }
}
