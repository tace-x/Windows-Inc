import Testing
import Foundation
#if canImport(AppKit)
import AppKit
#endif
@testable import DoomCore
@testable import DoomFeatures

@Suite("PanelStatusNoticeTests")
struct PanelStatusNoticeTests {
    @Test("PanelStatusNotice model properties and styles")
    func testPanelStatusNoticeModel() {
        let errorNotice = PanelStatusNotice(message: "An error occurred", style: .error)
        #expect(errorNotice.message == "An error occurred")
        #expect(errorNotice.style == .error)
        #expect(errorNotice.style.iconName == "xmark.circle.fill")
        #expect(errorNotice.actionTitle == nil)

        let warningNotice = PanelStatusNotice(
            message: "Permission needed",
            style: .warning,
            actionTitle: "Settings"
        )
        #expect(warningNotice.message == "Permission needed")
        #expect(warningNotice.style == .warning)
        #expect(warningNotice.style.iconName == "exclamationmark.triangle.fill")
        #expect(warningNotice.actionTitle == "Settings")

        let infoNotice = PanelStatusNotice(message: "No text selected", style: .info)
        #expect(infoNotice.message == "No text selected")
        #expect(infoNotice.style == .info)
        #expect(infoNotice.style.iconName == "info.circle.fill")
    }

    #if canImport(AppKit)
    @Test("PanelController presents and manually dismisses status notice")
    @MainActor
    func testShowAndDismissStatusNotice() {
        let controller = PanelController()
        #expect(controller.statusNotice == nil)

        let notice = PanelStatusNotice(message: "No text selected to copy", style: .info)
        controller.showStatusNotice(notice, autoDismissAfter: nil)

        #expect(controller.statusNotice == notice)
        #expect(controller.isVisible)

        controller.dismissStatusNotice()
        #expect(controller.statusNotice == nil)
    }

    @Test("PanelController auto-dismisses status notice after duration")
    @MainActor
    func testAutoDismissStatusNotice() async {
        let controller = PanelController()
        let notice = PanelStatusNotice(message: "Temporary warning", style: .warning)
        controller.showStatusNotice(notice, autoDismissAfter: .milliseconds(100))

        #expect(controller.statusNotice == notice)

        var dismissed = false
        for _ in 0..<20 {
            try? await Task.sleep(for: .milliseconds(50))
            if controller.statusNotice == nil {
                dismissed = true
                break
            }
        }
        #expect(dismissed)
    }

    @Test("PanelController showing new notice cancels previous dismiss task")
    @MainActor
    func testRapidNoticeUpdates() async {
        let controller = PanelController()
        let notice1 = PanelStatusNotice(message: "First notice", style: .info)
        controller.showStatusNotice(notice1, autoDismissAfter: .milliseconds(100))
        #expect(controller.statusNotice == notice1)

        // Show second notice immediately
        let notice2 = PanelStatusNotice(message: "Second notice", style: .error)
        controller.showStatusNotice(notice2, autoDismissAfter: .milliseconds(250))
        #expect(controller.statusNotice == notice2)

        // Wait past first notice duration
        try? await Task.sleep(for: .milliseconds(150))
        // Should still be showing notice2 because notice1's dismiss task was cancelled
        #expect(controller.statusNotice == notice2)

        // Wait for notice2 to auto-dismiss
        var dismissed = false
        for _ in 0..<20 {
            try? await Task.sleep(for: .milliseconds(50))
            if controller.statusNotice == nil {
                dismissed = true
                break
            }
        }
        #expect(dismissed)
    }

    @Test("Hiding panel cleans up active status notice")
    @MainActor
    func testHidePanelCleansUpNotice() {
        let controller = PanelController()
        let notice = PanelStatusNotice(message: "Some notice", style: .warning)
        controller.showStatusNotice(notice, autoDismissAfter: nil)
        #expect(controller.statusNotice != nil)
        #expect(controller.isVisible)

        controller.hide()
        #expect(controller.statusNotice == nil)
        #expect(!controller.isVisible)
    }

    @Test("Resetting layout cleans up active status notice")
    @MainActor
    func testResetLayoutCleansUpNotice() {
        let controller = PanelController()
        let notice = PanelStatusNotice(message: "Notice before reset", style: .error)
        controller.showStatusNotice(notice, autoDismissAfter: nil)
        #expect(controller.statusNotice != nil)

        controller.resetLayout()
        #expect(controller.statusNotice == nil)
    }
    #endif
}
