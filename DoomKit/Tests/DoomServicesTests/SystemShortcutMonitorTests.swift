import Testing
import Foundation
#if canImport(AppKit)
import AppKit
#endif
import DoomCore
@testable import DoomServices

private final class MutableFakePermissionChecker: PermissionChecking, @unchecked Sendable {
    var trusted: Bool

    init(trusted: Bool) {
        self.trusted = trusted
    }

    func accessibilityState() -> PermissionState {
        trusted ? .granted : .notGranted
    }

    @MainActor func requestAccessibility() {}
    @MainActor func openAccessibilitySettings() {}
}

@Suite("SystemShortcutMonitorTests", .serialized)
struct SystemShortcutMonitorTests {
    @Test("Status reflects initial permission state")
    @MainActor
    func testInitialStatus() {
        let untrustedChecker = MutableFakePermissionChecker(trusted: false)
        let monitorUntrusted = SystemShortcutMonitor(permissions: untrustedChecker)
        #expect(monitorUntrusted.status.activation == .needsAccessibility)

        let trustedChecker = MutableFakePermissionChecker(trusted: true)
        let monitorTrusted = SystemShortcutMonitor(permissions: trustedChecker)
        #expect(monitorTrusted.status.activation == .active)
    }

    @Test("Stop finishes event stream cleanly")
    @MainActor
    func testStopFinishesStream() async {
        let checker = MutableFakePermissionChecker(trusted: true)
        let monitor = SystemShortcutMonitor(permissions: checker)
        monitor.start()

        let task = Task {
            var eventCount = 0
            for await _ in monitor.events {
                eventCount += 1
            }
            return eventCount
        }

        monitor.stop()
        let count = await task.value
        #expect(count == 0)
    }

    @Test("Refresh after permission transition updates status")
    @MainActor
    func testRefreshAfterPermissionChange() {
        let checker = MutableFakePermissionChecker(trusted: false)
        let monitor = SystemShortcutMonitor(permissions: checker)
        monitor.start()
        #expect(monitor.status.activation == .needsAccessibility)

        checker.trusted = true
        monitor.refreshAfterPermissionChange()
        #expect(monitor.status.activation == .active)

        monitor.stop()
    }

    @Test("Start and stop are idempotent")
    @MainActor
    func testIdempotentStartStop() {
        let checker = MutableFakePermissionChecker(trusted: true)
        let monitor = SystemShortcutMonitor(permissions: checker)

        // Multiple starts
        monitor.start()
        monitor.start()
        #expect(monitor.status.panelToggle == .available)

        // Multiple stops
        monitor.stop()
        monitor.stop()
    }

    @Test("Carbon hotkey debounces duplicate rapid triggers")
    @MainActor
    func testCarbonHotKeyDebounce() async throws {
        let checker = MutableFakePermissionChecker(trusted: true)
        let monitor = SystemShortcutMonitor(permissions: checker)
        monitor.start()

        let task = Task { @MainActor () -> [ShortcutEvent] in
            var received: [ShortcutEvent] = []
            for await event in monitor.events {
                received.append(event)
                if received.count >= 2 {
                    break
                }
            }
            return received
        }

        // Rapid duplicate triggers
        monitor.handleCarbonHotKey()
        monitor.handleCarbonHotKey()
        monitor.handleCarbonHotKey()

        // Wait for debounce window to elapse before second valid trigger
        try await Task.sleep(for: .milliseconds(350))
        monitor.handleCarbonHotKey()

        let events = await task.value
        #expect(events.count == 2)
        #expect(events == [.togglePanel, .togglePanel])

        monitor.stop()
    }

    @Test("Carbon hotkey ignores repeats while held down and triggers exactly once")
    @MainActor
    func testCarbonHotKeyIgnoresRepeatsWhileHeldDown() async throws {
        let checker = MutableFakePermissionChecker(trusted: true)
        let monitor = SystemShortcutMonitor(permissions: checker)
        monitor.start()

        let task = Task { @MainActor () -> [ShortcutEvent] in
            var received: [ShortcutEvent] = []
            for await event in monitor.events {
                received.append(event)
                if received.count >= 2 {
                    break
                }
            }
            return received
        }

        // 1. Initial key press (kEventHotKeyPressed = 5)
        monitor.handleCarbonHotKeyEvent(kind: 5)

        // 2. Simulated key repeats while key is held down (same event kind, no release)
        monitor.handleCarbonHotKeyEvent(kind: 5)
        monitor.handleCarbonHotKeyEvent(kind: 5)

        // Wait beyond debounce window, still held down
        try await Task.sleep(for: .milliseconds(350))
        monitor.handleCarbonHotKeyEvent(kind: 5)

        // 3. Key is finally released (kEventHotKeyReleased = 6)
        monitor.handleCarbonHotKeyEvent(kind: 6)

        // 4. New key press after release
        monitor.handleCarbonHotKeyEvent(kind: 5)

        let events = await task.value
        // Only 2 toggle events should be received: the initial press and the second press after release
        #expect(events.count == 2)
        #expect(events == [.togglePanel, .togglePanel])

        monitor.stop()
    }

    @Test("Carbon hotkey release resets held state")
    @MainActor
    func testCarbonHotKeyReleaseResetsHeldState() async throws {
        let checker = MutableFakePermissionChecker(trusted: true)
        let monitor = SystemShortcutMonitor(permissions: checker)
        monitor.start()

        let task = Task { @MainActor () -> [ShortcutEvent] in
            var received: [ShortcutEvent] = []
            for await event in monitor.events {
                received.append(event)
                if received.count >= 1 {
                    break
                }
            }
            return received
        }

        // Release without prior press is a safe no-op
        monitor.handleCarbonHotKeyEvent(kind: 6)
        monitor.handleCarbonHotKeyRelease()

        // Press fires cleanly
        monitor.handleCarbonHotKeyEvent(kind: 5)
        let events = await task.value
        #expect(events == [.togglePanel])

        monitor.stop()
    }

    @Test("Command+C and Command+V yield expected events while repeats, extra modifiers, and synthetic DOOM fallback copies are ignored")
    @MainActor
    func testCommandCopyAndPasteMonitoring() async throws {
        final class ChangeCountBox: @unchecked Sendable {
            var value = 42
        }
        let checker = MutableFakePermissionChecker(trusted: true)
        let simulatedChangeCount = ChangeCountBox()
        let monitor = SystemShortcutMonitor(
            permissions: checker,
            pasteboardChangeCountProvider: { simulatedChangeCount.value }
        )
        monitor.start()

        let task = Task { @MainActor () -> [ShortcutEvent] in
            var received: [ShortcutEvent] = []
            for await event in monitor.events {
                received.append(event)
                if received.count >= 2 {
                    break
                }
            }
            return received
        }

        let cCode = KeyCodeResolver.currentKeyCodeForC().keyCode
        let vCode = KeyCodeResolver.currentKeyCodeForV().keyCode

        // 1. Auto-repeats ignored
        monitor.handleCommandShortcutKeyDown(keyCode: cCode, isExactCommandOnly: true, isRepeat: true, isLocal: false)
        // 2. Non-Command or extra modifiers ignored
        monitor.handleCommandShortcutKeyDown(keyCode: cCode, isExactCommandOnly: false, isRepeat: false, isLocal: false)
        // 3. Synthetic self-posted fallback Cmd+C ignored
        monitor.handleCommandShortcutKeyDown(
            keyCode: cCode,
            isExactCommandOnly: true,
            isRepeat: false,
            eventSourceTag: ClipboardFallbackHandler.syntheticCopyEventTag,
            isLocal: false
        )

        // 4. Genuine Cmd+C and Cmd+V arrive with accurate changeCount and local/global origin
        monitor.handleCommandShortcutKeyDown(keyCode: cCode, isExactCommandOnly: true, isRepeat: false, isLocal: false)
        simulatedChangeCount.value = 43
        monitor.handleCommandShortcutKeyDown(keyCode: vCode, isExactCommandOnly: true, isRepeat: false, isLocal: true)

        let events = await task.value
        #expect(events == [
            .copyShortcut(initialChangeCount: 42, isOwnApplication: false),
            .pasteShortcut(isOwnApplication: true)
        ])

        monitor.stop()
    }

    @Test("Panel toggle (ID 1) and OCR capture (ID 2) hotkeys operate independently without conflict")
    @MainActor
    func testPanelAndOCRHotKeysAreIndependent() async {
        let checker = MutableFakePermissionChecker(trusted: true)
        let monitor = SystemShortcutMonitor(permissions: checker)
        monitor.start()

        let task = Task { @MainActor () -> [ShortcutEvent] in
            var received: [ShortcutEvent] = []
            for await event in monitor.events {
                received.append(event)
                if received.count >= 3 {
                    break
                }
            }
            return received
        }

        // Hold Control+Shift+B (id 1): triggers .togglePanel once and ignores repeat
        monitor.handleCarbonHotKeyEvent(kind: 5, hotKeyID: 1)
        monitor.handleCarbonHotKeyEvent(kind: 5, hotKeyID: 1)

        // Pressing Control+M (id 2) while B is held triggers .ocrCapture immediately without interference
        monitor.handleCarbonHotKeyEvent(kind: 5, hotKeyID: 2)
        monitor.handleCarbonHotKeyEvent(kind: 5, hotKeyID: 2) // repeat ignored

        // Release id 2 does not clear id 1 held state; release id 1 allows re-trigger
        monitor.handleCarbonHotKeyEvent(kind: 6, hotKeyID: 2)
        monitor.handleCarbonHotKeyEvent(kind: 5, hotKeyID: 1) // still held, ignored
        monitor.handleCarbonHotKeyEvent(kind: 6, hotKeyID: 1)
        // Wait for debounce window to pass for id 1
        try? await Task.sleep(for: .milliseconds(350))
        monitor.handleCarbonHotKeyEvent(kind: 5, hotKeyID: 1)

        let events = await task.value
        #expect(events == [.togglePanel, .ocrCapture, .togglePanel])

        monitor.stop()
    }

    @Test("Real Carbon hotkey registration succeeds for Control+Shift+B and Control+M without conflict")
    @MainActor
    func testRealCarbonRegistrationSucceeds() {
        let checker = MutableFakePermissionChecker(trusted: true)
        let monitor = SystemShortcutMonitor(permissions: checker)
        monitor.start()
        let externalAppRunning = NSRunningApplication.runningApplications(
            withBundleIdentifier: BrandIdentity.bundleIdentifier
        ).contains { $0.processIdentifier != NSRunningApplication.current.processIdentifier }

        let initialPanel = monitor.status.panelToggle
        let initialOCR = monitor.status.ocrCapture
        let initialAuto = monitor.status.autoToggle
        if !externalAppRunning {
            #expect(initialPanel == .available)
            #expect(initialOCR == .available)
            #expect(initialAuto == .available)
        } else {
            // If an installed Windows Inc.app instance already holds the Carbon hotkeys,
            // registration must report conflict cleanly rather than crashing.
            let panelDesc = String(describing: initialPanel)
            let ocrDesc = String(describing: initialOCR)
            let autoDesc = String(describing: initialAuto)
            #expect(initialPanel == .available || panelDesc.contains("unavailable"))
            #expect(initialOCR == .available || ocrDesc.contains("unavailable"))
            #expect(initialAuto == .available || autoDesc.contains("unavailable"))
        }

        // Calling start again or refreshAfterPermissionChange must not fail or duplicate registrations
        monitor.start()
        monitor.refreshAfterPermissionChange()
        #expect(monitor.status.panelToggle == initialPanel)
        #expect(monitor.status.ocrCapture == initialOCR)
        #expect(monitor.status.autoToggle == initialAuto)

        monitor.stop()
    }

    @Test("Control+X (ID 3) operates independently from panel/OCR hotkeys, ignores repeats/debounce, and invokes immediate synchronous callback once")
    @MainActor
    func testAutoToggleHotKeySafetyAndImmediateFastPath() async throws {
        let checker = MutableFakePermissionChecker(trusted: true)
        let monitor = SystemShortcutMonitor(permissions: checker)
        monitor.start()

        // 1. Stream mode (no immediate handler installed): yields .toggleAuto without interfering with panel toggle
        let streamTask = Task { @MainActor () -> [ShortcutEvent] in
            var received: [ShortcutEvent] = []
            for await event in monitor.events {
                received.append(event)
                if received.count >= 3 {
                    break
                }
            }
            return received
        }

        monitor.handleCarbonHotKeyEvent(kind: 5, hotKeyID: 3) // Control+X press -> .toggleAuto
        monitor.handleCarbonHotKeyEvent(kind: 5, hotKeyID: 3) // held repeat ignored
        monitor.handleCarbonHotKeyEvent(kind: 5, hotKeyID: 1) // Control+Shift+B while X held -> .togglePanel
        monitor.handleCarbonHotKeyEvent(kind: 6, hotKeyID: 3) // release X
        monitor.handleCarbonHotKeyEvent(kind: 5, hotKeyID: 3) // rapid re-press inside 300ms debounce ignored
        monitor.handleCarbonHotKeyEvent(kind: 6, hotKeyID: 3) // release rejected rapid press
        try await Task.sleep(for: .milliseconds(350))
        monitor.handleCarbonHotKeyEvent(kind: 5, hotKeyID: 3) // valid second press -> .toggleAuto

        let streamEvents = await streamTask.value
        #expect(streamEvents == [.toggleAuto, .togglePanel, .toggleAuto])

        // 2. Immediate synchronous fast-path callback: runs synchronously on MainActor and skips duplicate stream yield
        var immediateCount = 0
        monitor.onAutoToggleImmediate = {
            immediateCount += 1
        }
        monitor.handleCarbonHotKeyEvent(kind: 6, hotKeyID: 3)
        try await Task.sleep(for: .milliseconds(350))
        monitor.handleCarbonHotKeyEvent(kind: 5, hotKeyID: 3)
        #expect(immediateCount == 1)

        monitor.stop()
    }
}
