import SwiftUI
import SwiftData

struct LessonView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel: LessonViewModel
    @State private var showSummary = false
    
    init(subtopic: Subtopic, context: ModelContext) {
        _viewModel = StateObject(wrappedValue: LessonViewModel(context: context, subtopic: subtopic))
    }
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                lessonHeader
                ProgressView(value: Double(viewModel.currentIndex + 1), total: max(Double(viewModel.questions.count), 1))
                    .padding(.horizontal)
                lessonContent
            }
            .navigationTitle(viewModel.subtopic.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
        .task {
            await viewModel.startLesson()
        }
        .onChange(of: viewModel.lessonFinished) { _, finished in
            if finished { showSummary = true }
        }
        .sheet(isPresented: $viewModel.showAPIKeySheet) {
            SettingsView()
                .presentationDetents([.large])
        }
        .fullScreenCover(isPresented: $showSummary) {
            LessonSummaryView(
                subtopic: viewModel.subtopic,
                accuracy: viewModel.accuracy,
                xp: viewModel.xpEarned,
                answers: viewModel.answerLog
            )
        }
    }
    
    private var lessonHeader: some View {
        HStack {
            if viewModel.heartsEnabled {
                HStack(spacing: 4) {
                    ForEach(0..<5, id: \.self) { index in
                        Image(systemName: index < viewModel.hearts ? "heart.fill" : "heart")
                            .foregroundStyle(index < viewModel.hearts ? .red : .gray)
                    }
                }
            }
            Spacer()
            Text("Q\(viewModel.currentIndex + 1)/\(viewModel.questions.count)")
                .font(.headline)
        }
        .padding()
    }
    
    @ViewBuilder
    private var lessonContent: some View {
        if viewModel.isLoading {
            Spacer()
            VStack(spacing: 16) {
                ProgressView()
                Text("Loading questions...")
                    .foregroundStyle(.secondary)
            }
            Spacer()
        } else if let error = viewModel.errorMessage {
            Spacer()
            VStack(spacing: 16) {
                Image(systemName: "wifi.exclamationmark")
                    .font(.largeTitle)
                    .foregroundStyle(.secondary)
                Text(error)
                    .multilineTextAlignment(.center)
                    .padding()
                Button("Try Again") {
                    Task { await viewModel.startLesson() }
                }
                .buttonStyle(.borderedProminent)
            }
            Spacer()
        } else if let question = viewModel.currentQuestion {
            QuestionView(
                question: question,
                feedback: viewModel.feedback[safe: viewModel.currentIndex] ?? nil,
                isCorrect: viewModel.correctness[safe: viewModel.currentIndex] ?? nil,
                isEvaluating: viewModel.isEvaluating,
                heartsEnabled: viewModel.heartsEnabled,
                isGameOver: viewModel.isGameOver,
                onSubmit: { answer in
                    Task { await viewModel.submitAnswer(answer) }
                },
                onNext: {
                    viewModel.nextQuestion()
                }
            )
            .padding()
        } else {
            Spacer()
            Text("No questions available.")
            Spacer()
        }
    }
}

extension Array {
    subscript(safe index: Int) -> Element? {
        return indices.contains(index) ? self[index] : nil
    }
}
