import Foundation

enum DirectProviderError: LocalizedError, Equatable {
    case missingConfiguration
    case missingAPIKey
    case missingModel
    case invalidEndpoint
    case insecureEndpoint
    case badResponse
    case emptyResponse
    case api(provider: String, status: Int, message: String)

    var errorDescription: String? {
        switch self {
        case .missingConfiguration:
            "The selected rewrite provider is not configured."
        case .missingAPIKey:
            "Enter an API key for the selected provider."
        case .missingModel:
            "Enter a model ID for the selected provider."
        case .invalidEndpoint:
            "Enter a valid custom endpoint URL without credentials, a query, or a fragment."
        case .insecureEndpoint:
            "Remote custom endpoints must use HTTPS. HTTP is allowed only for this Mac via localhost."
        case .badResponse:
            "The rewrite provider returned an invalid response."
        case .emptyResponse:
            "The rewrite provider returned an empty message."
        case .api(let provider, let status, let message):
            "\(provider) error \(status): \(message)"
        }
    }
}
