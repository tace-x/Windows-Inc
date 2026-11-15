import Foundation

/// Defines permission levels for autonomous tool execution.
/// - Level 1 (Read-Only): Analyzes supplied text, inspects selected files, computes results. Safe.
/// - Level 2 (Reversible): Prepares drafts or patches without applying them. Reversible.
/// - Level 3 (Sensitive): Modifies files, executes shell commands, or alters settings. STRICTLY requires explicit user confirmation.
public enum PermissionLevel: Int, Comparable, Sendable, Codable {
    case readOnly = 1
    case reversible = 2
    case sensitive = 3

    public static func < (lhs: PermissionLevel, rhs: PermissionLevel) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    public var displayName: String {
        switch self {
        case .readOnly: return "Read-Only (Level 1)"
        case .reversible: return "Reversible (Level 2)"
        case .sensitive: return "Sensitive / Requires Approval (Level 3)"
        }
    }

    public var requiresExplicitApproval: Bool {
        self == .sensitive
    }
}

