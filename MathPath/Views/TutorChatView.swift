import SwiftUI
import SwiftData

struct TutorChatView: View {
    @StateObject private var viewModel: TutorViewModel
    
    init(context: ModelContext) {
        _viewModel = StateObject(wrappedValue: TutorViewModel(context: context))
    }
    
    var body: some View {
        VStack(spacing: 0) {
            chatList
            inputBar
        }
        .navigationTitle("Tutor")
    }
    
    private var chatList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(viewModel.messages, id: \.id) { message in
                        ChatBubble(message: message)
                    }
                    if viewModel.isLoading {
                        HStack {
                            ProgressView()
                                .padding()
                            Spacer()
                        }
                    }
                }
                .padding()
            }
            .onChange(of: viewModel.messages.count) { _, _ in
                if let last = viewModel.messages.last {
                    withAnimation {
                        proxy.scrollTo(last.id, anchor: .bottom)
                    }
                }
            }
        }
    }
    
    private var inputBar: some View {
        HStack(spacing: 12) {
            TextField("Ask the tutor...", text: $viewModel.inputText, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(1...5)
            
            Button {
                Task { await viewModel.sendMessage() }
            } label: {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.title2)
                    .foregroundStyle(Color.mathPathPrimary)
            }
            .disabled(viewModel.inputText.trimmingCharacters(in: .whitespaces).isEmpty || viewModel.isLoading)
        }
        .padding()
        .background(Color(.secondarySystemBackground))
    }
}

struct ChatBubble: View {
    let message: ChatMessage
    
    var body: some View {
        HStack {
            if message.role == "user" { Spacer() }
            
            VStack(alignment: message.role == "user" ? .trailing : .leading, spacing: 4) {
                Text(message.content)
                    .padding(12)
                    .background(message.role == "user" ? Color.mathPathPrimary.opacity(0.2) : Color(.tertiarySystemBackground))
                    .cornerRadius(16)
                    .foregroundStyle(.primary)
            }
            .frame(maxWidth: 260, alignment: message.role == "user" ? .trailing : .leading)
            
            if message.role != "user" { Spacer() }
        }
    }
}
