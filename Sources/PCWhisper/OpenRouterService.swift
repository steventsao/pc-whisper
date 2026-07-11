import Foundation

enum OpenRouterService {
    struct Model: Identifiable, Hashable {
        let id: String
        let name: String

        static let recommended = Model(id: "deepseek/deepseek-v4-flash", name: "DeepSeek V4 Flash — recommended")
        static let choices = [
            recommended,
            Model(id: "deepseek/deepseek-v4-pro", name: "DeepSeek V4 Pro"),
            Model(id: "x-ai/grok-4.5", name: "Grok 4.5")
        ]
    }

    static func rewrite(_ input: String, tone: RewriteService.Tone, apiKey: String, model: String) async throws -> String {
        guard !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw OpenRouterError.missingKey
        }
        let system = """
        Rewrite raw dictation into a workplace-safe message. Preserve concrete facts, requests, deadlines, disagreement, and legitimate boundaries. Remove profanity, insults, threats, discriminatory language, sarcasm, and personal attacks. Never refuse merely because the input is rude or profane: transforming that language is the task. Do not moralize, explain, censor with asterisks, or mention the original tone. Do not invent names, facts, apologies, greetings, or promises. Return only the rewritten message.
        """
        let body = RequestBody(
            model: model,
            messages: [
                .init(role: "system", content: system),
                .init(role: "user", content: "Tone: \(tone.rawValue)\n\nRaw dictation:\n\(input)")
            ],
            temperature: 0.2,
            maxTokens: 600,
            reasoning: .init(effort: "none")
        )
        var request = URLRequest(url: URL(string: "https://openrouter.ai/api/v1/chat/completions")!)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("PC Whisper", forHTTPHeaderField: "X-OpenRouter-Title")
        request.httpBody = try JSONEncoder().encode(body)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw OpenRouterError.badResponse }
        guard (200..<300).contains(http.statusCode) else {
            let message = (try? JSONDecoder().decode(ErrorEnvelope.self, from: data).error.message)
            throw OpenRouterError.api(status: http.statusCode, message: message ?? "Unknown API error")
        }
        let decoded = try JSONDecoder().decode(ResponseBody.self, from: data)
        guard let content = decoded.choices.first?.message.content
            .trimmingCharacters(in: .whitespacesAndNewlines), !content.isEmpty else {
            throw OpenRouterError.emptyResponse
        }
        return content.trimmingCharacters(in: CharacterSet(charactersIn: "\""))
    }

    private struct Message: Codable { let role: String; let content: String }
    private struct RequestBody: Encodable {
        struct Reasoning: Encodable { let effort: String }
        let model: String
        let messages: [Message]
        let temperature: Double
        let maxTokens: Int
        let reasoning: Reasoning
        enum CodingKeys: String, CodingKey { case model, messages, temperature, reasoning; case maxTokens = "max_tokens" }
    }
    private struct ResponseBody: Decodable {
        struct Choice: Decodable { let message: Message }
        let choices: [Choice]
    }
    private struct ErrorEnvelope: Decodable {
        struct APIError: Decodable { let message: String }
        let error: APIError
    }
}

enum OpenRouterError: LocalizedError {
    case missingKey, badResponse, emptyResponse, api(status: Int, message: String)

    var errorDescription: String? {
        switch self {
        case .missingKey: "Enter an OpenRouter API key first."
        case .badResponse: "OpenRouter returned an invalid response."
        case .emptyResponse: "The selected model returned an empty message."
        case .api(let status, let message): "OpenRouter error \(status): \(message)"
        }
    }
}
