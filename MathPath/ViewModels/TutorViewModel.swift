import Foundation
import SwiftData

@MainActor
class TutorViewModel: ObservableObject {
    private let modelContext: ModelContext
    private let nimClient: NIMClient
    
    @Published var messages: [ChatMessage] = []
    @Published var inputText: String = ""
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    
    var currentSubtopic: Subtopic?
    
    init(context: ModelContext, subtopic: Subtopic? = nil) {
        self.modelContext = context
        self.nimClient = NIMClient.shared
        self.currentSubtopic = subtopic
        loadMessages()
    }
    
    func loadMessages() {
        do {
            let descriptor = FetchDescriptor<ChatMessage>(sortBy: [SortDescriptor(\.timestamp)])
            messages = try modelContext.fetch(descriptor)
        } catch {
            messages = []
        }
    }
    
    func sendMessage() async {
        guard !inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        
        let userMessage = ChatMessage(
            id: UUID().uuidString,
            role: "user",
            content: inputText,
            relatedSubtopicID: currentSubtopic?.id
        )
        modelContext.insert(userMessage)
        messages.append(userMessage)
        let sentText = inputText
        inputText = ""
        isLoading = true
        
        do {
            let response = try await nimClient.sendChatMessage(history: messages, context: currentSubtopic)
            let assistantMessage = ChatMessage(
                id: UUID().uuidString,
                role: "assistant",
                content: response,
                relatedSubtopicID: currentSubtopic?.id
            )
            modelContext.insert(assistantMessage)
            messages.append(assistantMessage)
            try? modelContext.save()
        } catch {
            errorMessage = "Tutor is unavailable. Check your API key or network."
        }
        
        isLoading = false
    }
    
    func sendPredefined(message: String) async {
        inputText = message
        await sendMessage()
    }
}
