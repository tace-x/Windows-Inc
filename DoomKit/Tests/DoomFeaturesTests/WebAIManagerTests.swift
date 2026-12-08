import Testing
import Foundation
#if canImport(WebKit) && canImport(AppKit)
import WebKit
import AppKit
@testable import DoomCore
@testable import DoomFeatures

@Suite("WebAIManager, Isolation & Multi-Mode Panel Tests")
struct WebAIManagerTests {

    @MainActor
    @Test("WebAISessionManager assigns distinct persistent stores to each provider")
    func testSessionManagerIsolation() {
        let manager = WebAISessionManager()
        let geminiStore = manager.dataStore(for: .gemini)
        let chatgptStore = manager.dataStore(for: .chatgpt)
        let claudeStore = manager.dataStore(for: .claude)
        let deepseekStore = manager.dataStore(for: .deepseek)

        #expect(geminiStore === WKWebsiteDataStore.default())
        #expect(geminiStore !== chatgptStore)
        #expect(geminiStore !== claudeStore)
        #expect(geminiStore !== deepseekStore)
        #expect(chatgptStore !== claudeStore)
        #expect(chatgptStore !== deepseekStore)
        #expect(claudeStore !== deepseekStore)

        #expect(chatgptStore.identifier == WebAIProviderID.chatgpt.persistentDataStoreIdentifier)
        #expect(claudeStore.identifier == WebAIProviderID.claude.persistentDataStoreIdentifier)
        #expect(deepseekStore.identifier == WebAIProviderID.deepseek.persistentDataStoreIdentifier)
    }

    @MainActor
    @Test("WebAIManager lazy-loads providers only on activation and preserves sessions across switches")
    func testLazyLoadingAndPreservationAcrossSwitches() {
        let manager = WebAIManager()

        // Initially nothing is loaded
        for provider in manager.allProviders {
            #expect(provider.webView == nil)
            #expect(provider.hasLoadedOnce == false)
        }

        // Activating ChatGPT creates only ChatGPT's WKWebView
        let chatgpt = manager.activate(mode: .chatgpt)
        #expect(chatgpt === manager.chatgptProvider)
        #expect(manager.chatgptProvider.webView != nil)
        #expect(manager.chatgptProvider.hasLoadedOnce == true)
        #expect(manager.geminiProvider.webView == nil)
        #expect(manager.claudeProvider.webView == nil)
        #expect(manager.deepseekProvider.webView == nil)

        let originalChatGPTWebView = manager.chatgptProvider.webView

        // Switching to Claude creates Claude's WKWebView without disturbing ChatGPT
        let claude = manager.activate(mode: .claude)
        #expect(claude === manager.claudeProvider)
        #expect(manager.claudeProvider.webView != nil)
        #expect(manager.chatgptProvider.webView === originalChatGPTWebView)
        #expect(manager.claudeProvider.webView !== manager.chatgptProvider.webView)
        #expect(manager.deepseekProvider.webView == nil)

        // Switching to non-web modes (.doom, .auto) leaves active web views untouched
        #expect(manager.activate(mode: .doom) == nil)
        #expect(manager.activate(mode: .auto) == nil)
        #expect(manager.chatgptProvider.webView === originalChatGPTWebView)
        #expect(manager.claudeProvider.webView != nil)
    }

    @MainActor
    @Test("WebAIHostContainerView hosts multiple providers simultaneously and hides inactive siblings")
    func testHostContainerPreservesSiblingWebViews() {
        let manager = WebAIManager()
        let host = WebAIHostContainerView(frame: NSRect(x: 0, y: 0, width: 680, height: 520))

        let geminiView = manager.geminiProvider.ensureWebViewCreated()
        let deepseekView = manager.deepseekProvider.ensureWebViewCreated()

        host.activate(providerID: .gemini, webView: geminiView)
        #expect(geminiView.superview === host)
        #expect(geminiView.isHidden == false)

        host.activate(providerID: .deepseek, webView: deepseekView)
        #expect(deepseekView.superview === host)
        #expect(deepseekView.isHidden == false)
        #expect(geminiView.superview === host)
        #expect(geminiView.isHidden == true)

        // Switching back flips visibility without tearing down or reloading
        host.activate(providerID: .gemini, webView: geminiView)
        #expect(geminiView.isHidden == false)
        #expect(deepseekView.isHidden == true)
    }

    @MainActor
    @Test("Resetting one provider session preserves other providers' WebViews and states")
    func testResetSessionIsolation() async {
        let manager = WebAIManager()
        let chatgptView = manager.chatgptProvider.ensureWebViewCreated()
        let claudeView = manager.claudeProvider.ensureWebViewCreated()
        manager.claudeProvider.lastErrorMessage = nil

        await manager.resetSession(for: .chatgpt)

        #expect(manager.chatgptProvider.webView === chatgptView)
        #expect(manager.claudeProvider.webView === claudeView)
        #expect(manager.chatgptProvider.lastErrorMessage == nil)
    }

    @MainActor
    @Test("PanelController switches across all 6 modes without resetting DOOM assistant or active AUTO session")
    func testPanelControllerSixModeIsolation() {
        let fakeKeyboard = WebAIMockKeyboardService()
        let coordinator = AutoTypingCoordinator(keyboardService: fakeKeyboard)
        coordinator.rawText = "func test() {}"
        coordinator.start()
        #expect(coordinator.isActive == true)
        #expect(fakeKeyboard.onKeyTrigger?() == "f")
        #expect(coordinator.currentCharacterIndex == 1)

        let controller = PanelController(assistant: nil, autoTypingCoordinator: coordinator)

        controller.updateState(.succeeded(
            text: "Preserved AI Response",
            isTruncated: false,
            restoreSkipped: false,
            providerID: .gemini
        ))

        for mode in PanelMode.allCases {
            controller.setMode(mode)
            #expect(controller.activeMode == mode)
            #expect(coordinator.rawText == "func test() {}")
            #expect(coordinator.isActive == true)
            #expect(coordinator.currentCharacterIndex == 1)
            if case .succeeded(let text, _, _, _, _, _, _, _) = controller.state {
                #expect(text == "Preserved AI Response")
            } else {
                Issue.record("Expected DOOM assistant state preserved across mode \(mode.rawValue)")
            }
        }
        coordinator.stop()
    }

    @MainActor
    @Test("Theme changes propagate to all instantiated WebAI providers without polluting DoomTheme")
    func testThemePropagation() {
        let manager = WebAIManager()
        let chatgptView = manager.chatgptProvider.ensureWebViewCreated()
        manager.applyTheme(.light)
        #expect(chatgptView.appearance?.name == .aqua)

        manager.applyTheme(.dark)
        #expect(chatgptView.appearance?.name == .darkAqua)
    }

    @MainActor
    @Test("Network failures surface recoverable error while cancellation -999 is ignored")
    func testNetworkErrorAndCancellationHandling() {
        let manager = WebAIManager()
        let claude = manager.claudeProvider
        let webView = claude.ensureWebViewCreated()

        // NSURLErrorCancelled (-999) from SPA/OAuth redirect must not display failure overlay
        let cancelError = NSError(domain: NSURLErrorDomain, code: NSURLErrorCancelled, userInfo: nil)
        claude.webView(webView, didFailProvisionalNavigation: nil, withError: cancelError)
        #expect(claude.lastErrorMessage == nil)

        // Real network failure must populate error state cleanly
        let offlineError = NSError(
            domain: NSURLErrorDomain,
            code: NSURLErrorNotConnectedToInternet,
            userInfo: [NSLocalizedDescriptionKey: "The Internet connection appears to be offline."]
        )
        claude.webView(webView, didFailProvisionalNavigation: nil, withError: offlineError)
        #expect(claude.lastErrorMessage == "The Internet connection appears to be offline.")
        #expect(claude.authenticationState == .failed(message: "The Internet connection appears to be offline."))
    }

    @MainActor
    @Test("PanelController fallback browser URL tracks active web provider")
    func testFallbackBrowserURLPerMode() {
        let controller = PanelController()
        controller.setMode(.doom)
        #expect(controller.activeWebProviderURL == nil)

        controller.setMode(.chatgpt)
        #expect(controller.activeWebProviderURL == WebAIProviderID.chatgpt.officialURL)

        controller.setMode(.claude)
        #expect(controller.activeWebProviderURL == WebAIProviderID.claude.officialURL)

        controller.setMode(.deepseek)
        #expect(controller.activeWebProviderURL == WebAIProviderID.deepseek.officialURL)

        controller.setMode(.gemini)
        #expect(controller.activeWebProviderURL == WebAIProviderID.gemini.officialURL)

        controller.setMode(.auto)
        #expect(controller.activeWebProviderURL == nil)
    }
}

@MainActor
private final class WebAIMockKeyboardService: AutoKeyboardEventManaging {
    var isIntercepting: Bool = false
    var onKeyTrigger: (() -> Character?)?
    var onLifecycleEvent: ((AutoKeyboardManagerEvent) -> Void)?

    func startIntercepting() -> Result<Void, AutoSafetyPauseReason> {
        isIntercepting = true
        return .success(())
    }

    func stopIntercepting() {
        isIntercepting = false
    }

    func currentPermissionStatus() -> AutoPermissionStatus {
        AutoPermissionStatus(accessibility: .granted, postEventAuthorized: true)
    }

    func isSecureInputCurrentlyActive() -> Bool {
        false
    }

    func requestPermissionIfNeeded() {}
    func openPrivacySettings() {}
}
#endif
