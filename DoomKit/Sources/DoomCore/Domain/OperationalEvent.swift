import Foundation

public struct OperationalEvent: Equatable, Sendable, Codable, Identifiable {
    public let id: UUID
    public let timestamp: Date
    public let providerID: ProviderID
    public let requestedModel: String
    public let actualServingModel: String?
    public let isSuccess: Bool
    public let durationSeconds: Double
    public let timeToFirstTokenSeconds: Double?
    public let failoverSequence: [ProviderID]
    public let errorCategory: ProviderFailureCategory?
    public let tokenUsage: TokenUsage?

    public init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        providerID: ProviderID,
        requestedModel: String,
        actualServingModel: String? = nil,
        isSuccess: Bool,
        durationSeconds: Double,
        timeToFirstTokenSeconds: Double? = nil,
        failoverSequence: [ProviderID] = [],
        errorCategory: ProviderFailureCategory? = nil,
        tokenUsage: TokenUsage? = nil
    ) {
        self.id = id
        self.timestamp = timestamp
        self.providerID = providerID
        self.requestedModel = requestedModel
        self.actualServingModel = actualServingModel
        self.isSuccess = isSuccess
        self.durationSeconds = durationSeconds
        self.timeToFirstTokenSeconds = timeToFirstTokenSeconds
        self.failoverSequence = failoverSequence
        self.errorCategory = errorCategory
        self.tokenUsage = tokenUsage
    }
}

