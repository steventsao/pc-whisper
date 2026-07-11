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
    @Published var openRouterModel: String {
        didSet { UserDefaults.standard.set(openRouterModel, forKey: "openRouterModel") }
    }
    @Published var openRouterAPIKey: String {
        didSet { KeychainStore.save(openRouterAPIKey, account: "openrouter-api-key") }
    }
    @Published var modelPath: String
    @Published var rewriteSource = ""

    private let recorder = AudioRecorder()

    init() {
        rewriteProvider = RewriteService.Provider(
            rawValue: UserDefaults.standard.string(forKey: "rewriteProvider") ?? ""
        ) ?? .apple
        openRouterModel = UserDefaults.standard.string(forKey: "openRouterModel")
            ?? OpenRouterService.Model.recommended.id
        openRouterAPIKey = KeychainStore.load("openrouter-api-key")
        modelPath = UserDefaults.standard.string(forKey: "modelPath")
            ?? ModelManager.defaultModelURL.path
    }

    var isBusy: Bool { phase != .idle && phase != .recording }
    var hasWhisperModel: Bool { FileManager.default.fileExists(atPath: modelPath) }
    var privacyStatus: String {
        rewriteProvider == .openRouter
            ? "Audio stays local; transcript is sent to OpenRouter"
            : "Audio + transcript remain local"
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
                apiKey: openRouterAPIKey,
                openRouterModel: openRouterModel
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
}
