import AVFoundation
import Foundation

@MainActor
final class AudioRecorder {
    private var recorder: AVAudioRecorder?
    private var outputURL: URL?

    func start() async throws {
        let granted = await AVCaptureDevice.requestAccess(for: .audio)
        guard granted else { throw RecordingError.permissionDenied }

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("pc-whisper-\(UUID().uuidString).wav")
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: 16_000,
            AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false
        ]
        let audioRecorder = try AVAudioRecorder(url: url, settings: settings)
        guard audioRecorder.prepareToRecord(), audioRecorder.record() else {
            throw RecordingError.couldNotStart
        }
        outputURL = url
        recorder = audioRecorder
    }

    func stop() -> URL? {
        recorder?.stop()
        recorder = nil
        defer { outputURL = nil }
        return outputURL
    }
}
enum RecordingError: LocalizedError {
    case permissionDenied, couldNotStart

    var errorDescription: String? {
        switch self {
        case .permissionDenied:
            "Microphone access is off. Enable PC Whisper in System Settings → Privacy & Security → Microphone."
        case .couldNotStart:
            "The microphone recording could not start."
        }
    }
}
