import Testing
import Foundation
import CoreGraphics
#if canImport(AppKit)
import AppKit
#endif
import DoomCore
@testable import DoomFeatures

@MainActor
struct FloatingPanelResizeTests {
    let standardScreen = CGRect(x: 0, y: 0, width: 1440, height: 900)
    let secondaryScreen = CGRect(x: 1440, y: 0, width: 1920, height: 1080)

    @Test("Mode dimensions: shared defaults and minimum constraints")
    func modeDimensionsConstants() {
        #expect(PanelGeometry.sharedDefaultWidth == 680.0)
        #expect(PanelGeometry.sharedDefaultHeight == 520.0)
        #expect(PanelGeometry.sharedMinWidth == 380.0)
        #expect(PanelGeometry.sharedMinHeight == 300.0)

        let doomDef = PanelGeometry.defaultSize(for: .doom)
        #expect(doomDef.width == 680.0)
        #expect(doomDef.height == 520.0)

        let geminiDef = PanelGeometry.defaultSize(for: .gemini)
        #expect(geminiDef.width == 680.0)
        #expect(geminiDef.height == 520.0)

        let doomMin = PanelGeometry.minSize(for: .doom)
        #expect(doomMin.width == 380.0)
        #expect(doomMin.height == 300.0)

        let geminiMin = PanelGeometry.minSize(for: .gemini)
        #expect(geminiMin.width == 380.0)
        #expect(geminiMin.height == 300.0)
    }

    @Test("Boundary Clamping: Off-screen candidate repositions safely to top-right of default screen")
    func offScreenRepositioning() {
        let disconnectedCandidate = CGRect(x: 9999, y: 9999, width: 560, height: 460)
        let minSize = CGSize(width: 380, height: 300)

        let clamped = PanelGeometry.validateAndClampFrame(
            candidate: disconnectedCandidate,
            allScreens: [standardScreen],
            defaultScreen: standardScreen,
            minSize: minSize
        )

        #expect(clamped.maxX <= standardScreen.maxX - 16)
        #expect(clamped.maxY <= standardScreen.maxY - 16)
        #expect(clamped.minX >= standardScreen.minX + 16)
        #expect(clamped.minY >= standardScreen.minY + 16)
        #expect(clamped.width >= minSize.width)
        #expect(clamped.height >= minSize.height)
    }

    @Test("Boundary Clamping: Multi-display placement and boundary clamping")
    func multiDisplayClamping() {
        // Candidate on secondary display
        let onSecondary = CGRect(x: 1600, y: 300, width: 900, height: 700)
        let clamped = PanelGeometry.validateAndClampFrame(
            candidate: onSecondary,
            allScreens: [standardScreen, secondaryScreen],
            defaultScreen: standardScreen,
            minSize: CGSize(width: 520, height: 420)
        )

        #expect(clamped.origin.x == 1600)
        #expect(clamped.origin.y == 300)
        #expect(clamped.width == 900)
        #expect(clamped.height == 700)

        // Partially overflowing right edge of secondary display
        let overflowing = CGRect(x: 2800, y: 300, width: 900, height: 700)
        let clampedOverflow = PanelGeometry.validateAndClampFrame(
            candidate: overflowing,
            allScreens: [standardScreen, secondaryScreen],
            defaultScreen: standardScreen,
            minSize: CGSize(width: 520, height: 420)
        )

        #expect(clampedOverflow.maxX <= secondaryScreen.maxX - 16)
        #expect(clampedOverflow.minX >= secondaryScreen.minX + 16)
    }

    @Test("PanelController unified workspace: mode switching preserves exact dimensions and position")
    func controllerModeSwitching() {
        let controller = PanelController()
        #expect(controller.activeMode == .doom)

        controller.show(deliberateUserAction: true)
        guard let panel = controller.panel else {
            Issue.record("Panel was not created")
            return
        }

        #expect(panel.minSize.width == PanelGeometry.sharedMinWidth)
        #expect(panel.minSize.height == PanelGeometry.sharedMinHeight)

        // Simulate user resizing DOOM to 850 × 650
        let resizedDOOM = CGRect(x: panel.frame.origin.x, y: panel.frame.origin.y, width: 850, height: 650)
        panel.setFrame(resizedDOOM, display: true)
        controller.windowDidResize(Notification(name: NSWindow.didResizeNotification, object: panel))
        #expect(panel.frame.width == 850)
        #expect(panel.frame.height == 650)

        // Switch to GEMINI mode -> Must occupy the exact same 850 × 650 panel
        controller.setMode(.gemini)
        #expect(controller.activeMode == .gemini)
        #expect(panel.frame.width == 850)
        #expect(panel.frame.height == 650)
        #expect(panel.minSize.width == PanelGeometry.sharedMinWidth)
        #expect(panel.minSize.height == PanelGeometry.sharedMinHeight)

        // Simulate user resizing GEMINI to 1000 × 750
        let resizedGemini = CGRect(x: panel.frame.origin.x, y: panel.frame.origin.y, width: 1000, height: 750)
        panel.setFrame(resizedGemini, display: true)
        controller.windowDidResize(Notification(name: NSWindow.didResizeNotification, object: panel))
        #expect(panel.frame.width == 1000)
        #expect(panel.frame.height == 750)

        // Switch back to DOOM mode -> Must occupy the exact same 1000 × 750 panel
        controller.setMode(.doom)
        #expect(controller.activeMode == .doom)
        #expect(panel.frame.width == 1000)
        #expect(panel.frame.height == 750)

        // Switch back to GEMINI mode -> Still occupies the exact same 1000 × 750 panel
        controller.setMode(.gemini)
        #expect(controller.activeMode == .gemini)
        #expect(panel.frame.width == 1000)
        #expect(panel.frame.height == 750)
    }

    @Test("PanelController resetLayout restores shared defaults and clears custom positions")
    func controllerResetLayout() {
        let controller = PanelController()
        controller.userOrigin = CGPoint(x: 100, y: 200)
        controller.lastPanelSize = CGSize(width: 1000, height: 800)

        var notifiedOrigin: CGPoint? = CGPoint(x: 1, y: 1)
        var notifiedSize: CGSize? = CGSize(width: 1, height: 1)
        controller.onSharedLayoutChangedHandler = { origin, size in
            notifiedOrigin = origin
            notifiedSize = size
        }

        controller.resetLayout()
        #expect(controller.userOrigin == nil)
        #expect(controller.lastPanelSize == nil)
        #expect(controller.lastDoomSize == nil)
        #expect(controller.lastGeminiSize == nil)
        #expect(notifiedOrigin == nil)
        #expect(notifiedSize == nil)
    }
}
