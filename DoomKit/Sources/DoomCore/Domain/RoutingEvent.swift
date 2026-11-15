import Foundation

/// Represents a provider routing and failover sequence execution.
/// STRICT PRIVACY: Zero user prompt text, zero response content, zero window or application metadata.
public struct RoutingEvent: Equatable, Sendable, Codable, Identifiable {
    public let id: UUID
    public let timestamp: Date
    public let initialProvider: ProviderID
    public let attemptedProviders: [ProviderID]
    public let winningProvider: ProviderID?
    public let isSuccess: Bool
    public let durationSeconds: Double
    public let failureReasons: [ProviderID: ProviderFailureCategory]

    public init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        initialProvider: ProviderID,
        attemptedProviders: [ProviderID],
        winningProvider: ProviderID?,
        isSuccess: Bool,
        durationSeconds: Double,
        failureReasons: [ProviderID: ProviderFailureCategory] = [:]
    ) {
        self.id = id
        self.timestamp = timestamp
        self.initialProvider = initialProvider
        self.attemptedProviders = attemptedProviders
        self.winningProvider = winningProvider
        self.isSuccess = isSuccess
        self.durationSeconds = durationSeconds
        self.failureReasons = failureReasons
    }

    public var didFailover: Bool {
        attemptedProviders.count > 1
    }
}

