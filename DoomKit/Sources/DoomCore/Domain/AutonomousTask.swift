import Foundation

public enum AutonomousTaskStatus: String, Codable, Sendable, Equatable {
    case planning = "Planning"
    case executing = "Executing"
    case awaitingApproval = "Awaiting Approval"
    case completed = "Completed"
    case failed = "Failed"
    case cancelled = "Cancelled"
}

/// Represents an autonomous workflow task consisting of planned sequential steps.
public struct AutonomousTask: Identifiable, Equatable, Sendable, Codable {
    public let id: UUID
    public let goal: String
    public var steps: [TaskStep]
    public var currentStepIndex: Int
    public var status: AutonomousTaskStatus
    public var finalSummary: String?
    public var pendingApproval: ApprovalRequest?

    public init(
        id: UUID = UUID(),
        goal: String,
        steps: [TaskStep] = [],
        currentStepIndex: Int = 0,
        status: AutonomousTaskStatus = .planning,
        finalSummary: String? = nil,
        pendingApproval: ApprovalRequest? = nil
    ) {
        self.id = id
        self.goal = goal
        self.steps = steps
        self.currentStepIndex = currentStepIndex
        self.status = status
        self.finalSummary = finalSummary
        self.pendingApproval = pendingApproval
    }

    public var isTerminal: Bool {
        status == .completed || status == .failed || status == .cancelled
    }
}

