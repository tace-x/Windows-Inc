import Testing
import Foundation
#if canImport(AppKit)
import AppKit
#endif
@testable import DoomCore
@testable import DoomFeatures

@Suite("ScreenSharingPrivacyTests")
struct ScreenSharingPrivacyTests {
    private final class MockPermissions: PermissionChecking, @unchecked Sendable {
        var state: PermissionState = .granted
        func accessibilityState() -> PermissionState { state }
        @MainActor func requestAccessibility() {}
        @MainActor func openAccessibilitySettings() {}
    }

    private final class MockPreferences: PreferencesStoring, @unchecked Sendable {
        var privacyNoticeAcknowledgedVersion: Int = 1
        var copyFallbackEnabled: Bool = false
        var modelIDOverride: String? = nil
        var panelTheme: AppTheme = .dark
        var restorePanelLayout: Bool = true
    }

    private func makeContext() -> AppContext {
        AppContext.make(
            infoDictionary: [
                "CFBundleDisplayName": "DOOM",
                "CFBundleIdentifier": "com.tace.doom",
                "CFBundleShortVersionString": "0.1.0",
                "CFBundleVersion": "1"
            ],
            arguments: ["DOOM"]
        )
    }

    @Test("MainWindowModel floating panel close and reopen actions synchronize visibility state")
    @MainActor
    func testFloatingPanelVisibilityActions() {
        let permissions = MockPermissions()
        let preferences = MockPreferences()

        var showCalled = false
        var hideCalled = false
        var mockIsVisible = true

        let deps = MainWindowModel.Dependencies(
            permissions: permissions,
            preferences: preferences,
            hasAPIKeyProvider: { true },
            saveAPIKeyAction: { _ in .success(()) },
            deleteAPIKeyAction: { true },
            showFloatingPanelAction: {
                showCalled = true
                mockIsVisible = true
            },
            hideFloatingPanelAction: {
                hideCalled = true
                mockIsVisible = false
            },
            isPanelVisibleProvider: {
                mockIsVisible
            }
        )

        let model = MainWindowModel(context: makeContext(), dependencies: deps)

        // Initial state from provider
        #expect(model.isPanelVisible == true)

        // Close panel
        model.closeFloatingPanel()
        #expect(hideCalled == true)
        #expect(model.isPanelVisible == false)

        // Reopen panel
        model.reopenFloatingPanel()
        #expect(showCalled == true)
        #expect(model.isPanelVisible == true)

        // Toggle panel
        hideCalled = false
        model.toggleFloatingPanel()
        #expect(hideCalled == true)
        #expect(model.isPanelVisible == false)

        showCalled = false
        model.toggleFloatingPanel()
        #expect(showCalled == true)
        #expect(model.isPanelVisible == true)
    }

    @Test("MainWindowModel privacy mode and local fallback update state and trigger dependency actions")
    @MainActor
    func testPrivacyModeActions() {
        let permissions = MockPermissions()
        let preferences = MockPreferences()

        var privacyModeActionValue: Bool? = nil
        var hideLocallyFallbackValue: Bool? = nil

        let deps = MainWindowModel.Dependencies(
            permissions: permissions,
            preferences: preferences,
            hasAPIKeyProvider: { true },
            saveAPIKeyAction: { _ in .success(()) },
            deleteAPIKeyAction: { true },
            isPrivacyModeEnabledProvider: { false },
            setPrivacyModeAction: { enabled in
                privacyModeActionValue = enabled
            },
            setHideLocallyFallbackAction: { enabled in
                hideLocallyFallbackValue = enabled
            }
        )

        let model = MainWindowModel(context: makeContext(), dependencies: deps)

        #expect(model.isPrivacyModeEnabled == false)
        #expect(model.privacyState.requested == false)

        // Enable privacy mode
        model.setPrivacyMode(true)
        #expect(model.isPrivacyModeEnabled == true)
        #expect(model.privacyState.requested == true)
        #expect(privacyModeActionValue == true)

        // Disable privacy mode
        model.setPrivacyMode(false)
        #expect(model.isPrivacyModeEnabled == false)
        #expect(model.privacyState.requested == false)
        #expect(privacyModeActionValue == false)

        // Set hide locally fallback
        model.setHideLocallyFallback(true)
        #expect(model.privacyState.hideLocallyFallbackEnabled == true)
        #expect(hideLocallyFallbackValue == true)

        model.setHideLocallyFallback(false)
        #expect(model.privacyState.hideLocallyFallbackEnabled == false)
        #expect(hideLocallyFallbackValue == false)
    }

    @Test("PanelController notifies onVisibilityChangedHandler when shown and hidden")
    @MainActor
    func testPanelControllerVisibilityChangedNotification() {
        let controller = PanelController()
        var visibilityEvents: [Bool] = []

        controller.onVisibilityChangedHandler = { isVisible in
            visibilityEvents.append(isVisible)
        }

        #expect(!controller.isVisible)
        #expect(visibilityEvents.isEmpty)

        controller.show()
        #expect(controller.isVisible)
        #expect(visibilityEvents == [true])

        controller.hide()
        #expect(!controller.isVisible)
        #expect(visibilityEvents == [true, false])

        // Redundant hide should not fire observer again
        controller.hide()
        #expect(visibilityEvents == [true, false])

        controller.toggle()
        #expect(controller.isVisible)
        #expect(visibilityEvents == [true, false, true])
    }

    @Test("PanelController setPrivacyMode toggles exclusion without destroying panel")
    @MainActor
    func testPanelControllerPrivacyMode() {
        let controller = PanelController()
        #expect(!controller.isPrivacyModeEnabled)

        var notifiedPrivacyValue: Bool? = nil
        controller.onPrivacyModeChange = { enabled in
            notifiedPrivacyValue = enabled
        }

        controller.setPrivacyMode(true)
        #expect(controller.isPrivacyModeEnabled == true)
        #expect(notifiedPrivacyValue == true)

        controller.setPrivacyMode(false)
        #expect(controller.isPrivacyModeEnabled == false)
        #expect(notifiedPrivacyValue == false)
    }
}
