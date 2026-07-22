import Testing
@testable import PCWhisper

struct PrivacyManifestTests {
    @Test func appleProviderKeepsTranscriptLocal() {
        let manifest = PrivacyManifest.make(
            provider: .apple,
            customEndpoint: "http://127.0.0.1:11434/v1"
        )

        #expect(manifest.destination == "No network request")
        #expect(manifest.sentFields.isEmpty)
        #expect(manifest.summary.contains("transcript stays local"))
    }

    @Test func directProviderNamesTheExactDestinationAndDataBoundary() {
        let manifest = PrivacyManifest.make(
            provider: .openAI,
            customEndpoint: ""
        )

        #expect(manifest.destination == "api.openai.com")
        #expect(manifest.intermediary == "No PC Whisper server")
        #expect(manifest.sentFields.contains("Raw transcript"))
        #expect(manifest.excludedFields.contains("Microphone audio"))
        #expect(manifest.excludedFields.contains("Screen contents"))
        #expect(manifest.excludedFields.contains("Clipboard contents"))
    }

    @Test func customProviderDisplaysConfiguredHost() {
        let manifest = PrivacyManifest.make(
            provider: .custom,
            customEndpoint: "https://llm.example.com/v1"
        )

        #expect(manifest.destination == "llm.example.com")
        #expect(manifest.summary.contains("your endpoint"))
    }
}
