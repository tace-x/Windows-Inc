#if canImport(WebKit) && canImport(AppKit)
import WebKit
import DoomCore

/// Dedicated embedded workspace provider for genuine Google Gemini Web (`https://gemini.google.com/`).
@MainActor
public final class GeminiWebProvider: BaseWebAIProvider {
    public init(sessionManager: WebAISessionManager, factory: WebAIWebViewFactory) {
        super.init(
            descriptor: WebAIProviderDescriptor(
                id: .gemini,
                compatibilityNote: "Uses Google account authentication inside your isolated persistent Gemini store."
            ),
            sessionManager: sessionManager,
            factory: factory
        )
    }

    public var isHandoffReady: Bool {
        pendingHandoffText != nil
    }

    public override func prepareHandoff(text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        self.pendingHandoffText = String(trimmed.prefix(20_000))
        _ = ensureWebViewCreated()
        focusComposer()
    }

    public override func focusComposer() {
        let script = """
        (function() {
            var el = document.querySelector('div[contenteditable="true"], textarea, rich-textarea');
            if (el) { el.focus(); }
        })();
        """
        webView?.evaluateJavaScript(script, completionHandler: nil)
    }
}
#endif
