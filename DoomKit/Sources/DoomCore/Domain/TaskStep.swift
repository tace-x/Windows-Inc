import Foundation

public enum TaskStepStatus: String, Codable, Sendable, Equatable {
    case pending = "Pending"
    case running = "Running"
    case awaitingApproval = "Awaiting Approval"
    case completed = "Completed"
    case failed = "Failed"
    case skipped = "Skipped"
}

/// Represents an individual step in a planned autonomous task workflow.
public struct TaskStep: Identifiable, Equatable, Sendable, Codable {
    public let id: UUID
    public let title: String
    public let stepDescription: String
    public let toolName: String
    public let arguments: [String: String]
    public let permissionLevel: PermissionLevel
    public var status: TaskStepStatus
    public var result: String?
    public var errorMessage: String?

    public init(
        id: UUID = UUID(),
        title: String,
        stepDescription: String,
        toolName: String,
        arguments: [String: String] = [:],
        permissionLevel: PermissionLevel,
        status: TaskStepStatus = .pending,
        result: String? = nil,
        errorMessage: String? = nil
    ) {
        self.id = id
        self.title = title
        self.stepDescription = stepDescription
        self.toolName = toolName
        self.arguments = arguments
        self.permissionLevel = permissionLevel
        self.status = status
        self.result = result
        self.errorMessage = errorMessage
    }
}

