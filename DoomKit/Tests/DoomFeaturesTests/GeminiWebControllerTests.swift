import Testing
import Foundation
#if canImport(WebKit) && canImport(AppKit)
import WebKit
import AppKit
@testable import DoomFeatures

@Suite("Gemini Web Controller Tests")
struct GeminiWebControllerTests {

    @MainActor
    @Test("GeminiWebController targets genuine Gemini web endpoint")
    func testTargetURL() {
        #expect(GeminiWebController.geminiURL.absoluteString == "https://gemini.google.com/")
    }

    @MainActor
    @Test("GeminiWebController initializes with default state")
    func testInitialState() {
        let controller = GeminiWebController()
        #expect(controller.isLoading == false)
        #expect(controller.canGoBack == false)
        #expect(controller.canGoForward == false)
        #expect(controller.currentTitle == "Gemini")
        #expect(controller.lastErrorMessage == nil)
        #expect(controller.isRestrictedOrBlocked == false)
    }

    @MainActor
    @Test("GeminiWebController session clearance API completes without error")
    func testClearSession() async {
        let controller = GeminiWebController()
        // clearSession runs against isolated WKWebsiteDataStore.default()
        await controller.clearSession()
        #expect(controller.lastErrorMessage == nil)
    }
}
#endif
