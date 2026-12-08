import Foundation

/// Operating mode of the DOOM floating response panel.
public enum PanelMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case doom = "DOOM"
    case gemini = "GEMINI"
    case chatgpt = "CHATGPT"
    case claude = "CLAUDE"
    case deepseek = "DEEPSEEK"
    case auto = "AUTO"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .doom: return "DOOM"
        case .gemini: return "GEMINI"
        case .chatgpt: return "CHATGPT"
        case .claude: return "CLAUDE"
        case .deepseek: return "DEEPSEEK"
        case .auto: return "AUTO"
        }
    }

    /// True for genuine embedded WKWebView AI workspaces.
    public var isWebProvider: Bool {
        webProviderID != nil
    }

    /// Maps a web-based panel mode to its isolated WebAI provider identifier.
    public var webProviderID: WebAIProviderID? {
        switch self {
        case .gemini: return .gemini
        case .chatgpt: return .chatgpt
        case .claude: return .claude
        case .deepseek: return .deepseek
        case .doom, .auto: return nil
        }
    }
}
