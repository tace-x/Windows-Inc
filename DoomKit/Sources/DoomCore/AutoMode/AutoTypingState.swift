import Foundation

/// Execution status of the AUTO HackerTyper-style key-replacement engine.
public enum AutoTypingStatus: String, Equatable, Sendable {
    case stopped
    case active
    case paused
    case completed
    case cancelled
    case pausedDueToTextChange

    public var badgeTitle: String {
        switch self {
        case .stopped:
            return "STOPPED"
        case .active:
            return "AUTO ACTIVE"
        case .paused, .pausedDueToTextChange:
            return "PAUSED"
        case .completed:
            return "COMPLETED"
        case .cancelled:
            return "CANCELLED"
        }
    }

    public var isRunning: Bool {
        self == .active
    }
}

/// Explicit high-level AUTO execution state for shortcut toggle transitions and UI status display.
public enum AutoExecutionState: String, Equatable, Sendable {
    case ready
    case running
    case paused
    case completed
    case cancelled
    case error

    public var displayTitle: String {
        switch self {
        case .ready:
            return "READY"
        case .running:
            return "RUNNING"
        case .paused:
            return "PAUSED"
        case .completed:
            return "COMPLETED"
        case .cancelled:
            return "CANCELLED"
        case .error:
            return "ERROR"
        }
    }
}

/// Validation defects that prevent starting AUTO mode cleanly.
public enum AutoValidationIssue: Error, Equatable, Sendable {
    case emptyText
    case multipleMarkers(count: Int)
    case noRemainingOutputAfterMarker

    public var userMessage: String {
        switch self {
        case .emptyText:
            return "Enter or paste prepared text before starting AUTO mode."
        case .multipleMarkers(let count):
            return "Multiple start markers (|) detected (\(count)). Keep at most one | marker to define the starting position."
        case .noRemainingOutputAfterMarker:
            return "No text follows the start marker (|). Add content after | or remove the marker."
        }
    }
}

/// System/safety reasons why AUTO key replacement could not start or had to pause.
public enum AutoSafetyPauseReason: Error, Equatable, Sendable {
    case permissionMissing
    case permissionRevoked
    case eventTapUnavailable
    case eventTapDisabledBySystem
    case secureInputActive
    case targetAppIncompatible(String?)

    public var userMessage: String {
        switch self {
        case .permissionMissing:
            return "Accessibility permission is required to replace physical keystrokes with prepared characters."
        case .permissionRevoked:
            return "Accessibility permission was revoked or lost. AUTO mode has stopped safely."
        case .eventTapUnavailable:
            return "Unable to attach macOS keyboard event tap. Verify Accessibility permission is granted and restart if needed."
        case .eventTapDisabledBySystem:
            return "macOS disabled the keyboard event handler. Click START to re-arm AUTO mode."
        case .secureInputActive:
            return "Protected input or Secure Event Input is active. Physical keys pass through untouched."
        case .targetAppIncompatible(let appName):
            if let appName, !appName.isEmpty {
                return "\(appName) restricts or ignores synthetic keyboard input. Direct key replacement may not work here."
            }
            return "Target application restricts synthetic keyboard input. Direct key replacement may not work here."
        }
    }
}

/// Snapshot of authorization required for AUTO mode.
public struct AutoPermissionStatus: Equatable, Sendable {
    public let accessibility: PermissionState
    public let postEventAuthorized: Bool

    public var isAuthorizedForAuto: Bool {
        accessibility == .granted && postEventAuthorized
    }

    public init(accessibility: PermissionState, postEventAuthorized: Bool = true) {
        self.accessibility = accessibility
        self.postEventAuthorized = postEventAuthorized
    }
}

/// Snapshot of character-position progress inside the prepared sequence.
public struct AutoProgressSnapshot: Equatable, Sendable {
    public let hasMarker: Bool
    public let skippedPrefixCount: Int
    public let startOffset: Int
    public let currentOutputIndex: Int
    public let totalOutputCount: Int

    public var remainingCount: Int {
        max(0, totalOutputCount - currentOutputIndex)
    }

    public var isAtStart: Bool {
        currentOutputIndex == 0
    }

    public var isCompleted: Bool {
        totalOutputCount > 0 && currentOutputIndex >= totalOutputCount
    }

    public var progressFraction: Double {
        guard totalOutputCount > 0 else { return 0.0 }
        return min(max(Double(currentOutputIndex) / Double(totalOutputCount), 0.0), 1.0)
    }

    public init(
        hasMarker: Bool = false,
        skippedPrefixCount: Int = 0,
        startOffset: Int = 0,
        currentOutputIndex: Int = 0,
        totalOutputCount: Int = 0
    ) {
        self.hasMarker = hasMarker
        self.skippedPrefixCount = skippedPrefixCount
        self.startOffset = startOffset
        self.currentOutputIndex = currentOutputIndex
        self.totalOutputCount = totalOutputCount
    }
}

/// Non-sensitive reason explaining why an AUTO session terminated or paused.
public enum AutoSessionTerminationReason: String, Equatable, Sendable {
    case explicitStop
    case shortcutPaused
    case cancelled
    case sequenceCompleted
    case preparedTextEdited
    case permissionRevoked
    case eventTapCreationFailed
    case eventTapDisabledBySystem
    case eventTapUnavailable
    case applicationTerminating

    public var diagnosticLabel: String {
        rawValue
    }
}

/// Live platform state of the global keyboard event pipeline.
/// Never stores physical key values, characters, or prepared text.
public struct AutoEventPipelineDiagnostics: Equatable, Sendable {
    public let isEventTapInstalled: Bool
    public let isEventTapEnabled: Bool
    public let isRunLoopSourceAttached: Bool
    public let lastCreationOutcome: String
    public let recoveryCount: Int
    public let lastEventNote: String?

    public init(
        isEventTapInstalled: Bool = false,
        isEventTapEnabled: Bool = false,
        isRunLoopSourceAttached: Bool = false,
        lastCreationOutcome: String = "notStarted",
        recoveryCount: Int = 0,
        lastEventNote: String? = nil
    ) {
        self.isEventTapInstalled = isEventTapInstalled
        self.isEventTapEnabled = isEventTapEnabled
        self.isRunLoopSourceAttached = isRunLoopSourceAttached
        self.lastCreationOutcome = lastCreationOutcome
        self.recoveryCount = recoveryCount
        self.lastEventNote = lastEventNote
    }
}

/// Application-lifetime AUTO session state observed independently of floating panel UI lifecycle.
public struct AutoSessionState: Equatable, Sendable {
    public var isAutoActive: Bool
    public var isEventTapInstalled: Bool
    public var isEventTapEnabled: Bool
    public var isRunLoopSourceAttached: Bool
    public var currentCharacterIndex: Int
    public var startingCharacterIndex: Int
    public var totalCharacterCount: Int
    public var preparedText: String
    public var isPanelVisible: Bool
    public var status: AutoTypingStatus
    public var executionState: AutoExecutionState
    public var validationIssue: AutoValidationIssue?
    public var safetyPauseReason: AutoSafetyPauseReason?
    public var lastTerminationReason: AutoSessionTerminationReason?
    public var permissionStatus: AutoPermissionStatus
    public var hasStartMarker: Bool
    public var markerCount: Int
    public var skippedPrefixCount: Int
    public var wasPausedByTextEdit: Bool
    public var compatibilityAppName: String?
    public var tapRecoveryCount: Int
    public var lastCreationOutcome: String
    public var lastEventNote: String?

    public init(
        isAutoActive: Bool = false,
        isEventTapInstalled: Bool = false,
        isEventTapEnabled: Bool = false,
        isRunLoopSourceAttached: Bool = false,
        currentCharacterIndex: Int = 0,
        startingCharacterIndex: Int = 0,
        totalCharacterCount: Int = 0,
        preparedText: String = "",
        isPanelVisible: Bool = false,
        status: AutoTypingStatus = .stopped,
        executionState: AutoExecutionState = .ready,
        validationIssue: AutoValidationIssue? = .emptyText,
        safetyPauseReason: AutoSafetyPauseReason? = nil,
        lastTerminationReason: AutoSessionTerminationReason? = nil,
        permissionStatus: AutoPermissionStatus = AutoPermissionStatus(accessibility: .notGranted, postEventAuthorized: false),
        hasStartMarker: Bool = false,
        markerCount: Int = 0,
        skippedPrefixCount: Int = 0,
        wasPausedByTextEdit: Bool = false,
        compatibilityAppName: String? = nil,
        tapRecoveryCount: Int = 0,
        lastCreationOutcome: String = "notStarted",
        lastEventNote: String? = nil
    ) {
        self.isAutoActive = isAutoActive
        self.isEventTapInstalled = isEventTapInstalled
        self.isEventTapEnabled = isEventTapEnabled
        self.isRunLoopSourceAttached = isRunLoopSourceAttached
        self.currentCharacterIndex = currentCharacterIndex
        self.startingCharacterIndex = startingCharacterIndex
        self.totalCharacterCount = totalCharacterCount
        self.preparedText = preparedText
        self.isPanelVisible = isPanelVisible
        self.status = status
        self.executionState = executionState
        self.validationIssue = validationIssue
        self.safetyPauseReason = safetyPauseReason
        self.lastTerminationReason = lastTerminationReason
        self.permissionStatus = permissionStatus
        self.hasStartMarker = hasStartMarker
        self.markerCount = markerCount
        self.skippedPrefixCount = skippedPrefixCount
        self.wasPausedByTextEdit = wasPausedByTextEdit
        self.compatibilityAppName = compatibilityAppName
        self.tapRecoveryCount = tapRecoveryCount
        self.lastCreationOutcome = lastCreationOutcome
        self.lastEventNote = lastEventNote
    }
}
