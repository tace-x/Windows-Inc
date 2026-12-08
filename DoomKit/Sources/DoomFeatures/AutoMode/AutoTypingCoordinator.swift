import Foundation
import Observation
import OSLog
import DoomCore

private let logger = Logger(subsystem: BrandIdentity.logSubsystem, category: "auto-mode")

/// Application-lifetime coordinator for AUTO mode key replacement.
/// Owned by the main application composition root (`DOOMApp` / `AppDelegate`), never by the floating panel UI.
/// Floating panel views and `PanelController` only observe and control this service.
@MainActor
@Observable
public final class AutoTypingCoordinator {
    private let engine: AutoTypingEngine
    private let keyboardService: any AutoKeyboardEventManaging

    public var rawText: String {
        didSet {
            guard !isSyncingRawText else { return }
            handleEditorTextChanged(rawText)
        }
    }

    public private(set) var sessionState: AutoSessionState

    public private(set) var status: AutoTypingStatus = .stopped
    public private(set) var executionState: AutoExecutionState = .ready
    public private(set) var validationIssue: AutoValidationIssue? = .emptyText
    public private(set) var safetyPauseReason: AutoSafetyPauseReason? = nil
    public private(set) var compatibilityAppName: String? = nil
    public private(set) var progress: AutoProgressSnapshot = AutoProgressSnapshot()
    public private(set) var permissionStatus: AutoPermissionStatus
    public private(set) var markerCount: Int = 0
    public private(set) var hasStartMarker: Bool = false
    public private(set) var skippedPrefixCount: Int = 0
    public private(set) var wasPausedByTextEdit: Bool = false
    public private(set) var isKeyboardEventMonitorRunning: Bool = false
    public private(set) var lastTerminationReason: AutoSessionTerminationReason? = nil

    @ObservationIgnored private var isSyncingRawText: Bool = false
    @ObservationIgnored private var lastNotifiedExecutionActive: Bool = false
    @ObservationIgnored public var onActiveExecutionChanged: ((Bool) -> Void)?

    public var isAutoActive: Bool {
        sessionState.isAutoActive
    }

    public var isActive: Bool {
        isAutoActive
    }

    public var isEventTapInstalled: Bool {
        sessionState.isEventTapInstalled
    }

    public var isEventTapEnabled: Bool {
        sessionState.isEventTapEnabled
    }

    public var isRunLoopSourceAttached: Bool {
        sessionState.isRunLoopSourceAttached
    }

    public var currentCharacterIndex: Int {
        sessionState.currentCharacterIndex
    }

    public var startingCharacterIndex: Int {
        sessionState.startingCharacterIndex
    }

    public var preparedText: String {
        sessionState.preparedText
    }

    public var isPanelVisible: Bool {
        sessionState.isPanelVisible
    }

    public var isCompleted: Bool {
        status == .completed
    }

    public var isPermissionGranted: Bool {
        permissionStatus.isAuthorizedForAuto
    }

    public var canStart: Bool {
        engine.canStart && isPermissionGranted
    }

    public var canClearIndentation: Bool {
        !isAutoActive && !rawText.isEmpty
    }

    public init(
        keyboardService: any AutoKeyboardEventManaging,
        initialText: String = "",
        configuration: AutoTypingConfiguration = .default
    ) {
        self.keyboardService = keyboardService
        self.engine = AutoTypingEngine(rawText: initialText, configuration: configuration)
        self.rawText = initialText
        let initialPerm = keyboardService.currentPermissionStatus()
        self.permissionStatus = initialPerm
        self.sessionState = AutoSessionState(
            preparedText: initialText,
            permissionStatus: initialPerm
        )

        wireKeyboardService()
        syncFromLiveServices()
    }

    public convenience init(
        keyboardManager: any AutoKeyboardEventManaging,
        initialText: String = "",
        configuration: AutoTypingConfiguration = .default
    ) {
        self.init(
            keyboardService: keyboardManager,
            initialText: initialText,
            configuration: configuration
        )
    }

    private func wireKeyboardService() {
        keyboardService.onKeyTrigger = { [weak self] in
            self?.handlePhysicalKeyTrigger()
        }

        keyboardService.onLifecycleEvent = { [weak self] event in
            self?.handleLifecycleEvent(event)
        }
    }

    private func handleEditorTextChanged(_ newText: String) {
        let pausedForEdit = engine.updateText(newText)
        if pausedForEdit {
            keyboardService.stopIntercepting()
            wasPausedByTextEdit = true
            lastTerminationReason = .preparedTextEdited
            logger.notice("AUTO paused due to prepared text edit (index=\(self.engine.progress.currentOutputIndex)/\(self.engine.progress.totalOutputCount))")
        } else if engine.status != .active {
            if safetyPauseReason == .eventTapDisabledBySystem {
                safetyPauseReason = nil
            }
        }
        syncFromLiveServices()
    }

    private func handlePhysicalKeyTrigger() -> Character? {
        guard let result = engine.consumeNextCharacter() else {
            if engine.status != .active {
                keyboardService.stopIntercepting()
                lastTerminationReason = .sequenceCompleted
                logger.notice("AUTO monitor stopped with no remaining output (status=\(self.engine.status.rawValue, privacy: .public), index=\(self.engine.progress.currentOutputIndex)/\(self.engine.progress.totalOutputCount))")
            }
            syncFromLiveServices()
            return nil
        }

        if result.didComplete {
            keyboardService.stopIntercepting()
            lastTerminationReason = .sequenceCompleted
            logger.notice("AUTO completed output sequence (total=\(self.engine.progress.totalOutputCount))")
        }
        syncFromLiveServices()
        return result.character
    }

    private func handleLifecycleEvent(_ event: AutoKeyboardManagerEvent) {
        switch event {
        case .tapDisabledByTimeout:
            logger.notice("AUTO recovered event tap timeout (installed=\(self.keyboardService.currentPipelineDiagnostics().isEventTapInstalled), enabled=\(self.keyboardService.currentPipelineDiagnostics().isEventTapEnabled))")
            syncFromLiveServices()
        case .tapDisabledBySystem:
            logger.warning("AUTO stopped safely: event tap disabled by system (index=\(self.engine.progress.currentOutputIndex)/\(self.engine.progress.totalOutputCount))")
            pauseActiveSessionSafely(reason: .eventTapDisabledBySystem, termination: .eventTapDisabledBySystem, stopMonitor: false)
        case .permissionRevoked:
            logger.warning("AUTO stopped safely: Accessibility permission revoked (index=\(self.engine.progress.currentOutputIndex)/\(self.engine.progress.totalOutputCount))")
            permissionStatus = keyboardService.currentPermissionStatus()
            pauseActiveSessionSafely(reason: .permissionRevoked, termination: .permissionRevoked, stopMonitor: false)
        case .secureInputDetected:
            safetyPauseReason = .secureInputActive
            syncFromLiveServices()
        case .secureInputCleared:
            if safetyPauseReason == .secureInputActive {
                safetyPauseReason = nil
            }
            syncFromLiveServices()
        case .compatibilityWarning(let appName):
            self.compatibilityAppName = appName
            syncFromLiveServices()
        }
    }

    private func pauseActiveSessionSafely(
        reason: AutoSafetyPauseReason,
        termination: AutoSessionTerminationReason,
        stopMonitor: Bool
    ) {
        if stopMonitor {
            keyboardService.stopIntercepting()
        }
        engine.pauseSafely()
        safetyPauseReason = reason
        lastTerminationReason = termination
        syncFromLiveServices()
    }

    private func syncFromLiveServices() {
        var diagnostics = keyboardService.currentPipelineDiagnostics()

        // Maintain strict honesty invariant: AUTO ACTIVE cannot remain true if keyboard interception or tap failed.
        if engine.status == .active &&
            (!keyboardService.isIntercepting || !diagnostics.isEventTapInstalled || !diagnostics.isEventTapEnabled || !diagnostics.isRunLoopSourceAttached) {
            logger.warning("Detected active AUTO engine without live verified event tap (intercepting=\(self.keyboardService.isIntercepting), installed=\(diagnostics.isEventTapInstalled), enabled=\(diagnostics.isEventTapEnabled), runLoop=\(diagnostics.isRunLoopSourceAttached)); pausing safely at index=\(self.engine.progress.currentOutputIndex)")
            keyboardService.stopIntercepting()
            engine.pauseSafely()
            if safetyPauseReason == nil {
                safetyPauseReason = .eventTapUnavailable
            }
            if lastTerminationReason == nil {
                lastTerminationReason = .eventTapUnavailable
            }
            diagnostics = keyboardService.currentPipelineDiagnostics()
        }

        let parsed = engine.parsedResult
        let currentProgress = engine.progress
        let livePerm = keyboardService.currentPermissionStatus()

        self.permissionStatus = livePerm
        self.status = engine.status
        self.validationIssue = engine.validationIssue
        self.progress = currentProgress
        self.markerCount = parsed.markerCount
        self.hasStartMarker = parsed.hasMarker
        self.skippedPrefixCount = parsed.skippedPrefixCount
        self.isKeyboardEventMonitorRunning = keyboardService.isIntercepting

        let active = (engine.status == .active && keyboardService.isIntercepting && diagnostics.isEventTapEnabled)
        let resolvedExecutionState = Self.resolveExecutionState(
            status: engine.status,
            isAutoActive: active,
            progress: currentProgress,
            validationIssue: engine.validationIssue,
            safetyPauseReason: safetyPauseReason,
            permissionStatus: livePerm
        )
        self.executionState = resolvedExecutionState

        self.sessionState = AutoSessionState(
            isAutoActive: active,
            isEventTapInstalled: diagnostics.isEventTapInstalled,
            isEventTapEnabled: diagnostics.isEventTapEnabled,
            isRunLoopSourceAttached: diagnostics.isRunLoopSourceAttached,
            currentCharacterIndex: currentProgress.currentOutputIndex,
            startingCharacterIndex: currentProgress.startOffset,
            totalCharacterCount: currentProgress.totalOutputCount,
            preparedText: engine.rawText,
            isPanelVisible: sessionState.isPanelVisible,
            status: engine.status,
            executionState: resolvedExecutionState,
            validationIssue: engine.validationIssue,
            safetyPauseReason: safetyPauseReason,
            lastTerminationReason: lastTerminationReason,
            permissionStatus: livePerm,
            hasStartMarker: parsed.hasMarker,
            markerCount: parsed.markerCount,
            skippedPrefixCount: parsed.skippedPrefixCount,
            wasPausedByTextEdit: wasPausedByTextEdit,
            compatibilityAppName: compatibilityAppName,
            tapRecoveryCount: diagnostics.recoveryCount,
            lastCreationOutcome: diagnostics.lastCreationOutcome,
            lastEventNote: diagnostics.lastEventNote
        )

        if active != lastNotifiedExecutionActive {
            lastNotifiedExecutionActive = active
            onActiveExecutionChanged?(active)
        }
    }

    private static func resolveExecutionState(
        status: AutoTypingStatus,
        isAutoActive: Bool,
        progress: AutoProgressSnapshot,
        validationIssue: AutoValidationIssue?,
        safetyPauseReason: AutoSafetyPauseReason?,
        permissionStatus: AutoPermissionStatus
    ) -> AutoExecutionState {
        if isAutoActive {
            return .running
        }
        if status == .cancelled {
            return .cancelled
        }
        if let safety = safetyPauseReason, safety != .secureInputActive {
            return .error
        }
        if let issue = validationIssue, issue != .emptyText {
            return .error
        }
        if !permissionStatus.isAuthorizedForAuto && (safetyPauseReason == .permissionMissing || safetyPauseReason == .permissionRevoked) {
            return .error
        }
        switch status {
        case .active:
            return .running
        case .completed:
            return .completed
        case .cancelled:
            return .cancelled
        case .paused, .pausedDueToTextChange:
            return .paused
        case .stopped:
            if !progress.isAtStart && progress.remainingCount > 0 {
                return .paused
            }
            return .ready
        }
    }

    // MARK: - Explicit User Controls

    public func start() {
        guard engine.status != .cancelled else {
            logger.notice("AUTO start ignored while session is cancelled")
            syncFromLiveServices()
            return
        }

        refreshPermissions()
        guard permissionStatus.isAuthorizedForAuto else {
            safetyPauseReason = .permissionMissing
            lastTerminationReason = .permissionRevoked
            logger.warning("AUTO start aborted: Accessibility permission not granted")
            syncFromLiveServices()
            return
        }

        switch engine.start() {
        case .failure:
            logger.warning("AUTO start rejected due to input validation")
            syncFromLiveServices()
            return
        case .success:
            break
        }

        switch keyboardService.startIntercepting() {
        case .failure(let reason):
            let term: AutoSessionTerminationReason = (reason == .permissionMissing || reason == .permissionRevoked) ? .permissionRevoked : .eventTapCreationFailed
            logger.error("AUTO start failed creating keyboard monitor: \(String(describing: reason), privacy: .public)")
            pauseActiveSessionSafely(reason: reason, termination: term, stopMonitor: false)
        case .success:
            safetyPauseReason = nil
            wasPausedByTextEdit = false
            lastTerminationReason = nil
            syncFromLiveServices()
            logger.notice("AUTO activated (index=\(self.sessionState.currentCharacterIndex)/\(self.sessionState.totalCharacterCount), installed=\(self.sessionState.isEventTapInstalled), enabled=\(self.sessionState.isEventTapEnabled), runLoop=\(self.sessionState.isRunLoopSourceAttached))")
        }
    }

    public func stop() {
        keyboardService.stopIntercepting()
        engine.stop()
        wasPausedByTextEdit = false
        lastTerminationReason = .explicitStop
        if safetyPauseReason == .secureInputActive {
            safetyPauseReason = nil
        }
        logger.notice("AUTO stopped by user STOP action (index=\(self.engine.progress.currentOutputIndex)/\(self.engine.progress.totalOutputCount))")
        syncFromLiveServices()
    }

    /// Immediately pauses active AUTO interception while preserving exact character index, marker, and prepared text.
    public func pause() {
        keyboardService.stopIntercepting()
        engine.pause()
        lastTerminationReason = .shortcutPaused
        if safetyPauseReason == .secureInputActive {
            safetyPauseReason = nil
        }
        logger.notice("AUTO paused immediately at index=\(self.engine.progress.currentOutputIndex)/\(self.engine.progress.totalOutputCount)")
        syncFromLiveServices()
    }

    /// Cancels the AUTO session cleanly; cancelled state remains cancelled across shortcut toggles until restarted or text changes.
    public func cancel() {
        keyboardService.stopIntercepting()
        engine.cancel()
        safetyPauseReason = nil
        wasPausedByTextEdit = false
        lastTerminationReason = .cancelled
        logger.notice("AUTO cancelled at index=\(self.engine.progress.currentOutputIndex)/\(self.engine.progress.totalOutputCount)")
        syncFromLiveServices()
    }

    public func toggleStartStop() {
        if isAutoActive {
            stop()
        } else {
            start()
        }
    }

    /// Toggles AUTO typing via the global `Control + X` shortcut:
    /// Ready -> Running, Running -> Paused, Paused -> Running, Completed -> Start from beginning, Cancelled -> Remain cancelled.
    public func toggleViaShortcut() {
        syncFromLiveServices()

        if isAutoActive || engine.status == .active {
            pause()
            return
        }

        switch executionState {
        case .cancelled:
            logger.notice("Control+X ignored: AUTO remains cancelled")
            return
        case .completed:
            restart()
            start()
        case .ready, .paused, .error:
            start()
        case .running:
            pause()
        }
    }

    public func restart() {
        keyboardService.stopIntercepting()
        engine.restart()
        safetyPauseReason = nil
        compatibilityAppName = nil
        wasPausedByTextEdit = false
        lastTerminationReason = nil
        logger.notice("AUTO restarted to start marker (index=\(self.engine.progress.currentOutputIndex)/\(self.engine.progress.totalOutputCount))")
        syncFromLiveServices()
    }

    /// Removes leading spaces and tabs from every line while stopped/paused,
    /// preserving blank lines, inline code/strings, and the `|` start marker.
    @discardableResult
    public func clearIndentation() -> Bool {
        guard !isAutoActive else {
            logger.notice("Ignored CLEAR INDENTATION while AUTO is active (index=\(self.sessionState.currentCharacterIndex)/\(self.sessionState.totalCharacterCount))")
            return false
        }
        guard !rawText.isEmpty else { return false }

        let cleaned = IndentationCleaner.clean(rawText)
        guard cleaned != rawText else { return false }

        rawText = cleaned
        logger.notice("Cleared leading indentation in AUTO editor (total=\(self.sessionState.totalCharacterCount))")
        return true
    }

    public func refreshPermissions() {
        let updated = keyboardService.currentPermissionStatus()
        self.permissionStatus = updated

        if updated.isAuthorizedForAuto {
            if safetyPauseReason == .permissionMissing ||
                safetyPauseReason == .permissionRevoked ||
                safetyPauseReason == .eventTapUnavailable {
                safetyPauseReason = nil
            }
            syncFromLiveServices()
        } else if engine.status == .active {
            logger.warning("AUTO paused in refreshPermissions: Accessibility permission no longer authorized (index=\(self.engine.progress.currentOutputIndex)/\(self.engine.progress.totalOutputCount))")
            pauseActiveSessionSafely(reason: .permissionRevoked, termination: .permissionRevoked, stopMonitor: true)
        } else {
            syncFromLiveServices()
        }
    }

    public func requestAndOpenAccessibilitySettings() {
        keyboardService.requestPermissionIfNeeded()
        keyboardService.openPrivacySettings()
    }

    public func openAccessibilitySettings() {
        keyboardService.openPrivacySettings()
    }

    // MARK: - Panel UI Observation Lifecycle (Never Stops Active Session)

    public func setPanelVisibility(_ isVisible: Bool) {
        if sessionState.isPanelVisible != isVisible {
            sessionState.isPanelVisible = isVisible
            logger.notice("Floating panel visibility -> \(isVisible ? "visible" : "hidden", privacy: .public) (autoActive=\(self.sessionState.isAutoActive), tapInstalled=\(self.sessionState.isEventTapInstalled), tapEnabled=\(self.sessionState.isEventTapEnabled), index=\(self.sessionState.currentCharacterIndex)/\(self.sessionState.totalCharacterCount))")
        }
        if isVisible {
            reconnectPanelView()
        }
    }

    /// Reconnects a newly shown or recreated panel directly to the live application-lifetime session state.
    public func reconnectPanelView() {
        refreshPermissions()
    }

    /// Panel visibility changes must never stop AUTO or alter its global event tap.
    public func handlePanelWillHide() {
        setPanelVisibility(false)
    }

    /// Panel mode switching must never stop an active AUTO session.
    public func handleModeDidDeactivate() {
        if isAutoActive {
            logger.notice("Floating panel mode switched while AUTO continues active (index=\(self.sessionState.currentCharacterIndex)/\(self.sessionState.totalCharacterCount))")
        }
        syncFromLiveServices()
    }

    /// Guarantees clean event tap teardown when DOOM terminates.
    public func handleApplicationWillTerminate() {
        if isAutoActive || keyboardService.isIntercepting {
            lastTerminationReason = .applicationTerminating
            logger.notice("AUTO stopped on application termination (index=\(self.engine.progress.currentOutputIndex)/\(self.engine.progress.totalOutputCount))")
        }
        keyboardService.stopIntercepting()
        engine.stop()
        syncFromLiveServices()
    }
}

/// Fallback event service used only in uninjected SwiftUI previews or non-runtime contexts.
/// Honestly reports event tap / permission unavailability rather than faking key replacement.
@MainActor
public final class UnavailableAutoKeyboardEventManager: AutoKeyboardEventManaging {
    public var isIntercepting: Bool { false }
    public var onKeyTrigger: (() -> Character?)?
    public var onLifecycleEvent: ((AutoKeyboardManagerEvent) -> Void)?

    private let permissionChecker: (any PermissionChecking)?

    public init(permissionChecker: (any PermissionChecking)? = nil) {
        self.permissionChecker = permissionChecker
    }

    public func startIntercepting() -> Result<Void, AutoSafetyPauseReason> {
        .failure(.eventTapUnavailable)
    }

    public func stopIntercepting() {}

    public func currentPermissionStatus() -> AutoPermissionStatus {
        let state = permissionChecker?.accessibilityState() ?? .notGranted
        return AutoPermissionStatus(accessibility: state, postEventAuthorized: state == .granted)
    }

    public func currentPipelineDiagnostics() -> AutoEventPipelineDiagnostics {
        AutoEventPipelineDiagnostics(
            isEventTapInstalled: false,
            isEventTapEnabled: false,
            isRunLoopSourceAttached: false,
            lastCreationOutcome: "unavailable"
        )
    }

    public func isSecureInputCurrentlyActive() -> Bool {
        false
    }

    public func requestPermissionIfNeeded() {
        permissionChecker?.requestAccessibility()
    }

    public func openPrivacySettings() {
        permissionChecker?.openAccessibilitySettings()
    }
}
