import Testing
import Foundation
import SwiftUI
#if canImport(AppKit)
import AppKit
#endif
@testable import DoomCore
@testable import DoomFeatures

@Suite("AUTO Mode Feature & Integration Tests")
@MainActor
struct AutoModeFeatureTests {

    @MainActor
    private final class MockAutoKeyboardManager: AutoKeyboardEventManaging {
        var isIntercepting: Bool = false
        var onKeyTrigger: (() -> Character?)?
        var onLifecycleEvent: ((AutoKeyboardManagerEvent) -> Void)?

        var permissionGranted: Bool = true
        var postAuthorized: Bool = true
        var simulatedTapDisabled: Bool = false
        var failStartReason: AutoSafetyPauseReason? = nil
        var startCallCount: Int = 0
        var stopCallCount: Int = 0
        var requestPermissionCount: Int = 0
        var openSettingsCount: Int = 0
        var secureInputActive: Bool = false

        var emittedCharacters: [Character] = []

        func startIntercepting() -> Result<Void, AutoSafetyPauseReason> {
            startCallCount += 1
            if let reason = failStartReason {
                return .failure(reason)
            }
            guard permissionGranted && postAuthorized else {
                return .failure(.permissionMissing)
            }
            simulatedTapDisabled = false
            isIntercepting = true
            return .success(())
        }

        func stopIntercepting() {
            stopCallCount += 1
            isIntercepting = false
            simulatedTapDisabled = false
        }

        func currentPermissionStatus() -> AutoPermissionStatus {
            AutoPermissionStatus(
                accessibility: permissionGranted ? .granted : .notGranted,
                postEventAuthorized: postAuthorized
            )
        }

        func currentPipelineDiagnostics() -> AutoEventPipelineDiagnostics {
            AutoEventPipelineDiagnostics(
                isEventTapInstalled: isIntercepting,
                isEventTapEnabled: isIntercepting && !simulatedTapDisabled,
                isRunLoopSourceAttached: isIntercepting,
                lastCreationOutcome: isIntercepting ? "active" : "stopped"
            )
        }

        func isSecureInputCurrentlyActive() -> Bool {
            secureInputActive
        }

        func requestPermissionIfNeeded() {
            requestPermissionCount += 1
        }

        func openPrivacySettings() {
            openSettingsCount += 1
        }

        /// Simulates one physical keypress while intercepting is active.
        @discardableResult
        func simulatePhysicalKeypress() -> Character? {
            guard isIntercepting else { return nil }
            if let ch = onKeyTrigger?() {
                emittedCharacters.append(ch)
                return ch
            }
            return nil
        }
    }

    @Test("AUTO starts STOPPED, enforces validation, and maps 1 physical keypress to 1 character without timers")
    func testFullAutoWorkflow() {
        let manager = MockAutoKeyboardManager()
        let vm = AutoModeViewModel(keyboardManager: manager)

        #expect(vm.status == .stopped)
        #expect(vm.isActive == false)
        #expect(vm.canStart == false)

        // Invalid multiple markers prevent start
        vm.rawText = "a|b|c"
        #expect(vm.validationIssue == .multipleMarkers(count: 2))
        #expect(vm.canStart == false)
        vm.start()
        #expect(vm.isActive == false)
        #expect(manager.isIntercepting == false)

        // Single marker skips prefix & preserves multiline + punctuation + Unicode
        vm.rawText = "Skipped intro |Hi!\n🌐"
        #expect(vm.validationIssue == nil)
        #expect(vm.hasStartMarker == true)
        #expect(vm.skippedPrefixCount == 14)
        #expect(vm.progress.totalOutputCount == 5)
        #expect(vm.canStart == true)

        // Explicit START activates event interception
        vm.start()
        #expect(vm.isActive == true)
        #expect(vm.status == .active)
        #expect(manager.isIntercepting == true)

        // Physical keypresses advance exactly 1 character each
        #expect(manager.simulatePhysicalKeypress() == "H")
        #expect(manager.simulatePhysicalKeypress() == "i")
        #expect(vm.progress.currentOutputIndex == 2)
        #expect(String(manager.emittedCharacters) == "Hi")

        // STOP immediately releases interception & preserves progress
        vm.stop()
        #expect(vm.isActive == false)
        #expect(vm.status == .stopped)
        #expect(manager.isIntercepting == false)
        #expect(vm.progress.currentOutputIndex == 2)

        // Typing physically while stopped emits nothing
        #expect(manager.simulatePhysicalKeypress() == nil)
        #expect(String(manager.emittedCharacters) == "Hi")

        // START resumes from index 2 ("!")
        vm.start()
        #expect(vm.isActive == true)
        #expect(manager.simulatePhysicalKeypress() == "!")
        #expect(manager.simulatePhysicalKeypress() == "\n")
        #expect(manager.simulatePhysicalKeypress() == "🌐")

        // Automatically completed & stopped
        #expect(vm.isCompleted == true)
        #expect(vm.status == .completed)
        #expect(vm.isActive == false)
        #expect(manager.isIntercepting == false)
        #expect(String(manager.emittedCharacters) == "Hi!\n🌐")

        // Does not auto-restart
        #expect(manager.simulatePhysicalKeypress() == nil)

        // RESTART rewinds cleanly back to after `|`
        vm.restart()
        #expect(vm.status == .stopped)
        #expect(vm.progress.currentOutputIndex == 0)
        #expect(vm.canStart == true)
    }

    @Test("Editing text while active pauses AUTO safely and preserves editable workflow")
    func testEditingWhileActivePausesSafely() {
        let manager = MockAutoKeyboardManager()
        let vm = AutoModeViewModel(keyboardManager: manager, initialText: "|ABC")

        vm.start()
        #expect(vm.isActive == true)
        #expect(manager.simulatePhysicalKeypress() == "A")

        // User edits notepad while AUTO is running
        vm.rawText = "|ABCD"
        #expect(vm.status == .pausedDueToTextChange)
        #expect(vm.wasPausedByTextEdit == true)
        #expect(manager.isIntercepting == false)
        #expect(vm.progress.currentOutputIndex == 1)

        // Resume works after validation
        vm.start()
        #expect(vm.isActive == true)
        #expect(vm.wasPausedByTextEdit == false)
        #expect(manager.simulatePhysicalKeypress() == "B")
    }

    @Test("Permission denial produces clear pause/status and blocks activation without mocking granted")
    func testPermissionDenialAndRecovery() {
        let manager = MockAutoKeyboardManager()
        manager.permissionGranted = false

        let vm = AutoModeViewModel(keyboardManager: manager, initialText: "Test")
        #expect(vm.isPermissionGranted == false)
        #expect(vm.canStart == false)

        vm.start()
        #expect(vm.isActive == false)
        #expect(vm.safetyPauseReason == .permissionMissing)

        vm.requestAndOpenAccessibilitySettings()
        #expect(manager.requestPermissionCount == 1)
        #expect(manager.openSettingsCount == 1)

        // Grant permission & refresh
        manager.permissionGranted = true
        vm.refreshPermissions()
        #expect(vm.isPermissionGranted == true)
        #expect(vm.safetyPauseReason == nil)
        #expect(vm.canStart == true)
    }

    @Test("Lifecycle safety: hide and mode switches preserve active AUTO, while permission loss, system tap disable, and app quit stop cleanly")
    func testLifecycleSafetyAndCleanup() {
        let manager = MockAutoKeyboardManager()
        let vm = AutoModeViewModel(keyboardManager: manager, initialText: "Line 1\nLine 2")
        var activityTransitions: [Bool] = []
        vm.onActiveExecutionChanged = { isExecuting in
            activityTransitions.append(isExecuting)
        }

        // 1. Hiding panel keeps active AUTO and monitor running while preserving text & progress
        vm.start()
        #expect(activityTransitions == [true])
        #expect(vm.isAutoActive == true)
        #expect(vm.isKeyboardEventMonitorRunning == true)
        #expect(manager.simulatePhysicalKeypress() == "L")
        vm.handlePanelWillHide()
        #expect(vm.isAutoActive == true)
        #expect(vm.isKeyboardEventMonitorRunning == true)
        #expect(manager.isIntercepting == true)
        #expect(vm.currentCharacterIndex == 1)
        #expect(vm.rawText == "Line 1\nLine 2")
        #expect(manager.simulatePhysicalKeypress() == "i")
        #expect(vm.currentCharacterIndex == 2)

        // 2. Switching UI panel mode away from AUTO leaves active AUTO running without resetting progress
        vm.handleModeDidDeactivate()
        #expect(vm.isAutoActive == true)
        #expect(vm.isKeyboardEventMonitorRunning == true)
        #expect(manager.isIntercepting == true)
        #expect(vm.currentCharacterIndex == 2)

        // 3. Timeout recovery keeps AUTO active
        manager.onLifecycleEvent?(.tapDisabledByTimeout)
        #expect(vm.isAutoActive == true)
        #expect(vm.isKeyboardEventMonitorRunning == true)

        // 4. Permission revoked mid-session stops safely with clear reason & preserves index
        manager.permissionGranted = false
        manager.stopIntercepting()
        manager.onLifecycleEvent?(.permissionRevoked)
        #expect(vm.isAutoActive == false)
        #expect(vm.isKeyboardEventMonitorRunning == false)
        #expect(vm.safetyPauseReason == .permissionRevoked)
        #expect(vm.currentCharacterIndex == 2)
        #expect(activityTransitions == [true, false])

        // 5. System tap disable stops safely with clear reason & preserves index
        manager.permissionGranted = true
        vm.refreshPermissions()
        vm.start()
        #expect(vm.isAutoActive == true)
        manager.stopIntercepting()
        manager.onLifecycleEvent?(.tapDisabledBySystem)
        #expect(vm.isAutoActive == false)
        #expect(vm.safetyPauseReason == .eventTapDisabledBySystem)
        #expect(vm.currentCharacterIndex == 2)

        // 6. Secure input notification surfaces non-destructive pause notice without stopping active state
        vm.start()
        manager.onLifecycleEvent?(.secureInputDetected)
        #expect(vm.safetyPauseReason == .secureInputActive)
        #expect(vm.isAutoActive == true)
        manager.onLifecycleEvent?(.secureInputCleared)
        #expect(vm.safetyPauseReason == nil)

        // 7. Application termination tears down event interception and activity assertion
        vm.handleApplicationWillTerminate()
        #expect(vm.isAutoActive == false)
        #expect(vm.isKeyboardEventMonitorRunning == false)
        #expect(manager.isIntercepting == false)
        #expect(activityTransitions.last == false)
    }

    #if canImport(AppKit)
    @Test("PanelController hide and repeated reopen keep AUTO active, preserve position, and prevent duplicate monitors")
    func testPanelControllerHideReopenAndModePreservation() {
        let autoManager = MockAutoKeyboardManager()
        let autoVM = AutoModeViewModel(keyboardManager: autoManager, initialText: "Prefix|Hello World")
        let controller = PanelController(autoModeViewModel: autoVM)

        let doomResponse = "DOOM response content"
        controller.updateState(.succeeded(text: doomResponse, isTruncated: false, restoreSkipped: false))

        // Switch DOOM -> AUTO and show floating panel
        controller.setMode(.auto)
        controller.show(deliberateUserAction: true)
        #expect(controller.activeMode == .auto)
        #expect(controller.isPanelVisible == true)

        // Start AUTO, type 3 chars ("Hel")
        autoVM.start()
        #expect(autoVM.isAutoActive == true)
        #expect(autoVM.isKeyboardEventMonitorRunning == true)
        #expect(autoManager.startCallCount == 1)
        #expect(autoManager.simulatePhysicalKeypress() == "H")
        #expect(autoManager.simulatePhysicalKeypress() == "e")
        #expect(autoManager.simulatePhysicalKeypress() == "l")
        #expect(autoVM.currentCharacterIndex == 3)

        // Hide floating panel (Control+Shift+B / Close): only panel visibility changes
        controller.hide()
        #expect(controller.isPanelVisible == false)
        #expect(controller.isVisible == false)
        #expect(controller.activeMode == .auto)
        #expect(autoVM.isAutoActive == true)
        #expect(autoVM.isKeyboardEventMonitorRunning == true)
        #expect(autoManager.isIntercepting == true)
        #expect(autoVM.currentCharacterIndex == 3)
        #expect(autoVM.rawText == "Prefix|Hello World")
        #expect(autoVM.hasStartMarker == true)

        // Typing continues while hidden ("lo ")
        #expect(autoManager.simulatePhysicalKeypress() == "l")
        #expect(autoManager.simulatePhysicalKeypress() == "o")
        #expect(autoManager.simulatePhysicalKeypress() == " ")
        #expect(autoVM.currentCharacterIndex == 6)

        // Reopen panel: mode is AUTO, AUTO ACTIVE intact, STOP shown (isAutoActive), exact index & marker preserved
        controller.show(deliberateUserAction: true)
        #expect(controller.isPanelVisible == true)
        #expect(controller.activeMode == .auto)
        #expect(autoVM.isAutoActive == true)
        #expect(autoVM.status == .active)
        #expect(autoVM.status.badgeTitle == "AUTO ACTIVE")
        #expect(autoVM.isKeyboardEventMonitorRunning == true)
        #expect(autoVM.currentCharacterIndex == 6)
        #expect(autoVM.rawText == "Prefix|Hello World")
        #expect(autoVM.hasStartMarker == true)
        #expect(autoManager.startCallCount == 1)

        // Repeated hide/show cycles never restart or duplicate keyboard monitor
        controller.hide()
        #expect(autoManager.simulatePhysicalKeypress() == "W")
        controller.show(deliberateUserAction: true)
        controller.hide()
        #expect(autoManager.simulatePhysicalKeypress() == "o")
        controller.show(deliberateUserAction: true)
        #expect(autoManager.startCallCount == 1)
        #expect(autoVM.currentCharacterIndex == 8)

        // Switching UI tabs to GEMINI / DOOM preserves active AUTO and DOOM state
        controller.setMode(.gemini)
        #expect(controller.activeMode == .gemini)
        #expect(autoVM.isAutoActive == true)
        #expect(autoManager.simulatePhysicalKeypress() == "r")
        #expect(autoVM.currentCharacterIndex == 9)

        controller.setMode(.doom)
        if case .succeeded(let text, _, _, _, _, _, _, _) = controller.state {
            #expect(text == doomResponse)
        } else {
            Issue.record("DOOM state was lost after switching modes")
        }
        #expect(autoVM.isAutoActive == true)

        controller.setMode(.auto)
        #expect(autoVM.currentCharacterIndex == 9)

        // Explicit STOP stops interception and preserves position; START resumes; RESTART rewinds to marker
        autoVM.stop()
        #expect(autoVM.isAutoActive == false)
        #expect(autoVM.isKeyboardEventMonitorRunning == false)
        #expect(autoVM.currentCharacterIndex == 9)
        #expect(autoManager.simulatePhysicalKeypress() == nil)

        autoVM.start()
        #expect(autoVM.isAutoActive == true)
        #expect(autoManager.simulatePhysicalKeypress() == "l")
        #expect(autoManager.simulatePhysicalKeypress() == "d")
        #expect(autoVM.isCompleted == true)
        #expect(autoVM.isKeyboardEventMonitorRunning == false)

        autoVM.restart()
        #expect(autoVM.currentCharacterIndex == 0)
        #expect(autoVM.status == .stopped)

        // Honest error behavior while hidden: if permission revoked while hidden, reopening displays STOPPED + reason
        autoVM.start()
        controller.hide()
        autoManager.permissionGranted = false
        autoManager.stopIntercepting()
        controller.show(deliberateUserAction: true)
        #expect(autoVM.isAutoActive == false)
        #expect(autoVM.isKeyboardEventMonitorRunning == false)
        #expect(autoVM.safetyPauseReason == .permissionRevoked)
    }

    @Test("AutoModeView and PanelView support Dark and Light themes cleanly in AUTO mode")
    func testAutoViewThemes() {
        let manager = MockAutoKeyboardManager()
        let vm = AutoModeViewModel(keyboardManager: manager, initialText: "|Theme check")

        let darkAutoView = AutoModeView(viewModel: vm, currentTheme: .dark)
        let lightAutoView = AutoModeView(viewModel: vm, currentTheme: .light)
        #expect(darkAutoView.currentTheme == .dark)
        #expect(lightAutoView.currentTheme == .light)

        let panelView = PanelView(
            state: .empty,
            activeMode: .auto,
            currentTheme: .dark,
            autoModeViewModel: vm
        )
        #expect(panelView.activeMode == .auto)
        #expect(panelView.autoModeViewModel != nil)
    }

    @Test("AutoTypingCoordinator survives PanelController destruction, windowWillClose, and panel recreation cleanly")
    func testAutoSessionSurvivesPanelControllerDestructionAndWindowClose() {
        let manager = MockAutoKeyboardManager()
        let coordinator = AutoTypingCoordinator(
            keyboardService: manager,
            initialText: "Intro|Hello Coordinator"
        )

        var controller: PanelController? = PanelController(autoTypingCoordinator: coordinator)
        controller?.setMode(.auto)
        controller?.show(deliberateUserAction: true)

        coordinator.start()
        #expect(coordinator.sessionState.isAutoActive == true)
        #expect(coordinator.sessionState.isEventTapInstalled == true)
        #expect(coordinator.sessionState.isEventTapEnabled == true)
        #expect(coordinator.sessionState.isRunLoopSourceAttached == true)
        #expect(coordinator.sessionState.startingCharacterIndex == 6)
        #expect(coordinator.sessionState.preparedText == "Intro|Hello Coordinator")
        #expect(coordinator.sessionState.isPanelVisible == true)
        #expect(manager.startCallCount == 1)

        #expect(manager.simulatePhysicalKeypress() == "H")
        #expect(manager.simulatePhysicalKeypress() == "e")
        #expect(coordinator.sessionState.currentCharacterIndex == 2)

        // Simulate windowWillClose directly -> must NOT stop AUTO or event tap
        controller?.windowWillClose(Notification(name: NSWindow.willCloseNotification))
        #expect(coordinator.sessionState.isPanelVisible == false)
        #expect(coordinator.sessionState.isAutoActive == true)
        #expect(coordinator.sessionState.isEventTapInstalled == true)
        #expect(coordinator.sessionState.isEventTapEnabled == true)

        // Completely destroy PanelController -> coordinator & event tap stay alive
        controller = nil
        #expect(coordinator.sessionState.isAutoActive == true)
        #expect(coordinator.sessionState.isEventTapInstalled == true)
        #expect(coordinator.sessionState.isEventTapEnabled == true)
        #expect(manager.simulatePhysicalKeypress() == "l")
        #expect(manager.simulatePhysicalKeypress() == "l")
        #expect(coordinator.sessionState.currentCharacterIndex == 4)

        // Recreate a fresh PanelController observing the same coordinator
        let recreated = PanelController(autoTypingCoordinator: coordinator)
        recreated.setMode(.auto)
        recreated.show(deliberateUserAction: true)
        #expect(coordinator.sessionState.isPanelVisible == true)
        #expect(coordinator.sessionState.isAutoActive == true)
        #expect(coordinator.sessionState.currentCharacterIndex == 4)
        #expect(coordinator.sessionState.preparedText == "Intro|Hello Coordinator")
        #expect(manager.startCallCount == 1)

        // If tap silently dies while hidden, reopening detects dead tap honestly rather than showing AUTO ACTIVE
        recreated.hide()
        manager.simulatedTapDisabled = true
        recreated.show(deliberateUserAction: true)
        #expect(coordinator.sessionState.isAutoActive == false)
        #expect(coordinator.sessionState.safetyPauseReason == .eventTapUnavailable)
        #expect(coordinator.sessionState.lastTerminationReason == .eventTapUnavailable)

        // Restart, resume, and verify explicit STOP sets explicitStop termination reason
        manager.simulatedTapDisabled = false
        coordinator.start()
        coordinator.stop()
        #expect(coordinator.sessionState.isAutoActive == false)
        #expect(coordinator.sessionState.lastTerminationReason == .explicitStop)
    }

    @Test("CLEAR INDENTATION cleans editor safely when stopped, preserves | marker, and blocks mutation during active AUTO")
    func testClearIndentationSafetyAndWorkflow() {
        let manager = MockAutoKeyboardManager()

        // Empty editor: cannot clear indentation
        let coordinator = AutoTypingCoordinator(keyboardService: manager, initialText: "")
        #expect(coordinator.canClearIndentation == false)
        #expect(coordinator.clearIndentation() == false)

        // Prepare indented code with | marker -> clear indentation cleans all lines cleanly
        coordinator.rawText = "    import os\n\n    |def main():\n            print(\"DOOM\")"
        #expect(coordinator.canClearIndentation == true)
        #expect(coordinator.clearIndentation() == true)
        #expect(coordinator.rawText == "import os\n\n|def main():\nprint(\"DOOM\")")
        #expect(coordinator.hasStartMarker == true)
        #expect(coordinator.markerCount == 1)
        #expect(coordinator.skippedPrefixCount == 11)
        #expect(coordinator.validationIssue == nil)

        // Active AUTO session: cannot clear indentation, preserves prepared text, index, and active tap
        coordinator.start()
        #expect(coordinator.isAutoActive == true)
        #expect(coordinator.canClearIndentation == false)
        #expect(manager.simulatePhysicalKeypress() == "d")
        #expect(manager.simulatePhysicalKeypress() == "e")
        #expect(coordinator.currentCharacterIndex == 2)

        let beforeAttempt = coordinator.rawText
        #expect(coordinator.clearIndentation() == false)
        #expect(coordinator.rawText == beforeAttempt)
        #expect(coordinator.isAutoActive == true)
        #expect(coordinator.isKeyboardEventMonitorRunning == true)
        #expect(coordinator.currentCharacterIndex == 2)

        // Resuming keypress continues at "f" cleanly
        #expect(manager.simulatePhysicalKeypress() == "f")
        #expect(coordinator.currentCharacterIndex == 3)

        // After stopping, user can edit/clean newly pasted indented text and start again
        coordinator.stop()
        coordinator.rawText = "    a = \"  spaced\"\n    b = 2"
        coordinator.restart()
        #expect(coordinator.canClearIndentation == true)
        #expect(coordinator.clearIndentation() == true)
        #expect(coordinator.rawText == "a = \"  spaced\"\nb = 2")
        coordinator.start()
        #expect(manager.simulatePhysicalKeypress() == "a")
    }

    @Test("Control+X shortcut toggles Ready -> Running -> Paused -> Running -> Completed -> Start from beginning, and respects Cancelled and hidden panel")
    func testControlXToggleTransitionsAndHiddenPanel() {
        let manager = MockAutoKeyboardManager()
        let coordinator = AutoTypingCoordinator(keyboardService: manager, initialText: "Prefix|Hello\nWorld")
        let controller = PanelController(autoTypingCoordinator: coordinator)
        controller.setMode(.auto)

        // Initial Ready state
        #expect(coordinator.executionState == .ready)
        #expect(coordinator.executionState.displayTitle == "READY")
        #expect(coordinator.isAutoActive == false)

        // 1. Ready -> Ctrl+X -> Running (works while floating panel is hidden)
        #expect(controller.isVisible == false)
        coordinator.toggleViaShortcut()
        #expect(coordinator.executionState == .running)
        #expect(coordinator.executionState.displayTitle == "RUNNING")
        #expect(coordinator.isAutoActive == true)
        #expect(manager.isIntercepting == true)
        #expect(manager.startCallCount == 1)

        // Emit first 3 characters ("Hel")
        #expect(manager.simulatePhysicalKeypress() == "H")
        #expect(manager.simulatePhysicalKeypress() == "e")
        #expect(manager.simulatePhysicalKeypress() == "l")
        #expect(coordinator.currentCharacterIndex == 3)

        // 2. Running -> Ctrl+X -> Paused immediately while hidden (preserves exact position, marker, and text)
        coordinator.toggleViaShortcut()
        #expect(coordinator.status == .paused)
        #expect(coordinator.executionState == .paused)
        #expect(coordinator.executionState.displayTitle == "PAUSED")
        #expect(coordinator.isAutoActive == false)
        #expect(manager.isIntercepting == false)
        #expect(coordinator.currentCharacterIndex == 3)
        #expect(coordinator.rawText == "Prefix|Hello\nWorld")
        #expect(coordinator.hasStartMarker == true)

        // Attempting trigger/keypress while paused emits zero queued characters and leaves index at 3
        #expect(manager.simulatePhysicalKeypress() == nil)
        #expect(manager.onKeyTrigger?() == nil)
        #expect(coordinator.currentCharacterIndex == 3)

        // Show panel: PAUSED state and index are faithfully reflected without auto-restarting
        controller.show(deliberateUserAction: true)
        #expect(coordinator.executionState == .paused)
        #expect(coordinator.currentCharacterIndex == 3)
        controller.hide()

        // 3. Paused -> Ctrl+X -> Running (resumes at index 3 = "l", zero skips, zero duplicates)
        coordinator.toggleViaShortcut()
        #expect(coordinator.executionState == .running)
        #expect(manager.isIntercepting == true)
        #expect(coordinator.currentCharacterIndex == 3)

        let remainingExpected = Array("lo\nWorld")
        for expectedChar in remainingExpected {
            #expect(manager.simulatePhysicalKeypress() == expectedChar)
        }
        #expect(String(manager.emittedCharacters) == "Hello\nWorld")
        #expect(coordinator.status == .completed)
        #expect(coordinator.executionState == .completed)
        #expect(coordinator.executionState.displayTitle == "COMPLETED")
        #expect(manager.isIntercepting == false)

        // 4. Completed -> Ctrl+X -> Start from beginning (rewinds after `|` marker and starts running)
        coordinator.toggleViaShortcut()
        #expect(coordinator.executionState == .running)
        #expect(coordinator.currentCharacterIndex == 0)
        #expect(manager.isIntercepting == true)
        #expect(manager.simulatePhysicalKeypress() == "H")
        #expect(coordinator.currentCharacterIndex == 1)

        // Existing Stop and Restart buttons continue to work alongside Ctrl+X
        coordinator.stop()
        #expect(coordinator.executionState == .paused)
        #expect(coordinator.currentCharacterIndex == 1)
        coordinator.start()
        #expect(coordinator.executionState == .running)
        #expect(manager.simulatePhysicalKeypress() == "e")

        // 5. Cancelled -> Ctrl+X -> Remain cancelled
        coordinator.cancel()
        #expect(coordinator.status == .cancelled)
        #expect(coordinator.executionState == .cancelled)
        #expect(coordinator.executionState.displayTitle == "CANCELLED")
        #expect(manager.isIntercepting == false)

        coordinator.toggleViaShortcut()
        #expect(coordinator.status == .cancelled)
        #expect(coordinator.executionState == .cancelled)
        #expect(manager.isIntercepting == false)
        #expect(manager.simulatePhysicalKeypress() == nil)

        // Explicit RESTART clears Cancelled back to Ready
        coordinator.restart()
        #expect(coordinator.executionState == .ready)
        #expect(coordinator.currentCharacterIndex == 0)

        // 6. Error state preserves text and recovers via Ctrl+X when fixed
        manager.permissionGranted = false
        coordinator.toggleViaShortcut()
        #expect(coordinator.executionState == .error)
        #expect(coordinator.executionState.displayTitle == "ERROR")
        #expect(coordinator.rawText == "Prefix|Hello\nWorld")

        manager.permissionGranted = true
        coordinator.toggleViaShortcut()
        #expect(coordinator.executionState == .running)
        #expect(manager.simulatePhysicalKeypress() == "H")

        // AutoModeView instantiates across running/paused/completed states without error
        _ = AutoModeView(viewModel: coordinator, currentTheme: .dark)
        coordinator.pause()
        _ = AutoModeView(viewModel: coordinator, currentTheme: .light)
    }
    #endif
}
