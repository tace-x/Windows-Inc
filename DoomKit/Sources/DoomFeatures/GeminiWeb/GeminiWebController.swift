#if canImport(WebKit) && canImport(AppKit)
import WebKit
import AppKit
import SwiftUI
import DoomCore

/// Compatibility facade delegating to the isolated `GeminiWebProvider` inside `WebAI/`.
/// Preserves existing Gemini Web APIs and tests while eliminating duplicate WebViews.
@MainActor
@Observable
public final class GeminiWebController: NSObject {
    public static let geminiURL: URL = WebAIProviderID.gemini.officialURL

    public let provider: GeminiWebProvider

    public var webView: WKWebView? { provider.webView }
    public var isLoading: Bool {
        get { provider.isLoading }
        set { provider.isLoading = newValue }
    }
    public var estimatedProgress: Double {
        get { provider.estimatedProgress }
        set { provider.estimatedProgress = newValue }
    }
    public var canGoBack: Bool {
        get { provider.canGoBack }
        set { provider.canGoBack = newValue }
    }
    public var canGoForward: Bool {
        get { provider.canGoForward }
        set { provider.canGoForward = newValue }
    }
    public var currentTitle: String? {
        get { provider.currentTitle }
        set { provider.currentTitle = newValue ?? WebAIProviderID.gemini.displayName }
    }
    public var currentURL: URL? {
        get { provider.currentURL }
        set { provider.currentURL = newValue ?? Self.geminiURL }
    }
    public var lastErrorMessage: String? {
        get { provider.lastErrorMessage }
        set { provider.lastErrorMessage = newValue }
    }
    public var isRestrictedOrBlocked: Bool {
        get { provider.authenticationState.isRestricted }
        set {
            if newValue {
                provider.authenticationState = .compatibilityLimited(reason: provider.compatibilityIssueMessage ?? "Restricted in embedded view")
            } else {
                provider.compatibilityIssueMessage = nil
                provider.authenticationState = provider.hasLoadedOnce ? .loaded : .notLoaded
            }
        }
    }
    public var pendingHandoffText: String? {
        get { provider.pendingHandoffText }
        set { provider.pendingHandoffText = newValue }
    }
    public var currentTheme: AppTheme {
        get { provider.currentTheme }
        set { provider.currentTheme = newValue }
    }

    public init(provider: GeminiWebProvider) {
        self.provider = provider
        super.init()
    }

    public convenience override init() {
        let sessionManager = WebAISessionManager()
        let factory = WebAIWebViewFactory(sessionManager: sessionManager)
        self.init(provider: GeminiWebProvider(sessionManager: sessionManager, factory: factory))
    }

    public func applyTheme(_ theme: AppTheme) {
        provider.applyTheme(theme)
    }

    public var isHandoffReady: Bool {
        provider.isHandoffReady
    }

    public func prepareHandoff(text: String) {
        provider.prepareHandoff(text: text)
    }

    public func clearHandoff() {
        provider.clearHandoff()
    }

    public func focusComposer() {
        provider.focusComposer()
    }

    public func ensureWebViewCreated() -> WKWebView {
        provider.ensureWebViewCreated()
    }

    public func load() {
        provider.loadHome()
    }

    public func reload() {
        provider.reload()
    }

    public func goBack() {
        provider.goBack()
    }

    public func goForward() {
        provider.goForward()
    }

    public func clearSession() async {
        await provider.resetSession()
    }
}
#endif
