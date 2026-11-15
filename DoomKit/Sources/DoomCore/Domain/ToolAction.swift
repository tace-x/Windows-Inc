import Foundation

/// Metadata defining an executable autonomous tool.
public struct ToolAction: Identifiable, Sendable, Equatable {
    public let id: String
    public let name: String
    public let toolDescription: String
    public let permissionLevel: PermissionLevel
    public let requiredParameters: [String]

    public init(
        name: String,
        toolDescription: String,
        permissionLevel: PermissionLevel,
        requiredParameters: [String] = []
    ) {
        self.id = name
        self.name = name
        self.toolDescription = toolDescription
        self.permissionLevel = permissionLevel
        self.requiredParameters = requiredParameters
    }
}

