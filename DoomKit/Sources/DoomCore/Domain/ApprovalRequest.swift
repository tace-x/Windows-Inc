import Foundation

/// Encapsulates a proposed sensitive tool action requiring explicit user confirmation.
public struct ApprovalRequest: Identifiable, Equatable, Sendable, Codable {
    public let id: UUID
    public let toolName: String
    public let reason: String
    public let target: String
    public let expectedResult: String

    public init(
        id: UUID = UUID(),
        toolName: String,
        reason: String,
        target: String,
        expectedResult: String
    ) {
        self.id = id
        self.toolName = toolName
        self.reason = reason
        self.target = target
        self.expectedResult = expectedResult
    }
}

