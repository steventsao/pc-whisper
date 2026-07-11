import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            ScrollView {
                VStack(spacing: 20) {
                    recordCard
                    rewriteSettingsCard
                    if let error = model.errorMessage { errorBanner(error) }
                    textCard(
                        title: "What Whisper heard",
                        subtitle: "Your unfiltered transcript stays on this Mac.",
                        text: $model.transcript,
                        icon: "waveform"
                    )
                    textCard(
                        title: "Ready to send",
                        subtitle: model.rewriteSource.isEmpty ? "Profanity out. Meaning intact." : "Rewritten with \(model.rewriteSource).",
                        text: $model.polishedText,
                        icon: "envelope.badge.shield.half.filled",
                        showActions: true
                    )
                }
                .padding(24)
            }
            Divider()
            statusBar
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: "quote.bubble.fill")
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(.indigo.gradient, in: RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 2) {
                Text("PC Whisper").font(.title2.bold())
                Text("Say it raw. Send it right.").foregroundStyle(.secondary)
            }
            Spacer()
            Picker("Tone", selection: $model.tone) {
                ForEach(RewriteService.Tone.allCases) { Text($0.rawValue).tag($0) }
            }
            .frame(width: 210)
            Button("Rewrite", action: model.rewriteAgain)
                .disabled(model.transcript.isEmpty || model.isBusy)
        }
        .padding(20)
    }

    private var recordCard: some View {
        HStack(spacing: 18) {
            Button(action: model.toggleRecording) {
                Image(systemName: model.phase == .recording ? "stop.fill" : "mic.fill")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 64, height: 64)
                    .background(model.phase == .recording ? Color.red.gradient : Color.indigo.gradient, in: Circle())
            }
            .buttonStyle(.plain)
            .disabled(model.isBusy || !model.hasWhisperModel)
            .accessibilityLabel(model.phase == .recording ? "Stop recording" : "Start recording")

            VStack(alignment: .leading, spacing: 5) {
                Text(model.phase == .recording ? "Recording…" : "Record a message")
                    .font(.title3.bold())
                Text(model.hasWhisperModel
                     ? (model.phase == .recording ? "Click stop when you’re done." : "Vent freely. The polished version appears below.")
                     : "A local Whisper model is needed before your first recording.")
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if model.phase == .downloading {
                ProgressView().controlSize(.small)
                Text("Downloading…").foregroundStyle(.secondary)
            } else if !model.hasWhisperModel {
                Button("Download model", action: model.downloadModel).buttonStyle(.borderedProminent)
                Button("Choose…", action: model.chooseModel)
            } else {
                Label("Whisper ready", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                Button("Change…", action: model.chooseModel).controlSize(.small)
            }
        }
        .padding(20)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 16))
    }

    private var rewriteSettingsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Rewrite engine", systemImage: "sparkles")
                    .font(.headline)
                Spacer()
                Picker("Rewrite engine", selection: $model.rewriteProvider) {
                    ForEach(RewriteService.Provider.allCases) { Text($0.rawValue).tag($0) }
                }
                .labelsHidden()
                .frame(width: 220)
            }
            if model.rewriteProvider == .openRouter {
                HStack {
                    Picker("Model", selection: $model.openRouterModel) {
                        ForEach(OpenRouterService.Model.choices) { choice in
                            Text(choice.name).tag(choice.id)
                        }
                    }
                    SecureField("OpenRouter API key (sk-or-v1-…)", text: $model.openRouterAPIKey)
                        .textFieldStyle(.roundedBorder)
                        .frame(minWidth: 260)
                    Link("Create key", destination: URL(string: "https://openrouter.ai/settings/keys")!)
                }
                Text("The key is stored in your Mac Keychain. Your transcript is sent to the selected OpenRouter model; microphone audio remains local.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Text("Private and free, but Apple’s model can occasionally be over-cautious. Refusals automatically fall back to the offline rewriter.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 14))
    }

    private func textCard(title: String, subtitle: String, text: Binding<String>, icon: String, showActions: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: icon).foregroundStyle(.indigo)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.headline)
                    Text(subtitle).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if showActions {
                    Button("Copy", systemImage: "doc.on.doc", action: model.copyResult)
                        .disabled(model.polishedText.isEmpty)
                        .buttonStyle(.borderedProminent)
                }
            }
            TextEditor(text: text)
                .font(.body)
                .scrollContentBackground(.hidden)
                .frame(minHeight: 112)
                .padding(10)
                .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(.separator, lineWidth: 1))
        }
        .padding(18)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 16))
    }

    private func errorBanner(_ error: String) -> some View {
        Label(error, systemImage: "exclamationmark.triangle.fill")
            .foregroundStyle(.red)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(.red.opacity(0.09), in: RoundedRectangle(cornerRadius: 10))
    }

    private var statusBar: some View {
        HStack(spacing: 8) {
            if model.isBusy { ProgressView().controlSize(.small) }
            Text(model.statusMessage).foregroundStyle(.secondary)
            Spacer()
            Text(model.privacyStatus).font(.caption).foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 20)
        .frame(height: 38)
    }
}
