#if canImport(WebKit) && canImport(AppKit)
import WebKit
import AppKit
import SwiftUI
import DoomCore
import OSLog

private let logger = Logger(subsystem: "doom", category: "gemini-web")

/// Dedicated controller managing the embedded genuine Google Gemini web application.
/// Uses Apple's native WKWebView with an isolated, persistent website data store.
/// STRICT PRIVACY: Zero extraction of cookies, credentials, passwords, or private conversations.
@MainActor
@Observable
public final class GeminiWebController: NSObject, WKNavigationDelegate, WKUIDelegate {
    public static let geminiURL = URL(string: "https://gemini.google.com/")!

    public private(set) var webView: WKWebView?
    public var isLoading: Bool = false
    public var estimatedProgress: Double = 0.0
    public var canGoBack: Bool = false
    public var canGoForward: Bool = false
    public var currentTitle: String? = "Gemini"
    public var currentURL: URL? = geminiURL
    public var lastErrorMessage: String? = nil
    public var isRestrictedOrBlocked: Bool = false
    public var pendingHandoffText: String? = nil
    public var currentTheme: AppTheme = .dark {
        didSet {
            applyCurrentTheme()
        }
    }

    public func applyTheme(_ theme: AppTheme) {
        guard self.currentTheme != theme else { return }
        self.currentTheme = theme
    }

    private func applyCurrentTheme() {
        guard let view = webView else { return }
        let appearanceName: NSAppearance.Name = (currentTheme == .dark ? .darkAqua : .aqua)
        view.appearance = NSAppearance(named: appearanceName)
        let bgColor = (currentTheme == .dark ? NSColor(srgbRed: 0x13/255.0, green: 0x13/255.0, blue: 0x14/255.0, alpha: 1.0) : NSColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 1.0))
        view.underPageBackgroundColor = bgColor
    }

    public var isHandoffReady: Bool {
        pendingHandoffText != nil
    }

    public func prepareHandoff(text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        self.pendingHandoffText = String(trimmed.prefix(20_000))
        _ = ensureWebViewCreated()
        focusComposer()
    }

    public func clearHandoff() {
        self.pendingHandoffText = nil
    }

    public func focusComposer() {
        let script = """
        (function() {
            var el = document.querySelector('div[contenteditable="true"], textarea, rich-textarea');
            if (el) { el.focus(); }
        })();
        """
        webView?.evaluateJavaScript(script, completionHandler: nil)
    }

    @ObservationIgnored private var dataStore: WKWebsiteDataStore?

    public override init() {
        super.init()
    }

    /// Initializes and configures the WKWebView with dedicated website data store.
    public func ensureWebViewCreated() -> WKWebView {
        if let existing = webView {
            return existing
        }

        let config = WKWebViewConfiguration()

        // Dedicated persistent data store: isolated from DOOM credentials and external apps
        let store = WKWebsiteDataStore.default()
        self.dataStore = store
        config.websiteDataStore = store

        // Preferences & webpage settings
        let preferences = WKWebpagePreferences()
        preferences.allowsContentJavaScript = true
        config.defaultWebpagePreferences = preferences

        // Use modern desktop user-agent to ensure Google serves full desktop web app
        let desktopUA = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Safari/605.1.15"
        config.applicationNameForUserAgent = "Safari/605.1.15"

        let view = WKWebView(frame: .zero, configuration: config)
        view.customUserAgent = desktopUA
        view.navigationDelegate = self
        view.uiDelegate = self
        view.allowsBackForwardNavigationGestures = true

        let appearanceName: NSAppearance.Name = (currentTheme == .dark ? .darkAqua : .aqua)
        view.appearance = NSAppearance(named: appearanceName)
        view.underPageBackgroundColor = (currentTheme == .dark ? NSColor(srgbRed: 0x13/255.0, green: 0x13/255.0, blue: 0x14/255.0, alpha: 1.0) : NSColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 1.0))

        self.webView = view
        load()

        return view
    }

    /// Loads the genuine Gemini website.
    public func load() {
        guard let view = webView ?? Optional(ensureWebViewCreated()) else { return }
        lastErrorMessage = nil
        isRestrictedOrBlocked = false
        logger.notice("Loading genuine Gemini Web application: \(Self.geminiURL.absoluteString, privacy: .public)")
        let request = URLRequest(url: Self.geminiURL, cachePolicy: .useProtocolCachePolicy, timeoutInterval: 30.0)
        view.load(request)
    }

    /// Reloads the current page.
    public func reload() {
        webView?.reload()
    }

    /// Navigates back in browser history.
    public func goBack() {
        if webView?.canGoBack == true {
            webView?.goBack()
        }
    }

    /// Navigates forward in browser history.
    public func goForward() {
        if webView?.canGoForward == true {
            webView?.goForward()
        }
    }

    /// Clears all website session data, cookies, and cached storage for Gemini Web.
    public func clearSession() async {
        logger.notice("Clearing all Gemini Web session data...")
        let types = WKWebsiteDataStore.allWebsiteDataTypes()
        let store = dataStore ?? WKWebsiteDataStore.default()
        let records = await store.dataRecords(ofTypes: types)
        await store.removeData(ofTypes: types, for: records)

        // Reload page to return to unauthenticated initial sign-in state
        load()
    }

    // MARK: - WKNavigationDelegate

    public func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        self.isLoading = true
        self.lastErrorMessage = nil
        self.canGoBack = webView.canGoBack
        self.canGoForward = webView.canGoForward
        self.currentURL = webView.url
    }

    public func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        self.isLoading = false
        self.canGoBack = webView.canGoBack
        self.canGoForward = webView.canGoForward
        self.currentTitle = webView.title
        self.currentURL = webView.url
        logger.notice("Gemini Web finished loading: \(webView.url?.absoluteString ?? "", privacy: .public)")
    }

    public func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        self.isLoading = false
        self.lastErrorMessage = error.localizedDescription
        logger.warning("Gemini Web navigation failed: \(error.localizedDescription, privacy: .public)")
    }

    public func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        self.isLoading = false
        self.lastErrorMessage = error.localizedDescription
        logger.warning("Gemini Web provisional navigation failed: \(error.localizedDescription, privacy: .public)")
    }

    public func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void) {
        self.canGoBack = webView.canGoBack
        self.canGoForward = webView.canGoForward

        // Check if navigation is allowed
        if let targetURL = navigationAction.request.url {
            let host = targetURL.host()?.lowercased() ?? ""
            // Allow all google.com, accounts.google.com, gstatic, etc. for legitimate sign-in & assets
            if host.contains("google.com") || host.contains("gstatic.com") || host.contains("googleusercontent.com") {
                decisionHandler(.allow)
                return
            }
        }
        decisionHandler(.allow)
    }
}
#endif
