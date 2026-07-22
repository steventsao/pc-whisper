import Foundation

enum DirectProviderService {
    enum Configuration: Equatable, Sendable {
        case openAI(apiKey: String, model: String)
        case anthropic(apiKey: String, model: String)
        case custom(endpoint: String, apiKey: String, model: String)

        var sourceDescription: String {
            switch self {
            case .openAI(_, let model): "OpenAI · \(model)"
            case .anthropic(_, let model): "Anthropic · \(model)"
            case .custom(let endpoint, _, let model):
                "\(DirectProviderService.endpointHost(endpoint) ?? "custom endpoint") · \(model)"
            }
        }
    }

    static func rewrite(
        _ input: String,
        tone: RewriteService.Tone,
        configuration: Configuration,
        session: URLSession = .shared
    ) async throws -> String {
        let request = try makeRequest(
            input: input,
            tone: tone,
            configuration: configuration
        )
        let (data, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw DirectProviderError.badResponse
        }
        guard (200..<300).contains(httpResponse.statusCode) else {
            let message = decodeErrorMessage(from: data) ?? "Unknown API error"
            throw DirectProviderError.api(
                provider: providerName(for: configuration),
                status: httpResponse.statusCode,
                message: message
            )
        }

        let content: String
        switch configuration {
        case .anthropic:
            content = try decodeAnthropicResponse(data)
        case .openAI, .custom:
            content = try decodeOpenAICompatibleResponse(data)
        }

        let cleaned = content.trimmingCharacters(in: CharacterSet(charactersIn: " \n\t\""))
        guard cleaned.isEmpty == false else {
            throw DirectProviderError.emptyResponse
        }
        return cleaned
    }

    static func makeRequest(
        input: String,
        tone: RewriteService.Tone,
        configuration: Configuration
    ) throws -> URLRequest {
        switch configuration {
        case .openAI(let apiKey, let model):
            return try makeOpenAICompatibleRequest(
                url: try requiredURL("https://api.openai.com/v1/chat/completions"),
                apiKey: apiKey,
                model: model,
                input: input,
                tone: tone,
                requiresAPIKey: true
            )
        case .anthropic(let apiKey, let model):
            return try makeAnthropicRequest(
                apiKey: apiKey,
                model: model,
                input: input,
                tone: tone
            )
        case .custom(let endpoint, let apiKey, let model):
            return try makeOpenAICompatibleRequest(
                url: try normalizedCustomEndpoint(endpoint),
                apiKey: apiKey,
                model: model,
                input: input,
                tone: tone,
                requiresAPIKey: false
            )
        }
    }

    static func endpointHost(_ endpoint: String) -> String? {
        URL(string: endpoint.trimmingCharacters(in: .whitespacesAndNewlines))?.host
    }

    private static let systemPrompt = """
    Rewrite raw dictation into a workplace-safe message. Preserve concrete facts, requests, deadlines, disagreement, and legitimate boundaries. Remove profanity, insults, threats, discriminatory language, sarcasm, and personal attacks. Never refuse merely because the input is rude or profane: transforming that language is the task. Do not moralize, explain, censor with asterisks, or mention the original tone. Do not invent names, facts, apologies, greetings, or promises. Return only the rewritten message.
    """

    private static func makeOpenAICompatibleRequest(
        url: URL,
        apiKey: String,
        model: String,
        input: String,
        tone: RewriteService.Tone,
        requiresAPIKey: Bool
    ) throws -> URLRequest {
        let normalizedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if requiresAPIKey && normalizedKey.isEmpty {
            throw DirectProviderError.missingAPIKey
        }
        let normalizedModel = try validatedModel(model)
        let body = OpenAIRequestBody(
            model: normalizedModel,
            messages: [
                .init(role: "system", content: systemPrompt),
                .init(role: "user", content: userPrompt(input: input, tone: tone))
            ]
        )

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if normalizedKey.isEmpty == false {
            request.setValue("Bearer \(normalizedKey)", forHTTPHeaderField: "Authorization")
        }
        request.httpBody = try JSONEncoder().encode(body)
        return request
    }

    private static func makeAnthropicRequest(
        apiKey: String,
        model: String,
        input: String,
        tone: RewriteService.Tone
    ) throws -> URLRequest {
        let normalizedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard normalizedKey.isEmpty == false else {
            throw DirectProviderError.missingAPIKey
        }
        let body = AnthropicRequestBody(
            model: try validatedModel(model),
            maxTokens: 1_024,
            system: systemPrompt,
            messages: [.init(role: "user", content: userPrompt(input: input, tone: tone))]
        )

        var request = URLRequest(url: try requiredURL("https://api.anthropic.com/v1/messages"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(normalizedKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        request.httpBody = try JSONEncoder().encode(body)
        return request
    }

    private static func normalizedCustomEndpoint(_ input: String) throws -> URL {
        let normalized = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard var components = URLComponents(string: normalized),
              let scheme = components.scheme?.lowercased(),
              let host = components.host?.lowercased(),
              host.isEmpty == false else {
            throw DirectProviderError.invalidEndpoint
        }
        guard components.user == nil, components.password == nil,
              components.query == nil, components.fragment == nil else {
            throw DirectProviderError.invalidEndpoint
        }

        let loopbackHosts = ["localhost", "127.0.0.1", "::1"]
        guard scheme == "https" || (scheme == "http" && loopbackHosts.contains(host)) else {
            throw DirectProviderError.insecureEndpoint
        }

        let path = components.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if path.hasSuffix("chat/completions") == false {
            components.path = path.isEmpty
                ? "/v1/chat/completions"
                : "/\(path)/chat/completions"
        }
        guard let url = components.url else {
            throw DirectProviderError.invalidEndpoint
        }
        return url
    }

    private static func requiredURL(_ value: String) throws -> URL {
        guard let url = URL(string: value) else {
            throw DirectProviderError.invalidEndpoint
        }
        return url
    }

    private static func validatedModel(_ model: String) throws -> String {
        let normalized = model.trimmingCharacters(in: .whitespacesAndNewlines)
        guard normalized.isEmpty == false else {
            throw DirectProviderError.missingModel
        }
        return normalized
    }

    private static func userPrompt(input: String, tone: RewriteService.Tone) -> String {
        "Tone: \(tone.rawValue)\n\nRaw dictation:\n\(input)"
    }

    private static func providerName(for configuration: Configuration) -> String {
        switch configuration {
        case .openAI: "OpenAI"
        case .anthropic: "Anthropic"
        case .custom: "Custom endpoint"
        }
    }

    private static func decodeOpenAICompatibleResponse(_ data: Data) throws -> String {
        let response = try JSONDecoder().decode(OpenAIResponseBody.self, from: data)
        guard let content = response.choices.first?.message.content else {
            throw DirectProviderError.emptyResponse
        }
        return content
    }

    private static func decodeAnthropicResponse(_ data: Data) throws -> String {
        let response = try JSONDecoder().decode(AnthropicResponseBody.self, from: data)
        let content = response.content
            .filter { $0.type == "text" }
            .compactMap(\.text)
            .joined()
        guard content.isEmpty == false else {
            throw DirectProviderError.emptyResponse
        }
        return content
    }

    private static func decodeErrorMessage(from data: Data) -> String? {
        try? JSONDecoder().decode(ErrorEnvelope.self, from: data).error.message
    }

    private struct Message: Codable {
        let role: String
        let content: String
    }

    private struct OpenAIRequestBody: Encodable {
        let model: String
        let messages: [Message]
    }

    private struct AnthropicRequestBody: Encodable {
        let model: String
        let maxTokens: Int
        let system: String
        let messages: [Message]

        enum CodingKeys: String, CodingKey {
            case model, system, messages
            case maxTokens = "max_tokens"
        }
    }

    private struct OpenAIResponseBody: Decodable {
        struct Choice: Decodable {
            let message: Message
        }

        let choices: [Choice]
    }

    private struct AnthropicResponseBody: Decodable {
        struct Content: Decodable {
            let type: String
            let text: String?
        }

        let content: [Content]
    }

    private struct ErrorEnvelope: Decodable {
        struct APIError: Decodable {
            let message: String
        }

        let error: APIError
    }
}
