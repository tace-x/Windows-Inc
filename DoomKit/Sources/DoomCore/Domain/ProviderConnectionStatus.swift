import Foundation

public enum ProviderConnectionStatus: String, Codable, Sendable, Equatable {
    case notConfigured = "Not Configured"
    case connecting = "Connecting"
    case connected = "Connected"
    case authenticationFailed = "Authentication Failed"
    case rateLimited = "Rate Limited"
    case serviceUnavailable = "Service Unavailable"
    case networkUnavailable = "Network Unavailable"
    case invalidConfiguration = "Invalid Configuration"
    case unknownError = "Unknown Error"

    public var isConnected: Bool {
        self == .connected
    }

    public var displayName: String {
        rawValue
    }
}

