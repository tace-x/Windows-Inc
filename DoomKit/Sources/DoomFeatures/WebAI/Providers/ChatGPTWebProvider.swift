#if canImport(WebKit) && canImport(AppKit)
import WebKit
import DoomCore

/// Dedicated embedded workspace provider for genuine ChatGPT Web (`https://chatgpt.com/`).
@MainActor
public final class ChatGPTWebProvider: BaseWebAIProvider {
    public init(sessionManager: WebAISessionManager, factory: WebAIWebViewFactory) {
        super.init(
            descriptor: WebAIProviderDescriptor(
                id: .chatgpt,
                compatibilityNote: "Uses an isolated persistent data store for OpenAI login. If security checks or passkeys require your default browser, choose Open in Browser."
            ),
            sessionManager: sessionManager,
            factory: factory
        )
    }
}
#endif
