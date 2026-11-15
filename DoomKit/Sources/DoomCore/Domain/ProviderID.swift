import Foundation

public enum ProviderID: String, Codable, CaseIterable, Sendable, Identifiable {
    case gemini
    case groq
    case freeLLMAPI

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .gemini: return "Google Gemini"
        case .groq: return "Groq"
        case .freeLLMAPI: return "FreeLLMAPI"
        }
    }

    public var defaultBaseURL: URL {
        switch self {
        case .gemini:
            return URL(string: "https://generativelanguage.googleapis.com/v1beta/interactions")!
        case .groq:
            return URL(string: "https://api.groq.com/openai/v1")!
        case .freeLLMAPI:
            return URL(string: "http://localhost:3001/v1")!
        }
    }

    public var defaultModelID: String {
        switch self {
        case .gemini: return "gemini-3.5-flash"
        case .groq: return "llama-3.3-70b-versatile"
        case .freeLLMAPI: return "auto"
        }
    }

    public var keychainAccount: String {
        switch self {
        case .gemini: return "gemini-api-key"
        case .groq: return "groq-api-key"
        case .freeLLMAPI: return "freellmapi-api-key"
        }
    }

    public static let defaultPriority: [ProviderID] = [.gemini, .groq, .freeLLMAPI]
}
