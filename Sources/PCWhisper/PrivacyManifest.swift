import Foundation

struct PrivacyManifest: Equatable {
    let destination: String
    let transcriptHandling: String
    let intermediary: String
    let sentFields: [String]
    let excludedFields: [String]

    var summary: String {
        "Audio stays local · \(transcriptHandling)"
    }

    static func make(
        provider: RewriteService.Provider,
        customEndpoint: String
    ) -> PrivacyManifest {
        switch provider {
        case .apple:
            PrivacyManifest(
                destination: "No network request",
                transcriptHandling: "transcript stays local",
                intermediary: "None",
                sentFields: [],
                excludedFields: excludedFields
            )
        case .openAI:
            remote(destination: "api.openai.com", provider: "OpenAI")
        case .anthropic:
            remote(destination: "api.anthropic.com", provider: "Anthropic")
        case .custom:
            remote(
                destination: DirectProviderService.endpointHost(customEndpoint) ?? "Invalid custom endpoint",
                provider: "your endpoint"
            )
        }
    }

    private static let excludedFields = [
        "Microphone audio",
        "Screen contents",
        "Clipboard contents",
        "Active app context",
        "Prior dictation history"
    ]

    private static func remote(destination: String, provider: String) -> PrivacyManifest {
        PrivacyManifest(
            destination: destination,
            transcriptHandling: "transcript goes directly to \(provider)",
            intermediary: "No PC Whisper server",
            sentFields: ["Raw transcript", "Selected tone", "Rewrite instructions", "Model ID"],
            excludedFields: excludedFields
        )
    }
}
