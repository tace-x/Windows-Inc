#if canImport(WebKit) && canImport(AppKit)
import WebKit
import DoomCore

/// Dedicated embedded workspace provider for genuine Claude Web (`https://claude.ai/`).
@MainActor
public final class ClaudeWebProvider: BaseWebAIProvider {
    public init(sessionManager: WebAISessionManager, factory: WebAIWebViewFactory) {
        super.init(
            descriptor: WebAIProviderDescriptor(
                id: .claude,
                compatibilityNote: "Uses an isolated persistent data store for Anthropic login. If email/OAuth verification requires your default browser, choose Open in Browser."
            ),
            sessionManager: sessionManager,
            factory: factory
        )
    }
}
#endif
