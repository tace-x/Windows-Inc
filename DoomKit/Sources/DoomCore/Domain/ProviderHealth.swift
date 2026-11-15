import Foundation

public struct ProviderHealth: Equatable, Sendable, Codable {
    public var providerID: ProviderID
    public var lastSuccessAt: Date?
    public var lastFailureAt: Date?
    public var consecutiveFailureCount: Int
    public var lastErrorCategory: String?
    public var lastDurationSeconds: Double?
    public var connectionState: ProviderConnectionStatus

    public init(
        providerID: ProviderID,
        lastSuccessAt: Date? = nil,
        lastFailureAt: Date? = nil,
        consecutiveFailureCount: Int = 0,
        lastErrorCategory: String? = nil,
        lastDurationSeconds: Double? = nil,
        connectionState: ProviderConnectionStatus = .notConfigured
    ) {
        self.providerID = providerID
        self.lastSuccessAt = lastSuccessAt
        self.lastFailureAt = lastFailureAt
        self.consecutiveFailureCount = consecutiveFailureCount
        self.lastErrorCategory = lastErrorCategory
        self.lastDurationSeconds = lastDurationSeconds
        self.connectionState = connectionState
    }

    public mutating func recordSuccess(durationSeconds: Double? = nil) {
        self.lastSuccessAt = Date()
        self.consecutiveFailureCount = 0
        self.lastErrorCategory = nil
        if let duration = durationSeconds {
            self.lastDurationSeconds = duration
        }
        self.connectionState = .connected
    }

    public mutating func recordFailure(category: ProviderFailureCategory, durationSeconds: Double? = nil, message: String? = nil) {
        self.lastFailureAt = Date()
        self.consecutiveFailureCount += 1
        self.lastErrorCategory = message ?? category.rawValue
        if let duration = durationSeconds {
            self.lastDurationSeconds = duration
        }
        switch category {
        case .authentication:
            self.connectionState = .authenticationFailed
        case .rateLimit:
            self.connectionState = .rateLimited
        case .networkUnavailable:
            self.connectionState = .networkUnavailable
        case .serviceUnavailable:
            self.connectionState = .serviceUnavailable
        case .configuration:
            self.connectionState = .invalidConfiguration
        case .malformedResponse, .other:
            self.connectionState = .unknownError
        }
    }
}

