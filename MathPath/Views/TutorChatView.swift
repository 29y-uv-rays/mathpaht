import SwiftUI
import SwiftData

struct TutorChatView: View {
    @StateObject private var viewModel: TutorViewModel
    @Binding var selectedTab: Int

    init(context: ModelContext, selectedTab: Binding<Int>) {
        _viewModel = StateObject(wrappedValue: TutorViewModel(context: context))
        _selectedTab = selectedTab
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                chatList
                inputBar
                if let err = viewModel.errorMessage {
                    apiKeyBanner(message: err)
                }
            }
            .navigationTitle("Tutor")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        // "Back" in this TabView context = jump to the
                        // Path tab so the user lands in their learning
                        // path. Easier than re-architecting into a
                        // NavigationStack-rooted flow and keeps the
                        // other tabs untouched.
                        selectedTab = 0
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "chevron.left")
                            Text("Path")
                        }
                        .foregroundStyle(Color.mathPathPrimary)
                    }
                    .accessibilityIdentifier("tutor_back_to_path")
                    .accessibilityLabel("Back to Path")
                }
            }
        }
        .sheet(isPresented: $viewModel.showAPIKeySheet) {
            SettingsView()
                .presentationDetents([.large])
        }
    }

    @ViewBuilder
    private func apiKeyBanner(message: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "key.fill")
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 4) {
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.primary)
                Button("Open Settings") {
                    viewModel.showAPIKeySheet = true
                }
                .font(.footnote.bold())
            }
            Spacer(minLength: 0)
        }
        .padding()
        .background(Color.orange.opacity(0.12))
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

/// A single chat bubble. User messages render natively with `Text` so
/// they stay snappy; assistant messages render through `MathWebView`,
/// which lets MathJax typeset `$..$` and `$$..$$` inline alongside the
/// prose without us having to parser the message in Swift.
struct ChatBubble: View {
    let message: ChatMessage

    private let assistantBubbleBg = "#26222A"
    private let userBubbleBg = "#0E3D40"  // tint of mathPathPrimary (cyan)
    private let textColor = "#F2F2F2"

    var body: some View {
        HStack {
            if message.role == "user" { Spacer() }

            if message.role == "user" {
                userContent
            } else {
                assistantContent
            }

            if message.role != "user" { Spacer() }
        }
    }

    private var userContent: some View {
        Text(message.content)
            .padding(12)
            .background(Color.mathPathPrimary.opacity(0.2))
            .cornerRadius(16)
            .foregroundStyle(.primary)
            .frame(maxWidth: 260, alignment: .trailing)
    }

    private var assistantContent: some View {
        MathWebView(
            content: message.content,
            textColorHex: textColor,
            bubbleBgHex: assistantBubbleBg
        )
        .frame(maxWidth: 260, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(red: 0.149, green: 0.133, blue: 0.165))
        )
        .accessibilityIdentifier("tutor_assistant_bubble")
        .accessibilityLabel("AI tutor message")
    }
}
