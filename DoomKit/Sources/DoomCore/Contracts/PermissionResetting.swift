import Foundation

public enum DetailedPermissionStatus: String, Sendable, Equatable, CaseIterable {
    case granted = "Granted"
    case notGranted = "Not Granted"
    case notDetermined = "Not Determined"
    case requiresUserAction = "Requires User Action"
    case statusUnavailable = "Status Unavailable"
}

public struct ManagedPermissionItem: Identifiable, Sendable, Equatable {
    public let id: String
    public let service: String
    public let displayName: String
    public let whyNeeded: String
    public let status: DetailedPermissionStatus
    public let canReset: Bool
    public let reauthorizationGuide: String
    public let settingsURLString: String?

    public init(
        id: String,
        service: String,
        displayName: String,
        whyNeeded: String,
        status: DetailedPermissionStatus,
        canReset: Bool = true,
        reauthorizationGuide: String,
        settingsURLString: String? = nil
    ) {
        self.id = id
        self.service = service
        self.displayName = displayName
        self.whyNeeded = whyNeeded
        self.status = status
        self.canReset = canReset
        self.reauthorizationGuide = reauthorizationGuide
        self.settingsURLString = settingsURLString
    }
}

public struct PermissionResetResult: Sendable, Equatable {
    public let service: String
    public let exitCode: Int32
    public let output: String
    public let isSuccess: Bool
    public let timestamp: Date

    public init(
        service: String,
        exitCode: Int32,
        output: String,
        isSuccess: Bool,
        timestamp: Date = Date()
    ) {
        self.service = service
        self.exitCode = exitCode
        self.output = output
        self.isSuccess = isSuccess
        self.timestamp = timestamp
    }
}

public protocol PermissionResetting: Sendable {
    func inspectPermissions() async -> [ManagedPermissionItem]
    func resetPermission(service: String) async -> PermissionResetResult
    func resetAllPermissions() async -> PermissionResetResult
}
