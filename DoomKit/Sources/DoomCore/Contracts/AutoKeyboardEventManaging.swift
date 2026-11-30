import Foundation

/// Events emitted asynchronously by the macOS keyboard-event manager during AUTO mode.
public enum AutoKeyboardManagerEvent: Equatable, Sendable {
    case tapDisabledByTimeout
    case tapDisabledBySystem
    case secureInputDetected
    case secureInputCleared
    case permissionRevoked
    case compatibilityWarning(String?)
}

/// Contract abstracting platform keyboard interception and character emission for AUTO mode.
@MainActor
public protocol AutoKeyboardEventManaging: AnyObject {
    var isIntercepting: Bool { get }
    var onKeyTrigger: (() -> Character?)? { get set }
    var onLifecycleEvent: ((AutoKeyboardManagerEvent) -> Void)? { get set }

    func startIntercepting() -> Result<Void, AutoSafetyPauseReason>
    func stopIntercepting()
    func currentPermissionStatus() -> AutoPermissionStatus
    func currentPipelineDiagnostics() -> AutoEventPipelineDiagnostics
    func isSecureInputCurrentlyActive() -> Bool
    func requestPermissionIfNeeded()
    func openPrivacySettings()
}

public extension AutoKeyboardEventManaging {
    func currentPipelineDiagnostics() -> AutoEventPipelineDiagnostics {
        AutoEventPipelineDiagnostics(
            isEventTapInstalled: isIntercepting,
            isEventTapEnabled: isIntercepting,
            isRunLoopSourceAttached: isIntercepting,
            lastCreationOutcome: isIntercepting ? "active" : "stopped"
        )
    }
}
