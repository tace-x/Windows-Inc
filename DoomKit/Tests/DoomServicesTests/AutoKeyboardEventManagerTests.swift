import Testing
import Foundation
#if canImport(CoreGraphics)
@preconcurrency import CoreGraphics
#endif
@testable import DoomCore
@testable import DoomServices

@Suite("AUTO Keyboard & Permission Manager Tests")
@MainActor
struct AutoKeyboardEventManagerTests {

    private final class MockPermissionChecker: PermissionChecking, @unchecked Sendable {
        var state: PermissionState = .notGranted
        var requestCount: Int = 0
        var openSettingsCount: Int = 0

        func accessibilityState() -> PermissionState { state }
        @MainActor func requestAccessibility() { requestCount += 1 }
        @MainActor func openAccessibilitySettings() { openSettingsCount += 1 }
    }

    @Test("AutoPermissionManager integrates with PermissionChecking without false grants or duplicate prompts")
    func testAutoPermissionManagerIntegration() {
        let checker = MockPermissionChecker()
        checker.state = .notGranted
        let manager = AutoPermissionManager(permissionChecker: checker)

        let deniedStatus = manager.currentStatus()
        #expect(deniedStatus.accessibility == .notGranted)
        #expect(deniedStatus.isAuthorizedForAuto == false)

        // Request when not granted calls requestAccessibility
        manager.requestPermissionIfNeeded()
        #expect(checker.requestCount == 1)

        // Open settings delegates cleanly
        manager.openPrivacySettings()
        #expect(checker.openSettingsCount == 1)

        // Transition to granted
        checker.state = .granted
        let beforeGranted = checker.requestCount
        // Already granted: do not prompt again
        if checker.accessibilityState() == .granted {
            // Depending on live CGPreflightPostEventAccess on host, postEventAuthorized may vary;
            // verify requestPermissionIfNeeded skips prompting if already authorized for auto.
            let status = manager.currentStatus()
            if status.isAuthorizedForAuto {
                manager.requestPermissionIfNeeded()
                #expect(checker.requestCount == beforeGranted)
            }
        }
    }

    @Test("SystemAutoKeyboardEventManager denies starting when Accessibility permission is missing")
    func testStartFailsCleanlyWhenPermissionDenied() {
        let checker = MockPermissionChecker()
        checker.state = .notGranted

        let manager = SystemAutoKeyboardEventManager(
            permissions: checker,
            ownProcessIdentifier: 99999,
            ownBundleIdentifier: "com.test.doom"
        )

        let result = manager.startIntercepting()
        if case .failure(let reason) = result {
            #expect(reason == .permissionMissing)
        } else {
            Issue.record("Expected .permissionMissing failure")
        }
        #expect(manager.isIntercepting == false)
    }

    @Test("Eligible typing keys include standard character keys and exclude navigation/delete/escape/return/tab")
    func testEligibleTypingKeyCodesSafetyBoundaries() {
        let keys = SystemAutoKeyboardEventManager.eligibleTypingKeyCodes

        // Ordinary letters, numbers, space, punctuation included
        #expect(keys.contains(0x00)) // A
        #expect(keys.contains(0x0B)) // B
        #expect(keys.contains(0x12)) // 1
        #expect(keys.contains(0x31)) // Space
        #expect(keys.contains(0x2F)) // Period

        // Control/navigation keys excluded
        #expect(!keys.contains(0x35)) // Escape
        #expect(!keys.contains(0x33)) // Delete / Backspace
        #expect(!keys.contains(0x75)) // Forward Delete
        #expect(!keys.contains(0x24)) // Return
        #expect(!keys.contains(0x30)) // Tab
        #expect(!keys.contains(0x7B)) // Left Arrow
        #expect(!keys.contains(0x7C)) // Right Arrow
        #expect(!keys.contains(0x7D)) // Down Arrow
        #expect(!keys.contains(0x7E)) // Up Arrow
        #expect(!keys.contains(0x7A)) // F1
    }

    @Test("SystemAutoKeyboardEventManager stopIntercepting is safe and idempotent")
    func testStopInterceptingIdempotent() {
        let checker = MockPermissionChecker()
        checker.state = .notGranted

        let manager = SystemAutoKeyboardEventManager(
            permissions: checker,
            ownProcessIdentifier: 99999,
            ownBundleIdentifier: "com.test.doom"
        )

        manager.stopIntercepting()
        manager.stopIntercepting()
        #expect(manager.isIntercepting == false)
    }

    #if canImport(CoreGraphics)
    @Test("SystemAutoKeyboardEventManager passes synthetic events, Command shortcuts, own-PID events, and handles system tap disable")
    func testTapEventSafetyAndLifecycle() {
        let checker = MockPermissionChecker()
        checker.state = .granted

        let ownPID: pid_t = 42424
        let manager = SystemAutoKeyboardEventManager(
            permissions: checker,
            ownProcessIdentifier: ownPID,
            ownBundleIdentifier: "com.test.doom"
        )

        var triggerCount = 0
        var lifecycleEvents: [AutoKeyboardManagerEvent] = []
        manager.onKeyTrigger = {
            triggerCount += 1
            return "X"
        }
        manager.onLifecycleEvent = { event in
            lifecycleEvents.append(event)
        }

        // 1. Own synthetic event tag is never re-intercepted
        if let syntheticEvent = CGEvent(keyboardEventSource: nil, virtualKey: 0x00, keyDown: true) {
            syntheticEvent.setIntegerValueField(.eventSourceUserData, value: SystemAutoKeyboardEventManager.syntheticEventTag)
            let returned = manager.handleTapEvent(type: .keyDown, event: syntheticEvent)
            #expect(returned != nil)
            #expect(triggerCount == 0)
        }

        // 2. When not intercepting, normal keyDown passes untouched
        if let plainEvent = CGEvent(keyboardEventSource: nil, virtualKey: 0x00, keyDown: true) {
            let returned = manager.handleTapEvent(type: .keyDown, event: plainEvent)
            #expect(returned != nil)
            #expect(triggerCount == 0)
        }

        // 3. System user-input tap disable notifies .tapDisabledBySystem
        if let disableEvent = CGEvent(keyboardEventSource: nil, virtualKey: 0x00, keyDown: true) {
            _ = manager.handleTapEvent(type: .tapDisabledByUserInput, event: disableEvent)
            #expect(lifecycleEvents.contains(.tapDisabledBySystem))
        }

        // 4. If host authorizes live tap, verify idempotent start (no duplicate monitor), own-PID bypass, shortcut bypass, and clean stop
        if manager.currentPermissionStatus().isAuthorizedForAuto {
            let start1 = manager.startIntercepting()
            let start2 = manager.startIntercepting()
            if case .success = start1, case .success = start2 {
                #expect(manager.isIntercepting == true)
                let diag = manager.currentPipelineDiagnostics()
                #expect(diag.isEventTapInstalled == true)
                #expect(diag.isEventTapEnabled == true)
                #expect(diag.isRunLoopSourceAttached == true)
                #expect(diag.lastCreationOutcome == "active")

                if let timeoutEvent = CGEvent(keyboardEventSource: nil, virtualKey: 0x00, keyDown: true) {
                    _ = manager.handleTapEvent(type: .tapDisabledByTimeout, event: timeoutEvent)
                    #expect(lifecycleEvents.contains(.tapDisabledByTimeout))
                    let postTimeoutDiag = manager.currentPipelineDiagnostics()
                    #expect(postTimeoutDiag.isEventTapInstalled == true)
                    #expect(postTimeoutDiag.isEventTapEnabled == true)
                    #expect(postTimeoutDiag.recoveryCount >= 1)
                }

                if let ownEvent = CGEvent(keyboardEventSource: nil, virtualKey: 0x00, keyDown: true) {
                    ownEvent.setIntegerValueField(.eventTargetUnixProcessID, value: Int64(ownPID))
                    let returned = manager.handleTapEvent(type: .keyDown, event: ownEvent)
                    #expect(returned != nil)
                    #expect(triggerCount == 0)
                }

                if let cmdShortcut = CGEvent(keyboardEventSource: nil, virtualKey: 0x08, keyDown: true) {
                    cmdShortcut.flags = .maskCommand
                    let returned = manager.handleTapEvent(type: .keyDown, event: cmdShortcut)
                    #expect(returned != nil)
                    #expect(triggerCount == 0)
                }

                // Control+X hotkey is never intercepted by AUTO event tap
                if let ctrlXShortcut = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(KeyCodeResolver.fallbackKeyCodeX), keyDown: true) {
                    ctrlXShortcut.flags = .maskControl
                    let returned = manager.handleTapEvent(type: .keyDown, event: ctrlXShortcut)
                    #expect(returned != nil)
                    #expect(triggerCount == 0)
                }

                manager.stopIntercepting()
                #expect(manager.isIntercepting == false)
            } else {
                manager.stopIntercepting()
            }
        }
    }
    #endif
}
