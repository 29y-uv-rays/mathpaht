import Foundation

enum NIMError: Error, Equatable {
    case noAPIKey
    case invalidURL
    case networkError(Error)
    case invalidResponse
    case decodingError(Error)
    case apiError(String)
    case malformedJSON
    case maxRetriesReached
    
    static func == (lhs: NIMError, rhs: NIMError) -> Bool {
        switch (lhs, rhs) {
        case (.noAPIKey, .noAPIKey), (.invalidURL, .invalidURL), (.invalidResponse, .invalidResponse), (.malformedJSON, .malformedJSON), (.maxRetriesReached, .maxRetriesReached):
            return true
        case let (.networkError(a), .networkError(b)):
            return (a as NSError).domain == (b as NSError).domain && (a as NSError).code == (b as NSError).code
        case let (.decodingError(a), .decodingError(b)):
            return (a as NSError).domain == (b as NSError).domain && (a as NSError).code == (b as NSError).code
        case let (.apiError(a), .apiError(b)):
            return a == b
        default:
            return false
        }
    }
}

struct GeneratedQuestion: Codable {
    let id: String
    let type: String
    let prompt: String
    let options: [String]?
    let correctAnswer: String
    let solutionSteps: String
}

struct QuestionGenerationResponse: Codable {
    let questions: [GeneratedQuestion]
}

struct MarkingResult: Codable {
    let correct: Bool
    let finalAnswerAssessment: String
    let shortExplanation: String
    let likelyMistake: String?
    let detailedFeedback: String?
}

actor NIMClient {
    static let shared = NIMClient()

    /// NVIDIA NIM OpenAI-compatible API root. The trailing slash here is
    /// load-bearing: `URL(string:relativeTo:)` follows RFC 3986 and drops the
    /// last path segment of the base when merging a relative string that does
    /// not begin with `/`. Without the trailing slash, `/v1` is treated as a
    /// leaf and `chat/completions` would replace it, giving
    /// `https://integrate.api.nvidia.com/chat/completions` instead of
    /// `https://integrate.api.nvidia.com/v1/chat/completions` and producing a
    /// 404 from NIM. Do NOT remove the trailing slash.
    /// Kept as the base URL (not the full chat-completions URL) so future
    /// endpoints under `/v1` can share it.
    private let baseURL = URL(string: "https://integrate.api.nvidia.com/v1/")!
    private let chatCompletionsPath = "chat/completions"
    private let model = "openai/gpt-oss-20b"
    private let maxRetries = 3
    private let initialDelay: UInt64 = 500_000_000

    private var apiKey: String? {
        KeychainManager.getKey()
    }

    /// Build an OpenAI-compatible chat-completions request body for the
    /// configured NIM model. Reasoning-capable models such as
    /// `openai/gpt-oss-20b` also surface a separate `reasoning_content` field
    /// in their response; that field is intentionally not surfaced to the UI.
    private func requestBody(messages: [[String: String]]) -> [String: Any] {
        return [
            "model": model,
            "messages": messages,
            "temperature": 1,
            "top_p": 1,
            "max_tokens": 4096,
            "stream": false
        ]
    }
    
    private func performRequest(messages: [[String: String]]) async throws -> String {
        guard let key = apiKey, !key.isEmpty else {
            throw NIMError.noAPIKey
        }
        
        var lastError: Error?
        var delay = initialDelay
        
        for attempt in 0..<maxRetries {
            do {
                return try await executeOnce(messages: messages, key: key)
            } catch {
                lastError = error
                if attempt < maxRetries - 1 {
                    try? await Task.sleep(nanoseconds: delay)
                    delay *= 2
                }
            }
        }
        
        if let lastError = lastError {
            throw NIMError.networkError(lastError)
        }
        throw NIMError.maxRetriesReached
    }
    
    private func executeOnce(messages: [[String: String]], key: String) async throws -> String {
        // Resolve `/v1/chat/completions` preserving the embedded `/` in the
        // path. `URL.appendingPathComponent` percent-encodes the slash, so
        // build the full URL via the relative-to initializer instead. The
        // base URL's trailing slash (see `baseURL`) is what keeps RFC 3986
        // from dropping `/v1` when merging the relative path.
        guard let url = URL(string: chatCompletionsPath, relativeTo: baseURL)?.absoluteURL else {
            throw NIMError.invalidURL
        }

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        req.timeoutInterval = 30

        let body = requestBody(messages: messages)
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw NIMError.invalidResponse
        }
        guard (200..<300).contains(http.statusCode) else {
            let text = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw NIMError.apiError("HTTP \(http.statusCode): \(text)")
        }

        // Only the user-facing `content` is read here. Reasoning-capable
        // models also send a sibling `reasoning_content` chain-of-thought
        // field; reading `content` is unaffected by its absence or presence,
        // and we deliberately do not surface or log the reasoning field.
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        guard let choices = json?["choices"] as? [[String: Any]], let first = choices.first, let message = first["message"] as? [String: Any], let content = message["content"] as? String else {
            throw NIMError.invalidResponse
        }
        return content
    }
    
    private func cleanJSON(_ raw: String) -> String {
        var cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("```json") {
            cleaned = String(cleaned.dropFirst(7)).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if cleaned.hasPrefix("```") {
            cleaned = String(cleaned.dropFirst(3)).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if cleaned.hasSuffix("```") {
            cleaned = String(cleaned.dropLast(3)).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return cleaned
    }
    
    func generateQuestions(for subtopic: Subtopic, count: Int, recentMastery: Double) async throws -> [GeneratedQuestion] {
        let prompt = buildQuestionGenerationPrompt(subtopic: subtopic, count: count, recentMastery: recentMastery)
        let raw = try await performRequest(messages: [["role": "system", "content": prompt]])
        let cleaned = cleanJSON(raw)
        
        guard let data = cleaned.data(using: .utf8) else {
            throw NIMError.malformedJSON
        }
        
        do {
            let response = try JSONDecoder().decode(QuestionGenerationResponse.self, from: data)
            let validated = response.questions.filter { validate($0) }
            guard !validated.isEmpty else { throw NIMError.malformedJSON }
            return validated
        } catch {
            throw NIMError.decodingError(error)
        }
    }
    
    private func validate(_ question: GeneratedQuestion) -> Bool {
        guard !question.id.isEmpty, !question.prompt.isEmpty, !question.correctAnswer.isEmpty, !question.solutionSteps.isEmpty else { return false }
        if question.type == "mcq" {
            guard let options = question.options, options.count >= 2, options.contains(question.correctAnswer) else { return false }
        }
        if question.type == "numeric" {
            guard Double(question.correctAnswer) != nil || !question.correctAnswer.isEmpty else { return false }
        }
        return true
    }
    
    func markFreeResponse(question: CachedQuestion, answer: String) async throws -> MarkingResult {
        let prompt = buildMarkingPrompt(question: question, answer: answer)
        let raw = try await performRequest(messages: [["role": "system", "content": prompt]])
        let cleaned = cleanJSON(raw)
        
        guard let data = cleaned.data(using: .utf8) else {
            throw NIMError.malformedJSON
        }
        
        do {
            let result = try JSONDecoder().decode(MarkingResult.self, from: data)
            return result
        } catch {
            throw NIMError.decodingError(error)
        }
    }
    
    func sendChatMessage(history: [ChatMessage], context: Subtopic?) async throws -> String {
        var messages: [[String: String]] = []
        let system = buildTutorSystemPrompt(context: context)
        messages.append(["role": "system", "content": system])
        
        for msg in history.suffix(10) {
            messages.append(["role": msg.role, "content": msg.content])
        }
        
        let raw = try await performRequest(messages: messages)
        return raw.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    private func buildQuestionGenerationPrompt(subtopic: Subtopic, count: Int, recentMastery: Double) -> String {
        return """
You are a strict JSON generator for a high-school Additional Mathematics app.
Generate \(count) questions for the subtopic "\(subtopic.name)".
Concepts: \(subtopic.concepts.joined(separator: ", "))
Formulas and methods: \(subtopic.formulasAndMethods.joined(separator: "; "))
Common mistakes: \(subtopic.commonMistakes.joined(separator: "; "))
Difficulty: \(subtopic.difficulty.rawValue)
Recent mastery score (0-100): \(recentMastery)

Return ONLY a JSON object with a single key "questions" containing an array. Each question must have:
- id: a stable unique string
- type: "mcq", "numeric", or "free_response"
- prompt: the question text (use ^ and _ for simple math formatting if needed)
- options: array of strings for mcq (include exactly one correct answer)
- correctAnswer: the exact correct answer string
- solutionSteps: a short step-by-step solution

Do not include Markdown code fences.
"""
    }
    
    private func buildMarkingPrompt(question: CachedQuestion, answer: String) -> String {
        return """
You are an AI math marker. The question is:
\(question.prompt)

Correct answer: \(question.correctAnswer)
Solution steps: \(question.solutionSteps)

Student's answer: \(answer)

Return ONLY a JSON object with these keys:
- correct: boolean
- finalAnswerAssessment: "correct" or "incorrect"
- shortExplanation: one sentence explaining the verdict
- likelyMistake: optional string describing a likely error
- detailedFeedback: optional longer explanation

Do not include Markdown code fences.
"""
    }
    
    private func buildTutorSystemPrompt(context: Subtopic?) -> String {
        var prompt = "You are a friendly, patient study buddy for Additional Mathematics. Explain concepts clearly and concisely. When the user is in a lesson, guide them with Socratic questions rather than giving the answer outright. When in standalone chat, you can give direct explanations. Stay within high-school Additional Mathematics."
        if let context = context {
            prompt += "\nCurrent subtopic: \(context.name). Concepts: \(context.concepts.joined(separator: ", "))."
        }
        return prompt
    }
}
