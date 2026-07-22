import AppKit
import Foundation

@MainActor
final class AppModel: ObservableObject {
    enum Phase: Equatable {
        case idle, recording, transcribing, rewriting, downloading
    }

    @Published var phase: Phase = .idle
    @Published var transcript = ""
    @Published var polishedText = ""
    @Published var statusMessage = "Ready when you are."
    @Published var errorMessage: String?
    @Published var tone: RewriteService.Tone = .professional
    @Published var rewriteProvider: RewriteService.Provider {
        didSet { UserDefaults.standard.set(rewriteProvider.rawValue, forKey: "rewriteProvider") }
    }
    @Published var openAIModel: String {
        didSet { UserDefaults.standard.set(openAIModel, forKey: "openAIModel") }
    }
    @Published var openAIAPIKey: String {
        didSet { KeychainStore.save(openAIAPIKey, account: "openai-api-key") }
    }
    @Published var anthropicModel: String {
        didSet { UserDefaults.standard.set(anthropicModel, forKey: "anthropicModel") }
    }
    @Published var anthropicAPIKey: String {
        didSet { KeychainStore.save(anthropicAPIKey, account: "anthropic-api-key") }
    }
    @Published var customEndpoint: String {
        didSet { UserDefaults.standard.set(customEndpoint, forKey: "customEndpoint") }
    }
    @Published var customModel: String {
        didSet { UserDefaults.standard.set(customModel, forKey: "customModel") }
    }
    @Published var customAPIKey: String {
        didSet { KeychainStore.save(customAPIKey, account: "custom-api-key") }
    }
    @Published var modelPath: String
    @Published var rewriteSource = ""

    private let recorder = AudioRecorder()

    init() {
        rewriteProvider = RewriteService.Provider(
            rawValue: UserDefaults.standard.string(forKey: "rewriteProvider") ?? ""
        ) ?? .apple
        openAIModel = UserDefaults.standard.string(forKey: "openAIModel")
            ?? "gpt-5.4-mini"
        openAIAPIKey = KeychainStore.load("openai-api-key")
        anthropicModel = UserDefaults.standard.string(forKey: "anthropicModel")
            ?? "claude-sonnet-5"
        anthropicAPIKey = KeychainStore.load("anthropic-api-key")
        customEndpoint = UserDefaults.standard.string(forKey: "customEndpoint")
            ?? "http://127.0.0.1:11434/v1"
        customModel = UserDefaults.standard.string(forKey: "customModel")
            ?? "llama3.2"
        customAPIKey = KeychainStore.load("custom-api-key")
        modelPath = UserDefaults.standard.string(forKey: "modelPath")
            ?? ModelManager.defaultModelURL.path
    }

    var isBusy: Bool { phase != .idle && phase != .recording }
    var hasWhisperModel: Bool { FileManager.default.fileExists(atPath: modelPath) }
    var privacyManifest: PrivacyManifest {
        PrivacyManifest.make(
            provider: rewriteProvider,
            customEndpoint: customEndpoint
        )
    }
    var privacyStatus: String {
        privacyManifest.summary
    }

    func toggleRecording() {
        errorMessage = nil
        if phase == .recording {
            guard let audioURL = recorder.stop() else {
                fail("The recording could not be saved.")
                return
            }
            Task { await process(audioURL) }
        } else {
            Task {
                do {
                    guard hasWhisperModel else {
                        fail("Download a Whisper model before recording.")
                        return
                    }
                    try await recorder.start()
                    phase = .recording
                    statusMessage = "Listening… say it exactly how you feel."
                } catch {
                    fail(error.localizedDescription)
                }
            }
        }
    }

    func rewriteAgain() {
        let source = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !source.isEmpty else { return }
        Task { await rewrite(source) }
    }

    func copyResult() {
        guard !polishedText.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(polishedText, forType: .string)
        statusMessage = "Copied. Paste it into your email."
    }

    func chooseModel() {
        let panel = NSOpenPanel()
        panel.title = "Choose a whisper.cpp model"
        panel.allowedContentTypes = [.data]
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            modelPath = url.path
            UserDefaults.standard.set(modelPath, forKey: "modelPath")
            statusMessage = "Using \(url.lastPathComponent)."
        }
    }

    func downloadModel() {
        guard phase == .idle else { return }
        phase = .downloading
        errorMessage = nil
        statusMessage = "Downloading Whisper base.en model (about 142 MB)…"
        Task {
            do {
                let url = try await ModelManager.downloadBaseEnglishModel()
                modelPath = url.path
                UserDefaults.standard.set(modelPath, forKey: "modelPath")
                phase = .idle
                statusMessage = "Whisper model is ready."
            } catch {
                fail("Model download failed: \(error.localizedDescription)")
            }
        }
    }

    private func process(_ audioURL: URL) async {
        phase = .transcribing
        transcript = ""
        polishedText = ""
        statusMessage = "Transcribing locally with Whisper…"
        do {
            let text = try await WhisperService.transcribe(
                audioURL: audioURL,
                modelURL: URL(fileURLWithPath: modelPath)
            )
            transcript = text
            await rewrite(text)
        } catch {
            fail(error.localizedDescription)
        }
        try? FileManager.default.removeItem(at: audioURL)
    }

    private func rewrite(_ text: String) async {
        phase = .rewriting
        statusMessage = "Turning heat into clarity…"
        do {
            let result = try await RewriteService.rewrite(
                text,
                tone: tone,
                provider: rewriteProvider,
                remoteConfiguration: remoteConfiguration
            )
            polishedText = result.text
            rewriteSource = result.source
            phase = .idle
            statusMessage = "Message polished with \(result.source)."
        } catch {
            fail("Rewriting failed: \(error.localizedDescription)")
        }
    }

    private func fail(_ message: String) {
        phase = .idle
        errorMessage = message
        statusMessage = "Something needs attention."
    }

    private var remoteConfiguration: DirectProviderService.Configuration? {
        switch rewriteProvider {
        case .apple:
            nil
        case .openAI:
            .openAI(apiKey: openAIAPIKey, model: openAIModel)
        case .anthropic:
            .anthropic(apiKey: anthropicAPIKey, model: anthropicModel)
        case .custom:
            .custom(
                endpoint: customEndpoint,
                apiKey: customAPIKey,
                model: customModel
            )
        }
    }
}
