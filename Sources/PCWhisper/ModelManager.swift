import Foundation

enum ModelManager {
    static let modelURL = URL(string: "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.en.bin")!

    static var modelsDirectory: URL {
        let root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return root.appendingPathComponent("PC Whisper/Models", isDirectory: true)
    }

    static var defaultModelURL: URL {
        modelsDirectory.appendingPathComponent("ggml-base.en.bin")
    }

    static func downloadBaseEnglishModel() async throws -> URL {
        try FileManager.default.createDirectory(at: modelsDirectory, withIntermediateDirectories: true)
        let (temporaryURL, response) = try await URLSession.shared.download(from: modelURL)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw ModelError.badResponse
        }
        let destination = defaultModelURL
        if FileManager.default.fileExists(atPath: destination.path) {
            try FileManager.default.removeItem(at: destination)
        }
        try FileManager.default.moveItem(at: temporaryURL, to: destination)
        return destination
    }
}

enum ModelError: LocalizedError {
    case badResponse
    var errorDescription: String? { "The model server returned an unexpected response." }
}
