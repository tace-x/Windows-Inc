import Foundation

public enum ActivationOrigin: Equatable, Sendable {
    case chord
    case menu
}

public enum ShortcutEvent: Equatable, Sendable {
    case activate(origin: ActivationOrigin)
    case togglePanel
    case ocrCapture
    case toggleAuto
    case geminiHandoff
    case masterCopy
    case copyShortcut(initialChangeCount: Int?, isOwnApplication: Bool)
    case pasteShortcut(isOwnApplication: Bool)
}

public enum ActivationShortcutState: Equatable, Sendable {
    case active
    case needsAccessibility
    case unverified
}

public typealias ActivationStatus = ActivationShortcutState

public enum PanelShortcutState: Equatable, Sendable {
    case available
    case unavailable(status: Int32)

    public static var active: PanelShortcutState { .available }
}

public typealias PanelToggleStatus = PanelShortcutState

public struct ShortcutStatus: Equatable, Sendable {
    public let activation: ActivationShortcutState
    public let panelToggle: PanelShortcutState
    public let ocrCapture: PanelShortcutState
    public let autoToggle: PanelShortcutState

    public init(
        activation: ActivationShortcutState,
        panelToggle: PanelShortcutState,
        ocrCapture: PanelShortcutState = .available,
        autoToggle: PanelShortcutState = .available
    ) {
        self.activation = activation
        self.panelToggle = panelToggle
        self.ocrCapture = ocrCapture
        self.autoToggle = autoToggle
    }
}

/// Canonical shortcut bindings managed by `ShortcutManager`.
public enum ManagedShortcutID: String, CaseIterable, Sendable {
    case smartCopy
    case smartPaste
    case togglePanel
    case ocrCapture
    case autoToggle
    case aiActivationChord
}

/// Documents how DOOM prevents interfering with system and third-party shortcuts.
public enum ShortcutOwnershipPolicy: Equatable, Sendable {
    /// Only triggers when DOOM's floating panel owns key focus; passes through natively otherwise.
    case doomOwnedInteractionOnly
    /// Global Carbon hot key owned exclusively by DOOM with explicit conflict reporting if taken.
    case exclusiveGlobalHotKey
    /// Modifier chord observed passively without consuming other applications' key events.
    case passiveGlobalObserver
}

/// Metadata and conflict state for a registered shortcut inside `ShortcutManager`.
public struct ShortcutConflictEntry: Equatable, Sendable {
    public let identifier: ManagedShortcutID
    public let displayShortcut: String
    public let ownershipPolicy: ShortcutOwnershipPolicy
    public let isAvailable: Bool
    public let conflictReason: String?

    public init(
        identifier: ManagedShortcutID,
        displayShortcut: String,
        ownershipPolicy: ShortcutOwnershipPolicy,
        isAvailable: Bool,
        conflictReason: String? = nil
    ) {
        self.identifier = identifier
        self.displayShortcut = displayShortcut
        self.ownershipPolicy = ownershipPolicy
        self.isAvailable = isAvailable
        self.conflictReason = conflictReason
    }
}

/// Aggregate thread-safe shortcut health & conflict report exposed by `ShortcutManager`.
public struct ShortcutConflictReport: Equatable, Sendable {
    public let entries: [ShortcutConflictEntry]

    public init(entries: [ShortcutConflictEntry]) {
        self.entries = entries
    }

    public var hasConflicts: Bool {
        entries.contains { !$0.isAvailable }
    }
}
