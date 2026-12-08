#if canImport(WebKit) && canImport(AppKit)
import WebKit
import AppKit
import SwiftUI
import DoomCore
import OSLog

private let webAILogger = Logger(subsystem: BrandIdentity.logSubsystem, category: "webai-provider")

/// Contract implemented by every embedded Web AI provider workspace.
@MainActor
public protocol WebAIProviding: AnyObject, Identifiable where ID == WebAIProviderID {
    var providerID: WebAIProviderID { get }
    var descriptor: WebAIProviderDescriptor { get }
    var webView: WKWebView? { get }
    var hasLoadedOnce: Bool { get }
    var isLoading: Bool { get }
    var estimatedProgress: Double { get }
    var canGoBack: Bool { get }
    var canGoForward: Bool { get }
    var currentTitle: String { get }
    var currentURL: URL { get }
    var lastErrorMessage: String? { get }
    var compatibilityIssueMessage: String? { get }
    var authenticationState: WebAIAuthenticationState { get }
    var pendingHandoffText: String? { get }

    @discardableResult
    func ensureWebViewCreated() -> WKWebView
    func loadHome()
    func reload()
    func stopLoading()
    func goBack()
    func goForward()
    func resetSession() async
    func applyTheme(_ theme: AppTheme)
    func releasePopupWindows()
}

/// Shared WebKit lifecycle, KVO navigation tracking, and popup auth handling
/// for an isolated Web AI provider. Never shares stores or injects appearance/automation JS.
@MainActor
@Observable
open class BaseWebAIProvider: NSObject, WebAIProviding, WKNavigationDelegate, WKUIDelegate, NSWindowDelegate {
    public nonisolated var id: WebAIProviderID { descriptor.id }
    public let providerID: WebAIProviderID
    public let descriptor: WebAIProviderDescriptor

    public private(set) var webView: WKWebView?
    public private(set) var hasLoadedOnce: Bool = false
    public var isLoading: Bool = false
    public var estimatedProgress: Double = 0.0
    public var canGoBack: Bool = false
    public var canGoForward: Bool = false
    public var currentTitle: String
    public var currentURL: URL
    public var lastErrorMessage: String? = nil
    public var compatibilityIssueMessage: String? = nil
    public var authenticationState: WebAIAuthenticationState = .notLoaded
    public var pendingHandoffText: String? = nil

    public var currentTheme: AppTheme = .dark {
        didSet {
            if let view = webView {
                WebAIWebViewFactory.applyAppearance(currentTheme, to: view)
            }
        }
    }

    @ObservationIgnored private let sessionManager: WebAISessionManager
    @ObservationIgnored private let factory: WebAIWebViewFactory
    @ObservationIgnored private var kvoObservations: [NSKeyValueObservation] = []
    @ObservationIgnored private var popupWindows: [ObjectIdentifier: NSWindow] = [:]
    @ObservationIgnored private var popupWebViews: [ObjectIdentifier: WKWebView] = [:]

    public init(
        descriptor: WebAIProviderDescriptor,
        sessionManager: WebAISessionManager,
        factory: WebAIWebViewFactory
    ) {
        self.providerID = descriptor.id
        self.descriptor = descriptor
        self.currentTitle = descriptor.displayName
        self.currentURL = descriptor.officialURL
        self.sessionManager = sessionManager
        self.factory = factory
        super.init()
    }

    public func applyTheme(_ theme: AppTheme) {
        if currentTheme != theme {
            currentTheme = theme
        }
        if let view = webView {
            WebAIWebViewFactory.applyAppearance(theme, to: view)
        }
        for window in popupWindows.values {
            window.appearance = NSAppearance(named: theme == .dark ? .darkAqua : .aqua)
        }
    }

    /// Lazily instantiates the WKWebView on first activation and loads the official URL.
    @discardableResult
    public func ensureWebViewCreated() -> WKWebView {
        if let existing = webView {
            return existing
        }

        let created = factory.makeWebView(
            for: providerID,
            theme: currentTheme,
            navigationDelegate: self,
            uiDelegate: self
        )
        self.webView = created
        installObservations(on: created)
        loadHome()
        return created
    }

    /// Navigates to the provider's official root URL.
    public func loadHome() {
        let view = ensureWebViewCreatedIfNeededWithoutLoading()
        hasLoadedOnce = true
        lastErrorMessage = nil
        compatibilityIssueMessage = nil
        authenticationState = .loading
        webAILogger.notice("Loading official workspace for \(self.providerID.rawValue, privacy: .public)")
        let request = URLRequest(
            url: descriptor.officialURL,
            cachePolicy: .useProtocolCachePolicy,
            timeoutInterval: 30.0
        )
        view.load(request)
    }

    public func reload() {
        guard let view = webView else {
            _ = ensureWebViewCreated()
            return
        }
        lastErrorMessage = nil
        compatibilityIssueMessage = nil
        view.reload()
    }

    public func stopLoading() {
        webView?.stopLoading()
        isLoading = false
    }

    public func goBack() {
        if webView?.canGoBack == true {
            webView?.goBack()
        }
    }

    public func goForward() {
        if webView?.canGoForward == true {
            webView?.goForward()
        }
    }

    /// Clears ONLY this provider's isolated website storage and reloads its initial state if open.
    public func resetSession() async {
        releasePopupWindows()
        lastErrorMessage = nil
        compatibilityIssueMessage = nil
        await sessionManager.clearSession(for: providerID)

        if webView != nil {
            loadHome()
        } else {
            authenticationState = .notLoaded
            currentURL = descriptor.officialURL
            currentTitle = descriptor.displayName
            canGoBack = false
            canGoForward = false
        }
    }

    public func releasePopupWindows() {
        let windowsToClose = Array(popupWindows.values)
        popupWindows.removeAll()
        for popupView in popupWebViews.values {
            popupView.uiDelegate = nil
            popupView.navigationDelegate = nil
        }
        popupWebViews.removeAll()
        for window in windowsToClose {
            window.delegate = nil
            window.close()
        }
    }

    open func prepareHandoff(text: String) {
        // Only Gemini implements selection handoff by default; other workspaces remain clean.
    }

    open func clearHandoff() {
        pendingHandoffText = nil
    }

    open func focusComposer() {
        // Optional per-provider override without auto-submitting or scraping.
    }

    private func ensureWebViewCreatedIfNeededWithoutLoading() -> WKWebView {
        if let existing = webView {
            return existing
        }
        let created = factory.makeWebView(
            for: providerID,
            theme: currentTheme,
            navigationDelegate: self,
            uiDelegate: self
        )
        self.webView = created
        installObservations(on: created)
        return created
    }

    private func installObservations(on view: WKWebView) {
        kvoObservations.forEach { $0.invalidate() }
        kvoObservations.removeAll()

        kvoObservations = [
            view.observe(\.canGoBack, options: [.new]) { [weak self] _, _ in
                Task { @MainActor [weak self] in
                    self?.syncNavigationProperties()
                }
            },
            view.observe(\.canGoForward, options: [.new]) { [weak self] _, _ in
                Task { @MainActor [weak self] in
                    self?.syncNavigationProperties()
                }
            },
            view.observe(\.estimatedProgress, options: [.new]) { [weak self] _, _ in
                Task { @MainActor [weak self] in
                    self?.syncNavigationProperties()
                }
            },
            view.observe(\.isLoading, options: [.new]) { [weak self] _, _ in
                Task { @MainActor [weak self] in
                    self?.syncNavigationProperties()
                }
            },
            view.observe(\.url, options: [.new]) { [weak self] _, _ in
                Task { @MainActor [weak self] in
                    self?.syncNavigationProperties()
                }
            },
            view.observe(\.title, options: [.new]) { [weak self] _, _ in
                Task { @MainActor [weak self] in
                    self?.syncNavigationProperties()
                }
            }
        ]
    }

    private func syncNavigationProperties() {
        guard let view = webView else { return }
        canGoBack = view.canGoBack
        canGoForward = view.canGoForward
        estimatedProgress = view.estimatedProgress
        isLoading = view.isLoading
        if let title = view.title, !title.isEmpty {
            currentTitle = title
        }
        if let url = view.url {
            currentURL = url
            updateAuthenticationClassification(for: url, isCurrentlyLoading: view.isLoading)
        }
    }

    private func updateAuthenticationClassification(for url: URL, isCurrentlyLoading: Bool) {
        switch providerID.classifyURL(url) {
        case .compatibilityChallenge:
            let message = "\(descriptor.displayName) security verification may require opening in your default browser."
            compatibilityIssueMessage = message
            authenticationState = .compatibilityLimited(reason: message)
        case .signInFlow(let host):
            authenticationState = .signingIn(host: host.isEmpty ? descriptor.hostDisplayName : host)
        case .workspace:
            if lastErrorMessage == nil {
                if isCurrentlyLoading {
                    authenticationState = .loading
                } else {
                    compatibilityIssueMessage = nil
                    authenticationState = .loaded
                }
            }
        }
    }

    // MARK: - WKNavigationDelegate

    public func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        guard webView === self.webView else { return }
        isLoading = true
        lastErrorMessage = nil
        syncNavigationProperties()
    }

    public func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        guard webView === self.webView else { return }
        lastErrorMessage = nil
        syncNavigationProperties()
    }

    public func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard webView === self.webView else { return }
        isLoading = false
        lastErrorMessage = nil
        syncNavigationProperties()
        if let finalURL = webView.url {
            updateAuthenticationClassification(for: finalURL, isCurrentlyLoading: false)
        }
        webAILogger.notice("\(self.providerID.rawValue, privacy: .public) finished loading: \(webView.url?.host() ?? "", privacy: .public)")
    }

    public func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        guard webView === self.webView else { return }
        handleNavigationError(error)
    }

    public func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        guard webView === self.webView else { return }
        handleNavigationError(error)
    }

    public func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationResponse: WKNavigationResponse,
        decisionHandler: @escaping @MainActor (WKNavigationResponsePolicy) -> Void
    ) {
        if webView === self.webView,
           navigationResponse.isForMainFrame,
           let httpResponse = navigationResponse.response as? HTTPURLResponse {
            if httpResponse.statusCode == 403 || httpResponse.statusCode == 401 {
                let reason = "\(descriptor.displayName) returned HTTP \(httpResponse.statusCode). Security verification or login in an external browser may be required."
                compatibilityIssueMessage = reason
                authenticationState = .compatibilityLimited(reason: reason)
            }
        }
        decisionHandler(.allow)
    }

    public func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void
    ) {
        if webView === self.webView {
            syncNavigationProperties()
        }

        guard let url = navigationAction.request.url else {
            decisionHandler(.allow)
            return
        }

        let scheme = url.scheme?.lowercased() ?? ""
        if scheme == "http" || scheme == "https" || scheme == "about" || scheme == "blob" || scheme == "data" {
            decisionHandler(.allow)
            return
        }

        // Do not pass unsupported custom schemes (e.g., passkey/fido/mailto) as broken navigations.
        if scheme == "fido" || scheme == "webauthn" {
            let reason = "\(descriptor.displayName) requested a passkey or security key unavailable in this embedded window. Use password/OAuth or Open in Browser."
            compatibilityIssueMessage = reason
            authenticationState = .compatibilityLimited(reason: reason)
        }
        decisionHandler(.cancel)
    }

    private func handleNavigationError(_ error: Error) {
        let nsError = error as NSError
        // Ignore expected SPA route/OAuth cancellation and policy-change handoff codes
        if (nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled) ||
            (nsError.domain == WKError.errorDomain && nsError.code == 102) {
            isLoading = webView?.isLoading ?? false
            return
        }

        isLoading = false
        let message = error.localizedDescription
        lastErrorMessage = message
        authenticationState = .failed(message: message)
        webAILogger.warning("\(self.providerID.rawValue, privacy: .public) navigation failed: \(message, privacy: .public)")
    }

    // MARK: - WKUIDelegate (Standard OAuth Popups & File Uploads)

    public func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        let width = windowFeatures.width?.doubleValue ?? 540
        let height = windowFeatures.height?.doubleValue ?? 680
        let popupFrame = NSRect(
            x: 0,
            y: 0,
            width: max(420, min(width, 900)),
            height: max(480, min(height, 900))
        )

        let popupWebView = WKWebView(frame: popupFrame, configuration: configuration)
        popupWebView.uiDelegate = self
        popupWebView.allowsBackForwardNavigationGestures = true
        WebAIWebViewFactory.applyAppearance(currentTheme, to: popupWebView)

        let popupWindow = NSWindow(
            contentRect: popupFrame,
            styleMask: [.titled, .closable, .resizable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        popupWindow.title = "\(descriptor.displayName) — Sign In"
        popupWindow.appearance = NSAppearance(named: currentTheme == .dark ? .darkAqua : .aqua)
        popupWindow.isReleasedWhenClosed = false
        popupWindow.delegate = self
        popupWindow.contentView = popupWebView
        popupWindow.center()
        popupWindow.makeKeyAndOrderFront(nil)

        let key = ObjectIdentifier(popupWebView)
        popupWindows[key] = popupWindow
        popupWebViews[key] = popupWebView
        return popupWebView
    }

    public func webViewDidClose(_ webView: WKWebView) {
        let key = ObjectIdentifier(webView)
        popupWebViews.removeValue(forKey: key)?.uiDelegate = nil
        if let window = popupWindows.removeValue(forKey: key) {
            window.delegate = nil
            window.close()
        }
    }

    public func webView(
        _ webView: WKWebView,
        runOpenPanelWith parameters: WKOpenPanelParameters,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping @MainActor ([URL]?) -> Void
    ) {
        let openPanel = NSOpenPanel()
        openPanel.canChooseFiles = true
        openPanel.canChooseDirectories = parameters.allowsDirectories
        openPanel.allowsMultipleSelection = parameters.allowsMultipleSelection
        openPanel.begin { response in
            if response == .OK {
                completionHandler(openPanel.urls)
            } else {
                completionHandler(nil)
            }
        }
    }

    public func windowWillClose(_ notification: Notification) {
        guard let closedWindow = notification.object as? NSWindow else { return }
        let matchingKeys = popupWindows.filter { $0.value === closedWindow }.map(\.key)
        for key in matchingKeys {
            popupWindows.removeValue(forKey: key)
            let popupView = popupWebViews.removeValue(forKey: key)
            popupView?.uiDelegate = nil
            popupView?.navigationDelegate = nil
        }
    }
}
#endif
