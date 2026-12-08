#if canImport(WebKit) && canImport(AppKit)
import WebKit
import AppKit
import DoomCore

/// Constructs documented `WKWebView` instances configured cleanly for desktop web AI apps.
/// Never injects appearance CSS or automation scripts into loaded websites.
@MainActor
public final class WebAIWebViewFactory {
    public static let desktopUserAgentApplicationName = "Version/27.2 Safari/605.1.15"

    private let sessionManager: WebAISessionManager

    public init(sessionManager: WebAISessionManager) {
        self.sessionManager = sessionManager
    }

    public func makeWebView(
        for providerID: WebAIProviderID,
        theme: AppTheme,
        navigationDelegate: (any WKNavigationDelegate)?,
        uiDelegate: (any WKUIDelegate)?
    ) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = sessionManager.dataStore(for: providerID)

        let webpagePrefs = WKWebpagePreferences()
        webpagePrefs.allowsContentJavaScript = true
        config.defaultWebpagePreferences = webpagePrefs
        config.preferences.javaScriptCanOpenWindowsAutomatically = true
        config.applicationNameForUserAgent = Self.desktopUserAgentApplicationName

        let view = WKWebView(frame: .zero, configuration: config)
        view.navigationDelegate = navigationDelegate
        view.uiDelegate = uiDelegate
        view.allowsBackForwardNavigationGestures = true
        Self.applyAppearance(theme, to: view)
        return view
    }

    /// Updates host container appearance without modifying website DOM or injecting CSS.
    public static func applyAppearance(_ theme: AppTheme, to webView: WKWebView) {
        let appearanceName: NSAppearance.Name = (theme == .dark ? .darkAqua : .aqua)
        if webView.appearance?.name != appearanceName {
            webView.appearance = NSAppearance(named: appearanceName)
        }
        let bgColor: NSColor = (theme == .dark
            ? NSColor(srgbRed: 0x13 / 255.0, green: 0x13 / 255.0, blue: 0x14 / 255.0, alpha: 1.0)
            : NSColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 1.0))
        if webView.underPageBackgroundColor != bgColor {
            webView.underPageBackgroundColor = bgColor
        }
    }
}
#endif
