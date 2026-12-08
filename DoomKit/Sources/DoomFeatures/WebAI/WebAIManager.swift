#if canImport(WebKit) && canImport(AppKit)
import WebKit
import AppKit
import DoomCore

/// Dedicated coordinator managing the four independent embedded Web AI workspaces.
/// Ensures strict per-provider session isolation, lazy initialization, and preserved state across mode switches.
@MainActor
@Observable
public final class WebAIManager {
    public let sessionManager: WebAISessionManager
    public let webViewFactory: WebAIWebViewFactory

    public let geminiProvider: GeminiWebProvider
    public let chatgptProvider: ChatGPTWebProvider
    public let claudeProvider: ClaudeWebProvider
    public let deepseekProvider: DeepSeekWebProvider

    public var currentTheme: AppTheme = .dark

    public init(
        sessionManager: WebAISessionManager = WebAISessionManager(),
        theme: AppTheme = .dark
    ) {
        self.sessionManager = sessionManager
        let factory = WebAIWebViewFactory(sessionManager: sessionManager)
        self.webViewFactory = factory
        self.currentTheme = theme

        self.geminiProvider = GeminiWebProvider(sessionManager: sessionManager, factory: factory)
        self.chatgptProvider = ChatGPTWebProvider(sessionManager: sessionManager, factory: factory)
        self.claudeProvider = ClaudeWebProvider(sessionManager: sessionManager, factory: factory)
        self.deepseekProvider = DeepSeekWebProvider(sessionManager: sessionManager, factory: factory)

        applyTheme(theme)
    }

    public var allProviders: [BaseWebAIProvider] {
        [geminiProvider, chatgptProvider, claudeProvider, deepseekProvider]
    }

    public func provider(for id: WebAIProviderID) -> BaseWebAIProvider {
        switch id {
        case .gemini: return geminiProvider
        case .chatgpt: return chatgptProvider
        case .claude: return claudeProvider
        case .deepseek: return deepseekProvider
        }
    }

    public func provider(for mode: PanelMode) -> BaseWebAIProvider? {
        guard let providerID = mode.webProviderID else { return nil }
        return provider(for: providerID)
    }

    /// Lazily creates and loads the requested web provider only when first activated.
    /// Does not disturb or reload any other provider's session or WebView.
    @discardableResult
    public func activate(mode: PanelMode) -> BaseWebAIProvider? {
        guard let targetProvider = provider(for: mode) else { return nil }
        targetProvider.applyTheme(currentTheme)
        _ = targetProvider.ensureWebViewCreated()
        return targetProvider
    }

    public func applyTheme(_ theme: AppTheme) {
        self.currentTheme = theme
        for provider in allProviders {
            provider.applyTheme(theme)
        }
    }

    /// Resets ONLY the selected provider's persistent website storage and reloads its initial state.
    public func resetSession(for id: WebAIProviderID) async {
        await provider(for: id).resetSession()
    }

    public func releaseTransientPopups() {
        for provider in allProviders {
            provider.releasePopupWindows()
        }
    }
}
#endif
