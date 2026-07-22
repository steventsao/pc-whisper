import SwiftUI

struct RewriteProviderFieldsView: View {
    @ObservedObject var model: AppModel

    @ViewBuilder
    var body: some View {
        switch model.rewriteProvider {
        case .apple:
            EmptyView()
        case .openAI:
            HStack {
                TextField("Model ID", text: $model.openAIModel)
                    .textFieldStyle(.roundedBorder)
                SecureField("OpenAI API key", text: $model.openAIAPIKey)
                    .textFieldStyle(.roundedBorder)
                    .frame(minWidth: 260)
                if let keyURL = URL(string: "https://platform.openai.com/api-keys") {
                    Link("Create key", destination: keyURL)
                }
            }
        case .anthropic:
            HStack {
                TextField("Model ID", text: $model.anthropicModel)
                    .textFieldStyle(.roundedBorder)
                SecureField("Anthropic API key", text: $model.anthropicAPIKey)
                    .textFieldStyle(.roundedBorder)
                    .frame(minWidth: 260)
                if let keyURL = URL(string: "https://console.anthropic.com/settings/keys") {
                    Link("Create key", destination: keyURL)
                }
            }
        case .custom:
            VStack(spacing: 8) {
                TextField("OpenAI-compatible base URL", text: $model.customEndpoint)
                    .textFieldStyle(.roundedBorder)
                HStack {
                    TextField("Model ID", text: $model.customModel)
                        .textFieldStyle(.roundedBorder)
                    SecureField("API key (optional for local servers)", text: $model.customAPIKey)
                        .textFieldStyle(.roundedBorder)
                }
            }
        }
    }
}
