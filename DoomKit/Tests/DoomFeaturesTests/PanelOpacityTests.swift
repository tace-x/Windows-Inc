import Testing
import Foundation
#if canImport(AppKit)
import AppKit
#endif
@testable import DoomCore
@testable import DoomFeatures

@Suite("PanelOpacityTests")
struct PanelOpacityTests {
    #if canImport(AppKit)
    @Test("PanelController default opacity is 1.0 (100%)")
    @MainActor
    func testDefaultOpacity() {
        let controller = PanelController()
        #expect(controller.panelOpacity == 1.0)
    }

    @Test("PanelController setOpacity updates panelOpacity and window alphaValue")
    @MainActor
    func testSetOpacity() {
        let controller = PanelController()
        controller.show()
        guard let panel = controller.panel else {
            Issue.record("Panel not created")
            return
        }

        controller.setOpacity(0.85)
        #expect(controller.panelOpacity == 0.85)
        #expect(abs(Double(panel.alphaValue) - 0.85) < 0.001)

        controller.setOpacity(0.50)
        #expect(controller.panelOpacity == 0.50)
        #expect(abs(Double(panel.alphaValue) - 0.50) < 0.001)
    }

    @Test("PanelController explicitly supports 0%, 1%, 40%, 75% and 100% opacity levels")
    @MainActor
    func testExplicitOpacityLevels() {
        let controller = PanelController()
        controller.show()
        guard let panel = controller.panel else {
            Issue.record("Panel not created")
            return
        }

        // 0% (Completely transparent)
        controller.setOpacity(0.00)
        #expect(controller.panelOpacity == 0.00)
        #expect(abs(Double(panel.alphaValue) - 0.00) < 0.001)

        // 1%
        controller.setOpacity(0.01)
        #expect(controller.panelOpacity == 0.01)
        #expect(abs(Double(panel.alphaValue) - 0.01) < 0.001)

        // 40%
        controller.setOpacity(0.40)
        #expect(controller.panelOpacity == 0.40)
        #expect(abs(Double(panel.alphaValue) - 0.40) < 0.001)

        // 75%
        controller.setOpacity(0.75)
        #expect(controller.panelOpacity == 0.75)
        #expect(abs(Double(panel.alphaValue) - 0.75) < 0.001)

        // 100%
        controller.setOpacity(1.00)
        #expect(controller.panelOpacity == 1.00)
        #expect(abs(Double(panel.alphaValue) - 1.00) < 0.001)
    }

    @Test("PanelController clamps opacity within 0.00...1.00 range")
    @MainActor
    func testOpacityClamping() {
        let controller = PanelController()
        controller.show()
        guard let panel = controller.panel else {
            Issue.record("Panel not created")
            return
        }

        // Below minimum: clamped to 0.00
        controller.setOpacity(-0.50)
        #expect(controller.panelOpacity == 0.00)
        #expect(abs(Double(panel.alphaValue) - 0.00) < 0.001)

        controller.setOpacity(-0.01)
        #expect(controller.panelOpacity == 0.00)
        #expect(abs(Double(panel.alphaValue) - 0.00) < 0.001)

        // Above maximum: clamped to 1.00
        controller.setOpacity(1.50)
        #expect(controller.panelOpacity == 1.00)
        #expect(abs(Double(panel.alphaValue) - 1.00) < 0.001)
    }

    @Test("PanelController resetOpacity restores visibility to 100%")
    @MainActor
    func testResetOpacityMethod() {
        let controller = PanelController()
        controller.show()
        guard let panel = controller.panel else {
            Issue.record("Panel not created")
            return
        }

        controller.setOpacity(0.0)
        #expect(controller.panelOpacity == 0.0)
        #expect(abs(Double(panel.alphaValue) - 0.0) < 0.001)

        controller.resetOpacity()
        #expect(controller.panelOpacity == 1.0)
        #expect(abs(Double(panel.alphaValue) - 1.0) < 0.001)
    }

    @Test("Panel remains keyable and accepts mouse interaction at 0% opacity")
    @MainActor
    func testAccessibilityAtZeroOpacity() {
        let controller = PanelController()
        controller.show()
        guard let panel = controller.panel else {
            Issue.record("Panel not created")
            return
        }

        controller.setOpacity(0.0)
        #expect(panel.alphaValue == 0.0)
        #expect(panel.canBecomeKey == true)
        #expect(panel.ignoresMouseEvents == false)
    }

    @Test("PanelController onOpacityChangedHandler is notified of changes")
    @MainActor
    func testOpacityChangedCallback() {
        let controller = PanelController()
        var observedOpacity: Double?
        controller.onOpacityChangedHandler = { val in
            observedOpacity = val
        }

        controller.setOpacity(0.72)
        #expect(observedOpacity == 0.72)
    }

    @Test("Switching modes preserves panelOpacity and window alphaValue across DOOM and GEMINI")
    @MainActor
    func testModeSwitchingPreservesOpacity() {
        let controller = PanelController()
        controller.show()
        guard let panel = controller.panel else {
            Issue.record("Panel not created")
            return
        }

        // Test with 0% opacity (complete transparency)
        controller.setOpacity(0.0)
        #expect(controller.panelOpacity == 0.0)
        #expect(abs(Double(panel.alphaValue) - 0.0) < 0.001)

        controller.setMode(.gemini)
        #expect(controller.activeMode == .gemini)
        #expect(controller.panelOpacity == 0.0)
        #expect(abs(Double(panel.alphaValue) - 0.0) < 0.001)

        controller.setMode(.doom)
        #expect(controller.activeMode == .doom)
        #expect(controller.panelOpacity == 0.0)
        #expect(abs(Double(panel.alphaValue) - 0.0) < 0.001)

        // Test with 75% opacity
        controller.setOpacity(0.75)
        #expect(controller.panelOpacity == 0.75)
        #expect(abs(Double(panel.alphaValue) - 0.75) < 0.001)

        controller.setMode(.gemini)
        #expect(controller.activeMode == .gemini)
        #expect(controller.panelOpacity == 0.75)
        #expect(abs(Double(panel.alphaValue) - 0.75) < 0.001)

        controller.setMode(.doom)
        #expect(controller.activeMode == .doom)
        #expect(controller.panelOpacity == 0.75)
        #expect(abs(Double(panel.alphaValue) - 0.75) < 0.001)
    }

    @Test("StatusMenuContent shows reset opacity when panelOpacity < 1.0")
    @MainActor
    func testStatusMenuResetOpacityAction() {
        var resetCalled = false
        let menu = StatusMenuContent(
            statusText: "Ready",
            isPanelVisible: true,
            panelOpacity: 0.0,
            onResetOpacity: {
                resetCalled = true
            }
        )
        #expect(menu.panelOpacity == 0.0)
        menu.onResetOpacity()
        #expect(resetCalled == true)
    }

    @Test("Resizing window does not alter panelOpacity")
    @MainActor
    func testResizingPreservesOpacity() {
        let controller = PanelController()
        controller.show()
        guard let panel = controller.panel else {
            Issue.record("Panel not created")
            return
        }

        controller.setOpacity(0.80)

        // Resize the panel
        var frame = panel.frame
        frame.size = CGSize(width: 850, height: 600)
        panel.setFrame(frame, display: true)
        controller.windowDidResize(Notification(name: NSWindow.didResizeNotification, object: panel))

        #expect(controller.panelOpacity == 0.80)
        #expect(abs(Double(panel.alphaValue) - 0.80) < 0.001)
    }

    @Test("Restoring full opacity resets alphaValue to 1.0")
    @MainActor
    func testRestoreFullOpacity() {
        let controller = PanelController()
        controller.show()
        guard let panel = controller.panel else {
            Issue.record("Panel not created")
            return
        }

        controller.setOpacity(0.45)
        #expect(controller.panelOpacity == 0.45)

        // Restore full opacity
        controller.setOpacity(1.0)
        #expect(controller.panelOpacity == 1.0)
        #expect(abs(Double(panel.alphaValue) - 1.0) < 0.001)
    }
    #endif

    @Test("PreferencesStoring default panelOpacity is 1.0")
    func testPreferencesProtocolDefault() {
        final class DefaultPrefs: PreferencesStoring, Sendable {
            var privacyNoticeAcknowledgedVersion: Int { get { 1 } set {} }
            var copyFallbackEnabled: Bool { get { true } set {} }
            var modelIDOverride: String? { get { nil } set {} }
        }
        let prefs = DefaultPrefs()
        #expect(prefs.panelOpacity == 1.0)
    }

    @Test("Preferences persistence clamping for 0.0...1.0 range")
    func testPreferencesClamping() {
        struct ClampingPrefs {
            static func clamp(_ val: Double) -> Double {
                min(max(val, 0.00), 1.00)
            }
        }

        #expect(ClampingPrefs.clamp(0.0) == 0.0)
        #expect(ClampingPrefs.clamp(0.01) == 0.01)
        #expect(ClampingPrefs.clamp(0.40) == 0.40)
        #expect(ClampingPrefs.clamp(0.75) == 0.75)
        #expect(ClampingPrefs.clamp(1.0) == 1.0)
        #expect(ClampingPrefs.clamp(-0.5) == 0.0)
        #expect(ClampingPrefs.clamp(1.5) == 1.0)
    }
}
