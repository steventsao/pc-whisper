import Foundation

enum WhisperService {
    static func transcribe(audioURL: URL, modelURL: URL) async throws -> String {
        try await Task.detached(priority: .userInitiated) {
            let executable = try findExecutable()
            let process = Process()
            let output = Pipe()
            let errors = Pipe()
            process.executableURL = executable
            process.arguments = [
                "-m", modelURL.path,
                "-f", audioURL.path,
                "--language", "en",
                "--no-timestamps",
                "--no-prints"
            ]
            process.standardOutput = output
            process.standardError = errors
            try process.run()
            process.waitUntilExit()

            let data = output.fileHandleForReading.readDataToEndOfFile()
            let errorData = errors.fileHandleForReading.readDataToEndOfFile()
            let text = String(decoding: data, as: UTF8.self)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard process.terminationStatus == 0 else {
                let detail = String(decoding: errorData, as: UTF8.self)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                throw WhisperError.failed(detail.isEmpty ? "whisper-cli exited with an error." : detail)
            }
            guard !text.isEmpty else { throw WhisperError.noSpeech }
            return text
        }.value
    }

    static func findExecutable() throws -> URL {
        let candidates = [
            "/opt/homebrew/bin/whisper-cli",
            "/usr/local/bin/whisper-cli",
            "/opt/local/bin/whisper-cli"
        ]
        if let path = candidates.first(where: FileManager.default.isExecutableFile(atPath:)) {
            return URL(fileURLWithPath: path)
        }
        throw WhisperError.notInstalled
    }
}
enum WhisperError: LocalizedError {
    case notInstalled, noSpeech, failed(String)

    var errorDescription: String? {
        switch self {
        case .notInstalled:
            "whisper.cpp is not installed. Run: brew install whisper-cpp"
        case .noSpeech:
            "Whisper did not detect speech. Try recording again a little closer to the microphone."
        case .failed(let detail):
            "Whisper transcription failed: \(detail)"
        }
    }
}
