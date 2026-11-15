import Foundation
import DoomCore

public enum PermissionDecision: Equatable, Sendable {
    case granted
    case requiresApproval(ApprovalRequest)
    case denied(reason: String)
}

/// Evaluates and enforces permission levels for autonomous tool execution.
/// Level 1 (Read-Only) and Level 2 (Reversible) can execute automatically.
/// Level 3 (Sensitive) strictly demands explicit user approval.
public final class PermissionManager: Sendable {
    public init() {}

    public func evaluate(
        step: TaskStep,
        limits: TaskPlanLimits
    ) -> PermissionDecision {
        switch step.permissionLevel {
        case .readOnly, .reversible:
            return .granted

        case .sensitive:
            if limits.requireApprovalForSensitive {
                let request = ApprovalRequest(
                    toolName: step.toolName,
                    reason: step.stepDescription,
                    target: step.arguments["path"] ?? step.arguments["command"] ?? step.arguments["target"] ?? "System Resource",
                    expectedResult: "Execute sensitive action [\(step.toolName)]"
                )
                return .requiresApproval(request)
            } else {
                return .granted
            }
        }
    }
}

