import Foundation
import DoomCore
import OSLog
import os

private let shortcutManagerLogger = Logger(subsystem: BrandIdentity.logSubsystem, category: "shortcuts")

/// Thread-safe snapshot of `ShortcutManager` runtime state readable without main-actor blocking.
public struct ShortcutManagerSnapshot: Equatable, Sendable {
    public let isRunning: Bool
    public let status: ShortcutStatus
    public let conflictReport: ShortcutConflictReport

    public init(isRunning: Bool, status: ShortcutStatus, conflictReport: ShortcutConflictReport) {
        self.isRunning = isRunning
        self.status = status
        self.conflictReport = conflictReport
    }
}

/// Coordinates DOOM's unified shortcut lifecycle, preventing duplicate event monitors,
/// preserving third-party Command+C/Command+V behavior, and reporting conflicts cleanly.
@MainActor
public final class ShortcutManager: ShortcutMonitoring {
    private let monitor: any ShortcutMonitoring
    private let stateLock: OSAllocatedUnfairLock<ShortcutManagerSnapshot>
    private var storedAutoToggleImmediate: (@MainActor () -> Void)?

    public var onAutoToggleImmediate: (@MainActor () -> Void)? {
        get {
            if let systemMonitor = monitor as? SystemShortcutMonitor {
                return systemMonitor.onAutoToggleImmediate
            }
            return storedAutoToggleImmediate
        }
        set {
            storedAutoToggleImmediate = newValue
            if let systemMonitor = monitor as? SystemShortcutMonitor {
                systemMonitor.onAutoToggleImmediate = newValue
            }
        }
    }

    public var events: AsyncStream<ShortcutEvent> {
        monitor.events
    }

    public var status: ShortcutStatus {
        monitor.status
    }

    public init(monitor: any ShortcutMonitoring) {
        self.monitor = monitor
        let initialStatus = monitor.status
        let initialReport = Self.buildConflictReport(for: initialStatus)
        self.stateLock = OSAllocatedUnfairLock(
            initialState: ShortcutManagerSnapshot(
                isRunning: false,
                status: initialStatus,
                conflictReport: initialReport
            )
        )
    }

    public func start() {
        let alreadyRunning = stateLock.withLock { $0.isRunning }
        guard !alreadyRunning else {
            shortcutManagerLogger.debug("ShortcutManager.start() skipped: already running")
            return
        }
        monitor.start()
        syncSnapshot(isRunning: true)
    }

    public func refreshAfterPermissionChange() {
        monitor.refreshAfterPermissionChange()
        let currentRunning = stateLock.withLock { $0.isRunning }
        syncSnapshot(isRunning: currentRunning)
    }

    public func stop() {
        let wasRunning = stateLock.withLock { $0.isRunning }
        guard wasRunning else { return }
        monitor.stop()
        syncSnapshot(isRunning: false)
    }

    /// Returns the structured shortcut ownership and conflict report.
    public func activeConflictReport() -> ShortcutConflictReport {
        syncSnapshot(isRunning: stateLock.withLock { $0.isRunning }).conflictReport
    }

    /// Thread-safe read usable from any concurrency domain.
    nonisolated public func currentSnapshot() -> ShortcutManagerSnapshot {
        stateLock.withLock { $0 }
    }

    /// Clear ownership policy for deciding whether DOOM should actively handle a Command shortcut
    /// instead of passing through untouched to the active window or external application.
    nonisolated public func shouldOwnLocalCommandShortcut(
        isOwnApplication: Bool,
        isFloatingPanelKey: Bool,
        isSyntheticSelfCopy: Bool
    ) -> Bool {
        guard !isSyntheticSelfCopy else { return false }
        return isOwnApplication && isFloatingPanelKey
    }

    @discardableResult
    private func syncSnapshot(isRunning: Bool) -> ShortcutManagerSnapshot {
        let latestStatus = monitor.status
        let report = Self.buildConflictReport(for: latestStatus)
        let snapshot = ShortcutManagerSnapshot(
            isRunning: isRunning,
            status: latestStatus,
            conflictReport: report
        )
        stateLock.withLock { $0 = snapshot }
        return snapshot
    }

    private static func buildConflictReport(for status: ShortcutStatus) -> ShortcutConflictReport {
        let toggleAvailable: Bool
        let toggleConflictReason: String?
        switch status.panelToggle {
        case .available:
            toggleAvailable = true
            toggleConflictReason = nil
        case .unavailable(let code):
            toggleAvailable = false
            toggleConflictReason = "Global shortcut Control+Shift+B could not be reserved (Carbon status \(code)). Existing system or third-party binding is preserved."
        }

        let ocrAvailable: Bool
        let ocrConflictReason: String?
        switch status.ocrCapture {
        case .available:
            ocrAvailable = true
            ocrConflictReason = nil
        case .unavailable(let code):
            ocrAvailable = false
            ocrConflictReason = "Global shortcut Control+M could not be reserved (Carbon status \(code)). Existing system or third-party binding is preserved."
        }

        let autoAvailable: Bool
        let autoConflictReason: String?
        switch status.autoToggle {
        case .available:
            autoAvailable = true
            autoConflictReason = nil
        case .unavailable(let code):
            autoAvailable = false
            autoConflictReason = "Global shortcut Control+X could not be reserved (Carbon status \(code)). Existing system or third-party binding is preserved."
        }

        let activationAvailable = (status.activation == .active)
        let activationReason: String? = activationAvailable
            ? nil
            : "Accessibility permission is required to observe fn+Control+Option globally."

        return ShortcutConflictReport(entries: [
            ShortcutConflictEntry(
                identifier: .smartCopy,
                displayShortcut: "⌘ C",
                ownershipPolicy: .doomOwnedInteractionOnly,
                isAvailable: true
            ),
            ShortcutConflictEntry(
                identifier: .smartPaste,
                displayShortcut: "⌘ V",
                ownershipPolicy: .doomOwnedInteractionOnly,
                isAvailable: true
            ),
            ShortcutConflictEntry(
                identifier: .togglePanel,
                displayShortcut: "⌃ ⇧ B",
                ownershipPolicy: .exclusiveGlobalHotKey,
                isAvailable: toggleAvailable,
                conflictReason: toggleConflictReason
            ),
            ShortcutConflictEntry(
                identifier: .ocrCapture,
                displayShortcut: "⌃ M",
                ownershipPolicy: .exclusiveGlobalHotKey,
                isAvailable: ocrAvailable,
                conflictReason: ocrConflictReason
            ),
            ShortcutConflictEntry(
                identifier: .autoToggle,
                displayShortcut: "⌃ X",
                ownershipPolicy: .exclusiveGlobalHotKey,
                isAvailable: autoAvailable,
                conflictReason: autoConflictReason
            ),
            ShortcutConflictEntry(
                identifier: .aiActivationChord,
                displayShortcut: "fn + ⌃ + ⌥",
                ownershipPolicy: .passiveGlobalObserver,
                isAvailable: activationAvailable,
                conflictReason: activationReason
            )
        ])
    }
}
