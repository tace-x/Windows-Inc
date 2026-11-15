import Foundation

public enum ProviderFailureCategory: String, Equatable, Sendable, Codable {
    case authentication
    case rateLimit
    case serviceUnavailable
    case networkUnavailable
    case configuration
    case malformedResponse
    case other

    public static func classify(_ error: GenerationError) -> ProviderFailureCategory {
        switch error {
        case .invalidAPIKey, .permissionDenied, .unavailableForAccount, .paymentRequired:
            return .authentication
        case .rateLimited, .quotaExceeded:
            return .rateLimit
        case .server(let status, _, _):
            if [500, 502, 503, 504].contains(status) {
                return .serviceUnavailable
            }
            return .other
        case .offline, .timedOut, .transport:
            return .networkUnavailable
        case .missingAPIKey, .badRequest, .modelNotFound:
            return .configuration
        case .emptyResponse, .malformedResponse:
            return .malformedResponse
        case .blocked, .cancelled, .keychain, .allProvidersFailed:
            return .other
        }
    }
}

