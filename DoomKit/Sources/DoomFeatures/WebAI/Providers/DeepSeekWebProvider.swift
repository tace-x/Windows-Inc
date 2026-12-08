#if canImport(WebKit) && canImport(AppKit)
import WebKit
import DoomCore

/// Dedicated embedded workspace provider for genuine DeepSeek Web (`https://chat.deepseek.com/`).
@MainActor
public final class DeepSeekWebProvider: BaseWebAIProvider {
    public init(sessionManager: WebAISessionManager, factory: WebAIWebViewFactory) {
        super.init(
            descriptor: WebAIProviderDescriptor(
                id: .deepseek,
                compatibilityNote: "Uses an isolated persistent data store for DeepSeek login. If external OAuth verification requires your default browser, choose Open in Browser."
            ),
            sessionManager: sessionManager,
            factory: factory
        )
    }
}
#endif
