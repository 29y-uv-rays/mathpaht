import SwiftUI

struct QuestionView: View {
    let question: CachedQuestion
    let feedback: String?
    let isCorrect: Bool?
    let isEvaluating: Bool
    let heartsEnabled: Bool
    let isGameOver: Bool
    let onSubmit: (String) -> Void
    let onNext: () -> Void
    
    @State private var selectedOption: String = ""
    @State private var numericInput: String = ""
    @State private var freeResponseInput: String = ""
    @State private var submitted = false
    
    var body: some View {
        VStack(spacing: 20) {
            questionPrompt
            answerArea
            feedbackArea
            actionButton
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
    
    private var questionPrompt: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(question.prompt)
                .font(.title3.bold())
                .lineLimit(nil)
            
            HStack {
                Spacer()
                Text(question.questionType.label)
                    .font(.caption.bold())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.mathPathSecondary.opacity(0.2))
                    .cornerRadius(8)
            }
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .cornerRadius(16)
    }
    
    @ViewBuilder
    private var answerArea: some View {
        switch question.questionType {
        case .mcq:
            mcqOptions
        case .numeric:
            numericField
        case .freeResponse:
            freeResponseField
        }
    }
    
    private var mcqOptions: some View {
        VStack(spacing: 12) {
            ForEach(Array(question.options.enumerated()), id: \.offset) { index, option in
                Button {
                    if !submitted {
                        selectedOption = option
                        submitted = true
                        onSubmit(option)
                    }
                } label: {
                    HStack {
                        Text(option)
                            .foregroundStyle(.primary)
                        Spacer()
                        if submitted && option == selectedOption {
                            Image(systemName: isCorrect == true ? "checkmark.circle.fill" : "x.circle.fill")
                                .foregroundStyle(isCorrect == true ? .green : .red)
                        }
                    }
                    .padding()
                    .background(optionBackground(for: option))
                    .cornerRadius(12)
                }
                .buttonStyle(.plain)
                .disabled(submitted || isEvaluating)
            }
        }
    }
    
    private func optionBackground(for option: String) -> Color {
        if submitted && option == selectedOption {
            return isCorrect == true ? .green.opacity(0.2) : .red.opacity(0.2)
        }
        return Color(.tertiarySystemBackground)
    }
    
    private var numericField: some View {
        VStack(spacing: 12) {
            TextField("Enter your answer", text: $numericInput)
                .keyboardType(.numbersAndPunctuation)
                .textFieldStyle(.roundedBorder)
                .font(.title3)
                .multilineTextAlignment(.center)
                .disabled(submitted)
            
            submitButton(answer: numericInput)
        }
    }
    
    private var freeResponseField: some View {
        VStack(spacing: 12) {
            TextEditor(text: $freeResponseInput)
                .frame(minHeight: 120)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.gray.opacity(0.3)))
                .disabled(submitted)
            
            submitButton(answer: freeResponseInput)
        }
    }
    
    private func submitButton(answer: String) -> some View {
        Button {
            if !submitted && !answer.trimmingCharacters(in: .whitespaces).isEmpty {
                submitted = true
                onSubmit(answer)
            }
        } label: {
            Text("Submit")
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.mathPathPrimary)
                .foregroundStyle(.white)
                .cornerRadius(12)
        }
        .buttonStyle(.plain)
        .disabled(submitted || isEvaluating)
    }
    
    @ViewBuilder
    private var feedbackArea: some View {
        if isEvaluating {
            HStack {
                ProgressView()
                Text("Checking...")
                    .foregroundStyle(.secondary)
            }
            .padding()
        } else if let feedback = feedback {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: isCorrect == true ? "checkmark.circle" : "x.circle")
                    .foregroundStyle(isCorrect == true ? .green : .red)
                Text(feedback)
                    .foregroundStyle(.primary)
                    .font(.body)
                Spacer()
            }
            .padding()
            .background((isCorrect == true ? Color.green : Color.red).opacity(0.1))
            .cornerRadius(12)
        }
    }
    
    @ViewBuilder
    private var actionButton: some View {
        if submitted && !isEvaluating {
            Button {
                resetForNext()
                onNext()
            } label: {
                Text(isGameOver ? "Finish" : "Next")
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.mathPathSecondary)
                    .foregroundStyle(.white)
                    .cornerRadius(12)
            }
            .buttonStyle(.plain)
        }
    }
    
    private func resetForNext() {
        selectedOption = ""
        numericInput = ""
        freeResponseInput = ""
        submitted = false
    }
}

extension QuestionType {
    var label: String {
        switch self {
        case .mcq: return "Multiple Choice"
        case .numeric: return "Numeric Entry"
        case .freeResponse: return "Free Response"
        }
    }
}
