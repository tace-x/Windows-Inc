import Testing
import Foundation
import CoreGraphics
import DoomCore
@testable import DoomFeatures

@MainActor
struct FloatingPanelResizeTests {
    let standardScreen = CGRect(x: 0, y: 0, width: 1440, height: 900)
    let secondaryScreen = CGRect(x: 1440, y: 0, width: 1920, height: 1080)

    @Test("Mode dimensions: defaults and minimum constraints")
    func modeDimensionsConstants() {
        #expect(PanelGeometry.doomDefaultWidth == 560.0)
        #expect(PanelGeometry.doomDefaultHeight == 460.0)
        #expect(PanelGeometry.doomMinWidth == 380.0)
        #expect(PanelGeometry.doomMinHeight == 300.0)

        #expect(PanelGeometry.geminiDefaultWidth == 900.0)
        #expect(PanelGeometry.geminiDefaultHeight == 700.0)
        #expect(PanelGeometry.geminiMinWidth == 520.0)
        #expect(PanelGeometry.geminiMinHeight == 420.0)

        let doomDef = PanelGeometry.defaultSize(for: .doom)
        #expect(doomDef.width == 560.0)
        #expect(doomDef.height == 460.0)

        let geminiDef = PanelGeometry.defaultSize(for: .gemini)
        #expect(geminiDef.width == 900.0)
        #expect(geminiDef.height == 700.0)

        let doomMin = PanelGeometry.minSize(for: .doom)
        #expect(doomMin.width == 380.0)
        #expect(doomMin.height == 300.0)

        let geminiMin = PanelGeometry.minSize(for: .gemini)
        #expect(geminiMin.width == 520.0)
        #expect(geminiMin.height == 420.0)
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

    @Test("PanelController mode switching updates dimensions and minimum constraints")
    func controllerModeSwitching() {
        let controller = PanelController()
        #expect(controller.activeMode == .doom)

        controller.show(deliberateUserAction: true)
        guard let panel = controller.panel else {
            Issue.record("Panel was not created")
            return
        }

        #expect(panel.minSize.width == PanelGeometry.doomMinWidth)
        #expect(panel.minSize.height == PanelGeometry.doomMinHeight)

        // Switch to GEMINI mode
        controller.setMode(.gemini)
        #expect(controller.activeMode == .gemini)
        #expect(panel.minSize.width == PanelGeometry.geminiMinWidth)
        #expect(panel.minSize.height == PanelGeometry.geminiMinHeight)
        #expect(panel.frame.width >= PanelGeometry.geminiMinWidth)
        #expect(panel.frame.height >= PanelGeometry.geminiMinHeight)

        // Switch back to DOOM mode
        controller.setMode(.doom)
        #expect(controller.activeMode == .doom)
        #expect(panel.minSize.width == PanelGeometry.doomMinWidth)
        #expect(panel.minSize.height == PanelGeometry.doomMinHeight)
    }

    @Test("PanelController resetLayout restores defaults and clears custom positions")
    func controllerResetLayout() {
        let controller = PanelController()
        controller.userOrigin = CGPoint(x: 100, y: 200)
        controller.lastDoomSize = CGSize(width: 700, height: 500)
        controller.lastGeminiSize = CGSize(width: 1000, height: 800)

        var notifiedOrigin: CGPoint? = CGPoint(x: 1, y: 1)
        controller.onLayoutChangedHandler = { origin, _, _ in
            notifiedOrigin = origin
        }

        controller.resetLayout()
        #expect(controller.userOrigin == nil)
        #expect(controller.lastDoomSize == nil)
        #expect(controller.lastGeminiSize == nil)
        #expect(notifiedOrigin == nil)
    }
}
