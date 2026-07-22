import SwiftUI

struct RewriteSettingsView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Rewrite engine", systemImage: "sparkles")
                    .font(.headline)
                Spacer()
                Picker("Rewrite engine", selection: $model.rewriteProvider) {
                    ForEach(RewriteService.Provider.allCases) { provider in
                        Text(provider.rawValue).tag(provider)
                    }
                }
                .labelsHidden()
                .frame(width: 220)
            }

            RewriteProviderFieldsView(model: model)

            Text(providerDescription)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 14))
    }

    private var providerDescription: String {
        switch model.rewriteProvider {
        case .apple:
            "Audio and transcript stay on this Mac. Apple Intelligence refusals fall back to the offline rewriter."
        case .openAI:
            "PC Whisper sends the transcript directly to OpenAI. The key stays in your Mac Keychain."
        case .anthropic:
            "PC Whisper sends the transcript directly to Anthropic. The key stays in your Mac Keychain."
        case .custom:
            "Use Ollama, LM Studio, or another OpenAI-compatible server. Remote URLs require HTTPS; localhost may use HTTP."
        }
    }
}
