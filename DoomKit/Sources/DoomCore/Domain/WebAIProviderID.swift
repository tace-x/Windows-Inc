import Foundation

/// Identifiers for genuine embedded Web AI workspaces supported by DOOM.
public enum WebAIProviderID: String, CaseIterable, Identifiable, Codable, Sendable {
    case gemini = "gemini"
    case chatgpt = "chatgpt"
    case claude = "claude"
    case deepseek = "deepseek"

    public var id: String { rawValue }

    /// Human-readable display name shown in toolbars and dialogs.
    public var displayName: String {
        switch self {
        case .gemini: return "Gemini"
        case .chatgpt: return "ChatGPT"
        case .claude: return "Claude"
        case .deepseek: return "DeepSeek"
        }
    }

    /// Short uppercase badge label matching the floating panel selector.
    public var modeLabel: String {
        switch self {
        case .gemini: return "GEMINI"
        case .chatgpt: return "CHATGPT"
        case .claude: return "CLAUDE"
        case .deepseek: return "DEEPSEEK"
        }
    }

    /// Official canonical website destination loaded inside WKWebView.
    public var officialURLString: String {
        switch self {
        case .gemini: return "https://gemini.google.com/"
        case .chatgpt: return "https://chatgpt.com/"
        case .claude: return "https://claude.ai/"
        case .deepseek: return "https://chat.deepseek.com/"
        }
    }

    /// Official URL value for the embedded workspace.
    public var officialURL: URL {
        guard let url = URL(string: officialURLString) else {
            return URL(fileURLWithPath: "/")
        }
        return url
    }

    /// Concise host caption displayed in the web navigation toolbar.
    public var hostDisplayName: String {
        switch self {
        case .gemini: return "gemini.google.com"
        case .chatgpt: return "chatgpt.com"
        case .claude: return "claude.ai"
        case .deepseek: return "chat.deepseek.com"
        }
    }

    /// Corresponding floating panel mode.
    public var panelMode: PanelMode {
        switch self {
        case .gemini: return .gemini
        case .chatgpt: return .chatgpt
        case .claude: return .claude
        case .deepseek: return .deepseek
        }
    }

    /// Persistent `WKWebsiteDataStore` identifier for strict cross-provider session isolation.
    /// Gemini preserves `nil` to retain existing authenticated sessions in `WKWebsiteDataStore.default()`.
    public var persistentDataStoreIdentifier: UUID? {
        switch self {
        case .gemini:
            return nil
        case .chatgpt:
            return UUID(uuidString: "7B4E6B6E-8F59-4E33-9C4D-1B0D9F1A0002")
        case .claude:
            return UUID(uuidString: "7B4E6B6E-8F59-4E33-9C4D-1B0D9F1A0003")
        case .deepseek:
            return UUID(uuidString: "7B4E6B6E-8F59-4E33-9C4D-1B0D9F1A0004")
        }
    }

    /// High-level navigation classification derived strictly from observed URL host/path.
    /// Never reads cookies, credentials, or DOM content.
    public enum URLNavigationClassification: Equatable, Sendable {
        case workspace
        case signInFlow(host: String)
        case compatibilityChallenge
    }

    /// Classifies an observed navigation URL to surface non-invasive status hints.
    public func classifyURL(_ url: URL) -> URLNavigationClassification {
        let host = (url.host()?.lowercased() ?? "")
        let path = url.path.lowercased()

        if path.contains("/cdn-cgi/challenge") || host.contains("challenges.cloudflare.com") {
            return .compatibilityChallenge
        }

        if Self.commonSignInHosts.contains(where: { host == $0 || host.hasSuffix("." + $0) }) {
            return .signInFlow(host: host)
        }

        switch self {
        case .gemini:
            if path.contains("/servicelogin") || path.contains("/signin") {
                return .signInFlow(host: host)
            }
        case .chatgpt:
            if host == "auth.openai.com" || host == "auth0.openai.com" || path.hasPrefix("/auth") {
                return .signInFlow(host: host)
            }
        case .claude:
            if path == "/login" || path.hasPrefix("/login/") || path.hasPrefix("/oauth") {
                return .signInFlow(host: host)
            }
        case .deepseek:
            if path == "/sign_in" || path.hasPrefix("/sign_in/") || path == "/login" || path.hasPrefix("/login/") {
                return .signInFlow(host: host)
            }
        }

        return .workspace
    }

    private static let commonSignInHosts: [String] = [
        "accounts.google.com",
        "appleid.apple.com",
        "login.microsoftonline.com",
        "login.live.com",
        "auth.openai.com",
        "auth0.openai.com"
    ]
}
