import Testing
import Foundation
#if canImport(AppKit)
import AppKit
@testable import DoomCore
@testable import DoomFeatures

@Suite("Panel Mode Switcher & Dynamic Geometry Tests")
struct PanelModeSwitcherTests {

    @Test("PanelGeometry constants for DOOM and Gemini Web")
    func testGeometryConstants() {
        #expect(PanelGeometry.defaultWidth == 440.0)
        #expect(PanelGeometry.geminiWebWidth == 620.0)
        #expect(PanelGeometry.geminiWebHeight == 580.0)
        #expect(PanelGeometry.minHeight == 132.0)
    }

    @Test("PanelGeometry frame calculation with custom width and height")
    func testCustomFrameCalculation() {
        let screen = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let frameDoom = PanelGeometry.frame(
            contentHeight: 300,
            visibleFrame: screen,
            width: PanelGeometry.defaultWidth
        )
        #expect(frameDoom.width == 440.0)
        #expect(frameDoom.height == 300.0)

        let frameGemini = PanelGeometry.frame(
            contentHeight: PanelGeometry.geminiWebHeight,
            visibleFrame: screen,
            width: PanelGeometry.geminiWebWidth
        )
        #expect(frameGemini.width == 620.0)
        #expect(frameGemini.height == 580.0)
    }

    @MainActor
    @Test("PanelController toggles modes and preserves assistant session state")
    func testModeSwitchingAndSessionPreservation() {
        let controller = PanelController()
        #expect(controller.activeMode == .doom)

        // Set state to succeeded with some text
        let initialText = "func calculateSum() -> Int { return 42 }"
        controller.updateState(.succeeded(
            text: initialText,
            isTruncated: false,
            restoreSkipped: false,
            providerID: .gemini,
            requestedModel: "gemini-2.5-flash",
            actualServingModel: "gemini-2.5-flash",
            durationSeconds: 1.2,
            tokenUsage: TokenUsage(totalInputTokens: 10, totalOutputTokens: 20, totalThoughtTokens: 0, totalTokens: 30)
        ))

        // Switch to Gemini Web mode
        controller.setMode(.gemini)
        #expect(controller.activeMode == .gemini)

        // Verify that the assistant state was NOT wiped or reset
        if case .succeeded(let text, _, _, let providerID, _, _, _, _) = controller.state {
            #expect(text == initialText)
            #expect(providerID == .gemini)
        } else {
            Issue.record("Expected state to remain .succeeded after switching mode to Gemini")
        }

        // Switch back to DOOM mode
        controller.setMode(.doom)
        #expect(controller.activeMode == .doom)

        // Verify state is still intact
        if case .succeeded(let text, _, _, _, _, _, _, _) = controller.state {
            #expect(text == initialText)
        } else {
            Issue.record("Expected state to remain .succeeded after switching back to DOOM")
        }
    }
}
#endif
