import Testing
import Foundation
import CoreGraphics
import AppKit
@testable import DoomCore
@testable import DoomFeatures

@Suite("OCR Display Selection & Panel Notification Isolation Tests", .serialized)
struct OCRStatusToastTests {

    @Test("OCRStatus internal status metadata remains accurate without presenting visual UI")
    func testOCRStatusMessages() {
        #expect(OCRStatus.idle.statusMessage == "")
        #expect(OCRStatus.capturing.statusMessage == "Capturing screen.")
        #expect(OCRStatus.capturing.isInProgress == true)
        #expect(OCRStatus.recognizing.statusMessage == "Extracting text.")
        #expect(OCRStatus.recognizing.isInProgress == true)
        #expect(OCRStatus.succeeded(characterCount: 42).statusMessage == "Text copied.")
        #expect(OCRStatus.succeeded(characterCount: 42).isSuccess == true)
        #expect(OCRStatus.succeeded(characterCount: 42).isInProgress == false)
        #expect(OCRStatus.cancelled.statusMessage == "Capture cancelled.")
        #expect(OCRStatus.permissionDenied.statusMessage == "Permission unavailable.")
        #expect(OCRStatus.noTextDetected.statusMessage == "No text detected.")
        #expect(OCRStatus.captureFailed(reason: "stream failed").statusMessage == "Capture failed.")
        #expect(OCRStatus.ocrFailed(reason: "timeout").statusMessage == "Capture failed.")
        #expect(OCRStatus.clipboardFailed(reason: "denied").statusMessage == "Capture failed.")
        #expect(OCRPermissionGuide.settingsURLString == "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")
    }

    @Test("Unrelated PanelController status notices remain functional while OCR UI feedback is removed")
    @MainActor
    func testUnrelatedPanelNoticesPreservedAndNoOCRToastWindows() {
        let controller = PanelController()
        let unrelatedNotice = PanelStatusNotice(message: "No text selected to copy", style: .info)
        controller.showStatusNotice(unrelatedNotice, autoDismissAfter: nil)
        #expect(controller.statusNotice == unrelatedNotice)
        controller.dismissStatusNotice()
        #expect(controller.statusNotice == nil)

        let hasOCRToastWindow = NSApp.windows.contains { window in
            let typeName = String(describing: type(of: window))
            return typeName.contains("OCRToast")
        }
        #expect(!hasOCRToastWindow)
    }

    @Test("MainWindowModel exposes multi-display OCR options and clears disconnected display preferences")
    @MainActor
    func testMainWindowModelMultiDisplaySelection() {
        let display1 = OCRDisplayDescriptor(
            displayID: 101,
            name: "Built-in Retina Display",
            widthPoints: 1512,
            heightPoints: 982,
            scaleFactor: 2.0,
            isPrimary: true,
            isActive: true
        )
        let display2 = OCRDisplayDescriptor(
            displayID: 202,
            name: "Studio Display",
            widthPoints: 2560,
            heightPoints: 1440,
            scaleFactor: 2.0,
            isPrimary: false,
            isActive: false
        )

        final class BoxedDisplays: @unchecked Sendable {
            var current: [OCRDisplayDescriptor]
            init(_ current: [OCRDisplayDescriptor]) { self.current = current }
        }
        final class OCRTestPreferences: PreferencesStoring, @unchecked Sendable {
            var privacyNoticeAcknowledgedVersion: Int = 0
            var copyFallbackEnabled: Bool = false
            var modelIDOverride: String? = nil
            var smartPasteMode: SmartPasteMode = .automatic
            var preferredOCRDisplayID: UInt32? = nil
        }
        let box = BoxedDisplays([display1, display2])
        let permissions = FakePermissionChecker()
        let preferences = OCRTestPreferences()

        let context = AppContext.make(
            infoDictionary: [
                "CFBundleDisplayName": "Windows Inc",
                "CFBundleIdentifier": "com.window.capture",
                "CFBundleShortVersionString": "1.0.0",
                "CFBundleVersion": "1"
            ],
            arguments: ["Windows Inc"]
        )

        let model = MainWindowModel(
            context: context,
            dependencies: MainWindowModel.Dependencies(
                permissions: permissions,
                preferences: preferences,
                hasAPIKeyProvider: { true },
                saveAPIKeyAction: { _ in .success(()) },
                deleteAPIKeyAction: { true },
                ocrDisplaysProvider: { box.current }
            )
        )

        #expect(model.availableOCRDisplays == [display1, display2])
        #expect(model.preferredOCRDisplayID == nil)

        model.setPreferredOCRDisplay(202)
        #expect(model.preferredOCRDisplayID == 202)
        #expect(preferences.preferredOCRDisplayID == 202)

        // Simulate Studio Display disconnection
        box.current = [display1]
        model.refreshOCRDisplays()
        #expect(model.availableOCRDisplays == [display1])
        #expect(model.preferredOCRDisplayID == nil)
        #expect(preferences.preferredOCRDisplayID == nil)

        // Setting back to nil represents Follow Cursor / Active Display
        model.setPreferredOCRDisplay(101)
        model.setPreferredOCRDisplay(nil)
        #expect(model.preferredOCRDisplayID == nil)
        #expect(preferences.preferredOCRDisplayID == nil)
    }

    @Test("Panel toggle preserves position, dimensions, active provider mode, and conversation state")
    @MainActor
    func testPanelTogglePreservesGeometryModeAndConversation() {
        let controller = PanelController()
        let customOrigin = CGPoint(x: 240, y: 220)
        let customSize = CGSize(width: 740, height: 560)

        controller.userOrigin = customOrigin
        controller.lastPanelSize = customSize
        controller.setMode(.chatgpt)
        let responseState = PanelContentState.succeeded(text: "Conversation intact", isTruncated: false, restoreSkipped: false)
        controller.updateState(responseState)

        controller.toggle() // show
        #expect(controller.isVisible == true)
        #expect(controller.activeMode == .chatgpt)
        #expect(controller.state == responseState)

        controller.toggle() // hide
        #expect(controller.isVisible == false)
        #expect(controller.userOrigin == customOrigin)
        #expect(controller.lastPanelSize == customSize)
        #expect(controller.activeMode == .chatgpt)
        #expect(controller.state == responseState)

        controller.toggle() // show again
        #expect(controller.isVisible == true)
        #expect(controller.userOrigin == customOrigin)
        #expect(controller.lastPanelSize == customSize)
        #expect(controller.activeMode == .chatgpt)
        #expect(controller.state == responseState)
    }
}
