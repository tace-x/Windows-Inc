import Foundation

/// Safety constraints preventing infinite autonomous loops and runaway executions.
public struct TaskPlanLimits: Equatable, Sendable, Codable {
    public var maxSteps: Int
    public var timeoutSeconds: Double
    public var requireApprovalForSensitive: Bool

    public init(
        maxSteps: Int = 5,
        timeoutSeconds: Double = 60.0,
        requireApprovalForSensitive: Bool = true
    ) {
        self.maxSteps = maxSteps
        self.timeoutSeconds = timeoutSeconds
        self.requireApprovalForSensitive = requireApprovalForSensitive
    }

    public static let `default` = TaskPlanLimits()
}

