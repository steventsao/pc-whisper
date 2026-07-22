import Foundation
import Testing
@testable import PCWhisper

extension Tag {
    @Tag static var networking: Self
}

@Suite("Direct provider request construction", .tags(.networking))
struct DirectProviderServiceTests {
    @Test func openAIRequestGoesDirectlyToOpenAI() throws {
        let request = try DirectProviderService.makeRequest(
            input: "Ship the report by Friday",
            tone: .concise,
            configuration: .openAI(apiKey: "direct-key", model: "gpt-5.4-mini")
        )

        #expect(request.url?.absoluteString == "https://api.openai.com/v1/chat/completions")
        #expect(request.httpMethod == "POST")
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer direct-key")

        let body = try bodyObject(from: request)
        #expect(Set(body.keys) == ["model", "messages"])
        #expect(body["model"] as? String == "gpt-5.4-mini")

        let messages = try #require(body["messages"] as? [[String: String]])
        #expect(messages.count == 2)
        #expect(messages[1]["content"] == "Tone: Concise\n\nRaw dictation:\nShip the report by Friday")
    }

    @Test func anthropicRequestUsesDirectMessagesAPIHeaders() throws {
        let request = try DirectProviderService.makeRequest(
            input: "Please reconsider this approach",
            tone: .professional,
            configuration: .anthropic(apiKey: "anthropic-key", model: "claude-sonnet-5")
        )

        #expect(request.url?.absoluteString == "https://api.anthropic.com/v1/messages")
        #expect(request.value(forHTTPHeaderField: "x-api-key") == "anthropic-key")
        #expect(request.value(forHTTPHeaderField: "anthropic-version") == "2023-06-01")
        #expect(request.value(forHTTPHeaderField: "Authorization") == nil)

        let body = try bodyObject(from: request)
        #expect(Set(body.keys) == ["model", "max_tokens", "system", "messages"])
        #expect(body["model"] as? String == "claude-sonnet-5")
        #expect(body["max_tokens"] as? Int == 1_024)
    }

    @Test func localhostCustomEndpointNeedsNoAPIKey() throws {
        let request = try DirectProviderService.makeRequest(
            input: "Draft this locally",
            tone: .warm,
            configuration: .custom(
                endpoint: "http://127.0.0.1:11434/v1",
                apiKey: "",
                model: "llama3.2"
            )
        )

        #expect(request.url?.absoluteString == "http://127.0.0.1:11434/v1/chat/completions")
        #expect(request.value(forHTTPHeaderField: "Authorization") == nil)
    }

    @Test func customEndpointAcceptsCompleteChatCompletionsPath() throws {
        let request = try DirectProviderService.makeRequest(
            input: "Draft this remotely",
            tone: .firm,
            configuration: .custom(
                endpoint: "https://models.example.com/api/v1/chat/completions",
                apiKey: "custom-key",
                model: "private-model"
            )
        )

        #expect(request.url?.absoluteString == "https://models.example.com/api/v1/chat/completions")
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer custom-key")
    }

    @Test func remotePlaintextEndpointIsRejected() {
        #expect(throws: DirectProviderError.insecureEndpoint) {
            try DirectProviderService.makeRequest(
                input: "Do not send this insecurely",
                tone: .professional,
                configuration: .custom(
                    endpoint: "http://models.example.com/v1",
                    apiKey: "",
                    model: "private-model"
                )
            )
        }
    }

    @Test func APIKeyIsNeverPlacedInRequestBody() throws {
        let request = try DirectProviderService.makeRequest(
            input: "A unique transcript",
            tone: .professional,
            configuration: .openAI(apiKey: "secret-key-marker", model: "gpt-5.4-mini")
        )
        let data = try #require(request.httpBody)
        let body = String(decoding: data, as: UTF8.self)

        #expect(body.contains("A unique transcript"))
        #expect(body.contains("secret-key-marker") == false)
    }

    private func bodyObject(from request: URLRequest) throws -> [String: Any] {
        let data = try #require(request.httpBody)
        return try #require(
            JSONSerialization.jsonObject(with: data) as? [String: Any]
        )
    }
}
